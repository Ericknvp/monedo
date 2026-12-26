import '../widgets/movement_keypad.dart';
import '../services/budget_service.dart';
import '../utils/balance_visibility.dart';
import '../utils/movement_hints.dart';
import '../widgets/movement_calculator.dart';
import '../widgets/masked_balance.dart';
import '../utils/money.dart';
import '../utils/movement_preferences.dart';
import '../utils/category_visibility.dart';
import '../utils/category_icons.dart';
import '../utils/modal_motion.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/transaction_service.dart';
import '../services/account_service.dart';
import '../services/budget_alert_service.dart';
import '../services/expense_reminder_service.dart';
import '../services/recurring_transaction_service.dart';
import '../models/transaction.dart';
import '../models/account.dart';
import '../models/recurring_transaction.dart';
import '../theme/app_theme.dart';
import '../utils/amount_input_formatter.dart';
import '../utils/currency_formatter.dart';
import '../widgets/app_toast.dart';
import '../widgets/undo_toast.dart';
import '../widgets/app_date_picker.dart';
import '../widgets/app_text_field.dart';
import '../widgets/form_kit.dart';
import '../widgets/pressable_scale.dart';

/// Abre el formulario de movimiento: como una ventana modal centrada (con
/// fondo oscurecido) en escritorio, o a pantalla completa en móvil.
Future<void> openAddTransaction(
  BuildContext context, {
  TransactionModel? transaction,
  TransactionModel? templateSource,
  bool initialIncome = false,
}) {
  final template = transaction == null ? templateSource?.template : null;
  final isDesktop = MediaQuery.of(context).size.width >= 900;

  if (isDesktop) {
    return showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Cerrar',
      barrierColor: Colors.black.withValues(alpha: 0.55),
      transitionDuration: dialogDuration(context),
      pageBuilder: (_, __, ___) => AddTransactionScreen(
          initialIncome: initialIncome,
          template: template,
          transaction: transaction,
          isDialog: true),
      transitionBuilder: revealDialog,
    );
  }

  return Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => AddTransactionScreen(
          initialIncome: initialIncome,
          template: template,
          transaction: transaction),
    ),
  );
}

class AddTransactionScreen extends StatefulWidget {
  final TransactionModel? transaction;
  final bool isDialog;
  final Stream<List<AccountModel>>? accounts;
  final String? owner;
  final bool initialIncome;
  final ({String title, double amount, bool income, String category})? template;

  const AddTransactionScreen({
    super.key,
    this.transaction,
    this.accounts,
    this.owner,
    this.isDialog = false,
    this.initialIncome = false,
    this.template,
  });

  @override
  State<AddTransactionScreen> createState() => _AddTransactionScreenState();
}

class _AddTransactionScreenState extends State<AddTransactionScreen> {
  final _titleCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  final _amountFocus = FocusNode();
  final _titleFocus = FocusNode();
  final _accountKey = GlobalKey();
  String? _titleError;
  String? _amountError;
  String? _accountError;
  late final _txService = TransactionService();
  late final _accountService = AccountService();
  late final _recurringService = RecurringTransactionService();

  late bool _isIncome = widget.initialIncome;
  bool _isLoading = false;
  DateTime _selectedDate = DateTime.now();
  String _selectedCategory = 'Otros';
  String? _selectedAccountId;
  late final _uid =
      widget.owner ?? FirebaseAuth.instance.currentUser?.uid ?? '';
  late final _preferences = MovementPreferences.load(_uid);
  MovementPreferences? _settings;
  List<AccountModel> _activeAccounts = const [];
  final _hints = <bool, MovementHints>{};
  bool _manualCategory = false;

  final _spent = <(int, int, String), int>{};
  final _limits = <String, double>{};

  int _hintVersion = 0;
  Future<void> _loadHints() async {
    final version = ++_hintVersion;
    try {
      final history = await _txService.getTransactions(_uid).first;
      if (!mounted || version != _hintVersion) return;
      _spent.clear();
      for (final t in history.where((t) => t.countsAsExpense)) {
        final key = (t.date.year, t.date.month, t.category);
        _spent[key] = (_spent[key] ?? 0) + cents(t.amount);
      }
      setState(() {
        for (final income in [true, false]) {
          _hints[income] = MovementHints(history, income);
        }
      });
      final budgets = await BudgetService().getBudgets(_uid).first;
      if (version != _hintVersion) return;
      _limits.clear();
      if (mounted)
        setState(() {
          for (final budget in budgets) {
            if (budget.monthlyLimit > 0)
              _limits[budget.category] = budget.monthlyLimit;
          }
        });
    } catch (_) {
      // Las sugerencias son opcionales al registrar un movimiento.
    }
  }

  bool _pickedAccount = false;
  late final _accounts = (widget.accounts ?? _accountService.getAccounts(_uid))
      .asyncMap((accounts) async {
    MovementPreferences? prefs;
    try {
      prefs = await _preferences;
    } catch (_) {
      // El almacenamiento local puede estar desactivado.
    }
    if (mounted) {
      setState(() {
        _settings = prefs;
        _activeAccounts = accounts;
        if (widget.transaction == null && !_pickedAccount && !_isLoading) {
          final ids = accounts.map((a) => a.id).toList();
          _selectedAccountId =
              ids.length == 1 ? ids.single : prefs?.initialAccount(ids);
          if (_selectedAccountId != null) _accountError = null;
        }
      });
    }
    return accounts;
  });

  bool _showNoteField = false;

  // Movimiento recurrente (solo aplica al crear uno nuevo, no al editar).
  bool _showRecurring = false;
  RecurrenceFrequency _frequency = RecurrenceFrequency.monthly;
  int _interval = 1;
  int? _dayOfWeek;
  int? _dayOfMonth;
  bool _noEndDate = true;
  DateTime? _endDate;

