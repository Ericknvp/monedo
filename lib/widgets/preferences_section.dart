import '../widgets/interactive_surface.dart';
import '../utils/motion_preferences.dart';
import 'organizer_filters.dart';
import '../screens/recurring_transactions_screen.dart';
import '../utils/balance_visibility.dart';
import '../utils/modal_motion.dart';
import '../screens/ledger_audit_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/auth_service.dart';
import '../services/expense_reminder_service.dart';
import '../services/notification_service.dart';
import '../theme/app_theme.dart';
import '../utils/currency_formatter.dart';
import '../screens/categories_screen.dart';
import '../screens/accounts_screen.dart';
import '../screens/budgets_screen.dart';
import '../screens/export_screen.dart';
import 'currency_picker.dart';
import 'app_text_field.dart';
import 'app_toast.dart';
import 'change_password_dialog.dart';
import 'telegram_link_section.dart';

/// Grupos de Ajustes compartidos por móvil y escritorio.
class PreferencesSection extends StatefulWidget {
  /// En escritorio, "Mis bolsillos", "Mis categorías" y "Presupuestos" ya
  /// tienen su propio ítem en el menú lateral, así que aquí no se repiten.
  /// En móvil (sin esos ítems en la barra inferior) siguen apareciendo.
  final bool showQuickLinks;
  final AuthService? auth;
  final Widget connection;
  final Widget? help;
  final bool showReminders;

  /// Se llama tras guardar un nombre de usuario nuevo, para que la pantalla
  /// que la contiene pueda refrescar el usuario que tiene en caché (por
  /// ejemplo el saludo o el avatar del dashboard).
  final VoidCallback? onUsernameChanged;

  const PreferencesSection({
    super.key,
    this.showQuickLinks = true,
    this.auth,
    this.help,
    this.connection = const TelegramLinkSection(),
    this.showReminders = !kIsWeb,
    this.onUsernameChanged,
  });

  @override
  State<PreferencesSection> createState() => _PreferencesSectionState();
}

class _PreferencesSectionState extends State<PreferencesSection> {
  final _query = TextEditingController();
  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  late final _authService = widget.auth ?? AuthService();
  late Currency _currency = CurrencyFormatter.current;
  bool _savingCurrency = false;
  String? _username;
  bool _loadingUsername = true;

  bool _reminderEnabled = false;
  TimeOfDay _reminderTime = ExpenseReminderService.defaultTime;
  bool _loadingReminder = true;

  @override
  void initState() {
    super.initState();
    _loadUsername();
    if (widget.showReminders) _loadReminderPreference();
  }

  Future<void> _loadReminderPreference() async {
    final service = ExpenseReminderService();
    final enabled = await service.isEnabled();
    final time = await service.getTime();
    if (!mounted) return;
    setState(() {
      _reminderEnabled = enabled;
      _reminderTime = time;
      _loadingReminder = false;
    });
  }

  Future<void> _saveReminder(bool enabled, TimeOfDay time,
      {bool request = false}) async {
    if (_loadingReminder) return;
    setState(() => _loadingReminder = true);
    try {
      if (request && !await NotificationService().requestPermission()) {
        if (mounted) {
          showAppToast(context,
              message:
                  'Permite las notificaciones de Monedo en Android para activar el recordatorio.');
        }
        return;
      }
      if (!mounted) return;
      final service = ExpenseReminderService();
      final id = FirebaseAuth.instance.currentUser?.uid ?? '';
      await service.setPreference(enabled: enabled, time: time);
      if (mounted) {
        setState(() {
          _reminderEnabled = enabled;
          _reminderTime = time;
        });
      }
      await service.evaluate(id);
    } catch (_) {
      if (mounted) {
        showAppToast(context,
            message: 'No se pudo guardar el recordatorio. Inténtalo de nuevo.');
      }
    } finally {
      if (mounted) setState(() => _loadingReminder = false);
    }
  }

