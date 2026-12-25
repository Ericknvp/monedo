import '../widgets/quick_actions.dart';
import '../widgets/app_toast.dart';
import 'recurring_transactions_screen.dart';
import 'export_screen.dart';
import '../widgets/section_stack.dart';
import '../widgets/transaction_detail_sheet.dart';
import '../widgets/desktop_sidebar.dart';
import '../utils/modal_motion.dart';
import '../widgets/section_navigation.dart';
import '../utils/money.dart';
import '../utils/balance_visibility.dart';
import '../widgets/masked_balance.dart';
import '../services/recurring_transaction_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:google_fonts/google_fonts.dart';
import 'dart:async';
import '../services/auth_service.dart';
import '../services/transaction_service.dart';
import '../services/category_service.dart';
import '../services/category_color_service.dart';
import '../services/category_visibility_service.dart';
import '../services/account_service.dart';
import '../services/expense_reminder_service.dart';
import '../services/goal_service.dart';
import '../models/transaction.dart';
import '../models/user_model.dart';
import '../models/category.dart';
import '../models/account.dart';
import '../models/goal.dart';
import '../theme/app_theme.dart';
import '../utils/currency_formatter.dart';
import '../utils/category_icons.dart';
import '../utils/category_colors.dart';
import '../utils/category_visibility.dart';
import '../widgets/balance_card.dart';

import '../widgets/accounts_summary.dart';
import '../widgets/transaction_tile.dart';
import '../widgets/update_dialog.dart';
import '../widgets/branded_loading_screen.dart';
import '../widgets/fade_slide_in.dart';
import '../widgets/undo_toast.dart';
import 'package:tutorial_coach_mark/tutorial_coach_mark.dart';
import '../widgets/coach_mark.dart';
import '../utils/onboarding_tour.dart';
import 'add_transaction_screen.dart';
import 'transactions_screen.dart';
import 'statistics_screen.dart';
import 'goals_screen.dart';
import 'about_screen.dart';

import 'login_screen.dart';
import 'accounts_screen.dart';
import 'categories_screen.dart';
import 'budgets_screen.dart';

const _greetingMonths = [
  'enero',
  'febrero',
  'marzo',
  'abril',
  'mayo',
  'junio',
  'julio',
  'agosto',
  'septiembre',
  'octubre',
  'noviembre',
  'diciembre',
];

String _formatGreetingDate(DateTime d) =>
    '${d.day} de ${_greetingMonths[d.month - 1]}';

