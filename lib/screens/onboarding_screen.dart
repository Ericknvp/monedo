import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/account.dart';
import '../models/category.dart';
import '../services/account_service.dart';
import '../services/auth_service.dart';
import '../services/category_service.dart';
import '../services/category_visibility_service.dart';
import '../services/enabled_categories_service.dart';
import '../theme/app_theme.dart';
import '../utils/category_icons.dart';
import '../utils/currency_formatter.dart';
import '../widgets/currency_picker.dart';
import 'accounts_screen.dart';
import 'categories_screen.dart';

enum _StepKind { welcome, currency, accounts, categories }

class _Step {
  final _StepKind kind;
  const _Step(this.kind);
}

/// Asistente de configuración inicial. Según los flags, muestra un
/// recorrido completo (cuenta nueva) o solo los pasos que falten
/// (cuenta existente sin moneda y/o sin bolsillos configurados).
///
/// [showWelcome] también controla si se marca 'has_seen_onboarding' al
/// terminar (ver [_complete]): solo lo activa [OnboardingGate] antes de
/// registrarse/iniciar sesión (un único slide de bienvenida, sin repetir
/// el mismo argumento de venta que ya hizo la landing) — todos los demás
/// llamadores (cuenta ya creada, herramientas de prueba) lo pasan en false.
class OnboardingScreen extends StatefulWidget {
  final VoidCallback onFinish;
  final bool showWelcome;
  final bool showCurrency;
  final bool showAccounts;
  final bool showCategories;

  const OnboardingScreen({
    super.key,
    required this.onFinish,
    this.showWelcome = true,
    this.showCurrency = false,
    this.showAccounts = false,
    this.showCategories = false,
  });

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _controller = PageController();
  final _accountService = AccountService();
  final _categoryService = CategoryService();
  final _categoryVisibilityService = CategoryVisibilityService();
  StreamSubscription<List<AccountModel>>? _accountsSub;
  StreamSubscription<List<CategoryModel>>? _customCategoriesSub;
  StreamSubscription<Set<String>>? _disabledCategoriesSub;

  late final List<_Step> _steps = [
    if (widget.showWelcome) const _Step(_StepKind.welcome),
    if (widget.showCurrency) const _Step(_StepKind.currency),
    if (widget.showAccounts) const _Step(_StepKind.accounts),
    if (widget.showCategories) const _Step(_StepKind.categories),
  ];

  int _page = 0;
  Currency? _selectedCurrency;
  List<AccountModel> _accounts = [];
  bool _accountsLoaded = false;
  bool _autoOpenedAccountSheet = false;
  List<CategoryModel> _customCategories = [];
  Set<String> _disabledCategories = {};
  bool _saving = false;

  bool get _isLast => _page == _steps.length - 1;

  bool get _canProceed {
    switch (_steps[_page].kind) {
      case _StepKind.currency:
        return _selectedCurrency != null;
      case _StepKind.accounts:
        return _accounts.isNotEmpty;
      default:
        return true;
    }
  }

  @override
  void initState() {
    super.initState();
    if (widget.showAccounts) {
      final userId = FirebaseAuth.instance.currentUser?.uid ?? '';
      _accountsSub = _accountService.getAccounts(userId).listen((accounts) {
        if (!mounted) return;
        setState(() {
          _accounts = accounts;
          _accountsLoaded = true;
        });
        _maybeAutoOpenAccountSheet();
      });
    }
    if (widget.showCategories) {
      final userId = FirebaseAuth.instance.currentUser?.uid ?? '';
      _customCategoriesSub =
          _categoryService.getCategories(userId).listen((categories) {
        if (mounted) setState(() => _customCategories = categories);
      });
      _disabledCategoriesSub =
          _categoryVisibilityService.getDisabled(userId).listen((disabled) {
        if (mounted) setState(() => _disabledCategories = disabled);
      });
    }
  }

  @override
  void dispose() {
    _accountsSub?.cancel();
    _customCategoriesSub?.cancel();
    _disabledCategoriesSub?.cancel();
    _controller.dispose();
    super.dispose();
  }

