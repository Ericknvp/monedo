import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../theme/app_theme.dart';
import '../utils/currency_formatter.dart';
import 'masked_balance.dart';

class BalanceCard extends StatelessWidget {
  /// `null` mientras el saldo real todavía no llegó del stream (ver doc de
  /// [MaskedAmount]).
  final Widget? breakdown;
  final double? balance;
  final double? income;
  final double? expenses;

  /// Llave opcional para señalar el toggle de modo privado desde afuera
  /// (recorrido guiado de bienvenida, ver [OnboardingTour]).
  final GlobalKey? privacyToggleKey;

  const BalanceCard({
    super.key,
    required this.balance,
    required this.income,
    required this.expenses,
    this.privacyToggleKey,
    this.breakdown,
  });

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return LayoutBuilder(builder: (context, box) {
      final wide = box.maxWidth >= 690;
      final net =
          income == null || expenses == null ? null : income! - expenses!;
      final summary =
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
              child: Text('Disponible · ${CurrencyFormatter.current.code}',
                  style: GoogleFonts.beVietnamPro(
                      color: AppTheme.secondaryFixed,
                      fontSize: 14,
                      fontWeight: FontWeight.w500))),
          BalanceVisibilityToggle(
              key: privacyToggleKey, color: AppTheme.secondaryFixed)
        ]),
        _money(balance, wide ? 42 : 34, animate: !still),
        SizedBox(height: wide ? 20 : 12),
        Row(children: [
          Flexible(
              child: Text('Resultado del mes',
                  style: GoogleFonts.beVietnamPro(
                      fontSize: 13, color: const Color(0xffc1d4db)))),
          const SizedBox(width: 10),
          Flexible(child: _money(net, 15, color: AppTheme.secondaryFixed))
        ]),
        if (breakdown != null)
          Theme(
              data:
                  Theme.of(context).copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  dense: true,
                  iconColor: Colors.white,
                  collapsedIconColor: Colors.white,
                  title: const Text('Ver patrimonio y ahorro',
                      style: TextStyle(color: Colors.white, fontSize: 14)),
                  children: [breakdown!]))
      ]);
      final flows = Row(children: [
        Expanded(child: _flow(true, income)),
        const SizedBox(width: 12),
        Expanded(child: _flow(false, expenses))
      ]);
      return Container(
          padding: EdgeInsets.fromLTRB(
              wide ? 30 : 20, wide ? 18 : 10, wide ? 30 : 20, wide ? 26 : 18),
          decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [AppTheme.navyFixed, Color(0xff104654)])),
          child: wide
              ? Row(children: [
                  Expanded(child: summary),
                  const SizedBox(width: 36),
                  Expanded(child: flows)
                ])
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [summary, const SizedBox(height: 18), flows]));
    });
  }

  Widget _money(double? amount, double size,
          {Color color = Colors.white, bool animate = false}) =>
      FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: amount == null
              ? Text('—', style: TextStyle(color: color, fontSize: size))
              : MaskedAmount(amount,
                  animate: animate,
                  style: GoogleFonts.plusJakartaSans(
                      fontWeight: FontWeight.w700,
                      fontSize: size,
                      letterSpacing: -size * .025,
                      color: color)));

  Widget _flow(bool incoming, double? amount) {
    final accent = incoming ? AppTheme.secondaryFixed : const Color(0xffffb9a6);
    return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        decoration: BoxDecoration(
            color: const Color(0x13ffffff),
            borderRadius: BorderRadius.circular(14)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(incoming ? Icons.south_west_rounded : Icons.north_east_rounded,
                size: 16, color: accent),
            const SizedBox(width: 6),
            Flexible(
                child: Text(incoming ? 'Ingresos' : 'Gastos',
                    style: GoogleFonts.beVietnamPro(
                        color: Colors.white, fontSize: 13)))
          ]),
          const SizedBox(height: 8),
          _money(amount, 18)
        ]));
  }
}
