import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class SectionBar extends StatelessWidget {
  const SectionBar({super.key, required this.index, required this.select});
  final int index;
  final ValueChanged<int> select;
  static const items = [
    (Icons.home_outlined, Icons.home_rounded, 'Inicio', 'Inicio'),
    (
      Icons.receipt_long_outlined,
      Icons.receipt_long_rounded,
      'Historial',
      'Movimientos'
    ),
    (
      Icons.analytics_outlined,
      Icons.analytics_rounded,
      'Análisis',
      'Estadísticas'
    ),
    (Icons.savings_outlined, Icons.savings_rounded, 'Metas', 'Metas'),
    (Icons.settings_outlined, Icons.settings_rounded, 'Ajustes', 'Ajustes')
  ];
  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return Material(
        color: AppTheme.surfaceContainerLowest,
        child: SafeArea(
            top: false,
            child: DecoratedBox(
                decoration: BoxDecoration(
                    border: Border(
                        top: BorderSide(color: AppTheme.outlineVariant))),
                child: Stack(children: [
                  Positioned.fill(
                      child: AnimatedAlign(
                          duration: Duration(milliseconds: still ? 0 : 230),
                          curve: Curves.easeOutCubic,
                          alignment: Alignment(index / 2 - 1, 0),
                          child: FractionallySizedBox(
                              widthFactor: .2,
                              child: Align(
                                  alignment: const Alignment(0, -.62),
                                  child: Container(
                                      width: 52,
                                      height: 32,
                                      decoration: BoxDecoration(
                                          color: AppTheme.secondaryContainer,
                                          borderRadius:
                                              BorderRadius.circular(18))))))),
                  Row(children: [
                    for (var i = 0; i < items.length; i++)
                      Expanded(
                          child: Semantics(
                              selected: i == index,
                              button: true,
                              child: Tooltip(
                                  message: items[i].$4,
                                  child: InkWell(
                                      onTap: () => select(i),
                                      borderRadius: BorderRadius.circular(14),
                                      child: SizedBox(
                                          height: 70,
                                          child: Column(
                                              mainAxisAlignment:
                                                  MainAxisAlignment.center,
                                              children: [
                                                AnimatedScale(
                                                    scale: still || index != i
                                                        ? 1
                                                        : 1.09,
                                                    duration: Duration(
                                                        milliseconds:
                                                            still ? 0 : 170),
                                                    curve: Curves.easeOutCubic,
                                                    child: Icon(
                                                        index == i
                                                            ? items[i].$2
                                                            : items[i].$1,
                                                        size: 22,
                                                        color: index == i
                                                            ? AppTheme
                                                                .onSecondaryContainer
                                                            : AppTheme
                                                                .onSurfaceVariant)),
                                                const SizedBox(height: 8),
                                                Padding(
                                                    padding:
                                                        const EdgeInsets.symmetric(
                                                            horizontal: 3),
                                                    child: FittedBox(
                                                        fit: BoxFit.scaleDown,
                                                        child: AnimatedDefaultTextStyle(
                                                            duration: Duration(
                                                                milliseconds:
                                                                    still
                                                                        ? 0
                                                                        : 160),
                                                            child: Text(
                                                                items[i].$3),
                                                            style: TextStyle(
                                                                fontSize: 12,
                                                                fontWeight: index ==
                                                                        i
                                                                    ? FontWeight
                                                                        .w700
                                                                    : FontWeight
                                                                        .w500,
                                                                color: index ==
                                                                        i
                                                                    ? AppTheme
                                                                        .secondary
                                                                    : AppTheme
                                                                        .onSurfaceVariant))))
                                              ]))))))
                  ])
                ]))));
  }
}
