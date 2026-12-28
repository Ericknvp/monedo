import '../widgets/responsive_size.dart';
import '../utils/movement_preferences.dart';
import '../widgets/interactive_surface.dart';
import '../utils/modal_motion.dart';
import '../utils/money.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/account.dart';
import '../services/account_service.dart';
import '../theme/app_theme.dart';
import '../utils/account_colors.dart';
import '../utils/amount_input_formatter.dart';
import '../utils/currency_formatter.dart';
import '../widgets/account_color_picker.dart';
import '../widgets/app_text_field.dart';
import '../widgets/app_toast.dart';
import '../widgets/undo_toast.dart';
import '../widgets/fade_slide_in.dart';
import '../widgets/form_kit.dart';
import '../widgets/masked_balance.dart';
import '../widgets/transfer_preview.dart';

/// Abre el formulario para crear un bolsillo nuevo (ej. Efectivo, Nu, Nequi):
/// ventana modal centrada en escritorio (mismo patrón que
/// [openAddTransaction]), hoja inferior en móvil. Devuelve el id del
/// bolsillo creado, o null si se canceló.
Future<String?> showAddAccountSheet(
  BuildContext context, {
  required String userId,
  PocketPreset? preset,
}) {
  final isDesktop = MediaQuery.of(context).size.width >= 900;

  if (isDesktop) {
    return showDialog<String>(
      context: context,
      animationStyle: modalMotion(context),
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(24),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460, maxHeight: 640),
            child: Material(
              color: AppTheme.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(28),
              clipBehavior: Clip.antiAlias,
              elevation: 4,
              shadowColor: Colors.black.withValues(alpha: 0.12),
              child: _AddAccountSheet(userId: userId, isDialog: true, preset: preset),
            ),
          ),
        ),
      ),
    );
  }

  return showModalBottomSheet<String>(
    context: context,
    sheetAnimationStyle: modalMotion(context, sheet: true),
    useSafeArea: true,
    backgroundColor: AppTheme.surfaceContainerLowest,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (ctx) => _AddAccountSheet(userId: userId, isDialog: false, preset: preset),
  );
}

