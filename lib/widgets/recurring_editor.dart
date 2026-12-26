import '../models/account.dart';
import '../utils/recurrence_calendar.dart';
import '../utils/modal_motion.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/recurring_transaction.dart';
import '../services/recurring_transaction_service.dart';
import '../theme/app_theme.dart';
import '../utils/amount_input_formatter.dart';
import '../utils/currency_formatter.dart';
import '../services/account_service.dart';
import '../utils/movement_preferences.dart';
import 'recurrence_fields.dart';
import 'app_text_field.dart';
import 'app_toast.dart';
import 'form_kit.dart';

/// Abre el formulario para crear o editar una regla de movimiento
/// recurrente: ventana modal centrada en escritorio (mismo patrón que
/// [openAddTransaction]), hoja inferior en móvil. La fecha de inicio
/// (`startDate`) no es editable una vez creada la regla: cambiar el ancla
/// reabriría la pregunta de qué pasa con las ocurrencias ya generadas, así
/// que se mantiene fija.
Future<void> showRecurringEditor(
  BuildContext context, {
  required String userId,
  RecurringTransactionModel? current,
  Stream<List<AccountModel>>? accounts,
}) {
  final isDesktop = MediaQuery.of(context).size.width >= 900;

  if (isDesktop) {
    return showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Cerrar',
      barrierColor: Colors.black.withValues(alpha: 0.55),
      transitionDuration: dialogDuration(context),
      pageBuilder: (_, __, ___) => _RecurringEditorBody(
        userId: userId,
        current: current,
        accounts: accounts,
        isDialog: true,
      ),
      transitionBuilder: revealDialog,
    );
  }

  return showModalBottomSheet(
    context: context,
    sheetAnimationStyle: modalMotion(context, sheet: true),
    useSafeArea: true,
    backgroundColor: AppTheme.surfaceContainerLowest,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => _RecurringEditorBody(
      userId: userId,
      current: current,
      accounts: accounts,
      isDialog: false,
    ),
  );
}

class _RecurringEditorBody extends StatefulWidget {
  const _RecurringEditorBody({
    this.accounts,
    required this.userId,
    required this.current,
    required this.isDialog,
  });

  final Stream<List<AccountModel>>? accounts;
  final String userId;
  final RecurringTransactionModel? current;
  final bool isDialog;

  @override
  State<_RecurringEditorBody> createState() => _RecurringEditorBodyState();
}

class _RecurringEditorBodyState extends State<_RecurringEditorBody> {
  late final _service = RecurringTransactionService();
  late final TextEditingController _titleCtrl;
  late final TextEditingController _amountCtrl;

  late bool _isIncome;
  late String _category;
  String? _accountId;
  late RecurrenceFrequency _frequency;
  late int _interval;
  late int _dayOfWeek;
  late int _dayOfMonth;
  late DateTime _startDate;
  late final _accounts =
      (widget.accounts ?? AccountService().getAccounts(widget.userId))
          .asyncMap((accounts) async {
    if (!_isEditing && _accountId == null) {
      final ids = accounts.map((a) => a.id).toList();
      String? id;
      if (ids.length == 1) {
        id = ids.single;
      } else {
        try {
          id = (await MovementPreferences.load(widget.userId))
              .initialAccount(ids);
        } catch (_) {/* Se puede elegir manualmente. */}
      }
      if (mounted && id != null && _accountId == null) {
        setState(() => _accountId = id);
      }
    }
    return accounts;
  });
  DateTime? _endDate;
  bool _isLoading = false;
  late bool _paused;

  bool get _isEditing => widget.current != null;

  @override
  void initState() {
    super.initState();
    final current = widget.current;
    _titleCtrl = TextEditingController(text: current?.title ?? '');
    _amountCtrl = TextEditingController(
      text:
          current != null ? CurrencyFormatter.formatNumber(current.amount) : '',
    );
    _paused = current?.paused ?? false;
    _isIncome = current?.isIncome ?? false;
    _category = current?.category ?? 'Otros';
    _accountId = current?.accountId;
    _frequency = current?.frequency ?? RecurrenceFrequency.monthly;
    _interval = current?.interval ?? 1;
    _startDate = current?.startDate ?? calendarDate(DateTime.now());
    _dayOfWeek = current?.dayOfWeek ?? _startDate.weekday;
    _dayOfMonth = current?.dayOfMonth ?? _startDate.day;

    _endDate = current?.endDate;
  }