  Future<void> _toggleReminder(bool value) =>
      _saveReminder(value, _reminderTime, request: value);
  Future<void> _pickReminderTime() async {
    final picked =
        await showTimePicker(context: context, initialTime: _reminderTime);
    if (picked != null && mounted) {
      await _saveReminder(_reminderEnabled, picked);
    }
  }

  Future<void> _loadUsername() async {
    try {
      final data = await _authService.getCurrentUserData();
      if (!mounted) return;
      setState(() {
        _username = data?.username;
        _loadingUsername = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadingUsername = false);
    }
  }

  Future<void> _editUsername() async {
    final controller = TextEditingController(text: _username ?? '');
    String? error;
    bool saving = false;

    Future<dynamic>? closed;
    final newUsername = await showDialog<String>(
      context: context,
      animationStyle: modalMotion(context),
      builder: (ctx) {
        closed = ModalRoute.of(ctx)?.completed;
        return StatefulBuilder(
          builder: (ctx, setDialogState) => PopScope(
              canPop: !saving,
              child: AlertDialog(
                scrollable: true,
                backgroundColor: AppTheme.surfaceContainerLowest,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20)),
                title: Text(
                  'Cambiar nombre de usuario',
                  style: GoogleFonts.plusJakartaSans(
                      fontWeight: FontWeight.w700, color: AppTheme.primary),
                ),
                content: AppTextField(
                  controller: controller,
                  label: 'Nombre de usuario',
                  icon: Icons.alternate_email_rounded,
                  autofocus: true,
                  textCapitalization: TextCapitalization.words,
                  errorText: error,
                  onChanged: (_) {
                    if (error != null) setDialogState(() => error = null);
                  },
                ),
                actions: [
                  TextButton(
                    onPressed: saving ? null : () => Navigator.pop(ctx),
                    child: Text('Cancelar',
                        style: TextStyle(color: AppTheme.onSurfaceVariant)),
                  ),
                  ElevatedButton(
                    onPressed: saving
                        ? null
                        : () async {
                            final trimmed = controller.text.trim();
                            if (trimmed.isEmpty) {
                              setDialogState(
                                  () => error = 'Ingresa un nombre de usuario');
                              return;
                            }
                            if (trimmed == _username) {
                              Navigator.pop(ctx);
                              return;
                            }
                            setDialogState(() => saving = true);
                            String? result;
                            try {
                              result =
                                  await _authService.updateUsername(trimmed);
                            } catch (_) {
                              result =
                                  'No se guardó el nombre. Revisa la conexión.';
                            }
                            if (!ctx.mounted) return;
                            if (result != null) {
                              setDialogState(() {
                                saving = false;
                                error = result;
                              });
                              return;
                            }
                            if (ctx.mounted) Navigator.pop(ctx, trimmed);
                          },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.successFixed,
                      foregroundColor: Colors.white,
                      shape: const StadiumBorder(),
                    ),
                    child: saving
                        ? const SizedBox(
                            height: 16,
                            width: 16,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: Colors.white),
                          )
                        : const Text('Guardar'),
                  ),
                ],
              )),
        );
      },
    );
    await closed;
    controller.dispose();

    if (newUsername == null || !mounted) return;
    setState(() => _username = newUsername);
    widget.onUsernameChanged?.call();
    showAppToast(
      context,
      message: 'Nombre de usuario actualizado',
      icon: Icons.check_circle_rounded,
      accentColor: AppTheme.secondary,
    );
  }

  Future<void> _changeCurrency(Currency currency) async {
    if (_savingCurrency || currency.code == _currency.code) return;
    setState(() => _savingCurrency = true);
    try {
      await _authService.updateCurrency(currency.code);
      if (!mounted) return;
      setState(() => _currency = currency);
      CurrencyFormatter.setCurrency(currency.code);
      if (mounted) {
        showAppToast(context,
            message: 'Moneda actualizada a ${currency.code}',
            icon: Icons.check_circle_rounded,
            accentColor: AppTheme.secondary);
      }
    } catch (_) {
      if (mounted) {
        showAppToast(context,
            message: 'No se pudo cambiar la moneda. Inténtalo de nuevo.');
      }
    } finally {
      if (mounted) setState(() => _savingCurrency = false);
    }
  }

  Widget _group(String name, IconData icon, List<Widget> items) => Material(
      key: ValueKey(name),
      color: AppTheme.surfaceContainerLowest,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: AppTheme.surfaceVariant)),
      child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                      color: AppTheme.secondaryContainer,
                      borderRadius: BorderRadius.circular(12)),
                  child: Icon(icon,
                      size: 19, color: AppTheme.onSecondaryContainer)),
              const SizedBox(width: 10),
              Expanded(
                  child: Text(name,
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.primary)))
            ]),
            const SizedBox(height: 14),
            ...items
          ])));
  @override
  Widget build(BuildContext context) {
    AppTheme.watch(context);
    const gap = SizedBox(height: 16);
    final profile = _group('Cuenta y seguridad', Icons.person_outline_rounded, [
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color: AppTheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppTheme.outlineVariant),
        ),
        child: Row(
          children: [
            Icon(Icons.alternate_email_rounded,
                color: AppTheme.onSurfaceVariant, size: 20),
            const SizedBox(width: 14),
            Expanded(
              child: _loadingUsername
                  ? const Align(
                      alignment: Alignment.centerLeft,
                      child: SizedBox(
                        height: 16,
                        width: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    )
                  : Text(
                      _username != null
                          ? '@$_username'
                          : 'Sin nombre de usuario',
                      style: GoogleFonts.beVietnamPro(
                        color: AppTheme.primary,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
            ),
            IconButton(
              tooltip: "Editar nombre de usuario",
              icon: Icon(Icons.edit_outlined,
                  size: 18, color: AppTheme.onSurfaceVariant),
              onPressed: _loadingUsername ? null : _editUsername,
            ),
          ],
        ),
      ),
      if (_authService.hasPasswordProvider) ...[
        const SizedBox(height: 10),
        _navRow(
          context,
          icon: Icons.password_rounded,
          label: 'Cambiar contraseña',
          builder: (_) => const SizedBox.shrink(),
          onTap: () => showDialog(
            context: context,
            animationStyle: modalMotion(context),
            builder: (_) => const ChangePasswordDialog(),
          ),
        ),
      ],
    ]);
    final personal = _group('Personalización', Icons.palette_outlined, [
      _appearanceSection(),
      ValueListenableBuilder<bool>(
          valueListenable: MotionPreferences.reduced,
          builder: (context, local, _) {
            final system = MediaQuery.disableAnimationsOf(context) && !local;
            return SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: const Text('Reducir movimiento'),
                subtitle: Text(system
                    ? 'Activado por el sistema'
                    : 'Menos animaciones en este dispositivo'),
                value: system || local,
                onChanged: system
                    ? null
                    : (value) async {
                        try {
                          await MotionPreferences.setReduced(value);
                        } catch (_) {
                          if (context.mounted)
                            showAppToast(context,
                                message: 'No se pudo guardar la preferencia.');
                        }
                      });
          }),
      if (widget.showReminders) ...[
        const SizedBox(height: 20),
        _reminderSection(),
      ],
      const SizedBox(height: 20),
      IgnorePointer(
        ignoring: _savingCurrency,
        child: AnimatedOpacity(
          duration: Duration(
              milliseconds: MediaQuery.disableAnimationsOf(context) ? 0 : 160),
          opacity: _savingCurrency ? 0.6 : 1,
          child: CurrencyPickerField(
            selected: _currency,
            onChanged: _changeCurrency,
          ),
        ),
      ),
      const SizedBox(height: 10),
      Text(
        'La moneda cambia el formato de las cifras. Los importes guardados mantienen su valor.',
        style: GoogleFonts.beVietnamPro(
          color: AppTheme.onSurfaceVariant,
          fontSize: 12,
          height: 1.4,
        ),
      ),
    ]);
    final finance = _group('Organización', Icons.folder_outlined, [
      if (widget.showQuickLinks) ...[
        _navRow(
          context,
          icon: Icons.account_balance_wallet_outlined,
          label: 'Mis bolsillos',
          builder: (_) => const AccountsScreen(),
          onTap: () => openAccountsScreen(context),
        ),
        const SizedBox(height: 10),
        _navRow(
          context,
          icon: Icons.category_outlined,
          label: 'Mis categorías',
          builder: (_) => const CategoriesScreen(),
          onTap: () => openCategoriesScreen(context),
        ),
        const SizedBox(height: 10),
        _navRow(
          context,
          icon: Icons.pie_chart_outline_rounded,
          label: 'Presupuestos',
          builder: (_) => const BudgetsScreen(),
          onTap: () => openBudgetsScreen(context),
        ),
        const SizedBox(height: 10),
      ],
      _navRow(context,
          icon: Icons.repeat_rounded,
          label: 'Movimientos recurrentes',
          builder: (_) => const SizedBox.shrink(),
          onTap: () => openRecurringTransactionsScreen(context))
    ]);
    final data = _group('Datos y privacidad', Icons.shield_outlined, [
      ValueListenableBuilder<bool>(
          valueListenable: BalanceVisibility.hiddenNotifier,
          builder: (context, hidden, _) => SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: const Text('Ocultar saldos'),
              subtitle: const Text('En este dispositivo'),
              value: hidden,
              onChanged: (_) => BalanceVisibility.toggle())),
      _navRow(context,
          icon: Icons.fact_check_outlined,
          label: 'Revisar mis datos',
          builder: (_) => const LedgerAuditScreen()),
      const SizedBox(height: 8),
      _navRow(
        context,
        icon: Icons.ios_share_rounded,
        label: 'Exportar datos',
        builder: (_) => const ExportScreen(),
        onTap: () => openExportScreen(context),
      ),
    ]);
    final link = _group('Conexiones', Icons.link_rounded, [widget.connection]);
    final terms = searchKey(_query.text).split(RegExp(r'\s+'));
    final groups = <Widget, String>{
      profile:
          'cuenta seguridad usuario perfil nombre editar ${_authService.hasPasswordProvider ? 'cambiar contraseña clave' : ''}',
      finance:
          'organización movimientos recurrentes repetir automáticos ${widget.showQuickLinks ? 'mis bolsillos mis categorías presupuestos límites' : ''}',
      personal:
          'personalización reducir movimiento animaciones accesibilidad apariencia tema claro oscuro sistema moneda divisa formato ${widget.showReminders ? 'recordarme registrar gastos recordatorios hora notificaciones' : ''}',
      data:
          'datos privacidad ocultar saldos revisar auditoría exportar excel csv',
      link: 'conexiones telegram vincular bot',
      if (widget.help != null)
        widget.help!:
            'ayuda soporte acerca de monedo correo id versión licencias instagram creador contacto problema',
    };
    final results = groups.entries
        .where((entry) => terms.every(searchKey(entry.value).contains))
        .map((e) => e.key)
        .toList();
    Widget stack(Iterable<Widget> list) =>
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final (i, item) in list.indexed) ...[if (i > 0) gap, item]
        ]);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      TextField(
          controller: _query,
          onChanged: (_) => setState(() {}),
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
              hintText: 'Buscar en ajustes',
              prefixIcon: const Icon(Icons.search_rounded),
              filled: true,
              fillColor: AppTheme.surfaceContainerLowest,
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide(color: AppTheme.surfaceVariant)),
              suffixIcon: _query.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Limpiar búsqueda',
                      onPressed: () {
                        setState(_query.clear);
                        FocusScope.of(context).unfocus();
                      },
                      icon: const Icon(Icons.close_rounded)))),
      gap,
      LayoutBuilder(builder: (context, box) {
        if (results.isEmpty) {
          return const NoMatches(
              'No hay ajustes con ese nombre. Prueba con «tema» o «saldo».');
        }
        if (box.maxWidth < 810 || results.length == 1) return stack(results);
        final left = results.length == groups.length
            ? [profile, personal, if (widget.help != null) widget.help!]
            : [for (int i = 0; i < results.length; i += 2) results[i]];
        return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: stack(left)),
          const SizedBox(width: 18),
          Expanded(child: stack(results.where((item) => !left.contains(item))))
        ]);
      })
    ]);
  }

  Widget _appearanceSection() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: AppTheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.dark_mode_outlined,
                  color: AppTheme.onSurfaceVariant, size: 20),
              const SizedBox(width: 14),
              Text(
                'Apariencia',
                style: GoogleFonts.beVietnamPro(
                  color: AppTheme.primary,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ValueListenableBuilder<ThemeMode>(
            valueListenable: AppTheme.themeModeNotifier,
            builder: (context, mode, _) {
              return Row(
                children: [
                  _appearanceOption('Sistema', Icons.brightness_auto_rounded,
                      ThemeMode.system, mode),
                  const SizedBox(width: 8),
                  _appearanceOption(
                      'Claro', Icons.light_mode_rounded, ThemeMode.light, mode),
                  const SizedBox(width: 8),
                  _appearanceOption(
                      'Oscuro', Icons.dark_mode_rounded, ThemeMode.dark, mode),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _appearanceOption(
      String label, IconData icon, ThemeMode value, ThemeMode current) {
    final selected = value == current;
    return Expanded(
        child: Semantics(
      selected: selected,
      button: true,
      child: InteractiveSurface(
        borderRadius: BorderRadius.circular(12),
        onTap: () => AppTheme.setThemeMode(value),
        child: AnimatedContainer(
          duration: Duration(
              milliseconds: MediaQuery.disableAnimationsOf(context) ? 0 : 160),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: selected
                ? AppTheme.successFixed
                : AppTheme.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? AppTheme.successFixed : AppTheme.outlineVariant,
            ),
          ),
          child: Column(
            children: [
              Icon(icon,
                  size: 18,
                  color: selected
                      ? AppTheme.onSecondary
                      : AppTheme.onSurfaceVariant),
              const SizedBox(height: 4),
              Text(
                label,
                style: GoogleFonts.beVietnamPro(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: selected
                      ? AppTheme.onSecondary
                      : AppTheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    ));
  }

  Widget _reminderSection() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: AppTheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.notifications_outlined,
                  color: AppTheme.onSurfaceVariant, size: 20),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  'Recordarme registrar mis gastos',
                  style: GoogleFonts.beVietnamPro(
                    color: AppTheme.primary,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Switch(
                value: _reminderEnabled,
                onChanged: _loadingReminder ? null : _toggleReminder,
                activeThumbColor: AppTheme.secondary,
              ),
            ],
          ),
          if (_reminderEnabled) ...[
            const SizedBox(height: 10),
            InteractiveSurface(
              borderRadius: BorderRadius.circular(12),
              onTap: _loadingReminder ? null : _pickReminderTime,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.schedule_rounded,
                        size: 16, color: AppTheme.secondary),
                    const SizedBox(width: 8),
                    Flexible(
                        child: Text(
                            'Si aún no registraste gastos a las ${_reminderTime.format(context)}',
                            style: GoogleFonts.beVietnamPro(
                                color: AppTheme.secondary,
                                fontSize: 13,
                                fontWeight: FontWeight.w600))),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _navRow(
    BuildContext context, {
    required IconData icon,
    required String label,
    required WidgetBuilder builder,
    VoidCallback? onTap,
  }) {
    return Material(
        color: Colors.transparent,
        child: ListTile(
            onTap: onTap ??
                () => Navigator.push(
                    context, MaterialPageRoute(builder: builder)),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            contentPadding: const EdgeInsets.symmetric(horizontal: 4),
            leading: Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                    color: AppTheme.secondaryContainer,
                    borderRadius: BorderRadius.circular(12)),
                child:
                    Icon(icon, color: AppTheme.onSecondaryContainer, size: 19)),
            title: Text(label,
                style: GoogleFonts.beVietnamPro(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.primary)),
            trailing: Icon(Icons.chevron_right_rounded,
                color: AppTheme.outline, size: 20)));
  }
}