/// Abre el diálogo para editar el nombre y el saldo de un bolsillo a la vez.
Future<void> showEditAccountDialog(
  BuildContext context,
  AccountModel account,
) async {
  final accountService = AccountService();
  final nameCtrl = TextEditingController(text: account.name);
  final balanceCtrl = TextEditingController(
      text: CurrencyFormatter.formatNumber(account.balance));
  String? nameError;
  String? balanceError;
  bool checking = false;
  late ModalRoute<dynamic> dialogRoute;
  final result = await showDialog<(String, double)>(
    context: context,
    animationStyle: modalMotion(context),
    builder: (ctx) {
      dialogRoute = ModalRoute.of(ctx)!;
      return StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          scrollable: true,
          insetPadding:
              const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          backgroundColor: AppTheme.surfaceContainerLowest,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Text('Editar bolsillo',
              style: GoogleFonts.plusJakartaSans(
                  color: AppTheme.primary, fontWeight: FontWeight.w700)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppTextField(
                controller: nameCtrl,
                label: 'Nombre del bolsillo',
                textInputAction: TextInputAction.next,
                errorText: nameError,
                onChanged: (_) {
                  if (nameError != null) setState(() => nameError = null);
                },
                icon: Icons.badge_outlined,
                textCapitalization: TextCapitalization.sentences,
              ),
              const SizedBox(height: 14),
              AppTextField(
                controller: balanceCtrl,
                label: 'Saldo actual',
                onChanged: (_) {
                  if (balanceError != null) setState(() => balanceError = null);
                },
                icon: Icons.payments_outlined,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [AmountInputFormatter()],
                errorText: balanceError,
              ),
              const SizedBox(height: 10),
              Text(
                'Escribe el saldo final del bolsillo. El ajuste quedará en el historial sin contar como ingreso o gasto.',
                style: GoogleFonts.beVietnamPro(
                    color: AppTheme.onSurfaceVariant,
                    fontSize: 13,
                    height: 1.45),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text('Cancelar',
                  style: TextStyle(color: AppTheme.onSurfaceVariant)),
            ),
            ElevatedButton(
              onPressed: () async {
                if (checking) return;
                final name = nameCtrl.text.trim();
                if (name.isEmpty) {
                  setState(() => nameError = 'Ponle un nombre al bolsillo');
                  return;
                }
                final parsed = CurrencyFormatter.parse(balanceCtrl.text.trim());
                if (parsed == null ||
                    !parsed.isFinite ||
                    parsed.abs() > 45035996273704) {
                  setState(() => balanceError = 'Ingresa un monto válido');
                  return;
                }
                setState(() => checking = true);
                try {
                  final duplicate = name != account.name &&
                      await accountService.nameExists(account.userId, name,
                          excludeId: account.id);
                  if (!ctx.mounted) return;
                  if (duplicate) {
                    setState(() => nameError = 'Ya existe un bolsillo "$name"');
                    return;
                  }
                  if (cents(parsed) != cents(account.balance)) {
                    final confirmed = await showDialog<bool>(
                      context: ctx,
                      animationStyle: modalMotion(ctx),
                      builder: (confirmCtx) => AlertDialog(
                        backgroundColor: AppTheme.surfaceContainerLowest,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20)),
                        title: Text('¿Confirmar cambio de saldo?',
                            style: GoogleFonts.plusJakartaSans(
                                color: AppTheme.primary,
                                fontWeight: FontWeight.w700)),
                        content: Text(
                          'El saldo de "$name" cambiará de '
                          '${CurrencyFormatter.format(account.balance)} a '
                          '${CurrencyFormatter.format(parsed)}.',
                          style: GoogleFonts.beVietnamPro(
                              color: AppTheme.onSurfaceVariant),
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(confirmCtx, false),
                            child: Text('Cancelar',
                                style: TextStyle(
                                    color: AppTheme.onSurfaceVariant)),
                          ),
                          ElevatedButton(
                            onPressed: () => Navigator.pop(confirmCtx, true),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.successFixed,
                              shape: const StadiumBorder(),
                            ),
                            child: const Text('Actualizar saldo'),
                          ),
                        ],
                      ),
                    );
                    if (!ctx.mounted || confirmed != true) return;
                  }
                  Navigator.pop(ctx, (name, parsed));
                } catch (_) {
                  if (ctx.mounted)
                    setState(() => nameError =
                        'No se pudo verificar el nombre. Inténtalo de nuevo.');
                } finally {
                  if (ctx.mounted) setState(() => checking = false);
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.successFixed,
                shape: const StadiumBorder(),
              ),
              child: Text(checking ? 'Verificando…' : 'Guardar'),
            ),
          ],
        ),
      );
    },
  );
  await dialogRoute.completed;
  nameCtrl.dispose();
  balanceCtrl.dispose();
  if (result != null) {
    final (name, balance) = result;
    try {
      await accountService.editAccount(account, name, balance);
    } catch (e) {
      if (context.mounted)
        showAppToast(context,
            message: e is LedgerError
                ? e.message
                : 'No se pudo actualizar el bolsillo.');
    }
  }
}

/// Abre la hoja para transferir dinero entre dos bolsillos propios.
Future<void> showTransferSheet(
  BuildContext context, {
  required List<AccountModel> accounts,
}) {
  final isDesktop = MediaQuery.of(context).size.width >= 900;
  final stream =
      AccountService().getAccounts(FirebaseAuth.instance.currentUser!.uid);
  Widget liveSheet(bool desktop) => StreamBuilder<List<AccountModel>>(
      stream: stream,
      initialData: accounts,
      builder: (context, snapshot) => _TransferSheet(
          accounts: snapshot.data ?? accounts, isDialog: desktop));
  if (isDesktop) {
    return showDialog(
      context: context,
      animationStyle: modalMotion(context),
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(24),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460, maxHeight: 680),
            child: Material(
              color: AppTheme.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(28),
              clipBehavior: Clip.antiAlias,
              elevation: 4,
              shadowColor: Colors.black.withValues(alpha: 0.12),
              child: liveSheet(true),
            ),
          ),
        ),
      ),
    );
  }

  return showModalBottomSheet(
    context: context,
    sheetAnimationStyle: modalMotion(context, sheet: true),
    useSafeArea: true,
    backgroundColor: AppTheme.surfaceContainerLowest,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (ctx) => liveSheet(false),
  );
}

