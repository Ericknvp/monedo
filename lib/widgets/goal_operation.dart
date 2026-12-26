import '../models/transaction.dart';
import 'package:flutter/material.dart';
import '../models/goal.dart';
import '../theme/app_theme.dart';
import '../services/goal_service.dart';
import '../utils/amount_input_formatter.dart';
import '../utils/balance_visibility.dart';
import '../utils/currency_formatter.dart';
import '../utils/money.dart';
import 'app_text_field.dart';
import 'form_kit.dart';
import 'masked_balance.dart';

class GoalOperation extends StatefulWidget {
  const GoalOperation(
      {super.key,
      required this.goal,
      required this.service,
      required this.operation,
      this.before});
  final TransactionModel? before;
  final GoalModel goal;
  final GoalService service;
  final String operation;
  @override
  State<GoalOperation> createState() => _GoalOperationState();
}

class _GoalOperationState extends State<GoalOperation> {
  late final accounts = widget.service.accounts.getAccounts(widget.goal.userId);
  final ctrl = TextEditingController();
  final focus = FocusNode();
  bool busy = false;
  String? error, accountId;
  bool get saving => widget.operation == 'saving';
  bool get purchase => widget.operation == 'purchase';
  double get old => widget.before?.amount ?? 0;
  double get limit => moneyTotal(
      [old, saving ? widget.goal.remaining : widget.goal.savedAmount]);
  int get projected =>
      cents(widget.goal.savedAmount) +
      (saving ? 1 : -1) * (cents(value) - cents(old));
  @override
  void initState() {
    super.initState();
    final before = widget.before;
    if (before != null) {
      accountId = before.accountId;
      ctrl.text = CurrencyFormatter.formatNumber(before.amount);
    }
  }

