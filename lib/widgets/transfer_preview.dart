import '../utils/money.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/account.dart';
import '../theme/app_theme.dart';
import 'masked_balance.dart';

class TransferPreview extends StatelessWidget {
  const TransferPreview(
      {super.key, required this.from, required this.to, required this.amount});
  final AccountModel from;
  final AccountModel to;
  final double? amount;
  @override
  Widget build(BuildContext context) {
    final value = amount;
    if (from.id == to.id || value == null || !value.isFinite || value <= 0) {
      return const SizedBox.shrink();
    }
    if (cents(value) > cents(from.balance)) {
      return Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Text('Saldo insuficiente en ${from.name}',
              style: GoogleFonts.beVietnamPro(
                  color: AppTheme.errorRed, fontSize: 13)));
    }
    Widget row(String name, double balance) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Row(children: [
          Expanded(
              child: Text(name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.beVietnamPro(
                      fontSize: 13, color: AppTheme.onSurfaceVariant))),
          const SizedBox(width: 12),
          Flexible(
              child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: MaskedAmount(balance,
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.primary)))),
        ]));
    return Container(
        margin: const EdgeInsets.only(top: 14),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            color: AppTheme.surfaceContainerLow),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Saldos estimados después de transferir',
              style: GoogleFonts.beVietnamPro(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.primary)),
          row(from.name, units(cents(from.balance) - cents(value))),
          row(to.name, units(cents(to.balance) + cents(value))),
        ]));
  }
}