class _MonthData {
  final DateTime month;
  final double income;
  final double expenses;
  const _MonthData(
      {required this.month, required this.income, required this.expenses});
}

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen>
    with WidgetsBindingObserver {
  Timer? _dayTimer;
  DateTime _day = DateTime.now();
  bool _syncing = false;
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _syncDay(force: true);
  }

  Future<void> _syncDay({bool force = false}) async {
    final now = DateTime.now();
    final changed = !DateUtils.isSameDay(_day, now);
    if (changed && mounted) setState(() => _day = now);
    if (_syncing || (!changed && !force)) return;
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    _syncing = true;
    try {
      await RecurringTransactionService().generateDueTransactions(uid);
      if (!kIsWeb) await ExpenseReminderService().evaluate(uid);
    } catch (_) {/* El inicio sigue disponible sin red. */} finally {
      _syncing = false;
    }
  }

  final _authService = AuthService();
  final _txService = TransactionService();
  final _categoryService = CategoryService();
  final _categoryColorService = CategoryColorService();
  final _categoryVisibilityService = CategoryVisibilityService();
  final _accountService = AccountService();
  final _goalService = GoalService();
  StreamSubscription<List<CategoryModel>>? _categorySub;
  StreamSubscription<Map<String, Color>>? _categoryColorSub;
  StreamSubscription<Set<String>>? _categoryVisibilitySub;
  int _selectedIndex = 0;
  UserModel? _currentUser;

  // Llaves de los widgets que señala el recorrido guiado de bienvenida
  // (ver [OnboardingTour]) en la pestaña de inicio. Se comparten entre las
  // variantes móvil y de escritorio porque solo una está montada/visible
  // según el ancho de pantalla.
  final _tourPrivacyToggleKey =
      GlobalKey(debugLabel: 'onboarding_privacy_toggle');
  final _tourAccountsCardKey =
      GlobalKey(debugLabel: 'onboarding_accounts_card');
  final _tourAddButtonKey = GlobalKey(debugLabel: 'onboarding_add_button');
  final _tourNavKey = GlobalKey(debugLabel: 'onboarding_nav');
  final _tourRecentActivityKey =
      GlobalKey(debugLabel: 'onboarding_recent_activity');
  bool _homeTourTriggered = false;

  // Nota: estas listas solo se usan en el menú lateral de escritorio.
  // La barra de navegación de móvil tiene sus propios destinos fijos.
  static const _sectionTitles = [
    'Vista general',
    'Movimientos',
    'Estadísticas',
    'Metas de ahorro',
    'Mis bolsillos',
    'Mis categorías',
    'Presupuestos',
    'Ajustes',
  ];

  @override
  void initState() {
    super.initState();
    _loadUser();
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    WidgetsBinding.instance.addObserver(this);
    _dayTimer = Timer.periodic(const Duration(minutes: 1), (_) => _syncDay());
    if (!kIsWeb) ExpenseReminderService().evaluate(uid);
    _categorySub = _categoryService.getCategories(uid).listen((categories) {
      CategoryIconRegistry.customIcons.value = {
        for (final c in categories) c.name: c.icon,
      };
    });
    _categoryColorSub = _categoryColorService.getColors(uid).listen((colors) {
      CategoryColorRegistry.customColors.value = colors;
    });
    _categoryVisibilitySub =
        _categoryVisibilityService.getDisabled(uid).listen((disabled) {
      CategoryVisibilityRegistry.disabled.value = disabled;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // El aviso es para descargar el APK de Android: no aplica en la
      // versión de escritorio.
      if (mounted && MediaQuery.of(context).size.width < 900) {
        checkAndShowUpdateDialog(context);
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _dayTimer?.cancel();
    _categorySub?.cancel();
    _categoryColorSub?.cancel();
    _categoryVisibilitySub?.cancel();
    super.dispose();
  }

  Future<void> _loadUser() async {
    final user = await _authService.getCurrentUserData();
    if (mounted) setState(() => _currentUser = user);
  }

  /// Cambia de pestaña y, si corresponde, dispara el recorrido guiado de
  /// esa sección (ver doc de [OnboardingTour]: solo se muestra una vez a
  /// cuentas nuevas, y nunca en Ajustes).
  void _setIndex(int index) {
    FocusManager.instance.primaryFocus?.unfocus();
    if (index == _selectedIndex) return;
    setState(() => _selectedIndex = index);
    _maybeShowSectionTour(index);
  }

  /// Recorrido de la pestaña de inicio: se dispara una sola vez, cuando
  /// llega el primer snapshot real de cuentas (para que "Dónde está tu
  /// dinero" ya tenga su contenido definitivo antes de señalarla).
  void _maybeShowHomeTour() {
    if (_homeTourTriggered) return;
    _homeTourTriggered = true;
    _maybeShowSectionTour(0);
  }

  Future<void> _maybeShowSectionTour(int index) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    final isDesktop =
        mounted ? MediaQuery.of(context).size.width >= 900 : false;

    late final String section;
    late final List<CoachStep> Function() buildSteps;
    switch (index) {
      case 0:
        section = OnboardingTour.dashboard;
        // Los mismos widgets viven en posiciones muy distintas según el
        // layout: el botón de agregar y la barra de navegación están arriba
        // en escritorio pero abajo en móvil, así que cada uno necesita su
        // propia alineación de burbuja para no salirse de la pantalla.
        buildSteps = () => [
              CoachStep(
                key: _tourAddButtonKey,
                title: 'Registra un movimiento',
                description:
                    'Toca aquí cada vez que gastes o recibas dinero. Es el '
                    'atajo que más vas a usar.',
                shape:
                    isDesktop ? ShapeLightFocus.RRect : ShapeLightFocus.Circle,
                // En móvil el FAB vive pegado a la esquina inferior, muy
                // cerca de la barra de navegación: alinear la burbuja
                // "arriba del objetivo" con el cálculo automático la deja
                // solapando el propio botón en vez de señalarlo. Una
                // posición fija, lejos del borde inferior, evita el choque
                // sin importar el tamaño real de la burbuja.
                align: isDesktop ? ContentAlign.bottom : ContentAlign.custom,
                customPosition:
                    isDesktop ? null : CustomTargetContentPosition(bottom: 170),
              ),
              CoachStep(
                key: _tourPrivacyToggleKey,
                title: 'Modo privado',
                description:
                    'Toca aquí para ocultar tus montos al instante, ideal si '
                    'alguien más está mirando la pantalla.',
                shape: ShapeLightFocus.Circle,
                align: ContentAlign.bottom,
              ),
              CoachStep(
                key: _tourAccountsCardKey,
                title: 'Mis bolsillos',
                description:
                    'Toca un bolsillo para editar su nombre o actualizar el saldo. En Administrar puedes verlos todos.',
                align: isDesktop ? ContentAlign.top : ContentAlign.bottom,
              ),
              if (isDesktop)
                CoachStep(
                  key: _tourRecentActivityKey,
                  title: 'Actividad reciente',
                  description:
                      'Tus últimos movimientos del mes, siempre a la vista '
                      'sin salir del inicio.',
                  align: ContentAlign.top,
                ),
              CoachStep(
                key: _tourNavKey,
                title: 'Navega por la app',
                description:
                    'Desde aquí saltas entre tus movimientos, estadísticas, '
                    'metas y ajustes.',
                align: ContentAlign.custom,
                customPosition: CustomTargetContentPosition(
                    top: isDesktop ? 140 : null,
                    bottom: isDesktop ? null : 170),
              ),
            ];
        break;
      case 1:
        section = OnboardingTour.movements;
        buildSteps = () => [
              CoachStep(
                key: OnboardingTargets.searchBar,
                title: 'Busca cualquier movimiento',
                description: 'Escribe una palabra de la descripción o nota y '
                    'aparecerá al instante.',
                align: ContentAlign.bottom,
              ),
              CoachStep(
                key: OnboardingTargets.filters,
                title: 'Filtra a tu gusto',
                description: 'Combina tipo, fecha, categoría o bolsillo para '
                    'encontrar justo lo que buscas.',
                align: ContentAlign.bottom,
              ),
              CoachStep(
                key: OnboardingTargets.exportButton,
                title: 'Exporta tus datos',
                description:
                    'Descarga tus movimientos en Excel o PDF cuando los '
                    'necesites fuera de la app.',
                align: ContentAlign.bottom,
              ),
            ];
        break;
      case 2:
        section = OnboardingTour.statistics;
        buildSteps = () => [
              CoachStep(
                key: OnboardingTargets.monthSelector,
                title: 'Cambia de periodo',
                description:
                    'Elige mes, semana o día. Toca la fecha para saltar a otro periodo.',
                align: ContentAlign.bottom,
              ),
              CoachStep(
                key: OnboardingTargets.categoryBreakdown,
                title: 'Tus gastos por categoría',
                description:
                    'Toca una categoría para ver los gastos del periodo elegido.',
                align: ContentAlign.top,
              ),
            ];
        break;
      case 3:
        section = OnboardingTour.goals;
        buildSteps = () => [
              CoachStep(
                key: OnboardingTargets.createGoal,
                title: 'Crea tu primera meta',
                description:
                    'Elige el monto y, si quieres, una fecha para ver cuánto ahorrar cada mes.',
                align: ContentAlign.top,
              ),
            ];
        break;
      default:
        // Ajustes (y pestañas exclusivas de escritorio) no tienen recorrido.
        return;
    }

    if (!await OnboardingTour.shouldShow(uid, section)) return;
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      showCoachMarkTour(
        context: context,
        steps: buildSteps(),
        onDone: () => OnboardingTour.markSeen(uid, section),
      );
    });
  }

  Stream<List<_MonthData>> _loadChartData(String userId) =>
      _txService.getTransactions(userId).map((all) {
        final now = DateTime.now();
        final result = <_MonthData>[];
        for (int i = 5; i >= 0; i--) {
          final d = DateTime(now.year, now.month - i, 1);
          final transactions = all
              .where((t) => t.date.year == d.year && t.date.month == d.month)
              .toList();
          result.add(_MonthData(
            month: d,
            income: _txService.calculateIncome(transactions),
            expenses: _txService.calculateExpenses(transactions),
          ));
        }
        return result;
      });

  Future<void> _logout() async {
    await _authService.logout();
    if (mounted) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const LoginScreen()),
      );
    }
  }

  Future<bool?> _confirmLogout() => showDialog<bool>(
        context: context,
        animationStyle: modalMotion(context),
        builder: (ctx) => AlertDialog(
          backgroundColor: AppTheme.surfaceContainerLowest,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text('¿Cerrar sesión?',
              style: GoogleFonts.plusJakartaSans(
                  color: AppTheme.primary, fontWeight: FontWeight.w600)),
          content: Text('¿Seguro que quieres salir de tu cuenta?',
              style:
                  GoogleFonts.beVietnamPro(color: AppTheme.onSurfaceVariant)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text('Cancelar',
                  style: TextStyle(color: AppTheme.onSurfaceVariant)),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text('Salir',
                  style: TextStyle(
                      color: AppTheme.errorRed, fontWeight: FontWeight.w600)),
            ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final userId = FirebaseAuth.instance.currentUser?.uid ?? '';
    final now = DateTime.now();
    final isDesktop = MediaQuery.of(context).size.width >= 900;

    final reduced = MediaQuery.disableAnimationsOf(context);
    return TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: Duration(milliseconds: reduced ? 0 : 340),
        curve: Curves.easeOutCubic,
        builder: (_, v, child) => Opacity(
            opacity: v,
            child: Transform.translate(
                offset: Offset(0, reduced ? 0 : 14 * (1 - v)), child: child)),
        child: QuickActionShortcuts(
            open: _quickActions,
            child: isDesktop
                ? _buildDesktop(userId, now)
                : _buildMobile(userId, now)));
  }

  bool _actionsOpen = false;
  Future<void> _quickActions() async {
    if (_actionsOpen || ModalRoute.of(context)?.isCurrent != true) return;
    _actionsOpen = true;
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    bool desktop() => MediaQuery.sizeOf(context).width >= 900;
    try {
      await showQuickActions(context, [
        QuickAction(Icons.arrow_upward_rounded, 'Registrar gasto',
            () => openAddTransaction(context), 'nuevo agregar movimiento'),
        QuickAction(
            Icons.arrow_downward_rounded,
            'Registrar ingreso',
            () => openAddTransaction(context, initialIncome: true),
            'nuevo agregar movimiento'),
        QuickAction(Icons.swap_horiz_rounded, 'Transferir entre bolsillos',
            () async {
          try {
            final accounts = await _accountService
                .getAccounts(uid)
                .first
                .timeout(const Duration(seconds: 8));
            if (!mounted ||
                ModalRoute.of(context)?.isCurrent != true ||
                uid != FirebaseAuth.instance.currentUser?.uid) return;
            if (accounts.length < 2) {
              if (desktop()) {
                _setIndex(4);
              } else {
                openAccountsScreen(context);
              }
              showAppToast(context,
                  message: 'Necesitas dos bolsillos activos para transferir.',
                  icon: Icons.info_outline_rounded);
              return;
            }
            showTransferSheet(context, accounts: accounts);
          } catch (_) {
            if (mounted)
              showAppToast(context,
                  message: 'No se pudieron cargar los bolsillos.',
                  icon: Icons.error_outline);
          }
        }, 'mover saldo dinero transferencia'),
        QuickAction(
            Icons.flag_outlined,
            'Crear meta',
            () => openNewGoal(context, uid, _goalService),
            'ahorrar ahorro nueva'),
        QuickAction(Icons.account_balance_wallet_outlined, 'Nuevo bolsillo',
            () => showAddAccountSheet(context, userId: uid), 'crear cuenta'),
        QuickAction(
            Icons.repeat_rounded,
            'Movimientos recurrentes',
            () => openRecurringTransactionsScreen(context),
            'pagos automáticos programados'),
        QuickAction(
            BalanceVisibility.hidden
                ? Icons.visibility_outlined
                : Icons.visibility_off_outlined,
            BalanceVisibility.hidden ? 'Mostrar saldos' : 'Ocultar saldos',
            BalanceVisibility.toggle,
            'privacidad montos'),
        QuickAction(Icons.ios_share_rounded, 'Exportar datos',
            () => openExportScreen(context), 'excel csv descargar'),
        for (final (i, item) in <(IconData, String)>[
          (Icons.home_outlined, 'Inicio'),
          (Icons.receipt_long_outlined, 'Movimientos'),
          (Icons.insights_rounded, 'Estadísticas'),
          (Icons.savings_outlined, 'Metas'),
          (Icons.account_balance_wallet_outlined, 'Bolsillos'),
          (Icons.category_outlined, 'Categorías'),
          (Icons.pie_chart_outline_rounded, 'Presupuestos'),
          (Icons.settings_outlined, 'Ajustes')
        ].indexed)
          QuickAction(item.$1, 'Ir a ' + item.$2, () {
            if (!desktop()) {
              if (i == 4) {
                openAccountsScreen(context);
                return;
              }
              if (i == 5) {
                openCategoriesScreen(context);
                return;
              }
              if (i == 6) {
                openBudgetsScreen(context);
                return;
              }
            }
            _setIndex(i);
          },
              i == 7
                  ? 'preferencias ayuda soporte'
                  : i == 4
                      ? 'ajustar saldo'
                      : '')
      ]);
    } finally {
      _actionsOpen = false;
    }
  }

  // ── DESKTOP ───────────────────────────────────────────────────
  Widget _buildDesktop(String userId, DateTime now) {
    final pages = [
      _buildDesktopHome(userId, now),
      const TransactionsScreen(),
      StatisticsScreen(key: ValueKey(userId), today: _day),
      const GoalsScreen(),
      const AccountsScreen(embedded: true),
      const CategoriesScreen(embedded: true),
      const BudgetsScreen(embedded: true),
      SettingsScreen(
          onUsernameChanged: _loadUser, memberSince: _currentUser?.createdAt),
    ];
    final safeIndex = _selectedIndex.clamp(0, pages.length - 1);

    return Scaffold(
      backgroundColor: AppTheme.background,
      body: Row(
        children: [
          _buildSidebar(),
          Expanded(
            child: Column(
              children: [
                _buildDesktopHeader(userId),
                // IndexedStack (no un simple pages[safeIndex]) para que las
                // pestañas no se destruyan y reconstruyan al navegar entre
                // ellas: así los StreamBuilder de cada una (saldo, etc.) no
                // pierden su suscripción ni vuelven a emitir un snapshot
                // vacío de arranque, que disparaba de nuevo animaciones
                // (conteo del balance) que solo deben verse una vez.
                Expanded(
                    child: SectionStack(index: safeIndex, children: pages)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSidebar() => DesktopSidebar(
      key: _tourNavKey,
      index: _selectedIndex,
      username: _currentUser?.username ?? 'Usuario',
      onSelect: _setIndex,
      onLogout: () async {
        if (await _confirmLogout() == true && mounted) await _logout();
      });
  Widget _buildDesktopHeader(String userId) {
    final now = DateTime.now();
    const months = [
      'enero',
      'febrero',
      'marzo',
      'abril',
      'mayo',
      'junio',
      'julio',
      'agosto',
      'septiembre',
      'octubre',
      'noviembre',
      'diciembre'
    ];
    final dateStr = '${now.day} de ${months[now.month - 1]} de ${now.year}';

    return Container(
      height: 72,
      padding: const EdgeInsets.symmetric(horizontal: 28),
      decoration: BoxDecoration(
        color: AppTheme.background,
        border: Border(bottom: BorderSide(color: AppTheme.surfaceVariant)),
      ),
      child: Row(
        children: [
          Expanded(
              child: AnimatedSwitcher(
                  duration: Duration(
                      milliseconds:
                          MediaQuery.disableAnimationsOf(context) ? 0 : 160),
                  layoutBuilder: (current, previous) => Stack(
                      alignment: Alignment.centerLeft,
                      children: [...previous, if (current != null) current]),
                  child: Align(
                      key: ValueKey(_selectedIndex),
                      alignment: Alignment.centerLeft,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _sectionTitles[_selectedIndex],
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.plusJakartaSans(
                              color: AppTheme.primary,
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            dateStr,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.beVietnamPro(
                              color: AppTheme.onSurfaceVariant,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      )))),
          Tooltip(
              message: 'Acciones rápidas · Ctrl + K o F2',
              child: TextButton.icon(
                  onPressed: _quickActions,
                  icon: const Icon(Icons.bolt_rounded),
                  label: const Text('Atajos  F2'))),
          const SizedBox(width: 12),
          ElevatedButton.icon(
            key: _tourAddButtonKey,
            onPressed: () => openAddTransaction(context),
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('Agregar movimiento'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.successFixed,
              foregroundColor: Colors.white,
              shape: const StadiumBorder(),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              elevation: 0,
              textStyle: GoogleFonts.beVietnamPro(
                  fontSize: 13, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  // ── DESKTOP HOME ──────────────────────────────────────────────
  Widget _accountSection(
      AsyncSnapshot<List<AccountModel>> snapshot, String userId) {
    if (snapshot.hasError) {
      return const Text('No se pudieron cargar los bolsillos.');
    }
    if (!snapshot.hasData) {
      return const LinearProgressIndicator(
          minHeight: 2, semanticsLabel: 'Cargando bolsillos');
    }
    return _homeEntry(
        70,
        AccountsSummaryCard(
            key: _tourAccountsCardKey,
            onAdd: () => showAddAccountSheet(context, userId: userId),
            accounts: snapshot.requireData));
  }

  Widget _homeEntry(int delay, Widget child) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return FadeSlideIn(delay: Duration(milliseconds: delay), child: child);
  }

  Widget _breakdown(String uid, double available, List<TransactionModel> month,
      double income, double expenses) {
    const style = TextStyle(color: Colors.white, fontSize: 13);
    Widget line(String label, Widget value) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(children: [
          Expanded(child: Text(label, style: style)),
          Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: value))
        ]));
    final net = moneyTotal(month
        .where((t) => t.goalId != null)
        .map((t) => t.kind == MovementKind.saving ? t.amount : -t.amount));
    return StreamBuilder<List<GoalModel>>(
        stream: _goalService.getGoals(uid),
        builder: (context, snapshot) {
          if (snapshot.hasError)
            return const Text('No se pudieron cargar las metas.', style: style);
          if (!snapshot.hasData) return const LinearProgressIndicator();
          final saved = moneyTotal(snapshot.data!.map((g) => g.savedAmount));
          return Column(children: [
            line('En metas', MaskedAmount(saved, style: style)),
            line('Patrimonio (bolsillos + metas)',
                MaskedAmount(moneyTotal([available, saved]), style: style)),
            line('Cambio neto en metas este mes',
                MaskedAmount(net, style: style)),
            line(
                'Resultado / ingresos del mes',
                ValueListenableBuilder<bool>(
                    valueListenable: BalanceVisibility.hiddenNotifier,
                    builder: (_, hidden, child) => Text(
                        hidden
                            ? BalanceVisibility.mask
                            : income <= 0
                                ? 'Sin ingresos'
                                : (((income - expenses) / income * 100)
                                        .toStringAsFixed(1) +
                                    ' %'),
                        style: style))),
          ]);
        });
  }

  Widget _buildDesktopHome(String userId, DateTime now) {
    return StreamBuilder<List<AccountModel>>(
      stream: _accountService.getAccounts(userId),
      builder: (context, accSnap) {
        // null mientras no llega el primer snapshot: evita que MaskedAmount
        // tome un 0 de relleno como saldo real (ver su doc).
        final totalBalance = accSnap.hasData
            ? _accountService.totalBalance(accSnap.data!)
            : null;
        if (accSnap.hasData) _maybeShowHomeTour();

        return StreamBuilder<List<TransactionModel>>(
          stream:
              _txService.getTransactionsByMonth(userId, now.year, now.month),
          builder: (context, monthSnap) {
            final monthTx = monthSnap.data ?? [];
            final income = _txService.calculateIncome(monthTx);
            final expenses = _txService.calculateExpenses(monthTx);

            final expList = monthTx.where((t) => t.countsAsExpense).toList();
            final incList = monthTx.where((t) => t.countsAsIncome).toList();
            TransactionModel? maxExpTx;
            for (final t in expList) {
              if (maxExpTx == null || t.amount > maxExpTx.amount) maxExpTx = t;
            }
            TransactionModel? maxIncTx;
            for (final t in incList) {
              if (maxIncTx == null || t.amount > maxIncTx.amount) maxIncTx = t;
            }

            return SingleChildScrollView(
              padding: const EdgeInsets.all(40),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Hero card
                  _homeEntry(
                      0,
                      BalanceCard(
                          balance: totalBalance,
                          breakdown: totalBalance == null || !monthSnap.hasData
                              ? null
                              : _breakdown(userId, totalBalance, monthTx,
                                  income, expenses),
                          income: monthSnap.hasData ? income : null,
                          expenses: monthSnap.hasData ? expenses : null,
                          privacyToggleKey: _tourPrivacyToggleKey)),
                  const SizedBox(height: 24),

                  _accountSection(accSnap, userId),
                  const SizedBox(height: 24),

                  // Franja de métricas: un solo contenedor dividido en vez de
                  // cuatro tarjetas idénticas ícono+valor+label repetidas.
                  _homeEntry(
                      130,
                      _buildStatsStrip(
                          monthTx.length, maxExpTx, maxIncTx, userId)),
                  const SizedBox(height: 24),

                  LayoutBuilder(builder: (context, box) {
                    final chart = _buildBarChartCard(userId);
                    final recent = KeyedSubtree(
                        key: _tourRecentActivityKey,
                        child: _buildRecentPanel(monthTx, monthSnap));
                    if (box.maxWidth < 860) {
                      return Column(children: [
                        chart,
                        const SizedBox(height: 20),
                        recent
                      ]);
                    }
                    return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(flex: 3, child: chart),
                          const SizedBox(width: 20),
                          Expanded(flex: 2, child: recent)
                        ]);
                  }),
                ],
              ),
            );
          },
        );
      },
    );
  }

  // Menciona las metas de ahorro en la vista general de escritorio (en
  // móvil ya tienen su propia pestaña fija en la barra inferior, así que
  // no hace falta repetirlas aquí).
  // Misma forma que _statCard (movimientos / mayor gasto / mayor ingreso),
  // como una cuarta tarjeta al lado de ellas, tocable para ir a Metas.
  Widget _buildStatsStrip(int txCount, TransactionModel? maxExpTx,
      TransactionModel? maxIncTx, String userId) {
    return Container(
      decoration: BoxDecoration(
        color: AppTheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.surfaceVariant),
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: _statSegment(
                '$txCount',
                'Movimientos este mes',
                Icons.receipt_long_rounded,
                AppTheme.primary,
              ),
            ),
            _statDivider(),
            Expanded(
              flex: 2,
              child: _statComparisonSegment(maxExpTx, maxIncTx),
            ),
            _statDivider(),
            Expanded(child: _buildGoalsStatSegment(userId)),
          ],
        ),
      ),
    );
  }

  Widget _statDivider() => Container(width: 1, color: AppTheme.surfaceVariant);

  Widget _statSegment(String value, String label, IconData icon, Color color) {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.plusJakartaSans(
                color: AppTheme.primary,
                fontSize: 22,
                fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Icon(icon, size: 14, color: color),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.beVietnamPro(
                      color: AppTheme.onSurfaceVariant, fontSize: 12),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _statComparisonSegment(
      TransactionModel? maxExpTx, TransactionModel? maxIncTx) {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _comparisonRow(
            Icons.trending_up_rounded,
            AppTheme.secondary,
            'Mayor ingreso',
            maxIncTx == null
                ? '—'
                : '${CurrencyFormatter.format(maxIncTx.amount)} · ${maxIncTx.title}',
          ),
          const SizedBox(height: 12),
          _comparisonRow(
            Icons.trending_down_rounded,
            AppTheme.errorRed,
            'Mayor gasto',
            maxExpTx == null
                ? '—'
                : '${CurrencyFormatter.format(maxExpTx.amount)} · ${maxExpTx.title}',
          ),
        ],
      ),
    );
  }

  Widget _comparisonRow(
      IconData icon, Color color, String label, String value) {
    return Row(
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: 8),
        SizedBox(
          width: 84,
          child: Text(
            label,
            style: GoogleFonts.beVietnamPro(
                color: AppTheme.onSurfaceVariant, fontSize: 12),
          ),
        ),
        Expanded(
          child: Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.plusJakartaSans(
                color: AppTheme.primary,
                fontSize: 14,
                fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }

  Widget _buildGoalsStatSegment(String userId) {
    return StreamBuilder<List<GoalModel>>(
      stream: _goalService.getGoals(userId),
      builder: (context, snap) {
        final goals = (snap.data ?? []).where((g) => !g.isCompleted).toList();
        final avgProgress = goals.isEmpty
            ? 0.0
            : goals.map((g) => g.progressPercent).reduce((a, b) => a + b) /
                goals.length;

        return InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => _setIndex(3),
          child: _statSegment(
            goals.isEmpty ? 'Crear meta' : '${(avgProgress * 100).floor()}%',
            goals.isEmpty
                ? 'Metas de ahorro'
                : '${goals.length} ${goals.length == 1 ? 'meta activa' : 'metas activas'}',
            Icons.savings_rounded,
            AppTheme.secondary,
          ),
        );
      },
    );
  }

  Widget _buildBarChartCard(String userId) {
    const monthNames = [
      'Ene',
      'Feb',
      'Mar',
      'Abr',
      'May',
      'Jun',
      'Jul',
      'Ago',
      'Sep',
      'Oct',
      'Nov',
      'Dic'
    ];

    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: AppTheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.surfaceVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'Ingresos vs Gastos',
                style: GoogleFonts.plusJakartaSans(
                  color: AppTheme.primary,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const Spacer(),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                decoration: BoxDecoration(
                  color: AppTheme.surfaceContainer,
                  borderRadius: BorderRadius.circular(100),
                ),
                child: Text(
                  'Últimos 6 meses',
                  style: GoogleFonts.beVietnamPro(
                    color: AppTheme.onSurfaceVariant,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 28),
          StreamBuilder<List<_MonthData>>(
            stream: _loadChartData(userId),
            builder: (ctx, snap) {
              if (!snap.hasData) {
                return const SizedBox(
                  height: 200,
                  child: Center(child: BrandedInlineLoader()),
                );
              }
              final data = snap.data!;
              final maxY = data.fold<double>(
                0,
                (prev, d) => [prev, d.income, d.expenses]
                    .reduce((a, b) => a > b ? a : b),
              );

              return SizedBox(
                height: 220,
                child: BarChart(
                  BarChartData(
                    barTouchData: BarTouchData(
                      touchTooltipData: BarTouchTooltipData(
                        getTooltipColor: (group) => AppTheme.navyFixed,
                        getTooltipItem: (group, groupIndex, rod, rodIndex) {
                          final textColor = rodIndex == 0
                              ? AppTheme.secondaryFixed
                              : Colors.white;
                          return BarTooltipItem(
                            rod.toY.toStringAsFixed(0),
                            TextStyle(
                              color: textColor,
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          );
                        },
                      ),
                    ),
                    alignment: BarChartAlignment.spaceAround,
                    maxY: maxY == 0 ? 100 : maxY * 1.25,
                    barGroups: data.asMap().entries.map((e) {
                      return BarChartGroupData(
                        x: e.key,
                        groupVertically: false,
                        barRods: [
                          BarChartRodData(
                            toY: e.value.income,
                            color: AppTheme.secondaryFixed,
                            width: 12,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          BarChartRodData(
                            toY: e.value.expenses,
                            color: AppTheme.navyFixed.withValues(alpha: 0.15),
                            width: 12,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ],
                      );
                    }).toList(),
                    gridData: const FlGridData(show: false),
                    borderData: FlBorderData(show: false),
                    titlesData: FlTitlesData(
                      leftTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false)),
                      rightTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false)),
                      topTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false)),
                      bottomTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 28,
                          getTitlesWidget: (value, meta) {
                            final idx = value.toInt();
                            if (idx < 0 || idx >= data.length) {
                              return const SizedBox.shrink();
                            }
                            return Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Text(
                                monthNames[data[idx].month.month - 1],
                                style: GoogleFonts.beVietnamPro(
                                  color: AppTheme.onSurfaceVariant,
                                  fontSize: 11,
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              _chartLegend(AppTheme.secondaryFixed, 'Ingresos'),
              const SizedBox(width: 20),
              _chartLegend(AppTheme.navyFixed.withValues(alpha: 0.2), 'Gastos'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _chartLegend(Color color, String label) {
    return Row(
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: GoogleFonts.beVietnamPro(
              color: AppTheme.onSurfaceVariant, fontSize: 12),
        ),
      ],
    );
  }

  Widget _buildRecentPanel(List<TransactionModel> monthTx,
      AsyncSnapshot<List<TransactionModel>> snapshot,
      {int limit = 7}) {
    return Container(
      decoration: BoxDecoration(
        color: AppTheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.surfaceVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
            child: Row(
              children: [
                Expanded(
                    child: Text(
                  'Movimientos del mes',
                  style: GoogleFonts.plusJakartaSans(
                    color: AppTheme.primary,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                )),
                TextButton(
                  onPressed: () => _setIndex(1),
                  child: Text(
                    'Historial',
                    style: GoogleFonts.beVietnamPro(
                      color: AppTheme.secondary,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: AppTheme.surfaceVariant),
          if (snapshot.hasError)
            const Padding(
                padding: EdgeInsets.all(20),
                child: Text('No se pudieron cargar los movimientos.'))
          else if (!snapshot.hasData)
            const LinearProgressIndicator(minHeight: 2)
          else if (monthTx.isEmpty)
            Padding(
              padding: const EdgeInsets.all(32),
              child: Center(
                child: Column(
                  children: [
                    Icon(Icons.receipt_long_outlined,
                        size: 40, color: AppTheme.outlineVariant),
                    const SizedBox(height: 10),
                    Text(
                      'Aún no tienes movimientos este mes',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.beVietnamPro(
                          color: AppTheme.onSurfaceVariant, fontSize: 13),
                    ),
                    TextButton.icon(
                        onPressed: () => openAddTransaction(context),
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: const Text('Agregar movimiento')),
                  ],
                ),
              ),
            )
          else
            ...monthTx
                .take(limit)
                .toList()
                .asMap()
                .entries
                .map((e) => FadeSlideIn(
                      delay: Duration(milliseconds: e.key * 35),
                      child: TransactionTile(
                        transaction: e.value,
                        onEdit: () =>
                            openAddTransaction(context, transaction: e.value),
                        onDelete: () => _deleteTransaction(e.value),
                      ),
                    )),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  /// Devuelve si realmente se eliminó (no si solo se abrió y canceló la
  /// confirmación) — la vista de detalle del movimiento usa esto para saber
  /// si debe cerrarse ella misma o quedarse abierta.
  Future<bool> _deleteTransaction(TransactionModel t) async {
    final confirm = await confirmMovementRemoval(context, t);
    if (confirm != true) return false;
    if (mounted) {
      showUndoToast(
        context,
        message: 'Eliminando "${t.title}"',
        onConfirmed: () => _txService.deleteTransaction(t),
        duration: const Duration(seconds: 3),
      );
    } else {
      await _txService.deleteTransaction(t);
    }
    return true;
  }

  // ── MOBILE ───────────────────────────────────────────────────
  Widget _buildMobile(String userId, DateTime now) {
    final pages = [
      _buildMobileHome(userId, now),
      const TransactionsScreen(),
      StatisticsScreen(key: ValueKey(userId), today: _day),
      const GoalsScreen(),
      SettingsScreen(
        memberSince: _currentUser?.createdAt,
        onUsernameChanged: _loadUser,
      ),
    ];
    // Al pasar a móvil, los destinos de organización se agrupan en Ajustes y
    // el índice guardado puede no existir aquí si se redimensiona la
    // ventana estando en una pestaña que solo vive en escritorio.
    final safeIndex = _selectedIndex.clamp(0, pages.length - 1);

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        backgroundColor: AppTheme.navyFixed,
        elevation: 0,
        titleSpacing: 20,
        actions: [
          IconButton(
              tooltip: 'Acciones rápidas',
              onPressed: _quickActions,
              icon: const Icon(Icons.bolt_rounded, color: Colors.white)),
          if (safeIndex == 1)
            IconButton(
                tooltip: "Agregar movimiento",
                color: Colors.white,
                onPressed: () => openAddTransaction(context),
                icon: const Icon(Icons.add_circle_outline_rounded))
        ],
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(
              'assets/images/logomonedo_new.png',
              width: 32,
              height: 32,
              fit: BoxFit.contain,
            ),
            const SizedBox(width: 8),
            Flexible(
                child: AnimatedSwitcher(
                    duration: Duration(
                        milliseconds:
                            MediaQuery.disableAnimationsOf(context) ? 0 : 160),
                    child: Text(
                        const [
                          'Monedo',
                          'Movimientos',
                          'Estadísticas',
                          'Metas',
                          'Ajustes'
                        ][safeIndex],
                        key: ValueKey(safeIndex),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.plusJakartaSans(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.4,
                        )))),
          ],
        ),
      ),
// IndexedStack en vez de pages[safeIndex]: mantiene las 5 pestañas
      // montadas (solo oculta las que no están activas) para que sus
      // StreamBuilder no se reinicien al navegar — evita el "parpadeo" a un
      // snapshot vacío que reactivaba la animación del balance en cada
      // cambio de pestaña.
      body: SectionStack(index: safeIndex, children: pages),
      floatingActionButton: safeIndex == 0
          ? FloatingActionButton(
              tooltip: 'Agregar movimiento',
              key: _tourAddButtonKey,
              backgroundColor: AppTheme.successFixed,
              foregroundColor: Colors.white,
              onPressed: () => openAddTransaction(context),
              child: const Icon(Icons.add_rounded),
            )
          : null,
      bottomNavigationBar: SectionBar(
          key: _tourNavKey,
          index: safeIndex,
          select: (i) => _setIndex(i == 4 ? 7 : i)),
    );
  }

  Widget _buildMobileHome(String userId, DateTime now) {
    return StreamBuilder<List<AccountModel>>(
      stream: _accountService.getAccounts(userId),
      builder: (context, accSnap) {
        // null mientras no llega el primer snapshot: evita que MaskedAmount
        // tome un 0 de relleno como saldo real (ver su doc).
        final totalBalance = accSnap.hasData
            ? _accountService.totalBalance(accSnap.data!)
            : null;
        if (accSnap.hasData) _maybeShowHomeTour();

        return StreamBuilder<List<TransactionModel>>(
          stream:
              _txService.getTransactionsByMonth(userId, now.year, now.month),
          builder: (context, monthSnap) {
            final monthTx = monthSnap.data ?? [];
            final income = _txService.calculateIncome(monthTx);
            final expenses = _txService.calculateExpenses(monthTx);

            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 96),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                      padding: const EdgeInsets.only(left: 4, bottom: 18),
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(_formatGreetingDate(now),
                                style: GoogleFonts.beVietnamPro(
                                    fontSize: 13,
                                    color: AppTheme.onSurfaceVariant)),
                            const SizedBox(height: 4),
                            Text(
                                _currentUser == null
                                    ? 'Resumen del mes'
                                    : 'Hola, ${_currentUser!.username}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.plusJakartaSans(
                                    fontSize: 25,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -.7,
                                    color: AppTheme.primary))
                          ])),
                  _homeEntry(
                      0,
                      BalanceCard(
                          balance: totalBalance,
                          breakdown: totalBalance == null || !monthSnap.hasData
                              ? null
                              : _breakdown(userId, totalBalance, monthTx,
                                  income, expenses),
                          income: monthSnap.hasData ? income : null,
                          expenses: monthSnap.hasData ? expenses : null,
                          privacyToggleKey: _tourPrivacyToggleKey)),
                  const SizedBox(height: 20),
                  _accountSection(accSnap, userId),
                  const SizedBox(height: 16),
                  _homeEntry(
                      130, _buildRecentPanel(monthTx, monthSnap, limit: 5)),
                ],
              ),
            );
          },
        );
      },
    );
  }
}