  double get value => CurrencyFormatter.parse(ctrl.text) ?? 0;
  String get title => widget.before != null
      ? 'Editar ' + widget.before!.kindLabel.toLowerCase()
      : saving
          ? 'Aportar'
          : purchase
              ? 'Registrar compra'
              : 'Retirar';
  @override
  void dispose() {
    ctrl.dispose();
    focus.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (busy) return;
    if (value <= 0 ||
        cents(value) > cents(limit) ||
        projected < 0 ||
        projected > cents(widget.goal.targetAmount)) {
      setState(() => error = value <= 0
          ? 'Escribe un monto mayor que cero.'
          : saving
              ? 'El aporte supera lo que falta.'
              : 'El monto supera el ahorro disponible.');
      focus.requestFocus();
      return;
    }
    focus.unfocus();
    if (!purchase && accountId == null) {
      setState(() => error = 'Selecciona un bolsillo.');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      if (widget.before != null) {
        await widget.service.editOperation(
            goal: widget.goal,
            before: widget.before!,
            amount: value,
            accountId: accountId);
      } else
        await widget.service.addSavingsToGoal(
            goal: widget.goal,
            amount: value,
            operation: widget.operation,
            accountId: accountId);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted)
        setState(() {
          error = e is LedgerError
              ? e.message
              : 'No se pudo guardar el movimiento.';
          busy = false;
        });
    }
  }

  void preset(int part) {
    final divisor = CurrencyFormatter.current.decimalDigits == 0 ? 100 : 1;
    final n = part == 100
        ? cents(limit)
        : (cents(limit) * part ~/ (100 * divisor)) * divisor;
    final text = CurrencyFormatter.formatNumber(units(n));
    ctrl.value = TextEditingValue(
        text: text, selection: TextSelection.collapsed(offset: text.length));
    focus.unfocus();
    setState(() => error = null);
  }

  @override
  Widget build(BuildContext context) {
    AppTheme.watch(context);
    final g = widget.goal;

    final valid =
        value > 0 && projected >= 0 && projected <= cents(g.targetAmount);
    final after = valid ? units(projected) : g.savedAmount;
    final accountChange = units((saving ? -1 : 1) *
        (cents(value) -
            (widget.before?.accountId == accountId ? cents(old) : 0)));
    return PopScope(
        canPop: !busy,
        child: SafeArea(
            top: false,
            child: SingleChildScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: EdgeInsets.fromLTRB(
                    20, 14, 20, MediaQuery.viewInsetsOf(context).bottom + 20),
                child: AbsorbPointer(
                    absorbing: busy,
                    child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(children: [
                            Expanded(
                                child: Text(title,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleLarge)),
                            IconButton(
                                tooltip: 'Cerrar',
                                onPressed: () => Navigator.pop(context),
                                icon: const Icon(Icons.close_rounded))
                          ]),
                          Text(g.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.primary)),
                          const SizedBox(height: 6),
                          Text(
                              saving
                                  ? 'El dinero pasa de tu bolsillo a la meta. No cuenta como gasto.'
                                  : purchase
                                      ? 'La compra cuenta como gasto y se descuenta solo de esta meta.'
                                      : 'El ahorro vuelve al bolsillo elegido. No cuenta como ingreso.',
                              style: TextStyle(
                                  color: AppTheme.onSurfaceVariant,
                                  fontSize: 13)),
                          const SizedBox(height: 18),
                          AppTextField(
                              controller: ctrl,
                              focusNode: focus,
                              label: 'Monto',
                              icon: Icons.payments_outlined,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                      decimal: true),
                              inputFormatters: [AmountInputFormatter()],
                              onChanged: (_) => setState(() => error = null)),
                          if (!BalanceVisibility.hidden &&
                              widget.before == null)
                            Padding(
                                padding: const EdgeInsets.only(top: 10),
                                child: Text(
                                    saving
                                        ? 'Porcentaje de lo que falta'
                                        : 'Porcentaje del ahorro disponible',
                                    style: TextStyle(
                                        fontSize: 12,
                                        color: AppTheme.onSurfaceVariant))),
                          if (!BalanceVisibility.hidden &&
                              widget.before == null)
                            Wrap(spacing: 7, children: [
                              for (final percent in [25, 50, 100])
                                if (percent == 100 ||
                                    limit * percent / 100 >=
                                        (CurrencyFormatter
                                                    .current.decimalDigits ==
                                                0
                                            ? 1
                                            : .01))
                                  ActionChip(
                                      label: Text(percent == 100
                                          ? saving
                                              ? 'Completar'
                                              : 'Todo'
                                          : '$percent %'),
                                      onPressed: () => preset(percent))
                            ]),
                          const SizedBox(height: 12),
                          if (!purchase)
                            AccountPickerField(
                                owner: g.userId,
                                source: accounts,
                                balanceDelta: valid ? accountChange : null,
                                selectedAccountId: accountId,
                                label: saving
                                    ? 'Bolsillo de origen'
                                    : 'Bolsillo de destino',
                                onChanged: (id) => setState(() {
                                      accountId = id;
                                      error = null;
                                    })),
                          const SizedBox(height: 12),
                          Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                  color: AppTheme.surfaceContainerLow,
                                  borderRadius: BorderRadius.circular(14)),
                              child: Column(children: [
                                for (final line in [
                                  (
                                    widget.before != null
                                        ? 'Monto original'
                                        : saving
                                            ? 'Falta por ahorrar'
                                            : 'Disponible',
                                    widget.before != null ? old : limit
                                  ),
                                  ('Saldo tras el movimiento', after)
                                ])
                                  if (line.$1 != 'Saldo tras el movimiento' ||
                                      valid)
                                    Padding(
                                        padding: const EdgeInsets.symmetric(
                                            vertical: 3),
                                        child: Row(children: [
                                          Expanded(
                                              child: Text(line.$1,
                                                  style: const TextStyle(
                                                      fontSize: 13))),
                                          Flexible(
                                              child: FittedBox(
                                                  fit: BoxFit.scaleDown,
                                                  child: MaskedAmount(line.$2,
                                                      style: TextStyle(
                                                          fontWeight:
                                                              FontWeight.w700,
                                                          color: AppTheme
                                                              .primary))))
                                        ]))
                              ])),
                          if (error != null)
                            Semantics(
                                liveRegion: true,
                                child: Padding(
                                    padding: const EdgeInsets.only(top: 12),
                                    child: Text(error!,
                                        style: TextStyle(
                                            color: AppTheme.errorRed)))),
                          const SizedBox(height: 16),
                          FullWidthPrimaryButton(
                              label: widget.before != null
                                  ? "Guardar cambios"
                                  : title,
                              onTap: submit,
                              isLoading: busy)
                        ])))));
  }
}
