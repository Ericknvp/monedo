import '../screens/add_transaction_screen.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/account.dart';
import '../models/goal.dart';
import '../models/transaction.dart';
import '../services/goal_service.dart';
import '../theme/app_theme.dart';
import '../utils/balance_visibility.dart';
import '../utils/category_colors.dart';
import '../utils/category_icons.dart';
import '../utils/currency_formatter.dart';
import '../utils/modal_motion.dart';
import '../utils/money.dart';
import 'goal_operation.dart';
import 'masked_balance.dart';

Future<void> showTransactionDetail(
  BuildContext context, {
  required TransactionModel transaction,
  required VoidCallback onEdit,
  required Future<bool> Function() onDelete,
  GoalService? service,
}) {
  final view = MovementReceipt(
      onCopy: transaction.template == null
          ? null
          : () => openAddTransaction(context, templateSource: transaction),
      transaction: transaction,
      onEdit: onEdit,
      onDelete: onDelete,
      service: service ?? GoalService());
  if (MediaQuery.sizeOf(context).width >= 900) {
    return showDialog<void>(
        context: context,
        animationStyle: modalMotion(context),
        builder: (_) => Dialog(
            clipBehavior: Clip.antiAlias,
            child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: view)));
  }
  return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      sheetAnimationStyle: modalMotion(context, sheet: true),
      builder: (_) => view);
}

class MovementReceipt extends StatefulWidget {
  final TransactionModel transaction;
  final VoidCallback onEdit;
  final VoidCallback? onCopy;
  final Future<bool> Function() onDelete;
  final GoalService service;
  const MovementReceipt(
      {super.key,
      required this.transaction,
      required this.onEdit,
      this.onCopy,
      required this.onDelete,
      required this.service});
  @override
  State<MovementReceipt> createState() => _MovementReceiptState();
}

class _MovementReceiptState extends State<MovementReceipt> {
  TransactionModel get t => widget.transaction;
  late final accounts =
      widget.service.accounts.getAccounts(t.userId, includeArchived: true);
  late final goals = t.goalId == null
      ? null
      : widget.service.getGoals(t.userId, includeArchived: true);
  bool deleting = false;
  String? error;
  Future<void> remove() async {
    if (deleting) return;
    setState(() {
      deleting = true;
      error = null;
    });
    try {
      final done = await widget.onDelete();
      if (done && mounted && ModalRoute.of(context)?.isCurrent == true)
        Navigator.pop(context);
    } catch (e) {
      if (mounted)
        setState(() => error = e is LedgerError
            ? e.message
            : 'No se pudo deshacer el movimiento.');
    } finally {
      if (mounted) setState(() => deleting = false);
    }
  }