  @override
  void initState() {
    super.initState();
    if (widget.transaction == null) _loadHints();

    if (widget.transaction != null) {
      final t = widget.transaction!;
      _titleCtrl.text = t.title;
      _amountCtrl.text = CurrencyFormatter.formatNumber(t.amount);
      _noteCtrl.text = t.note ?? '';
      _isIncome = t.isIncome;
      _selectedDate = t.date;
      _selectedCategory = t.category;
      _selectedAccountId = t.accountId;
      _showNoteField = _noteCtrl.text.isNotEmpty;
    } else if (widget.template case final draft?) {
      _titleCtrl.text = draft.title;
      _amountCtrl.text = CurrencyFormatter.formatNumber(draft.amount);
      _isIncome = draft.income;
      if (!CategoryVisibilityRegistry.disabled.value.contains(draft.category) &&
          draft.category != 'Transferencia' &&
          (kDefaultCategoryIcons.containsKey(draft.category) ||
              CategoryIconRegistry.customIcons.value
                  .containsKey(draft.category)))
        _selectedCategory = draft.category;
    }
  }

  Future<void> _selectDate() async {
    final picked = await showAppDatePicker(
      context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
    );
    if (picked != null && mounted)
      setState(() {
        _selectedDate = picked;
        if (_endDate?.isBefore(picked) == true) _endDate = picked;
      });
  }

  Future<void> _selectEndDate() async {
    final picked = await showAppDatePicker(
      context,
      initialDate: _endDate ?? _selectedDate,
      firstDate: _selectedDate,
      lastDate: DateTime(_selectedDate.year + 20),
    );
    if (picked != null) setState(() => _endDate = picked);
  }

  void _showError(String message) {
    showAppToast(
      context,
      message: message,
      icon: Icons.error_outline_rounded,
      accentColor: AppTheme.errorRed,
    );
  }

