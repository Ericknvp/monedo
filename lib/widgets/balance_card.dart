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
    AppTheme.watch(context);
    final net = income == null || expenses == null ? null : income! - expenses!;
    return LayoutBuilder(builder: (context, box) {
      final wide = box.maxWidth >= 690 &&
          MediaQuery.textScalerOf(context).scale(14) < 19;
      final summary =
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
              child: Text('Disponible · ${CurrencyFormatter.current.code}',
                  style: GoogleFonts.beVietnamPro(
                      color: AppTheme.onSurfaceVariant,
                      fontSize: 14,
                      fontWeight: FontWeight.w500))),
          BalanceVisibilityToggle(
              key: privacyToggleKey, color: AppTheme.onSurfaceVariant)
        ]),
        _money(balance, wide ? 48 : 38,
            animate: !MediaQuery.disableAnimationsOf(context)),
        const SizedBox(height: 10),
        Row(children: [
          Flexible(
              child: Text('Resultado del mes',
                  style: GoogleFonts.beVietnamPro(
                      fontSize: 13, color: AppTheme.onSurfaceVariant))),
          const SizedBox(width: 10),
          Flexible(child: _money(net, 15))
        ]),
      ]);
      final flows = Row(children: [
        Expanded(child: _flow(true, income, wide)),
        Container(
            width: 1,
            height: 52,
            margin: EdgeInsets.symmetric(horizontal: wide ? 22 : 14),
            color: AppTheme.surfaceVariant),
        Expanded(child: _flow(false, expenses, wide))
      ]);
      return Container(
          decoration: AppTheme.summarySurface,
          padding: EdgeInsets.fromLTRB(wide ? 28 : 18, wide ? 16 : 8,
              wide ? 28 : 18, breakdown == null ? 22 : 6),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (wide)
              Row(children: [
                Expanded(flex: 5, child: summary),
                Container(
                    width: 1,
                    height: 84,
                    margin: const EdgeInsets.symmetric(horizontal: 28),
                    color: AppTheme.surfaceVariant),
                Expanded(flex: 6, child: flows)
              ])
            else ...[
              summary,
              Divider(height: 36, color: AppTheme.surfaceVariant),
              flows
            ],
            if (breakdown != null) ...[
              const SizedBox(height: 18),
              Divider(height: 1, color: AppTheme.surfaceVariant),
              ExpansionTile(
                  expansionAnimationStyle:
                      MediaQuery.disableAnimationsOf(context)
                          ? AnimationStyle.noAnimation
                          : const AnimationStyle(
                              curve: Curves.easeOutCubic,
                              reverseCurve: Curves.easeInCubic,
                              duration: Duration(milliseconds: 220),
                              reverseDuration: Duration(milliseconds: 160)),
                  tilePadding: EdgeInsets.zero,
                  dense: true,
                  shape: const Border(),
                  collapsedShape: const Border(),
                  iconColor: AppTheme.primary,
                  collapsedIconColor: AppTheme.onSurfaceVariant,
                  title: Text('Ver patrimonio y ahorro',
                      style: GoogleFonts.beVietnamPro(
                          color: AppTheme.primary,
                          fontSize: 13,
                          fontWeight: FontWeight.w600)),
                  children: [breakdown!])
            ]
          ]));
    });
  }

  Widget _money(double? amount, double size, {bool animate = false}) =>
      FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: amount == null
              ? Text('—',
                  style: TextStyle(color: AppTheme.primary, fontSize: size))
              : MaskedAmount(amount,
                  animate: animate,
                  style: GoogleFonts.plusJakartaSans(
                      fontWeight: size > 30 ? FontWeight.w800 : FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      fontSize: size,
                      letterSpacing: -size * .035,
                      color: AppTheme.primary)));

  Widget _flow(bool incoming, double? amount, bool wide) {
    final accent = incoming ? AppTheme.incomeInk : AppTheme.expenseInk;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Container(
            padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(
                color: accent.withValues(alpha: .10),
                borderRadius: BorderRadius.circular(8)),
            child: Icon(
                incoming ? Icons.south_west_rounded : Icons.north_east_rounded,
                size: 15,
                color: accent)),
        const SizedBox(width: 7),
        Flexible(
            child: Text(incoming ? 'Ingresos' : 'Gastos',
                style: GoogleFonts.beVietnamPro(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: AppTheme.onSurfaceVariant)))
      ]),
      const SizedBox(height: 9),
      _money(amount, wide ? 24 : 20)
    ]);
  }
}