/// Abre "Mis bolsillos": como una ventana modal centrada (con fondo
/// oscurecido) en escritorio, o a pantalla completa en móvil.
Future<void> openAccountsScreen(BuildContext context) {
  final isDesktop = MediaQuery.of(context).size.width >= 900;

  if (isDesktop) {
    return showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Cerrar',
      barrierColor: Colors.black.withValues(alpha: 0.55),
      transitionDuration: dialogDuration(context),
      pageBuilder: (_, __, ___) => const AccountsScreen(isDialog: true),
      transitionBuilder: revealDialog,
    );
  }

  return Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => const AccountsScreen()),
  );
}

class AccountsScreen extends StatefulWidget {
  final bool isDialog;
  // Incrustada como sección propia del menú lateral de escritorio: sin
  // AppBar ni botón de volver (el encabezado ya lo pone el panel principal).
  final bool embedded;

  const AccountsScreen({
    super.key,
    this.isDialog = false,
    this.embedded = false,
  });

  @override
  State<AccountsScreen> createState() => _AccountsScreenState();
}

class _AccountsScreenState extends State<AccountsScreen> {
  final _accountService = AccountService();

  late final _records =
      _accountService.getAccounts(_userId, includeArchived: true);
  String get _userId => FirebaseAuth.instance.currentUser?.uid ?? '';