  Future<void> edit(GoalModel? goal) async {
    if (t.editable) {
      Navigator.pop(context);
      widget.onEdit();
      return;
    }
    if (goal == null || goal.archived) return;
    final editor = GoalOperation(
        goal: goal,
        service: widget.service,
        operation: t.operation ?? 'saving',
        before: t);
    final saved = MediaQuery.sizeOf(context).width >= 900
        ? await showDialog<bool>(
            context: context,
            barrierDismissible: false,
            animationStyle: modalMotion(context),
            builder: (_) => Dialog(
                child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 460),
                    child: editor)))
        : await showModalBottomSheet<bool>(
            context: context,
            enableDrag: false,
            isDismissible: false,
            useSafeArea: true,
            isScrollControlled: true,
            sheetAnimationStyle: modalMotion(context, sheet: true),
            builder: (_) => editor);
    if (saved == true && mounted) Navigator.pop(context);
  }

  Widget line(IconData icon, String label, String text) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, size: 18, color: AppTheme.onSurfaceVariant),
        const SizedBox(width: 9),
        Expanded(
            flex: 4,
            child: Text(label,
                style:
                    TextStyle(fontSize: 13, color: AppTheme.onSurfaceVariant))),
        const SizedBox(width: 8),
        Expanded(
            flex: 6,
            child: Text(text,
                textAlign: TextAlign.right,
                style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.primary)))
      ]));
  @override
  Widget build(BuildContext context) => StreamBuilder<List<GoalModel>>(
      stream: goals,
      builder: (context, snap) {
        final goal = snap.data?.where((g) => g.id == t.goalId).firstOrNull;
        final editable = t.editable ||
            (goal != null &&
                !goal.archived &&
                (t.kind == MovementKind.purchase || t.accountId != null));
        final color = CategoryColors.forCategory(t.category);
        final note = t.note?.trim() ?? '';
        final effect = switch (t.kind) {
          MovementKind.transfer =>
            'El dinero cambió de bolsillo. El saldo total se mantuvo.',
          MovementKind.saving =>
            'El dinero pasó a la meta. Este aporte no cuenta como gasto.',
          MovementKind.withdrawal =>
            'El dinero volvió a tu bolsillo. Este retiro no cuenta como ingreso.',
          MovementKind.purchase =>
            'La compra se descontó de la meta y cuenta como gasto.',
          MovementKind.adjustment =>
            'Este ajuste actualizó el saldo sin afectar tus ingresos ni gastos.',
          _ => null
        };
        final date = t.date;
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
        return PopScope(
            canPop: !deleting,
            child: SafeArea(
                top: false,
                child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
                    child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(children: [
                            Expanded(
                                child: Text('Detalle del movimiento',
                                    style: GoogleFonts.plusJakartaSans(
                                        fontWeight: FontWeight.w700,
                                        color: AppTheme.primary,
                                        fontSize: 17))),
                            IconButton(
                                tooltip: 'Cerrar',
                                onPressed: deleting
                                    ? null
                                    : () => Navigator.pop(context),
                                icon: const Icon(Icons.close_rounded))
                          ]),
                          const SizedBox(height: 8),
                          Container(
                              padding: const EdgeInsets.all(18),
                              decoration: BoxDecoration(
                                  color: AppTheme.surfaceContainerLow,
                                  borderRadius: BorderRadius.circular(18)),
                              child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(children: [
                                      CircleAvatar(
                                          backgroundColor:
                                              color.withValues(alpha: .14),
                                          foregroundColor: color,
                                          child: Icon(
                                              CategoryIconRegistry.iconFor(
                                                  t.category),
                                              size: 20)),
                                      const SizedBox(width: 12),
                                      Expanded(
                                          child: Text(t.kindLabel,
                                              style: TextStyle(
                                                  fontWeight: FontWeight.w600,
                                                  color: AppTheme.primary))),
                                      BalanceVisibilityToggle(
                                          color: AppTheme.secondary)
                                    ]),
                                    const SizedBox(height: 14),
                                    FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: ValueListenableBuilder<bool>(
                                            valueListenable: BalanceVisibility
                                                .hiddenNotifier,
                                            builder: (context, hidden, _) =>
                                                Text(
                                                    hidden
                                                        ? BalanceVisibility.mask
                                                        : t.isTransfer ||
                                                                t.kind ==
                                                                    MovementKind
                                                                        .saving ||
                                                                t.kind ==
                                                                    MovementKind
                                                                        .withdrawal
                                                            ? CurrencyFormatter
                                                                .format(
                                                                    t.amount)
                                                            : CurrencyFormatter
                                                                .formatWithSign(
                                                                    t.amount,
                                                                    t.isIncome),
                                                    style: GoogleFonts
                                                        .plusJakartaSans(
                                                            fontSize: 32,
                                                            fontWeight:
                                                                FontWeight.w800,
                                                            color: t.countsAsIncome
                                                                ? AppTheme
                                                                    .secondary
                                                                : AppTheme
                                                                    .primary)))),
                                    const SizedBox(height: 6),
                                    Text(t.title,
                                        style: GoogleFonts.beVietnamPro(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w500,
                                            color: AppTheme.primary))
                                  ])),
                          const SizedBox(height: 12),
                          line(Icons.calendar_today_outlined, 'Fecha',
                              '${date.day} de ${months[date.month - 1]} de ${date.year}'),
                          if (!t.isTransfer)
                            line(Icons.category_outlined, 'Categoría',
                                t.category),
                          if (t.goalId != null)
                            line(
                                Icons.flag_outlined,
                                'Meta',
                                goal?.title ??
                                    (snap.hasData || snap.hasError
                                        ? 'No disponible'
                                        : 'Cargando…')),
                          if (t.accountId != null || t.isTransfer)
                            StreamBuilder<List<AccountModel>>(
                                stream: accounts,
                                builder: (context, bank) {
                                  String account(String? id) {
                                    final a = bank.data
                                        ?.where((a) => a.id == id)
                                        .firstOrNull;
                                    return a == null
                                        ? bank.hasData || bank.hasError
                                            ? 'No disponible'
                                            : 'Cargando…'
                                        : a.name +
                                            (a.archived ? ' (archivado)' : '');
                                  }

                                  return Column(children: [
                                    line(
                                        Icons.account_balance_wallet_outlined,
                                        t.isTransfer ||
                                                t.kind == MovementKind.saving
                                            ? 'Desde'
                                            : t.kind == MovementKind.withdrawal
                                                ? 'Hacia'
                                                : 'Bolsillo',
                                        account(t.accountId)),
                                    if (t.isTransfer)
                                      line(Icons.south_east_rounded, 'Hacia',
                                          account(t.transferAccountId))
                                  ]);
                                }),
                          if (note.isNotEmpty)
                            line(Icons.notes_rounded, 'Nota', note),
                          if (t.recurringId != null)
                            line(Icons.repeat_rounded, 'Frecuencia',
                                'Movimiento recurrente'),
                          if (effect != null || t.recurringId != null)
                            Padding(
                                padding: const EdgeInsets.only(top: 12),
                                child: Text(
                                    effect ??
                                        'Los cambios afectan solo a este movimiento. La regla seguirá activa si está programada.',
                                    style: TextStyle(
                                        color: AppTheme.onSurfaceVariant,
                                        fontSize: 13,
                                        height: 1.45))),
                          if (goal?.archived == true)
                            const Text(
                                'Restaura la meta antes de modificar su historial.'),
                          if (error != null)
                            Text(error!,
                                style: TextStyle(color: AppTheme.errorRed)),
                          if (widget.onCopy != null)
                            Padding(
                                padding: const EdgeInsets.only(top: 14),
                                child: OutlinedButton.icon(
                                    icon: const Icon(Icons.copy_all_rounded,
                                        size: 18),
                                    label: const Text('Usar como plantilla'),
                                    onPressed: deleting
                                        ? null
                                        : () {
                                            if (ModalRoute.of(context)
                                                    ?.isCurrent !=
                                                true) return;
                                            Navigator.pop(context);
                                            widget.onCopy!();
                                          })),
                          const SizedBox(height: 12),
                          if (goal?.archived != true)
                            Row(children: [
                              Expanded(
                                  child: TextButton.icon(
                                      style: TextButton.styleFrom(
                                          foregroundColor: AppTheme.errorRed,
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 5),
                                          minimumSize: const Size(0, 48)),
                                      onPressed: deleting ? null : remove,
                                      icon: Icon(
                                          t.editable
                                              ? Icons.delete_outline
                                              : Icons.undo_rounded,
                                          size: 18),
                                      label: Text(deleting
                                          ? 'Espera…'
                                          : t.editable
                                              ? 'Eliminar'
                                              : 'Deshacer'))),
                              if (editable) ...[
                                const SizedBox(width: 8),
                                Expanded(
                                    child: FilledButton.icon(
                                        style: FilledButton.styleFrom(
                                            minimumSize: const Size(0, 48),
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 6)),
                                        onPressed:
                                            deleting ? null : () => edit(goal),
                                        icon: const Icon(Icons.edit_outlined,
                                            size: 17),
                                        label: const Text('Editar')))
                              ]
                            ])
                        ]))));
      });
}

