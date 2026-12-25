import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../utils/currency_formatter.dart';

typedef ReportPoint = ({
  String label,
  String detail,
  double income,
  double expenses
});

class ReportChart extends StatefulWidget {
  const ReportChart(
      {super.key,
      required this.points,
      required this.onOpen,
      required this.action});
  final List<ReportPoint> points;
  final ValueChanged<int> onOpen;
  final String action;
  @override
  State<ReportChart> createState() => _ReportChartState();
}

class _ReportChartState extends State<ReportChart> {
  int? selected;
  @override
  Widget build(BuildContext context) {
    final points = widget.points;
    final maxValue = points.fold<double>(
        0, (v, p) => math.max(v, math.max(p.income, p.expenses)));
    if (maxValue == 0)
      return const Padding(
          padding: EdgeInsets.symmetric(vertical: 22),
          child: Text('Sin ingresos ni gastos registrados.'));
    final i =
        (selected ?? points.lastIndexWhere((p) => p.income + p.expenses > 0))
            .clamp(0, points.length - 1);
    final p = points[i];
    final green = AppTheme.secondary;
    final coral = AppTheme.isDarkNotifier.value
        ? const Color(0xffffac93)
        : const Color(0xffcc5439);
    final still = MediaQuery.disableAnimationsOf(context);
    final speed = Duration(milliseconds: still ? 0 : 200);
    String money(double value) => CurrencyFormatter.format(value);
    Widget mark(String name, Color color) =>
        Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.circle, color: color, size: 9),
          const SizedBox(width: 5),
          Flexible(
              child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(name,
                      style: TextStyle(
                          fontSize: 12, color: AppTheme.onSurfaceVariant))))
        ]);
    Widget bar(double n, Color color) => Expanded(
        child: Align(
            alignment: Alignment.bottomCenter,
            child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: n / maxValue),
                duration: speed,
                curve: Curves.easeOutCubic,
                builder: (_, v, child) => Container(
                    height: v == 0 ? 0 : math.max(2.0, 144 * v),
                    decoration: BoxDecoration(
                        color: color,
                        borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(5)))))));
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const SizedBox(height: 14),
      Wrap(
          spacing: 18,
          runSpacing: 4,
          children: [mark('Ingresos', green), mark('Gastos', coral)]),
      const SizedBox(height: 8),
      Text('Máximo · ' + money(maxValue),
          style: TextStyle(color: AppTheme.onSurfaceVariant, fontSize: 12)),
      const SizedBox(height: 16),
      SizedBox(
          height: 178,
          child: LayoutBuilder(builder: (context, box) {
            final dense = points.length > 10;
            final width = box.maxWidth / points.length;
            void pick(double x) {
              final next = (x / width).floor().clamp(0, points.length - 1);
              if (next != selected) setState(() => selected = next);
            }

            return GestureDetector(
                onHorizontalDragUpdate: (d) => pick(d.localPosition.dx),
                child: Stack(children: [
                  for (int j = 0; j < 4; j++)
                    Positioned(
                        top: 6.0 + j * 48,
                        left: 0,
                        right: 0,
                        child:
                            Divider(height: 1, color: AppTheme.surfaceVariant)),
                  Row(children: [
                    for (final e in points.asMap().entries)
                      Expanded(
                          child: Semantics(
                              selected: e.key == i,
                              label:
                                  '${e.value.detail}, ingresos ${money(e.value.income)}, gastos ${money(e.value.expenses)}',
                              child: InkWell(
                                  onTap: () => pick((e.key + .5) * width),
                                  borderRadius: BorderRadius.circular(8),
                                  child: AnimatedContainer(
                                      duration: speed,
                                      decoration: BoxDecoration(
                                          color: e.key == i
                                              ? green.withValues(alpha: .09)
                                              : Colors.transparent,
                                          borderRadius:
                                              BorderRadius.circular(8)),
                                      child: Column(children: [
                                        SizedBox(
                                            height: 150,
                                            child: Center(
                                                child: ConstrainedBox(
                                                    constraints: BoxConstraints(
                                                        maxWidth: math.min(
                                                            38, width * .78)),
                                                    child: Padding(
                                                        padding:
                                                            const EdgeInsets
                                                                .only(top: 6),
                                                        child: Row(children: [
                                                          bar(e.value.income,
                                                              green),
                                                          SizedBox(
                                                              width: dense
                                                                  ? 1
                                                                  : 3),
                                                          bar(e.value.expenses,
                                                              coral)
                                                        ]))))),
                                        if (!dense || e.key % 5 == 0)
                                          Expanded(
                                              child: OverflowBox(
                                                  maxWidth: dense ? 26 : width,
                                                  child: FittedBox(
                                                      fit: BoxFit.scaleDown,
                                                      child: Text(e.value.label,
                                                          style: TextStyle(
                                                              color: AppTheme
                                                                  .onSurfaceVariant,
                                                              fontSize: 11,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w600)))))
                                      ])))))
                  ])
                ]));
          })),
      const SizedBox(height: 10),
      if (points.length > 10)
        Row(children: [
          IconButton(
              tooltip: 'Día anterior',
              onPressed: i > 0 ? () => setState(() => selected = i - 1) : null,
              icon: const Icon(Icons.chevron_left_rounded)),
          Expanded(
              child: Center(
                  child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(p.detail,
                          style: TextStyle(
                              color: AppTheme.primary,
                              fontWeight: FontWeight.w600))))),
          IconButton(
              tooltip: 'Día siguiente',
              onPressed: i < points.length - 1
                  ? () => setState(() => selected = i + 1)
                  : null,
              icon: const Icon(Icons.chevron_right_rounded))
        ]),
      Material(
          color: AppTheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => widget.onOpen(i),
              child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(children: [
                    Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                          Text(points.length > 10 ? widget.action : p.detail,
                              style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.primary)),
                          const SizedBox(height: 5),
                          Wrap(spacing: 12, runSpacing: 4, children: [
                            mark(money(p.income), green),
                            mark(money(p.expenses), coral)
                          ])
                        ])),
                    Tooltip(
                        message: widget.action,
                        child: const Icon(Icons.chevron_right_rounded))
                  ]))))
    ]);
  }
}