  @override
  void dispose() {
    _titleFocus.dispose();
    _amountFocus.dispose();
    _titleCtrl.dispose();
    _amountCtrl.dispose();
    super.dispose();
  }

  final _titleFocus = FocusNode(), _amountFocus = FocusNode();
  bool _attempted = false;
  RecurringTransactionModel _draft(double amount) {
    final current = widget.current;
    return RecurringTransactionModel(
      id: current?.id ?? '',
      paused: _paused,
      userId: widget.userId,
      title: _titleCtrl.text.trim(),
      amount: amount,
      category: _category,
      isIncome: _isIncome,
      accountId: _accountId,
      note: current?.note,
      frequency: _frequency,
      interval: _interval,
      dayOfWeek: _frequency == RecurrenceFrequency.weekly ? _dayOfWeek : null,
      dayOfMonth: (_frequency == RecurrenceFrequency.monthly ||
              _frequency == RecurrenceFrequency.yearly)
          ? _dayOfMonth
          : null,
      startDate: _startDate,
      endDate: _endDate,
      lastGeneratedDate: current?.lastGeneratedDate,
    );
  }

  Future<void> _save() async {
    if (_isLoading) return;
    setState(() => _attempted = true);
    final amount = CurrencyFormatter.parse(_amountCtrl.text.trim());
    if (_titleCtrl.text.trim().isEmpty) {
      _titleFocus.requestFocus();
      return;
    }
    if (amount == null || amount <= 0) {
      _amountFocus.requestFocus();
      return;
    }
    FocusScope.of(context).unfocus();
    if (_accountId == null ||
        (!_isEditing && nextOccurrence(_draft(amount)) == null)) {
      showAppToast(context,
          message: _accountId == null
              ? 'Selecciona un bolsillo.'
              : 'La fecha de fin es anterior al primer registro.',
          icon: Icons.error_outline_rounded);
      return;
    }
    setState(() => _isLoading = true);
    final current = widget.current;
    final base = _draft(amount);
    try {
      if (current != null) {
        await _service.updateRule(base);
      } else {
        await _service.addRule(base);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isLoading = false);
        showAppToast(
          context,
          message: 'No se pudo guardar. Intenta de nuevo.',
          icon: Icons.error_outline_rounded,
          accentColor: AppTheme.errorRed,
        );
      }
      return;
    }
    if (mounted) Navigator.pop(context);
  }

  Future<void> _delete() async {
    final current = widget.current;
    if (current == null || _isLoading) return;
    final confirm = await confirmDestructiveAction(
      context,
      title: '¿Eliminar programación?',
      message:
          'Se dejará de registrar "${current.title}". Los movimientos ya creados no se eliminan.',
    );
    if (!confirm || !mounted) return;
    setState(() => _isLoading = true);
    try {
      await _service.deleteRule(current.id);
    } catch (_) {
      if (mounted) {
        setState(() => _isLoading = false);
        showAppToast(
          context,
          message: 'No se pudo eliminar. Intenta de nuevo.',
          icon: Icons.error_outline_rounded,
          accentColor: AppTheme.errorRed,
        );
      }
      return;
    }
    if (mounted) Navigator.pop(context);
  }

  Widget _buildFields({required bool compact}) {
    final gap = SizedBox(height: compact ? 14 : 16);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SegmentedButton<bool>(
          segments: const [
            ButtonSegment(
                value: false,
                label: Text('Gasto'),
                icon: Icon(Icons.north_east_rounded)),
            ButtonSegment(
                value: true,
                label: Text('Ingreso'),
                icon: Icon(Icons.south_west_rounded)),
          ],
          selected: {
            _isIncome
          },
          showSelectedIcon: false,
          onSelectionChanged: (v) => setState(() => _isIncome = v.single)),
      gap,
      AppTextField(
          controller: _titleCtrl,
          focusNode: _titleFocus,
          textInputAction: TextInputAction.next,
          onSubmitted: (_) => _amountFocus.requestFocus(),
          errorText: _attempted && _titleCtrl.text.trim().isEmpty
              ? 'Escribe una descripción'
              : null,
          onChanged: (_) {
            if (_attempted) setState(() {});
          },
          label:
              _isIncome ? 'Descripción del ingreso' : 'Descripción del gasto',
          icon: Icons.edit_note_rounded,
          textCapitalization: TextCapitalization.sentences,
          dense: compact),
      gap,
      AppTextField(
          controller: _amountCtrl,
          focusNode: _amountFocus,
          errorText: _attempted &&
                  (CurrencyFormatter.parse(_amountCtrl.text) ?? 0) <= 0
              ? 'Ingresa un monto mayor que cero'
              : null,
          onChanged: (_) {
            if (_attempted) setState(() {});
          },
          label: 'Monto por registro (${CurrencyFormatter.current.code})',
          icon: Icons.payments_outlined,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [AmountInputFormatter()],
          dense: compact),
      gap,
      AccountPickerField(
          source: _accounts,
          owner: widget.userId,
          label: _isIncome ? 'Bolsillo de destino' : 'Bolsillo de origen',
          selectedAccountId: _accountId,
          onChanged: (id) => setState(() => _accountId = id),
          dense: compact),
      gap,
      CategoryPickerField(
          selectedCategory: _category,
          onChanged: (v) => setState(() => _category = v),
          compact: compact),
      Divider(height: 32, color: AppTheme.surfaceVariant),
      Text('Programación',
          style: GoogleFonts.plusJakartaSans(
              color: AppTheme.primary,
              fontSize: 18,
              fontWeight: FontWeight.w700)),
      const SizedBox(height: 5),
      Text(
          'Monedo registra los movimientos en tu historial. No hace pagos ni transferencias bancarias.',
          style: TextStyle(
              fontSize: 13, height: 1.4, color: AppTheme.onSurfaceVariant)),
      gap,
      if (_isEditing)
        SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            title: const Text('Pausar registros automáticos'),
            value: _paused,
            onChanged: (v) => setState(() => _paused = v)),
      RecurrenceFields(
          rule: _draft(1),
          resuming: widget.current?.paused == true && !_paused,
          onStart: _isEditing
              ? null
              : (date) => setState(() {
                    _startDate = date;
                    _dayOfWeek = date.weekday;
                    _dayOfMonth = date.day;
                    if (_endDate?.isBefore(date) == true) _endDate = null;
                  }),
          onChanged: (rule) => setState(() {
                _frequency = rule.frequency;
                _interval = rule.interval;
                _dayOfWeek = rule.dayOfWeek ?? _dayOfWeek;
                _dayOfMonth = rule.dayOfMonth ?? _dayOfMonth;
                _endDate = rule.endDate;
              })),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    AppTheme.watch(context);
    return widget.isDialog ? _buildDialog() : _buildSheet();
  }

  /// Ventana modal centrada (escritorio) — mismo patrón visual que
  /// [openAddTransaction]: tarjeta flotante con encabezado (ícono + título +
  /// subtítulo + cierre), cuerpo scrolleable y acciones flotantes fuera del
  /// scroll.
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
            elevation: 24,
            shadowColor: Colors.black.withValues(alpha: 0.4),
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
                              child: Icon(Icons.repeat_rounded,
                                  color: AppTheme.secondary, size: 20),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _isEditing
                                        ? 'Editar programación'
                                        : 'Movimiento recurrente',
                                    style: GoogleFonts.plusJakartaSans(
                                      color: AppTheme.primary,
                                      fontSize: 18,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Configura el monto y las fechas de registro.',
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
                        _buildFields(compact: true),
                      ],
                    ),
                  ),
                ),
                _buildDialogFooter(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDialogFooter() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(36, 0, 36, 22),
      child: Row(
        children: [
          if (_isEditing)
            DangerTextAction(
              label: 'Eliminar programación',
              dense: true,
              onTap: _isLoading ? null : _delete,
            ),
          const Spacer(),
          FloatingPillButton(
            color: AppTheme.successFixed,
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
                    _isEditing ? 'Guardar cambios' : 'Programar',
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

  /// Hoja inferior (móvil): mismo contenido que el diálogo, sin densidad
  /// reducida (hay más alto disponible que ancho para respetar).
  Widget _buildSheet() {
    return Padding(
      padding: EdgeInsets.only(
        left: 24,
        right: 24,
        top: 24,
        bottom: MediaQuery.of(context).viewInsets.bottom + 28,
      ),
      child: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: Column(
          mainAxisSize: MainAxisSize.min,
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
              _isEditing ? 'Editar programación' : 'Movimiento recurrente',
              style: GoogleFonts.plusJakartaSans(
                color: AppTheme.primary,
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 20),
            _buildFields(compact: false),
            const SizedBox(height: 24),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                FullWidthPrimaryButton(
                  label: _isEditing ? 'Guardar cambios' : 'Programar',
                  isLoading: _isLoading,
                  onTap: _save,
                ),
                if (_isEditing)
                  DangerTextAction(
                    label: 'Eliminar programación',
                    onTap: _isLoading ? null : _delete,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