Future<bool?> confirmMovementRemoval(BuildContext context, TransactionModel t) {
  final action = t.editable ? 'Eliminar' : 'Deshacer';
  final effect = switch (t.kind) {
    MovementKind.saving =>
      'El aporte saldrá de la meta y volverá al bolsillo de origen.',
    MovementKind.withdrawal =>
      'El dinero saldrá del bolsillo y volverá a la meta.',
    MovementKind.purchase =>
      'El importe volverá a la meta y la compra dejará de contar como gasto.',
    MovementKind.transfer =>
      'El dinero volverá del bolsillo de destino al de origen.',
    MovementKind.adjustment => 'Se revertirá el ajuste de saldo del bolsillo.',
    MovementKind.income => 'Se descontará el ingreso del saldo del bolsillo.',
    MovementKind.expense => 'El importe del gasto volverá al bolsillo.'
  };
  return showDialog<bool>(
      context: context,
      animationStyle: modalMotion(context),
      builder: (ctx) => AlertDialog(
              scrollable: true,
              title: Text('¿' + action + ' este movimiento?'),
              content: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(t.title,
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                    MaskedAmount(t.amount),
                    const SizedBox(height: 12),
                    Text(t.accountId == null && t.kind != MovementKind.purchase
                        ? 'Este registro no tiene bolsillo asociado. Se quitará del historial.'
                        : effect),
                    if (t.recurringId != null)
                      const Text('La regla recurrente no se modificará.')
                  ]),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(ctx, false),
                    child: const Text('Cancelar')),
                FilledButton(
                    style: FilledButton.styleFrom(
                        backgroundColor: AppTheme.errorRed,
                        foregroundColor: Theme.of(context).colorScheme.onError),
                    onPressed: () => Navigator.pop(ctx, true),
                    child: Text(action))
              ]));
}
