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
  final bool initialIncome;
  final ({String title, double amount, bool income, String category})? template;

  const AddTransactionScreen({
    super.key,
    this.transaction,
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
  final _txService = TransactionService();
  final _accountService = AccountService();
  final _recurringService = RecurringTransactionService();

  late bool _isIncome = widget.initialIncome;
  bool _isLoading = false;
  DateTime _selectedDate = DateTime.now();
  String _selectedCategory = 'Otros';
  String? _selectedAccountId;
  final _uid = FirebaseAuth.instance.currentUser?.uid ?? '';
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
  late final _accounts =
      _accountService.getAccounts(_uid).asyncMap((accounts) async {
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
    _amountFocus.addListener(() => setState(() {}));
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
    final isEditing = widget.transaction != null;

    if (widget.isDialog) {
      return _buildDialog(isEditing);
    }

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

  /// Ventana modal centrada (escritorio): misma tarjeta de formulario que
  /// antes ocupaba toda la pantalla, ahora flotando sobre el fondo
  /// oscurecido, con un botón de cierre en vez de una AppBar completa.
  Widget _buildDialog(bool isEditing) {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680, maxHeight: 760),
          child: Material(
            color: AppTheme.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(28),
            clipBehavior: Clip.antiAlias,
            elevation: 4,
            shadowColor: Colors.black.withValues(alpha: 0.12),
            // Column con altura mínima: el cuerpo scrollea internamente al
            // llegar al maxHeight de arriba, mientras el footer de botones
            // queda fijo fuera del scroll (no se pierde al hacer scroll).
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(36, 26, 36, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color:
                                    AppTheme.secondary.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(
                                isEditing
                                    ? Icons.edit_note_rounded
                                    : Icons.receipt_long_rounded,
                                color: AppTheme.secondary,
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    isEditing
                                        ? 'Editar movimiento'
                                        : 'Registrar movimiento',
                                    style: GoogleFonts.plusJakartaSans(
                                      color: AppTheme.primary,
                                      fontSize: 18,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    widget.template != null
                                        ? 'Revisa los datos y elige un bolsillo para guardar una copia.'
                                        : 'Completa los datos del movimiento',
                                    style: GoogleFonts.beVietnamPro(
                                        color: AppTheme.onSurfaceVariant,
                                        fontSize: 12.5),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              icon: Icon(Icons.close_rounded,
                                  color: AppTheme.onSurfaceVariant),
                              onPressed: () => Navigator.pop(context),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        AbsorbPointer(
                            absorbing: _isLoading,
                            child: _buildFormFields(isEditing)),
                      ],
                    ),
                  ),
                ),
                _buildDialogFooter(isEditing),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Acciones flotantes del diálogo de escritorio: sin barra ni fondo
  /// detrás, solo los botones con su propia sombra (como el FAB de "+" en
  /// móvil), quedando fijos fuera del área scrolleable.
  /// Un solo botón manda: el primario flota a la derecha, y "Eliminar"
  /// (si se está editando) queda como texto discreto a la izquierda — sin
  /// "Cancelar", ya que la "X" del encabezado cierra el diálogo.
  Widget _buildDialogFooter(bool isEditing) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(36, 0, 36, 22),
      child: Row(
        children: [
          if (isEditing)
            DangerTextAction(
              label: 'Eliminar movimiento',
              dense: true,
              onTap: _isLoading ? null : _confirmDelete,
            ),
          if (!isEditing && !_showRecurring) Flexible(child: _saveAnother()),
          const Spacer(),
          FloatingPillButton(
            color: AppTheme.secondary,
            width: 220,
            onTap: _isLoading ? null : _save,
            child: _isLoading
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(
                        color: Colors.white, strokeWidth: 2.4),
                  )
                : Text(
                    isEditing
                        ? 'Guardar cambios'
                        : _showRecurring
                            ? 'Programar movimiento'
                            : _isIncome
                                ? 'Registrar ingreso'
                                : 'Registrar gasto',
                    style: GoogleFonts.plusJakartaSans(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  /// Versión de escritorio: más densa que móvil (héroe más chico, menos
  /// aire entre secciones) para que todo el formulario quepa en el diálogo
  /// sin scroll — hay ancho de sobra, pero el alto es limitado.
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
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(child: _buildDesktopAmountField()),
            const SizedBox(width: 14),
            _buildTypeToggle(compact: true),
          ],
        ),
        if (_amountError != null) _fieldError(_amountError!),
        const SizedBox(height: 14),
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
        _buildAccountDropdown(),
        const SizedBox(height: 14),
        _buildCategoryDropdown(),
        _budgetHint(),
        const SizedBox(height: 12),
        _buildDatePicker(),
        const SizedBox(height: 16),
        _buildNoteField(),
        if (widget.transaction == null) ...[
          const SizedBox(height: 16),
          _buildRecurringSection(),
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
          24, 14, 24, MediaQuery.of(context).padding.bottom + 18),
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
          FullWidthPrimaryButton(
            label: isEditing
                ? 'Guardar cambios'
                : _showRecurring
                    ? 'Programar movimiento'
                    : _isIncome
                        ? 'Registrar ingreso'
                        : 'Registrar gasto',
            isLoading: _isLoading,
            onTap: _save,
          ),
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

  /// Monto primero (solo móvil): número gigante que lleva el color/signo
  /// del tipo (Gasto/Ingreso), con el selector de tipo como píldora
  /// compacta encima — mismo campo de texto y `AmountInputFormatter` de
  /// siempre, solo que se ve como un display en vez de una caja de
  /// formulario. En escritorio se usa [_buildDesktopAmountField] en su
  /// lugar: un "hero" táctil de pantalla completa no encaja en un diálogo
  /// pensado para mouse y teclado.
  Future<void> _calculate() async {
    final result = await showMovementCalculator(context, _amountCtrl.text);
    if (!mounted || result == null) return;
    _amountCtrl.text = CurrencyFormatter.formatNumber(result);
    setState(() => _amountError = null);
    if (_titleCtrl.text.isEmpty) _titleFocus.requestFocus();
  }

  Widget _buildAmountHero() {
    final color = _isIncome ? AppTheme.secondaryFixed : const Color(0xffffb9a6);
    const amountSize = 52.0;
    return AnimatedContainer(
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AppTheme.navyFixed, Color(0xff104654)]),
        border: Border.all(
            color: _amountFocus.hasFocus ? color : Colors.transparent,
            width: 2),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        children: [
          _buildTypeToggle(),
          const SizedBox(height: 6),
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
                              color: color,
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
                              color: Colors.white70,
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
              style: TextButton.styleFrom(foregroundColor: Colors.white),
              icon: const Icon(Icons.calculate_outlined, size: 18),
              label: Text('Calcular en ${CurrencyFormatter.current.code}')),
        ],
      ),
    );
  }

  /// Monto para escritorio: campo normal (no "hero"), del mismo tamaño que
  /// los demás controles del diálogo, con anillo de foco del color del tipo
  /// — va en la misma fila que el selector Gasto/Ingreso compacto.
  Widget _buildDesktopAmountField() {
    final color = _isIncome ? AppTheme.secondary : AppTheme.primary;
    final focused = _amountFocus.hasFocus;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [
          const Expanded(child: FormFieldLabel('Monto', dense: true)),
          IconButton(
              tooltip: 'Calcular monto',
              onPressed: _calculate,
              icon: const Icon(Icons.calculate_outlined))
        ]),
        AnimatedContainer(
          duration: Duration(
              milliseconds: MediaQuery.disableAnimationsOf(context) ? 0 : 160),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: focused
                ? AppTheme.surfaceContainerLowest
                : AppTheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: focused ? color : Colors.transparent,
              width: 1.5,
            ),
            boxShadow: focused
                ? [
                    BoxShadow(
                      color: color.withValues(alpha: 0.14),
                      blurRadius: 0,
                      spreadRadius: 3,
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                _isIncome ? '+' : '−',
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 17, fontWeight: FontWeight.w700, color: color),
              ),
              const SizedBox(width: 2),
              Text(
                CurrencyFormatter.current.symbol,
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.onSurfaceVariant),
              ),
              const SizedBox(width: 4),
              IntrinsicWidth(
                child: TextField(
                  controller: _amountCtrl,
                  autofocus:
                      widget.transaction == null && widget.template == null,
                  focusNode: _amountFocus,
                  textInputAction: TextInputAction.next,
                  onSubmitted: (_) => _titleFocus.requestFocus(),
                  onChanged: (_) {
                    if (_amountError != null) {
                      setState(() => _amountError = null);
                    }
                  },
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [AmountInputFormatter()],
                  cursorColor: color,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                    color: color,
                    height: 1,
                  ),
                  decoration: InputDecoration(
                    border: InputBorder.none,
                    isDense: true,
                    isCollapsed: true,
                    hintText: '0',
                    hintStyle: GoogleFonts.plusJakartaSans(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: color.withValues(alpha: 0.3),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Segmentos iguales para mantener alineado el indicador al cambiar de tipo.
  Widget _buildTypeToggle({bool compact = false}) {
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 200);
    final selectedColor =
        _isIncome ? AppTheme.secondaryFixed : const Color(0xffffb9a6);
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
                      minimumSize: Size(0, compact ? 36 : 44),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      foregroundColor: active
                          ? AppTheme.navyFixed
                          : compact
                              ? AppTheme.onSurfaceVariant
                              : Colors.white,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10)),
                      textStyle: GoogleFonts.beVietnamPro(
                          fontSize: compact ? 12 : 14,
                          fontWeight: FontWeight.w600)),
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
        constraints: BoxConstraints(maxWidth: compact ? 184 : 320),
        child: Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
                color: compact
                    ? AppTheme.surfaceContainerLow
                    : const Color(0x20ffffff),
                borderRadius: BorderRadius.circular(14)),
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
                                  borderRadius: BorderRadius.circular(10)))))),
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
                Text(
                  'Hacer movimiento recurrente',
                  style: GoogleFonts.beVietnamPro(
                    color: AppTheme.onSurfaceVariant,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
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
                Text(
                  _noteCtrl.text.isEmpty
                      ? 'Agregar nota (opcional)'
                      : _noteCtrl.text,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.beVietnamPro(
                    color: AppTheme.onSurfaceVariant,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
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
                  _noteCtrl.text.isEmpty
                      ? 'Agregar nota (opcional)'
                      : _noteCtrl.text,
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
      if (mounted) setState(() {});
    } catch (_) {
      if (mounted) _showError('No se pudo guardar la preferencia.');
    }
  }

  Widget _buildAccountDropdown({bool dense = false}) {
    final preferred = _settings?.preferred == _selectedAccountId;
    return Column(
      key: _accountKey,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AccountPickerField(
          source: _accounts,
          accountAction: _settings == null || widget.transaction != null
              ? null
              : Tooltip(
                  message: preferred
                      ? 'Quitar como predeterminado'
                      : 'Usar en nuevos movimientos de este dispositivo',
                  child: TextButton.icon(
                    style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 4)),
                    onPressed: () =>
                        _setDefault(preferred ? null : _selectedAccountId),
                    icon: Icon(
                        preferred
                            ? Icons.star_rounded
                            : Icons.star_outline_rounded,
                        size: 18),
                    label: Text(
                        preferred ? 'Predeterminado' : 'Usar por defecto',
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
          label: _isIncome ? 'Recibido en' : 'Pagado con',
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [
          Expanded(child: FormFieldLabel('Fecha', dense: dense)),
          TextButton(
              onPressed: () => setState(() {
                    _selectedDate = isToday ? yesterday : today;
                    if (_endDate?.isBefore(_selectedDate) == true)
                      _endDate = _selectedDate;
                  }),
              child: Text(isToday ? 'Usar ayer' : 'Usar hoy')),
        ]),
        AppFieldShell(
          icon: Icons.calendar_today_outlined,
          onTap: _selectDate,
          dense: dense,
          child: Text(
            label == null ? date : '$label · $date',
            style: GoogleFonts.beVietnamPro(
                color: AppTheme.primary,
                fontSize: 14.5,
                fontWeight: FontWeight.w500),
          ),
        ),
      ],
    );
  }
}