  /// Abre el formulario de "Agregar bolsillo" automáticamente la primera
  /// vez que se llega a este paso sin ningún bolsillo creado — evita que
  /// el usuario tenga que tocar el botón para el primero. Espera a que
  /// llegue el primer snapshot real de Firestore ([_accountsLoaded]) antes
  /// de decidir, para no abrirlo de más si la cuenta ya tenía bolsillos
  /// (p. ej. al repetir la configuración inicial desde una cuenta existente).
  void _maybeAutoOpenAccountSheet() {
    if (_autoOpenedAccountSheet) return;
    if (!_accountsLoaded || _accounts.isNotEmpty) return;
    if (_steps.isEmpty || _steps[_page].kind != _StepKind.accounts) return;
    _autoOpenedAccountSheet = true;
    final userId = FirebaseAuth.instance.currentUser?.uid ?? '';
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) showAddAccountSheet(context, userId: userId);
    });
  }

  Future<void> _complete() async {
    if (widget.showWelcome) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('has_seen_onboarding', true);
    }
    // Publica las categorías que quedaron habilitadas para que el bot de
    // Telegram sepa dónde encajar un movimiento.
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    if (uid.isNotEmpty) {
      await EnabledCategoriesService().publish(uid);
    }
    widget.onFinish();
  }

  Future<void> _next() async {
    if (!_canProceed) return;

    if (_steps[_page].kind == _StepKind.currency) {
      setState(() => _saving = true);
      await AuthService().updateCurrency(_selectedCurrency!.code);
      CurrencyFormatter.setCurrency(_selectedCurrency!.code);
      if (mounted) setState(() => _saving = false);
    }

    if (_isLast) {
      await _complete();
    } else {
      if (MediaQuery.disableAnimationsOf(context)) {
        _controller.jumpToPage(_page + 1);
        return;
      }
      _controller.nextPage(
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: AppTheme.backgroundGradient),
        child: Stack(
          children: [
            Positioned(
              top: -90,
              left: -70,
              child: _blob(240, AppTheme.secondaryFixed, 0.18),
            ),
            Positioned(
              bottom: -120,
              right: -80,
              child: _blob(280, AppTheme.successFixed, 0.2),
            ),
            SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: Column(
                    children: [
                      const SizedBox(height: 12),
                      Expanded(
                        child: PageView.builder(
                          controller: _controller,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: _steps.length,
                          onPageChanged: (i) {
                            setState(() => _page = i);
                            _maybeAutoOpenAccountSheet();
                          },
                          itemBuilder: (context, i) => SingleChildScrollView(
                            padding: const EdgeInsets.fromLTRB(32, 12, 32, 12),
                            child: _buildStepContent(_steps[i]),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(28, 0, 28, 32),
                        child: Column(
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: List.generate(
                                _steps.length,
                                (i) => AnimatedContainer(
                                  duration: Duration(
                                      milliseconds:
                                          MediaQuery.disableAnimationsOf(
                                                  context)
                                              ? 0
                                              : 250),
                                  margin:
                                      const EdgeInsets.symmetric(horizontal: 4),
                                  width: i == _page ? 22 : 8,
                                  height: 8,
                                  decoration: BoxDecoration(
                                    color: i == _page
                                        ? AppTheme.secondaryFixed
                                        : Colors.white.withOpacity(0.24),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 28),
                            SizedBox(
                              width: double.infinity,
                              child: ElevatedButton(
                                onPressed:
                                    _canProceed && !_saving ? _next : null,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppTheme.successFixed,
                                  foregroundColor: Colors.white,
                                  disabledBackgroundColor:
                                      Colors.white.withOpacity(0.12),
                                  shape: const StadiumBorder(),
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 18),
                                  elevation: 0,
                                ),
                                child: _saving
                                    ? const SizedBox(
                                        width: 22,
                                        height: 22,
                                        child: CircularProgressIndicator(
                                            color: Colors.white,
                                            strokeWidth: 2.4),
                                      )
                                    : Text(
                                        _isLast ? 'Comenzar' : 'Siguiente',
                                        style: GoogleFonts.plusJakartaSans(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStepContent(_Step step) {
    switch (step.kind) {
      case _StepKind.welcome:
        return _buildWelcomeStep();
      case _StepKind.currency:
        return _buildCurrencyStep();
      case _StepKind.accounts:
        return _buildAccountsStep();
      case _StepKind.categories:
        return _buildCategoriesStep();
    }
  }

  Widget _buildWelcomeStep() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Image.asset(
          'assets/images/logomonedo_new.png',
          width: 92,
          height: 92,
          fit: BoxFit.contain,
        ),
        const SizedBox(height: 32),
        Text(
          'Bienvenido a Monedo',
          textAlign: TextAlign.center,
          style: GoogleFonts.plusJakartaSans(
            fontSize: 27,
            fontWeight: FontWeight.w700,
            color: Colors.white,
            letterSpacing: -0.3,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'Tu dinero, por fin tiene sentido.',
          textAlign: TextAlign.center,
          style: GoogleFonts.beVietnamPro(
            fontSize: 14.5,
            color: AppTheme.onPrimaryContainer,
            height: 1.6,
          ),
        ),
      ],
    );
  }

  Widget _buildCurrencyStep() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _stepIcon(Icons.payments_outlined),
        const SizedBox(height: 28),
        Text(
          '¿Qué moneda usas?',
          textAlign: TextAlign.center,
          style: GoogleFonts.plusJakartaSans(
            fontSize: 25,
            fontWeight: FontWeight.w700,
            color: Colors.white,
            letterSpacing: -0.3,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'Elige tu moneda para que Monedo muestre tus cifras correctamente.',
          textAlign: TextAlign.center,
          style: GoogleFonts.beVietnamPro(
            fontSize: 14.5,
            color: AppTheme.onPrimaryContainer,
            height: 1.6,
          ),
        ),
        const SizedBox(height: 28),
        CurrencyPickerField(
          selected: _selectedCurrency,
          onChanged: (c) => setState(() => _selectedCurrency = c),
        ),
      ],
    );
  }

  Widget _buildAccountsStep() {
    final userId = FirebaseAuth.instance.currentUser?.uid ?? '';
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _stepIcon(Icons.account_balance_wallet_outlined),
        const SizedBox(height: 28),
        Text(
          '¿Dónde tienes tu dinero?',
          textAlign: TextAlign.center,
          style: GoogleFonts.plusJakartaSans(
            fontSize: 25,
            fontWeight: FontWeight.w700,
            color: Colors.white,
            letterSpacing: -0.3,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'Agrega tu efectivo y crea bolsillos para tus cuentas bancarias o billeteras digitales, así separas tus saldos.',
          textAlign: TextAlign.center,
          style: GoogleFonts.beVietnamPro(
            fontSize: 14.5,
            color: AppTheme.onPrimaryContainer,
            height: 1.6,
          ),
        ),
        const SizedBox(height: 24),
        if (_accounts.isNotEmpty)
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: 16),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.07),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              children: [
                for (int i = 0; i < _accounts.length; i++) ...[
                  if (i > 0)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Divider(
                          height: 1, color: Colors.white.withOpacity(0.1)),
                    ),
                  Row(
                    children: [
                      const Icon(Icons.account_balance_wallet_rounded,
                          color: AppTheme.secondaryFixed, size: 16),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _accounts[i].name,
                          style: GoogleFonts.beVietnamPro(
                            color: Colors.white,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Text(
                        CurrencyFormatter.format(_accounts[i].balance),
                        style: GoogleFonts.beVietnamPro(
                          color: Colors.white70,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        OutlinedButton.icon(
          onPressed: () => showAddAccountSheet(context, userId: userId),
          icon: const Icon(Icons.add_rounded, size: 18),
          label: Text(
              _accounts.isEmpty ? 'Agregar bolsillo' : 'Agregar otro bolsillo'),
          style: OutlinedButton.styleFrom(
            foregroundColor: Colors.white,
            side: BorderSide(color: Colors.white.withOpacity(0.4)),
            shape: const StadiumBorder(),
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
            textStyle: GoogleFonts.beVietnamPro(
                fontSize: 14, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }

  Widget _buildCategoriesStep() {
    final userId = FirebaseAuth.instance.currentUser?.uid ?? '';
    final defaultNames = kDefaultCategoryIcons.keys.toList();
    final existingNames = {
      ...defaultNames,
      ..._customCategories.map((c) => c.name),
    };
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _stepIcon(Icons.category_rounded),
        const SizedBox(height: 28),
        Text(
          '¿Qué categorías usas?',
          textAlign: TextAlign.center,
          style: GoogleFonts.plusJakartaSans(
            fontSize: 25,
            fontWeight: FontWeight.w700,
            color: Colors.white,
            letterSpacing: -0.3,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'Dejamos las más comunes activadas. Toca una para desactivarla, '
          'o agrega las tuyas.',
          textAlign: TextAlign.center,
          style: GoogleFonts.beVietnamPro(
            fontSize: 14.5,
            color: AppTheme.onPrimaryContainer,
            height: 1.6,
          ),
        ),
        const SizedBox(height: 28),
        GridView.count(
          crossAxisCount: 3,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 20,
          crossAxisSpacing: 8,
          childAspectRatio: 0.85,
          children: [
            for (final name in defaultNames)
              _categoryTile(
                icon: kDefaultCategoryIcons[name]!,
                label: name,
                selected: !_disabledCategories.contains(name),
                onTap: () => _toggleDefaultCategory(userId, name),
              ),
            for (final c in _customCategories)
              _categoryTile(icon: c.icon, label: c.name, selected: true),
            _addCategoryTile(
              () => showAddCategorySheet(
                context,
                userId: userId,
                existingNames: existingNames,
              ),
            ),
          ],
        ),
      ],
    );
  }

  /// Activa/desactiva una categoría predeterminada. Actualización local
  /// optimista (no espera el round-trip de Firestore) + persistencia real
  /// vía [CategoryVisibilityService], igual que en Mis categorías.
  void _toggleDefaultCategory(String userId, String name) {
    final wasEnabled = !_disabledCategories.contains(name);
    setState(() {
      final next = {..._disabledCategories};
      wasEnabled ? next.add(name) : next.remove(name);
      _disabledCategories = next;
    });
    _categoryVisibilityService.setDisabled(
      userId: userId,
      category: name,
      disabled: wasEnabled,
    );
  }

  Widget _categoryTile({
    required IconData icon,
    required String label,
    required bool selected,
    VoidCallback? onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: selected
                      ? AppTheme.secondaryFixed.withOpacity(0.18)
                      : Colors.white.withOpacity(0.05),
                  shape: BoxShape.circle,
                  border: selected
                      ? null
                      : Border.all(color: Colors.white.withOpacity(0.18)),
                ),
                child: Icon(
                  icon,
                  size: 24,
                  color: selected
                      ? AppTheme.secondaryFixed
                      : Colors.white.withOpacity(0.35),
                ),
              ),
              if (selected)
                Positioned(
                  right: -2,
                  top: -2,
                  child: Container(
                    width: 18,
                    height: 18,
                    decoration: BoxDecoration(
                      color: AppTheme.successFixed,
                      shape: BoxShape.circle,
                      border: Border.all(color: AppTheme.navyFixed, width: 2),
                    ),
                    child: const Icon(Icons.check_rounded,
                        color: Colors.white, size: 12),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.beVietnamPro(
              color: selected ? Colors.white : Colors.white.withOpacity(0.45),
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _addCategoryTile(VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white.withOpacity(0.35)),
            ),
            child: Icon(Icons.add_rounded, color: Colors.white70, size: 24),
          ),
          const SizedBox(height: 8),
          Text(
            'Agregar',
            style: GoogleFonts.beVietnamPro(
              color: Colors.white70,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _stepIcon(IconData icon) {
    return Container(
      width: 84,
      height: 84,
      decoration: BoxDecoration(
        color: AppTheme.secondaryFixed.withOpacity(0.16),
        shape: BoxShape.circle,
      ),
      child: Icon(icon, color: AppTheme.secondaryFixed, size: 38),
    );
  }

  Widget _blob(double size, Color color, double opacity) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color.withOpacity(opacity),
      ),
    );
  }
}