  Future<void> _toggleDefault(AccountModel account) async {
    try {
      final prefs = await MovementPreferences.load(_userId);
      final remove = prefs.preferred == account.id;
      if (!await prefs.choose(remove ? null : account.id))
        throw StateError('prefs');
      if (!mounted) return;
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(remove
              ? 'Quitaste el bolsillo predeterminado.'
              : '${account.name} se usará en nuevos movimientos en este dispositivo.')));
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('No se pudo guardar la preferencia.')));
    }
  }

  Future<void> _confirmDelete(AccountModel account) async {
    if (cents(account.balance) != 0) {
      showAppToast(context,
          message: 'Transfiere o ajusta el saldo antes de archivar.');
      return;
    }
    final confirm = await showDialog<bool>(
      context: context,
      animationStyle: modalMotion(context),
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surfaceContainerLowest,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text('¿Archivar bolsillo?',
            style: GoogleFonts.plusJakartaSans(
                color: AppTheme.primary, fontWeight: FontWeight.w700)),
        content: Text(
          'Se archivará "${account.name}". Los movimientos que ya lo usan conservarán su historial, y podrás restaurarlo cuando quieras.',
          style: GoogleFonts.beVietnamPro(color: AppTheme.onSurfaceVariant),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Cancelar',
                style: TextStyle(color: AppTheme.onSurfaceVariant)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.dangerFixed,
              shape: const StadiumBorder(),
            ),
            child: const Text('Archivar'),
          ),
        ],
      ),
    );
    if (confirm == true && mounted) {
      showUndoToast(
        context,
        message: 'Archivando "${account.name}"',
        onConfirmed: () => _accountService.archiveAccount(account.id),
      );
    }
  }

  Future<void> _editAccount(AccountModel account) =>
      showEditAccountDialog(context, account);

  @override
  Widget build(BuildContext context) {
    AppTheme.watch(context);
    if (widget.isDialog) return _buildDialog();
    if (widget.embedded) return _buildBody();

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        backgroundColor: AppTheme.surfaceContainerLowest,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_rounded, color: AppTheme.primary),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Mis bolsillos',
          style: GoogleFonts.plusJakartaSans(
            color: AppTheme.primary,
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      body: _buildBody(),
    );
  }

  /// Ventana modal centrada (escritorio).
  Widget _buildDialog() {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640, maxHeight: 760),
          child: Material(
            color: AppTheme.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(28),
            clipBehavior: Clip.antiAlias,
            elevation: 4,
            shadowColor: Colors.black.withValues(alpha: 0.12),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(28, 24, 20, 4),
                  child: Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: AppTheme.secondary.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(Icons.account_balance_wallet_outlined,
                            color: AppTheme.secondary, size: 20),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Text(
                          'Mis bolsillos',
                          style: GoogleFonts.plusJakartaSans(
                            color: AppTheme.primary,
                            fontSize: 19,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: Icon(Icons.close_rounded,
                            color: AppTheme.onSurfaceVariant),
                        onPressed: () => Navigator.pop(context),
                      ),
                    ],
                  ),
                ),
                Expanded(child: _buildBody(isDialog: true)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBody({bool isDialog = false}) {
    final isDesktop = MediaQuery.of(context).size.width >= 900;

    return StreamBuilder<List<AccountModel>>(
      stream: _records,
      builder: (context, snap) {
        if (snap.hasError)
          return const Center(
              child: Text('No se pudieron cargar tus bolsillos.'));
        if (!snap.hasData)
          return const Center(child: CircularProgressIndicator());
        final all = snap.data ?? [];
        final accounts = all.where((a) => !a.archived).toList();
        final archived = all.where((a) => a.archived).toList();
        // null mientras no llega el primer snapshot: evita que
        // MaskedAmount tome un 0 de relleno como saldo real (ver su doc).
        final total =
            snap.hasData ? _accountService.totalBalance(accounts) : null;

        final content = SingleChildScrollView(
          padding: EdgeInsets.all(isDialog ? 24 : (isDesktop ? 32 : 20)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(24),
                decoration: AppTheme.summarySurface,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.account_balance_wallet_rounded,
                            color: AppTheme.onSurfaceVariant, size: 16),
                        const SizedBox(width: 8),
                        Text(
                          'Saldo total',
                          style: GoogleFonts.beVietnamPro(
                            color: AppTheme.onSurfaceVariant,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const Spacer(),
                        BalanceVisibilityToggle(
                            color: AppTheme.onSurfaceVariant),
                      ],
                    ),
                    const SizedBox(height: 10),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: MaskedAmount(
                        total,
                        animate: !MediaQuery.disableAnimationsOf(context),
                        style: GoogleFonts.plusJakartaSans(
                          color: AppTheme.primary,
                          fontSize: 30,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${accounts.length} ${accounts.length == 1 ? 'bolsillo' : 'bolsillos'}',
                      style: GoogleFonts.beVietnamPro(
                        color: AppTheme.onSurfaceVariant,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Wrap(spacing: 8, runSpacing: 8, children: [
                FilledButton.icon(
                    onPressed: () =>
                        showAddAccountSheet(context, userId: _userId),
                    icon: const Icon(Icons.add_rounded),
                    label: const Text('Nuevo bolsillo')),
                if (accounts.length >= 2)
                  OutlinedButton.icon(
                      onPressed: () =>
                          showTransferSheet(context, accounts: accounts),
                      icon: const Icon(Icons.swap_horiz_rounded),
                      label: const Text('Transferir'))
              ]),
              const SizedBox(height: 20),
              if (archived.isNotEmpty)
                ExpansionTile(
                    title: const Text('Bolsillos archivados'),
                    children: [
                      for (final item in archived)
                        ListTile(
                            title: Text(item.name),
                            trailing: TextButton(
                                onPressed: () async {
                                  try {
                                    await _accountService
                                        .restoreAccount(item.id);
                                  } catch (_) {
                                    if (context.mounted)
                                      showAppToast(context,
                                          message: 'No se pudo restaurar.');
                                  }
                                },
                                child: const Text('Restaurar')))
                    ]),
              if (accounts.isEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(28),
                  decoration: BoxDecoration(
                    color: AppTheme.surfaceContainerLowest,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppTheme.surfaceVariant),
                  ),
                  child: Column(
                    children: [
                      Icon(Icons.account_balance_wallet_outlined,
                          size: 40, color: AppTheme.outlineVariant),
                      const SizedBox(height: 10),
                      Text(
                        'Todavía no tienes bolsillos registrados',
                        style: GoogleFonts.beVietnamPro(
                            color: AppTheme.onSurfaceVariant, fontSize: 13),
                      ),
                    ],
                  ),
                )
              else
                ...accounts.asMap().entries.map((entry) {
                  final a = entry.value;
                  final color = AccountColors.forAccount(a);
                  return FadeSlideIn(
                    key: ValueKey(a.id),
                    delay: Duration(milliseconds: entry.key.clamp(0, 5) * 32),
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      decoration: BoxDecoration(
                        color: AppTheme.surfaceContainerLowest,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppTheme.surfaceVariant),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: InteractiveSurface(
                        onTap: () => _editAccount(a),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 18, vertical: 14),
                          child: Row(
                            children: [
                              Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  color: color.withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Icon(
                                    Icons.account_balance_wallet_rounded,
                                    color: color,
                                    size: 20),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                  child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                    Text(
                                      a.name,
                                      style: GoogleFonts.beVietnamPro(
                                        color: AppTheme.primary,
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: MaskedAmount(a.balance,
                                            animate:
                                                !MediaQuery.disableAnimationsOf(
                                                    context),
                                            style: GoogleFonts.plusJakartaSans(
                                                color: a.balance < 0
                                                    ? AppTheme.errorRed
                                                    : AppTheme.primary,
                                                fontSize: 19,
                                                fontWeight: FontWeight.w700))),
                                    const SizedBox(height: 4),
                                    Row(children: [
                                      Icon(Icons.edit_outlined,
                                          size: 14, color: AppTheme.secondary),
                                      const SizedBox(width: 5),
                                      Flexible(
                                          child: Text('Ajustar saldo',
                                              style: TextStyle(
                                                  color: AppTheme.secondary,
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.w600)))
                                    ])
                                  ])),
                              PopupMenuButton<String>(
                                tooltip: 'Opciones del bolsillo',
                                onSelected: (v) {
                                  if (v == 'color')
                                    showAccountColorPicker(context, account: a);
                                  if (v == 'default') _toggleDefault(a);
                                  if (v == 'archive') _confirmDelete(a);
                                  if (v == 'transfer')
                                    showTransferSheet(context, accounts: [
                                      a,
                                      ...accounts
                                          .where((item) => item.id != a.id)
                                    ]);
                                  if (v == 'edit') _editAccount(a);
                                },
                                itemBuilder: (_) => [
                                  PopupMenuItem(
                                      value: 'default',
                                      child: FutureBuilder(
                                        future:
                                            MovementPreferences.load(_userId),
                                        builder: (_, snapshot) => Text(
                                            snapshot.data?.preferred == a.id
                                                ? 'Quitar como predeterminado'
                                                : 'Usar como predeterminado'),
                                      )),
                                  const PopupMenuItem(
                                      value: 'edit',
                                      child: Text('Editar bolsillo')),
                                  if (accounts.length > 1)
                                    const PopupMenuItem(
                                        value: 'transfer',
                                        child: Text('Transferir desde aquí')),
                                  const PopupMenuItem(
                                      value: 'color',
                                      child: Text('Cambiar color')),
                                  const PopupMenuDivider(),
                                  const PopupMenuItem(
                                      value: 'archive',
                                      child: Text('Archivar bolsillo'))
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }),
            ],
          ),
        );

        if (isDialog) return content;
        return Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: isDesktop ? 640 : 700),
            child: content,
          ),
        );
      },
    );
  }
}

