import '../utils/balance_visibility.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/transaction.dart';
import '../theme/app_theme.dart';
import '../utils/currency_formatter.dart';
import '../utils/category_icons.dart';
import '../utils/category_colors.dart';
import 'transaction_detail_sheet.dart';

class TransactionTile extends StatefulWidget {
  final TransactionModel transaction;
  final VoidCallback onEdit;
  // Devuelve si realmente se eliminó (false si se canceló la confirmación),
  // para que la vista de detalle sepa si debe cerrarse o quedarse abierta.
  final Future<bool> Function() onDelete;

  const TransactionTile({
    super.key,
    required this.transaction,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  State<TransactionTile> createState() => _TransactionTileState();
}

class _TransactionTileState extends State<TransactionTile> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final t = widget.transaction;
    final isIncome = t.isIncome;
    final amountColor = !t.countsAsIncome && !t.countsAsExpense
        ? AppTheme.onSurfaceVariant
        : (isIncome ? AppTheme.secondary : AppTheme.primary);
    // El ícono se colorea por categoría (para distinguirlas de un vistazo);
    // "Transferencia" ya cae en el tono neutro de CategoryColors.
    final categoryColor = CategoryColors.forCategory(t.category);
    final iconBg = categoryColor.withValues(alpha: 0.14);
    final iconColor = categoryColor;

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: Duration(
            milliseconds: MediaQuery.disableAnimationsOf(context) ? 0 : 200),
        margin: const EdgeInsets.only(bottom: 8),
        decoration: BoxDecoration(
          color: _hovered
              ? AppTheme.surfaceContainerLowest
              : AppTheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: _hovered ? AppTheme.outlineVariant : Colors.transparent,
          ),
          boxShadow: _hovered
              ? [
                  BoxShadow(
                    color: AppTheme.primary.withValues(alpha: 0.08),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  )
                ]
              : [],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            // Tocar el movimiento completo abre el detalle; "Editar"/"Eliminar"
            // viven dentro de esa hoja, no en la fila.
            onTap: () => showTransactionDetail(
              context,
              transaction: t,
              onEdit: widget.onEdit,
              onDelete: widget.onDelete,
            ),
            borderRadius: BorderRadius.circular(16),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
              child: Row(
                children: [
                  // Icon
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: iconBg,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: ValueListenableBuilder<Map<String, IconData>>(
                      valueListenable: CategoryIconRegistry.customIcons,
                      builder: (context, _, __) => Icon(
                        CategoryIconRegistry.iconFor(t.category),
                        color: iconColor,
                        size: 20,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),

                  // Title + note
                  Expanded(
                      flex: 2,
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (t.recurringId != null) ...[
                                  Icon(Icons.repeat_rounded,
                                      size: 12,
                                      color: AppTheme.onSurfaceVariant),
                                  const SizedBox(width: 4),
                                ],
                                Flexible(
                                  child: Text(
                                    t.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.plusJakartaSans(
                                      color: AppTheme.primary,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                                t.kindLabel == t.category
                                    ? t.category
                                    : t.kindLabel + ' · ' + t.category,
                                style: GoogleFonts.beVietnamPro(
                                    color: AppTheme.onSurfaceVariant,
                                    fontSize: 12),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis),
                            if (t.note?.trim().isNotEmpty == true &&
                                MediaQuery.sizeOf(context).width >= 900)
                              Text(t.note!,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                      fontSize: 12,
                                      color: AppTheme.onSurfaceVariant))
                          ])),
                  const SizedBox(width: 6),
                  Flexible(
                      fit: FlexFit.tight,
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            FittedBox(
                                fit: BoxFit.scaleDown,
                                child: ValueListenableBuilder<bool>(
                                    valueListenable:
                                        BalanceVisibility.hiddenNotifier,
                                    builder: (_, hidden, child) => Text(
                                        hidden
                                            ? BalanceVisibility.mask
                                            : t.isTransfer
                                                ? CurrencyFormatter.format(
                                                    t.amount)
                                                : CurrencyFormatter
                                                    .formatWithSign(
                                                        t.amount, t.isIncome),
                                        style: GoogleFonts.plusJakartaSans(
                                            color: amountColor,
                                            fontSize: 15,
                                            fontWeight: FontWeight.w700)))),
                            const SizedBox(height: 4),
                            Text(
                                MaterialLocalizations.of(context)
                                    .formatShortDate(t.date),
                                style: TextStyle(
                                    color: AppTheme.onSurfaceVariant,
                                    fontSize: 11),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis)
                          ])),
                  AnimatedSlide(
                      offset: Offset(
                          _hovered && !MediaQuery.disableAnimationsOf(context)
                              ? 0.15
                              : 0,
                          0),
                      duration: Duration(
                          milliseconds: MediaQuery.disableAnimationsOf(context)
                              ? 0
                              : 150),
                      child: Icon(Icons.chevron_right_rounded,
                          size: 17, color: AppTheme.outline))
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