  Future<bool> _confirmInsufficientFunds(
      String accountName, double balance) async {
    final confirm = await showDialog<bool>(
      context: context,
      animationStyle: modalMotion(context),
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surfaceContainerLowest,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text('Fondos insuficientes',
            style: GoogleFonts.plusJakartaSans(
                color: AppTheme.primary, fontWeight: FontWeight.w700)),
        content: Text(
          '"$accountName" tiene ${CurrencyFormatter.format(balance)}. Este gasto dejaría el bolsillo en negativo. ¿Quieres continuar de todas formas?',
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
            child: const Text('Continuar'),
          ),
        ],
      ),
    );
    return confirm == true;
  }

  Future<void> _save({bool another = false}) async {
    if (_isLoading) return;
    if (_showRecurring &&
        !_noEndDate &&
        (_endDate == null ||
            _endDate!.isBefore(DateTime(
                _selectedDate.year, _selectedDate.month, _selectedDate.day)))) {
      _showError('Revisa la fecha de fin.');
      return;
    }
    final amount = CurrencyFormatter.parse(_amountCtrl.text.trim());
    setState(() {
      _amountError = amount == null || !amount.isFinite || amount <= 0
          ? 'Ingresa un monto mayor que cero'
          : null;
      _titleError =
          _titleCtrl.text.trim().isEmpty ? 'Escribe una descripción' : null;
      _accountError = _activeAccounts.any((a) => a.id == _selectedAccountId)
          ? null
          : 'Selecciona un bolsillo';
    });
    if (_amountError != null || amount == null) {
      _amountFocus.requestFocus();
      return;
    }
    if (_titleError != null) {
      _titleFocus.requestFocus();
      return;
    }
    if (_accountError != null) {
      FocusScope.of(context).unfocus();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final target = _accountKey.currentContext;
        if (target != null) {
          Scrollable.ensureVisible(target,
              alignment: .3,
              duration: MediaQuery.disableAnimationsOf(target)
                  ? Duration.zero
                  : const Duration(milliseconds: 200));
        }
      });
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() => _isLoading = true);
    TransactionModel? saved;
    try {
      if (!_isIncome) {
        final userId = FirebaseAuth.instance.currentUser?.uid ?? '';
        final accounts = await _accountService.getAccounts(userId).first;
        if (!mounted) return;
        AccountModel? account;
        for (final a in accounts) {
          if (a.id == _selectedAccountId) {
            account = a;
            break;
          }
        }
        if (account != null) {
          // Si se está editando el mismo movimiento sin cambiar de bolsillo,
          // el monto anterior ya estaba descontado: se repone antes de comparar.
          final alreadyDeducted = (widget.transaction != null &&
                  widget.transaction!.accountId == _selectedAccountId)
              ? (widget.transaction!.isIncome
                  ? -widget.transaction!.amount
                  : widget.transaction!.amount)
              : 0.0;
          final availableBalance = account.balance + alreadyDeducted;
          if (amount > availableBalance) {
            final proceed =
                await _confirmInsufficientFunds(account.name, availableBalance);
            if (!mounted || !proceed) return;
          }
        }
      }
      final userId = FirebaseAuth.instance.currentUser?.uid ?? '';
      final note = _noteCtrl.text.trim().isEmpty ? null : _noteCtrl.text.trim();
      saved =
          await _saveTransaction(userId: userId, amount: amount, note: note);
    } catch (_) {
      if (mounted) {
        _showError('No se pudo guardar el movimiento. Intenta de nuevo.');
      }
      return;
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
    if (!mounted) return;
    if (saved != null) _offerUndo(saved);
    if (another && saved != null) {
      _amountCtrl.clear();
      _titleCtrl.clear();
      _noteCtrl.clear();
      setState(() {
        _showNoteField = false;
        _manualCategory = false;
        _selectedCategory = 'Otros';
      });
      _amountFocus.requestFocus();
      _loadHints();
      return;
    }
    Navigator.pop(context);
  }

  Widget _saveAnother() => TextButton.icon(
      onPressed: _isLoading ? null : () => _save(another: true),
      icon: const Icon(Icons.add_rounded, size: 18),
      label: const Text('Guardar y agregar otro'));

  void _offerUndo(TransactionModel saved) {
    final messenger = ScaffoldMessenger.of(context);
    final service = _txService;
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(SnackBar(
        content:
            Text(saved.isIncome ? 'Ingreso registrado' : 'Gasto registrado'),
        action: SnackBarAction(
            label: 'Deshacer',
            onPressed: () async {
              try {
                await service.deleteTransaction(saved);
                if (mounted) _loadHints();
              } catch (_) {
                if (messenger.mounted)
                  messenger.showSnackBar(const SnackBar(
                      content: Text(
                          'No se pudo deshacer. Revisa tus movimientos.')));
              }
            })));
  }

  Future<TransactionModel?> _saveTransaction({
    required String userId,
    required double amount,
    required String? note,
  }) async {
    if (widget.transaction == null && _showRecurring) {
      final rule = RecurringTransactionModel(
        id: '',
        userId: userId,
        title: _titleCtrl.text.trim(),
        amount: amount,
        category: _selectedCategory,
        isIncome: _isIncome,
        accountId: _selectedAccountId,
        note: note,
        frequency: _frequency,
        interval: _interval,
        dayOfWeek: _frequency == RecurrenceFrequency.weekly
            ? (_dayOfWeek ?? _selectedDate.weekday)
            : null,
        dayOfMonth: (_frequency == RecurrenceFrequency.monthly ||
                _frequency == RecurrenceFrequency.yearly)
            ? (_dayOfMonth ?? _selectedDate.day)
            : null,
        startDate: _selectedDate,
        endDate: _noEndDate ? null : _endDate,
      );
      await _recurringService.addRule(rule);
      if (!kIsWeb) {
        try {
          await ExpenseReminderService().evaluate(userId);
        } catch (_) {/* Regla guardada. */}
      }
      return null;
    } else {
      final tx = TransactionModel(
        id: widget.transaction?.id ?? '',
        userId: userId,
        title: _titleCtrl.text.trim(),
        amount: amount,
        category: _selectedCategory,
        isIncome: _isIncome,
        date: _selectedDate,
        note: note,
        accountId: _selectedAccountId,
        goalId: widget.transaction?.goalId,
        recurringId: widget.transaction?.recurringId,
      );
      TransactionModel? receipt;
      if (widget.transaction != null) {
        await _txService.updateTransaction(widget.transaction!, tx);
      } else {
        receipt = await _txService.addTransaction(tx);
      }
      if (!kIsWeb) {
        try {
          await ExpenseReminderService().evaluate(userId);
          if (!_isIncome) {
            await BudgetAlertService().checkAfterExpense(
              userId: userId,
              category: tx.category,
              date: tx.date,
            );
          }
        } catch (_) {
          // El registro ya se confirmó aunque falle una alerta local.
        }
      }
      return receipt;
    }
  }

  Future<void> _confirmDelete() async {
    final t = widget.transaction;
    if (t == null || _isLoading) return;
    final confirm = await showDialog<bool>(
      context: context,
      animationStyle: modalMotion(context),
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surfaceContainerLowest,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('¿Eliminar movimiento?',
            style: GoogleFonts.plusJakartaSans(
                color: AppTheme.primary, fontWeight: FontWeight.w600)),
        content: Text(
          'Se eliminará "${t.title}" (${CurrencyFormatter.format(t.amount)}).',
          style: GoogleFonts.beVietnamPro(color: AppTheme.onSurfaceVariant),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Cancelar',
                style: TextStyle(color: AppTheme.onSurfaceVariant)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('Eliminar',
                style: TextStyle(
                    color: AppTheme.errorRed, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    // El toast se inserta en el overlay raíz antes de cerrar esta pantalla,
    // así que sigue visible (y el borrado real sigue pendiente) aunque la
    // pantalla de edición ya se haya cerrado.
    showUndoToast(
      context,
      message: 'Eliminando "${t.title}"',
      onConfirmed: () => _txService.deleteTransaction(t),
      duration: const Duration(seconds: 3),
    );
    Navigator.pop(context);
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    _amountFocus.dispose();
    _titleFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    AppTheme.watch(context);
    final isEditing = widget.transaction != null;

    if (widget.isDialog) {
      return _buildDialog(isEditing);
    }

    return Scaffold(
      backgroundColor: AppTheme.surfaceContainerLowest,
      appBar: AppBar(
        backgroundColor: AppTheme.surfaceContainerLowest,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_rounded, color: AppTheme.primary),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          isEditing ? 'Editar movimiento' : 'Nuevo movimiento',
          style: GoogleFonts.plusJakartaSans(
            color: AppTheme.primary,
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
              child: AbsorbPointer(
                  absorbing: _isLoading, child: _buildMobileFields()),
            ),
          ),
          _buildMobileFooter(isEditing),
        ],
      ),
    );
  }

  Widget _buildDialog(bool isEditing) {
    return Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 18),
        backgroundColor: AppTheme.surfaceContainerLowest,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 948, maxHeight: 688),
            child:
                Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Expanded(
                  flex: 4,
                  child: ColoredBox(
                      color: AppTheme.navyFixed,
                      child: AbsorbPointer(
                          absorbing: _isLoading,
                          child: LayoutBuilder(
                              builder: (context, box) => SingleChildScrollView(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 26, vertical: 28),
                                  child: ConstrainedBox(
                                      constraints: BoxConstraints(
                                          minHeight: (box.maxHeight - 56)
                                              .clamp(0.0, double.infinity)),
                                      child: Column(
                                          mainAxisAlignment:
                                              MainAxisAlignment.spaceEvenly,
                                          children: [
                                            _buildAmountHero(),
                                            if (_amountError != null)
                                              Text(_amountError!,
                                                  style: const TextStyle(
                                                      color:
                                                          Color(0xffffb9a6))),
                                            const SizedBox(height: 18),
                                            MovementKeypad(
                                                controller: _amountCtrl,
                                                onChanged: () {
                                                  if (_amountError != null)
                                                    setState(() =>
                                                        _amountError = null);
                                                }),
                                          ]))))))),
              Expanded(
                  flex: 6,
                  child: Column(children: [
                    Padding(
                        padding: const EdgeInsets.fromLTRB(28, 18, 16, 10),
                        child: Row(children: [
                          Expanded(
                              child: Text(
                                  isEditing
                                      ? 'Editar movimiento'
                                      : 'Nuevo movimiento',
                                  style: GoogleFonts.plusJakartaSans(
                                      color: AppTheme.primary,
                                      fontSize: 23,
                                      letterSpacing: -.7,
                                      fontWeight: FontWeight.w800))),
                          IconButton.filledTonal(
                              tooltip: 'Cerrar',
                              onPressed: _isLoading
                                  ? null
                                  : () => Navigator.pop(context),
                              icon: const Icon(Icons.close_rounded, size: 20)),
                        ])),
                    Expanded(
                        child: SingleChildScrollView(
                            padding: const EdgeInsets.fromLTRB(28, 4, 28, 20),
                            child: AbsorbPointer(
                                absorbing: _isLoading,
                                child: _buildFormFields(isEditing)))),
                    Divider(height: 1, color: AppTheme.surfaceVariant),
                    _buildDialogFooter(isEditing),
                  ]))
            ])));
  }

  Widget _submitButton(bool editing) {
    final label = editing
        ? 'Guardar cambios'
        : _showRecurring
            ? 'Programar movimiento'
            : _isIncome
                ? 'Registrar ingreso'
                : 'Registrar gasto';
    return FilledButton(
        onPressed: _isLoading ? null : _save,
        style: FilledButton.styleFrom(
            backgroundColor: AppTheme.successFixed,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
            minimumSize: const Size(0, 54),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(17))),
        child: _isLoading
            ? const SizedBox.square(
                dimension: 20,
                child: CircularProgressIndicator(
                    strokeWidth: 2, semanticsLabel: 'Guardando'))
            : ValueListenableBuilder<TextEditingValue>(
                valueListenable: _amountCtrl,
                builder: (context, value, _) {
                  final amount = CurrencyFormatter.parse(value.text);
                  return FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Text(label,
                            style: GoogleFonts.plusJakartaSans(
                                fontSize: 15, fontWeight: FontWeight.w700)),
                        if (amount != null &&
                            amount > 0 &&
                            !editing &&
                            !_showRecurring) ...[
                          const SizedBox(width: 10),
                          Text(CurrencyFormatter.format(amount),
                              style: GoogleFonts.plusJakartaSans(
                                  fontSize: 16, fontWeight: FontWeight.w800))
                        ],
                        const SizedBox(width: 12),
                        const Icon(Icons.check_rounded, size: 19)
                      ]));
                }));
  }

  Widget _buildDialogFooter(bool isEditing) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
      child: Row(children: [
        if (isEditing)
          Flexible(
              child: DangerTextAction(
                  label: 'Eliminar movimiento',
                  dense: true,
                  onTap: _isLoading ? null : _confirmDelete))
        else if (!_showRecurring)
          Flexible(child: _saveAnother()),
        const SizedBox(width: 12),
        Expanded(flex: 2, child: _submitButton(isEditing))
      ]));

  Widget _suggestions() {
    final hints = _hints[_isIncome];
    if (hints == null) return const SizedBox.shrink();
    return ValueListenableBuilder<TextEditingValue>(
        valueListenable: _titleCtrl,
        builder: (context, value, _) {
          final title = hints.complete(value.text);
          final category = hints.suggest(value.text, _isIncome);
          final allowed = category != null &&
              category != 'Transferencia' &&
              category != _selectedCategory &&
              !CategoryVisibilityRegistry.disabled.value.contains(category) &&
              (kDefaultCategoryIcons.containsKey(category) ||
                  CategoryIconRegistry.customIcons.value.containsKey(category));
          return Wrap(spacing: 8, children: [
            if (title != null)
              ActionChip(
                  avatar: const Icon(Icons.history_rounded, size: 17),
                  label: Text(title, overflow: TextOverflow.ellipsis),
                  onPressed: () {
                    _titleCtrl.value = TextEditingValue(
                        text: title,
                        selection:
                            TextSelection.collapsed(offset: title.length));
                    setState(() => _titleError = null);
                  }),
            if (!_manualCategory && allowed)
              ActionChip(
                  avatar: const Icon(Icons.sell_outlined, size: 17),
                  label: Text(category, overflow: TextOverflow.ellipsis),
                  onPressed: () => setState(() {
                        _manualCategory = true;
                        _selectedCategory = category;
                      })),
          ]);
        });
  }

  Widget _buildFormFields(bool isEditing) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppTextField(
          controller: _titleCtrl,
          focusNode: _titleFocus,
          errorText: _titleError,
          onChanged: (_) {
            if (_titleError != null) setState(() => _titleError = null);
          },
          label: 'Descripción',
          icon: Icons.edit_note_rounded,
          textCapitalization: TextCapitalization.sentences,
          dense: true,
        ),
        _suggestions(),
        const SizedBox(height: 14),
        // Las etiquetas comparten la altura incluso si una ocupa dos líneas.
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          const Expanded(child: FormFieldLabel('Fecha', dense: true)),
          const SizedBox(width: 16),
          Expanded(child: FormFieldLabel(_accountLabel, dense: true)),
        ]),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: _buildDatePicker(dense: true)),
            const SizedBox(width: 16),
            Expanded(child: _buildAccountDropdown(dense: true)),
          ],
        ),
        const SizedBox(height: 14),
        _buildCategoryDropdown(compact: true),
        _budgetHint(),
        const SizedBox(height: 8),
        _buildNoteField(dense: true, compact: true),
        if (!isEditing) ...[
          const SizedBox(height: 8),
          _buildRecurringSection(compact: true),
        ],
      ],
    );
  }

  /// Campos de la pantalla completa de móvil, sin los botones (esos van en
  /// [_buildMobileFooter], fijos abajo fuera del scroll).
  Widget _buildMobileFields() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildAmountHero(),
        Divider(height: 22, color: AppTheme.surfaceVariant),
        _buildAccountDropdown(dense: true),
        if (widget.template != null)
          const Padding(
              padding: EdgeInsets.only(top: 12),
              child:
                  Text('Borrador de hoy. Revisa el bolsillo y la categoría.')),
        if (_amountError != null) _fieldError(_amountError!),
        const SizedBox(height: 20),
        AppTextField(
          controller: _titleCtrl,
          focusNode: _titleFocus,
          errorText: _titleError,
          onChanged: (_) {
            if (_titleError != null) setState(() => _titleError = null);
          },
          label: 'Descripción',
          icon: Icons.edit_note_rounded,
          textCapitalization: TextCapitalization.sentences,
        ),
        _suggestions(),
        const SizedBox(height: 16),
        _buildCategoryDropdown(),
        _budgetHint(),
        const SizedBox(height: 12),
        _buildDatePicker(),
        const SizedBox(height: 16),
        _buildNoteField(compact: true),
        if (widget.transaction == null) ...[
          const SizedBox(height: 16),
          _buildRecurringSection(compact: true),
        ],
      ],
    );
  }

  /// Botones fijos abajo, fuera del área que scrollea: un solo botón
  /// primario a todo el ancho, y (solo al editar) "Eliminar" como texto
  /// discreto debajo — sin "Cancelar", ya está la flecha de la AppBar.
  Widget _buildMobileFooter(bool isEditing) {
    return Container(
      padding: EdgeInsets.fromLTRB(
          18, 10, 18, MediaQuery.of(context).padding.bottom + 8),
      decoration: BoxDecoration(
        color: AppTheme.surfaceContainerLowest,
        border: Border(top: BorderSide(color: AppTheme.surfaceContainerHigh)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 20,
            offset: const Offset(0, -6),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(width: double.infinity, child: _submitButton(isEditing)),
          if (!isEditing &&
              !_showRecurring &&
              MediaQuery.viewInsetsOf(context).bottom == 0)
            _saveAnother(),
          if (isEditing)
            DangerTextAction(
              label: 'Eliminar movimiento',
              onTap: _isLoading ? null : _confirmDelete,
            ),
        ],
      ),
    );
  }

  Future<void> _calculate() async {
    final result = await showMovementCalculator(context, _amountCtrl.text);
    if (!mounted || result == null) return;
    _amountCtrl.text = CurrencyFormatter.formatNumber(result);
    setState(() => _amountError = null);
    if (_titleCtrl.text.isEmpty) _titleFocus.requestFocus();
  }

  Widget _buildAmountHero() {
    final dark =
        widget.isDialog || Theme.of(context).brightness == Brightness.dark;
    final color = dark ? Colors.white : AppTheme.navyFixed;
    final accent = _isIncome
        ? (dark ? const Color(0xff89e7bf) : AppTheme.successFixed)
        : (dark ? const Color(0xffffbb9f) : const Color(0xffb13f22));
    final amountSize = widget.isDialog ? 56.0 : 50.0;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Column(
        children: [
          _buildTypeToggle(),
          SizedBox(height: widget.isDialog ? 32 : 18),
          GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _amountFocus.requestFocus,
              child: SizedBox(
                  width: double.infinity,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Text(
                            _isIncome ? '+' : '−',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 30,
                              fontWeight: FontWeight.w700,
                              color: accent,
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8, right: 2),
                          child: Text(
                            CurrencyFormatter.current.symbol,
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 24,
                              fontWeight: FontWeight.w600,
                              color: color.withValues(alpha: .7),
                            ),
                          ),
                        ),
                        IntrinsicWidth(
                          child: TextField(
                            controller: _amountCtrl,
                            autofocus: widget.transaction == null &&
                                widget.template == null,
                            focusNode: _amountFocus,
                            textInputAction: TextInputAction.next,
                            onSubmitted: (_) => _titleFocus.requestFocus(),
                            onChanged: (_) {
                              if (_amountError != null) {
                                setState(() => _amountError = null);
                              }
                            },
                            keyboardType: const TextInputType.numberWithOptions(
                                decimal: true),
                            inputFormatters: [AmountInputFormatter()],
                            textAlign: TextAlign.center,
                            cursorColor: color,
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: amountSize,
                              fontFeatures: const [
                                FontFeature.tabularFigures()
                              ],
                              fontWeight: FontWeight.w800,
                              letterSpacing: -amountSize * 0.023,
                              color: color,
                              height: 1,
                            ),
                            decoration: InputDecoration(
                              border: InputBorder.none,
                              isDense: true,
                              isCollapsed: true,
                              hintText: '0',
                              hintStyle: GoogleFonts.plusJakartaSans(
                                fontSize: amountSize,
                                fontWeight: FontWeight.w800,
                                color: color.withValues(alpha: .72),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ))),
          const SizedBox(height: 6),
          TextButton.icon(
              onPressed: _calculate,
              style: TextButton.styleFrom(
                  foregroundColor: color.withValues(alpha: .78)),
              icon: const Icon(Icons.calculate_outlined, size: 18),
              label: Text('Calcular en ${CurrencyFormatter.current.code}')),
        ],
      ),
    );
  }

  Widget _buildTypeToggle() {
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 200);
    final selectedColor =
        _isIncome ? const Color(0xff99edc7) : const Color(0xffffc5ac);
    Widget option(bool income, String label, IconData icon) {
      final active = income == _isIncome;
      return Expanded(
          child: Semantics(
              selected: active,
              child: TextButton(
                  onPressed: _isLoading
                      ? null
                      : () => setState(() => _isIncome = income),
                  style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      minimumSize: const Size(0, 44),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      foregroundColor: active
                          ? AppTheme.navyFixed
                          : !widget.isDialog
                              ? AppTheme.onSurfaceVariant
                              : Colors.white,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(40)),
                      textStyle: GoogleFonts.beVietnamPro(
                          fontSize: 14, fontWeight: FontWeight.w600)),
                  child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (MediaQuery.textScalerOf(context).scale(14) <=
                            16) ...[
                          Icon(icon, size: 16),
                          const SizedBox(width: 4)
                        ],
                        Flexible(
                            child: Text(label, textAlign: TextAlign.center)),
                      ]))));
    }

    return ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 320),
        child: Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
                color: !widget.isDialog
                    ? AppTheme.surfaceContainerHigh
                    : const Color(0x20ffffff),
                borderRadius: BorderRadius.circular(40)),
            child: Stack(children: [
              Positioned.fill(
                  child: AnimatedAlign(
                      duration: duration,
                      curve: Curves.easeOutCubic,
                      alignment: _isIncome
                          ? Alignment.centerRight
                          : Alignment.centerLeft,
                      child: FractionallySizedBox(
                          widthFactor: .5,
                          heightFactor: 1,
                          child: AnimatedContainer(
                              duration: duration,
                              decoration: BoxDecoration(
                                  color: selectedColor,
                                  borderRadius: BorderRadius.circular(40)))))),
              Row(children: [
                option(false, 'Gasto', Icons.north_east_rounded),
                option(true, 'Ingreso', Icons.south_west_rounded)
              ])
            ])));
  }

  static const _weekdayLetters = ['L', 'M', 'M', 'J', 'V', 'S', 'D'];

  String _frequencyLabel(RecurrenceFrequency f) {
    switch (f) {
      case RecurrenceFrequency.daily:
        return 'Diario';
      case RecurrenceFrequency.weekly:
        return 'Semanal';
      case RecurrenceFrequency.monthly:
        return 'Mensual';
      case RecurrenceFrequency.yearly:
        return 'Anual';
    }
  }

  String _intervalUnitLabel(RecurrenceFrequency f, int n) {
    final plural = n != 1;
    switch (f) {
      case RecurrenceFrequency.daily:
        return plural ? 'días' : 'día';
      case RecurrenceFrequency.weekly:
        return plural ? 'semanas' : 'semana';
      case RecurrenceFrequency.monthly:
        return plural ? 'meses' : 'mes';
      case RecurrenceFrequency.yearly:
        return plural ? 'años' : 'año';
    }
  }

  /// Sección "Hacer movimiento recurrente" (escritorio) / "Hacer recurrente"
  /// (móvil), colapsada por defecto igual que
  /// [_buildNoteField]: solo se muestra al crear un movimiento nuevo (no
  /// al editar uno ya existente, que edita esa transacción puntual y no la
  /// regla recurrente que la generó).
  Widget _buildRecurringSection({bool compact = false}) {
    void expand() => setState(() {
          _showRecurring = true;
          _dayOfWeek ??= _selectedDate.weekday;
          _dayOfMonth ??= _selectedDate.day;
        });

    if (!_showRecurring) {
      if (compact) {
        return InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: expand,
          hoverColor: AppTheme.surfaceContainerHigh,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.repeat_rounded,
                    size: 15, color: AppTheme.onSurfaceVariant),
                const SizedBox(width: 7),
                Flexible(
                    child: Text(
                  'Repetir movimiento',
                  style: GoogleFonts.beVietnamPro(
                    color: AppTheme.onSurfaceVariant,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                )),
              ],
            ),
          ),
        );
      }
      return InkWell(
        borderRadius: BorderRadius.circular(100),
        onTap: expand,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: AppTheme.surfaceContainer,
            borderRadius: BorderRadius.circular(100),
          ),
          child: Row(
            children: [
              Icon(Icons.repeat_rounded,
                  size: 18, color: AppTheme.onSurfaceVariant),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Hacer recurrente',
                  style: GoogleFonts.beVietnamPro(
                    color: AppTheme.onSurfaceVariant,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.surfaceContainer,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.repeat_rounded, size: 16, color: AppTheme.primary),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  compact ? 'Hacer movimiento recurrente' : 'Hacer recurrente',
                  style: GoogleFonts.beVietnamPro(
                    color: AppTheme.primary,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                'Activado',
                style: GoogleFonts.beVietnamPro(
                  color: AppTheme.successFixed,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Switch(
                value: _showRecurring,
                activeThumbColor: AppTheme.successFixed,
                onChanged: (v) => setState(() => _showRecurring = v),
              ),
            ],
          ),
          const SizedBox(height: 14),
          const FormFieldLabel('Frecuencia'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: RecurrenceFrequency.values
                .map((f) => _frequencyPill(f))
                .toList(),
          ),
          const SizedBox(height: 14),
          const FormFieldLabel('Cada cuánto'),
          _intervalStepper(),
          if (_frequency == RecurrenceFrequency.weekly) ...[
            const SizedBox(height: 14),
            const FormFieldLabel('Día de la semana'),
            _dayOfWeekPicker(),
          ],
          if (_frequency == RecurrenceFrequency.monthly ||
              _frequency == RecurrenceFrequency.yearly) ...[
            const SizedBox(height: 14),
            const FormFieldLabel('Día del mes'),
            _dayOfMonthField(),
          ],
          const SizedBox(height: 14),
          _endDateControl(),
        ],
      ),
    );
  }

  Widget _frequencyPill(RecurrenceFrequency f) {
    final selected = _frequency == f;
    return PressableScale(
      onTap: () => setState(() => _frequency = f),
      child: AnimatedContainer(
        duration: Duration(
            milliseconds: MediaQuery.disableAnimationsOf(context) ? 0 : 160),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
        decoration: BoxDecoration(
          color:
              selected ? AppTheme.navyFixed : AppTheme.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(100),
        ),
        child: Text(
          _frequencyLabel(f),
          style: GoogleFonts.beVietnamPro(
            color: selected ? Colors.white : AppTheme.onSurfaceVariant,
            fontSize: 12.5,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    );
  }

  Widget _stepperButton(IconData icon, {VoidCallback? onTap}) {
    final enabled = onTap != null;
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Container(
        width: 30,
        height: 30,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: AppTheme.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(icon,
            size: 16,
            color: enabled ? AppTheme.primary : AppTheme.outlineVariant),
      ),
    );
  }

  Widget _intervalStepper() {
    return Row(
      children: [
        Text('Cada',
            style: GoogleFonts.beVietnamPro(
                color: AppTheme.onSurfaceVariant, fontSize: 13.5)),
        const SizedBox(width: 10),
        _stepperButton(Icons.remove_rounded,
            onTap: _interval > 1 ? () => setState(() => _interval--) : null),
        SizedBox(
          width: 36,
          child: Text(
            '$_interval',
            textAlign: TextAlign.center,
            style: GoogleFonts.beVietnamPro(
                color: AppTheme.primary,
                fontSize: 15,
                fontWeight: FontWeight.w700),
          ),
        ),
        _stepperButton(Icons.add_rounded,
            onTap: _interval < 99 ? () => setState(() => _interval++) : null),
        const SizedBox(width: 8),
        Text(_intervalUnitLabel(_frequency, _interval),
            style: GoogleFonts.beVietnamPro(
                color: AppTheme.onSurfaceVariant, fontSize: 13.5)),
      ],
    );
  }

  Widget _dayOfWeekPicker() {
    return Row(
      children: List.generate(7, (i) {
        final dow = i + 1; // 1=lunes .. 7=domingo (DateTime.weekday)
        final selected = _dayOfWeek == dow;
        return Expanded(
          child: Padding(
            padding: EdgeInsets.only(right: i < 6 ? 6 : 0),
            child: InkWell(
              borderRadius: BorderRadius.circular(100),
              onTap: () => setState(() => _dayOfWeek = dow),
              child: AnimatedContainer(
                duration: Duration(
                    milliseconds:
                        MediaQuery.disableAnimationsOf(context) ? 0 : 140),
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: selected
                      ? AppTheme.navyFixed
                      : AppTheme.surfaceContainerLowest,
                  shape: BoxShape.circle,
                ),
                child: Text(
                  _weekdayLetters[i],
                  style: GoogleFonts.beVietnamPro(
                    color: selected ? Colors.white : AppTheme.onSurfaceVariant,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
        );
      }),
    );
  }

  Widget _dayOfMonthField() {
    return AppFieldShell(
      icon: Icons.event_note_outlined,
      child: DropdownButtonHideUnderline(
        child: DropdownButton<int>(
          value: _dayOfMonth,
          isExpanded: true,
          isDense: true,
          icon: Icon(Icons.expand_more_rounded,
              color: AppTheme.onSurfaceVariant, size: 18),
          dropdownColor: AppTheme.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(14),
          items: List.generate(31, (i) => i + 1)
              .map((d) => DropdownMenuItem(
                    value: d,
                    child: Text('Día $d',
                        style: GoogleFonts.beVietnamPro(
                            color: AppTheme.primary, fontSize: 14)),
                  ))
              .toList(),
          onChanged: (v) => setState(() => _dayOfMonth = v),
        ),
      ),
    );
  }

  Widget _endDateControl() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Sin fecha de fin',
                style: GoogleFonts.beVietnamPro(
                  color: AppTheme.primary,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Switch(
              value: _noEndDate,
              activeThumbColor: AppTheme.successFixed,
              onChanged: (v) => setState(() {
                _noEndDate = v;
                _endDate ??= DateTime(_selectedDate.year,
                    _selectedDate.month + 1, _selectedDate.day);
              }),
            ),
          ],
        ),
        if (!_noEndDate)
          AppFieldShell(
            icon: Icons.event_busy_outlined,
            onTap: _selectEndDate,
            child: Text(
              _endDate == null
                  ? 'Selecciona una fecha'
                  : '${_endDate!.day}/${_endDate!.month}/${_endDate!.year}',
              style: GoogleFonts.beVietnamPro(
                  color: AppTheme.primary,
                  fontSize: 14.5,
                  fontWeight: FontWeight.w500),
            ),
          ),
      ],
    );
  }

  /// Campo de nota colapsado por defecto: muestra un botón compacto que,
  /// al tocarlo, revela el campo de texto (evita ocupar espacio fijo
  /// cuando la mayoría de movimientos no llevan nota).
  Widget _buildNoteField({bool dense = false, bool compact = false}) {
    if (!_showNoteField) {
      // En escritorio: link de texto plano con hover, no la píldora táctil
      // de móvil — coherente con el resto de controles densos del diálogo.
      if (compact) {
        return InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () => setState(() => _showNoteField = true),
          hoverColor: AppTheme.surfaceContainerHigh,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.note_add_outlined,
                    size: 15, color: AppTheme.onSurfaceVariant),
                const SizedBox(width: 7),
                Flexible(
                    child: Text(
                  _noteCtrl.text.isEmpty ? 'Añadir nota' : _noteCtrl.text,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.beVietnamPro(
                    color: AppTheme.onSurfaceVariant,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                )),
              ],
            ),
          ),
        );
      }
      return InkWell(
        borderRadius: BorderRadius.circular(100),
        onTap: () => setState(() => _showNoteField = true),
        child: Container(
          width: double.infinity,
          padding:
              EdgeInsets.symmetric(horizontal: 16, vertical: dense ? 9 : 12),
          decoration: BoxDecoration(
            color: AppTheme.surfaceContainer,
            borderRadius: BorderRadius.circular(100),
          ),
          child: Row(
            children: [
              Icon(Icons.note_add_outlined,
                  size: 18, color: AppTheme.onSurfaceVariant),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _noteCtrl.text.isEmpty ? 'Añadir nota' : _noteCtrl.text,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.beVietnamPro(
                    color: AppTheme.onSurfaceVariant,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        AppTextField(
          controller: _noteCtrl,
          label: 'Nota (opcional)',
          icon: Icons.note_outlined,
          maxLines: 3,
          dense: dense,
        ),
        TextButton.icon(
          onPressed: () => setState(() => _showNoteField = false),
          icon: const Icon(Icons.expand_less_rounded, size: 18),
          label: Text('Ocultar', style: GoogleFonts.beVietnamPro(fontSize: 12)),
          style: TextButton.styleFrom(
            foregroundColor: AppTheme.onSurfaceVariant,
            padding: EdgeInsets.zero,
            minimumSize: const Size(0, 28),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
        ),
      ],
    );
  }

  Widget _budgetHint() {
    final limit = _limits[_selectedCategory];
    if (limit == null ||
        _isIncome ||
        _showRecurring ||
        BalanceVisibility.hidden) return const SizedBox.shrink();
    final spent =
        _spent[(_selectedDate.year, _selectedDate.month, _selectedCategory)] ??
            0;
    return ValueListenableBuilder<TextEditingValue>(
        valueListenable: _amountCtrl,
        builder: (context, value, _) {
          final amount = CurrencyFormatter.parse(value.text);
          if (amount == null || amount <= 0) return const SizedBox.shrink();
          final ratio = (spent + cents(amount)) / (limit * 100);
          if (ratio < .8 || !ratio.isFinite) return const SizedBox.shrink();
          return Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                  'Con este gasto usarías el ${(ratio * 100).round()} % del presupuesto mensual de $_selectedCategory.',
                  style: GoogleFonts.beVietnamPro(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color:
                          ratio > 1 ? AppTheme.errorRed : AppTheme.primary)));
        });
  }

  Widget _buildCategoryDropdown({bool compact = false}) {
    return CategoryPickerField(
      selectedCategory: _selectedCategory,
      frequent: _hints[_isIncome]?.frequent ?? const [],
      onChanged: (v) => setState(() {
        _manualCategory = true;
        _selectedCategory = v;
      }),
      compact: compact,
    );
  }

  Widget _fieldError(String message) => Semantics(
        liveRegion: true,
        child: Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(message,
              style: GoogleFonts.beVietnamPro(
                  fontSize: 13, color: AppTheme.errorRed)),
        ),
      );

  Future<void> _setDefault(String? id) async {
    try {
      if (!await _settings!.choose(id)) throw StateError('prefs');
      if (!mounted) return;
      setState(() {});
      final name = _activeAccounts.where((a) => a.id == id).firstOrNull?.name;
      showAppToast(context,
          message: name == null
              ? 'Quitaste el bolsillo predeterminado'
              : '$name se seleccionará en tus próximos movimientos');
    } catch (_) {
      if (mounted) _showError('No se pudo guardar la preferencia.');
    }
  }

  String get _accountLabel =>
      _isIncome ? 'Bolsillo de destino' : 'Bolsillo de origen';

  Widget _buildAccountDropdown({bool dense = false}) {
    final preferred = _settings?.preferred == _selectedAccountId;
    return Column(
      key: _accountKey,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AccountPickerField(
          source: _accounts,
          externalLabel: widget.isDialog,
          owner: _uid,
          accountAction: _settings == null || widget.transaction != null
              ? null
              : Tooltip(
                  message: preferred
                      ? 'Quitar como predeterminado'
                      : 'Usar en nuevos movimientos de este dispositivo',
                  child: TextButton.icon(
                    style: TextButton.styleFrom(
                        backgroundColor: preferred
                            ? AppTheme.successFixed.withValues(alpha: .12)
                            : AppTheme.surfaceContainerLow,
                        foregroundColor: AppTheme.primary,
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        minimumSize: const Size(0, 34)),
                    onPressed: () =>
                        _setDefault(preferred ? null : _selectedAccountId),
                    icon: AnimatedSwitcher(
                        duration: MediaQuery.disableAnimationsOf(context)
                            ? Duration.zero
                            : const Duration(milliseconds: 170),
                        switchInCurve: Curves.easeOutCubic,
                        transitionBuilder: (child, animation) => FadeTransition(
                            opacity: animation,
                            child: ScaleTransition(
                                scale: Tween<double>(begin: .78, end: 1)
                                    .animate(animation),
                                child: child)),
                        child: Icon(
                            preferred
                                ? Icons.star_rounded
                                : Icons.star_outline_rounded,
                            key: ValueKey(preferred),
                            size: 18)),
                    label: Text(preferred ? 'Predeterminado' : 'Fijar bolsillo',
                        style: const TextStyle(fontSize: 12)),
                  )),
          selectedAccountId: _selectedAccountId,
          onChanged: (v) {
            if (!mounted) return;
            setState(() {
              _pickedAccount = true;
              _selectedAccountId = v;
              _accountError = null;
            });
          },
          label: _accountLabel,
          dense: dense,
        ),
        if (!_showRecurring && _selectedAccountId != null)
          ValueListenableBuilder<TextEditingValue>(
              valueListenable: _amountCtrl,
              builder: (context, value, _) {
                final account = _activeAccounts
                    .where((a) => a.id == _selectedAccountId)
                    .firstOrNull;
                final amount = CurrencyFormatter.parse(value.text);
                if (account == null || amount == null || amount <= 0)
                  return const SizedBox.shrink();
                final old = widget.transaction;
                final double after;
                try {
                  after = moneyTotal([
                    account.balance,
                    if (old != null && old.accountId == account.id)
                      old.isIncome ? -old.amount : old.amount,
                    _isIncome ? amount : -amount
                  ]);
                } on FormatException {
                  return const SizedBox.shrink();
                }
                final style = GoogleFonts.beVietnamPro(
                    fontSize: 13, color: AppTheme.onSurfaceVariant);
                return Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Wrap(spacing: 6, children: [
                      Text('Saldo después', style: style),
                      MaskedAmount(after,
                          style: style.copyWith(
                              fontWeight: FontWeight.w700,
                              color: after < 0
                                  ? AppTheme.errorRed
                                  : AppTheme.primary))
                    ]));
              }),
        if (_accountError != null) _fieldError(_accountError!),
      ],
    );
  }

  Widget _buildDatePicker({bool dense = false}) {
    final today = DateUtils.dateOnly(DateTime.now());
    final yesterday = DateUtils.addDaysToDate(today, -1);
    final isToday = DateUtils.isSameDay(today, _selectedDate);
    final label = isToday
        ? 'Hoy'
        : DateUtils.isSameDay(yesterday, _selectedDate)
            ? 'Ayer'
            : null;
    final date =
        '${_selectedDate.day}/${_selectedDate.month}/${_selectedDate.year}';
    final shortcut = TextButton(
        onPressed: () => setState(() {
              _selectedDate = isToday ? yesterday : today;
              if (_endDate?.isBefore(_selectedDate) == true)
                _endDate = _selectedDate;
            }),
        child: Text(isToday ? 'Usar ayer' : 'Usar hoy'));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!widget.isDialog)
          Row(children: [
            Expanded(child: FormFieldLabel('Fecha', dense: dense)),
            shortcut,
          ]),
        AppFieldShell(
          icon: Icons.calendar_today_outlined,
          alignWithPeer: widget.isDialog,
          onTap: _selectDate,
          dense: dense,
          child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                label == null ? date : '$label · $date',
                style: GoogleFonts.beVietnamPro(
                    color: AppTheme.primary,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w500),
              )),
        ),
        if (widget.isDialog) shortcut,
      ],
    );
  }
}