enum PocketPreset { cash, bank, wallet }

class _AddAccountSheet extends StatefulWidget {
  final String userId;
  final bool isDialog;

  final PocketPreset? preset;
  const _AddAccountSheet({required this.userId, required this.isDialog, this.preset});

  @override
  State<_AddAccountSheet> createState() => _AddAccountSheetState();
}

enum _AccountKind { cash, bank }

class _AddAccountSheetState extends State<_AddAccountSheet> {
  final _accountService = AccountService();
  final _nameCtrl = TextEditingController();
  final _balanceCtrl = TextEditingController();
  final _nameFocus = FocusNode();
  bool _saving = false;
  String? _error;
  String? _nameError;
  String? _balanceError;
  String _cashName = 'Efectivo';
  String _bankName = '';
  _AccountKind? _kind;

  @override
  void initState() {
    super.initState();
    final preset = widget.preset;
    if (preset == null) return;
    _kind = preset == PocketPreset.cash ? _AccountKind.cash : _AccountKind.bank;
    _nameCtrl.text = switch (preset) {
      PocketPreset.cash => _cashName,
      PocketPreset.bank => '',
      PocketPreset.wallet => 'Billetera digital',
    };
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _balanceCtrl.dispose();
    _nameFocus.dispose();
    super.dispose();
  }

  void _pickCash() {
    if (_saving || _kind == _AccountKind.cash) return;
    if (_kind == _AccountKind.bank) _bankName = _nameCtrl.text;
    setState(() {
      _kind = _AccountKind.cash;
      _nameCtrl.text = _cashName;
      _nameError = null;
      _error = null;
    });
  }

  void _pickBank() {
    if (_saving || _kind == _AccountKind.bank) return;
    if (_kind == _AccountKind.cash) _cashName = _nameCtrl.text;
    setState(() {
      _kind = _AccountKind.bank;
      _nameCtrl.text = _bankName;
      _nameError = null;
      _error = null;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _nameFocus.requestFocus();
    });
  }

  Future<void> _save() async {
    if (_saving) return;
    final name = _nameCtrl.text.trim();
    final balance = _balanceCtrl.text.trim().isEmpty
        ? 0.0
        : CurrencyFormatter.parse(_balanceCtrl.text.trim());
    setState(() {
      _error = _kind == null ? 'Elige el tipo de bolsillo' : null;
      _nameError = name.isEmpty ? 'Escribe un nombre para el bolsillo' : null;
      _balanceError = balance == null || !balance.isFinite
          ? 'Ingresa un saldo inicial válido'
          : null;
    });
    if (_kind == null) return;
    if (_nameError != null) {
      _nameFocus.requestFocus();
      return;
    }
    if (balance == null || _balanceError != null) return;
    setState(() => _saving = true);
    try {
      final duplicate = await _accountService.nameExists(widget.userId, name);
      if (!mounted) return;
      if (duplicate) {
        setState(() {
          _saving = false;
          _nameError = 'Ya existe un bolsillo con ese nombre';
        });
        _nameFocus.requestFocus();
        return;
      }
      final id = await _accountService.addAccount(
        userId: widget.userId,
        name: name,
        initialBalance: balance,
      );
      if (mounted) Navigator.pop(context, id);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'No se pudo crear el bolsillo. Inténtalo de nuevo.';
      });
    }
  }

  Widget _header() {
    if (!widget.isDialog) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppTheme.outlineVariant,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'Nuevo bolsillo',
            style: GoogleFonts.plusJakartaSans(
              color: AppTheme.primary,
              fontSize: 20,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '¿Dónde tienes tu dinero?',
            style: GoogleFonts.beVietnamPro(
                color: AppTheme.onSurfaceVariant, fontSize: 13),
          ),
          const SizedBox(height: 20),
        ],
      );
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppTheme.secondary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(Icons.account_balance_wallet_rounded,
                color: AppTheme.secondary, size: 20),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Nuevo bolsillo',
                  style: GoogleFonts.plusJakartaSans(
                    color: AppTheme.primary,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '¿Dónde tienes tu dinero?',
                  style: GoogleFonts.beVietnamPro(
                      color: AppTheme.onSurfaceVariant, fontSize: 12.5),
                ),
              ],
            ),
          ),
          IconButton(
            icon: Icon(Icons.close_rounded, color: AppTheme.onSurfaceVariant),
            onPressed: () => Navigator.pop(context),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    AppTheme.watch(context);
    return SingleChildScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: widget.isDialog
          ? const EdgeInsets.fromLTRB(28, 24, 28, 28)
          : EdgeInsets.only(
              left: 20,
              right: 20,
              top: 28,
              bottom: MediaQuery.viewInsetsOf(context).bottom +
                  MediaQuery.paddingOf(context).bottom +
                  24,
            ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _header(),
          IntrinsicHeight(
              child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _kindCard(
                  label: 'Efectivo',
                  description: 'Dinero en billetes y monedas',
                  icon: Icons.payments_rounded,
                  selected: _kind == _AccountKind.cash,
                  onTap: _pickCash,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _kindCard(
                  label: 'Banco o billetera',
                  description: 'Cuenta bancaria o digital',
                  icon: Icons.account_balance_rounded,
                  selected: _kind == _AccountKind.bank,
                  onTap: _pickBank,
                ),
              ),
            ],
          )),
          if (_kind == null && _error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(_error!, style: TextStyle(color: AppTheme.errorRed)),
            ),
          if (_kind != null) ...[
            const SizedBox(height: 16),
            AppTextField(
              controller: _nameCtrl,
              focusNode: _nameFocus,
              autofocus: _kind == _AccountKind.bank,
              textInputAction: TextInputAction.next,
              errorText: _nameError,
              onChanged: (_) {
                if (_nameError != null) setState(() => _nameError = null);
              },
              textCapitalization: TextCapitalization.sentences,
              label: _kind == _AccountKind.cash
                  ? 'Nombre del bolsillo'
                  : 'Nombre del banco o billetera',
              icon: _kind == _AccountKind.cash
                  ? Icons.payments_outlined
                  : Icons.account_balance_outlined,
            ),
          ],
          const SizedBox(height: 16),
          AppTextField(
            controller: _balanceCtrl,
            errorText: _balanceError,
            onChanged: (_) {
              if (_balanceError != null) setState(() => _balanceError = null);
            },
            label: 'Saldo inicial (opcional)',
            icon: Icons.payments_outlined,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [AmountInputFormatter()],
          ),
          if (_kind != null && _error != null) ...[
            const SizedBox(height: 12),
            Text(_error!,
                style: GoogleFonts.beVietnamPro(
                    color: AppTheme.errorRed, fontSize: 13)),
          ],
          const SizedBox(height: 28),
          FullWidthPrimaryButton(
            label: 'Crear bolsillo',
            isLoading: _saving,
            onTap: _save,
          ),
        ],
      ),
    );
  }

  Widget _kindCard({
    required String label,
    required String description,
    required IconData icon,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return InteractiveSurface(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: AnimatedContainer(
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
        decoration: BoxDecoration(
          color: selected
              ? AppTheme.secondary.withValues(alpha: 0.08)
              : AppTheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? AppTheme.secondary : AppTheme.outlineVariant,
            width: 1.5,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Icon(icon,
                  color:
                      selected ? AppTheme.secondary : AppTheme.onSurfaceVariant,
                  size: 24),
              const Spacer(),
              Icon(
                  selected ? Icons.check_circle_rounded : Icons.circle_outlined,
                  color: selected ? AppTheme.secondary : AppTheme.outline,
                  size: 18),
            ]),
            const SizedBox(height: 10),
            Text(
              label,
              style: GoogleFonts.beVietnamPro(
                color: selected ? AppTheme.secondary : AppTheme.primary,
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              description,
              style: GoogleFonts.beVietnamPro(
                color: AppTheme.onSurfaceVariant,
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TransferSheet extends StatefulWidget {
  final List<AccountModel> accounts;
  final bool isDialog;

  const _TransferSheet({required this.accounts, required this.isDialog});

  @override
  State<_TransferSheet> createState() => _TransferSheetState();
}

class _TransferSheetState extends State<_TransferSheet> {
  final _accountService = AccountService();
  final _amountCtrl = TextEditingController();
  String? _fromId;
  String? _toId;
  bool _saving = false;
  String? _error;
  String? _amountError;
  AccountModel? _account(String? id) =>
      widget.accounts.where((account) => account.id == id).firstOrNull;

  void _select(String? from, String? to) {
    if (_saving) return;
    setState(() {
      _fromId = from;
      _toId = to;
      _error = null;
      _amountError = null;
    });
  }

  @override
  void initState() {
    super.initState();
    if (widget.accounts.isNotEmpty) _fromId = widget.accounts.first.id;
    if (widget.accounts.length > 1) _toId = widget.accounts[1].id;
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    super.dispose();
  }

  Future<void> _transfer() async {
    if (_saving) return;
    final from = _account(_fromId);
    final to = _account(_toId);
    if (from == null || to == null || from.id == to.id) {
      setState(() => _error = 'Elige dos bolsillos distintos');
      return;
    }
    final amount = CurrencyFormatter.parse(_amountCtrl.text.trim());
    if (amount == null || !amount.isFinite || amount <= 0) {
      setState(() => _amountError = 'Ingresa un monto mayor que cero');
      return;
    }
    if (amount > 45035996273704 || cents(amount) == 0) {
      setState(() => _amountError = 'Revisa el monto a transferir');
      return;
    }
    if (cents(amount) > cents(from.balance)) {
      setState(
          () => _amountError = 'Saldo insuficiente en el bolsillo de origen');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await _accountService.transferBetweenAccounts(
        userId: FirebaseAuth.instance.currentUser?.uid ?? '',
        fromAccountId: from.id,
        toAccountId: to.id,
        amount: amount,
      );
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = error is InsufficientBalance
            ? 'El saldo cambió. Revisa el monto antes de transferir.'
            : 'No se pudo transferir. Revisa los bolsillos e inténtalo de nuevo.';
      });
      return;
    }
    if (!mounted) return;

    showAppToast(
      context,
      message:
          'Transferiste ${CurrencyFormatter.format(amount)} de ${from.name} a ${to.name}',
      icon: Icons.swap_horiz_rounded,
      accentColor: AppTheme.secondary,
    );
    Navigator.pop(context);
  }

  Widget _header() {
    if (!widget.isDialog) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppTheme.outlineVariant,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'Transferir entre bolsillos',
            style: GoogleFonts.plusJakartaSans(
              color: AppTheme.primary,
              fontSize: 20,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 24),
        ],
      );
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppTheme.secondary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(Icons.swap_horiz_rounded,
                color: AppTheme.secondary, size: 20),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              'Transferir entre bolsillos',
              style: GoogleFonts.plusJakartaSans(
                color: AppTheme.primary,
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          IconButton(
            icon: Icon(Icons.close_rounded, color: AppTheme.onSurfaceVariant),
            onPressed: () => Navigator.pop(context),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    AppTheme.watch(context);
    return SingleChildScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: widget.isDialog
          ? const EdgeInsets.fromLTRB(28, 24, 28, 28)
          : EdgeInsets.only(
              left: 20,
              right: 20,
              top: 28,
              bottom: MediaQuery.viewInsetsOf(context).bottom +
                  MediaQuery.paddingOf(context).bottom +
                  24,
            ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _header(),
          AccountPickerField(
            label: 'Desde',
            selectedAccountId: _fromId,
            showAddAccount: false,
            onChanged: (v) => _select(v, v == _toId ? _fromId : _toId),
          ),
          Center(
            child: IconButton(
              tooltip: 'Intercambiar origen y destino',
              color: AppTheme.secondary,
              onPressed: _saving ? null : () => _select(_toId, _fromId),
              icon: const Icon(Icons.swap_vert_rounded),
            ),
          ),
          AccountPickerField(
            label: 'Hacia',
            selectedAccountId: _toId,
            showAddAccount: false,
            onChanged: (v) => _select(v == _fromId ? _toId : _fromId, v),
          ),
          const SizedBox(height: 16),
          AppTextField(
            controller: _amountCtrl,
            errorText: _amountError,
            onChanged: (_) {
              if (_amountError != null || _error != null) {
                setState(() {
                  _amountError = null;
                  _error = null;
                });
              }
            },
            label: 'Monto a transferir',
            icon: Icons.payments_outlined,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [AmountInputFormatter()],
          ),
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: _amountCtrl,
            builder: (context, value, _) {
              final from = _account(_fromId);
              final to = _account(_toId);
              if (from == null || to == null) return const SizedBox.shrink();
              return ResponsiveSize(
                duration: const Duration(milliseconds: 190),
                alignment: Alignment.topCenter,
                child: TransferPreview(
                  from: from,
                  to: to,
                  amount: CurrencyFormatter.parse(value.text.trim()),
                ),
              );
            },
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!,
                style: GoogleFonts.beVietnamPro(
                    color: AppTheme.errorRed, fontSize: 13)),
          ],
          const SizedBox(height: 28),
          FullWidthPrimaryButton(
            label: 'Transferir',
            isLoading: _saving,
            onTap: _transfer,
          ),
        ],
      ),
    );
  }
}
