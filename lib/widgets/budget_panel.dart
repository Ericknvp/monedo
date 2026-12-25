import '../widgets/interactive_surface.dart';
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../models/budget.dart';
import '../utils/category_colors.dart';
import '../utils/category_icons.dart';
import '../utils/money.dart';
import '../utils/balance_visibility.dart';
import 'masked_balance.dart';
import 'organizer_filters.dart';

class BudgetPanel extends StatelessWidget {
  final Map<String, BudgetModel> budgets;
  final Map<String, double> spent;
  final List<String> categories;
  final ValueChanged<String> edit;
  const BudgetPanel(
      {super.key,
      required this.budgets,
      required this.spent,
      required this.categories,
      required this.edit});
  @override
  Widget build(BuildContext context) {
    final names = {...categories, ...budgets.keys}.toList();
    double ratio(String n) {
      final limit = budgets[n]?.monthlyLimit ?? 0;
      return limit > 0 ? (spent[n] ?? 0) / limit : 0;
    }

    names.sort((a, b) {
      if (budgets.containsKey(a) != budgets.containsKey(b))
        return budgets.containsKey(a) ? -1 : 1;
      final order = ratio(b).compareTo(ratio(a));
      return order != 0 ? order : a.compareTo(b);
    });
    return ValueListenableBuilder<bool>(
        valueListenable: BalanceVisibility.hiddenNotifier,
        builder: (context, hidden, _) =>
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                      gradient: AppTheme.heroGradient,
                      borderRadius: BorderRadius.circular(20)),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          const Expanded(
                              child: Text('Límites mensuales',
                                  style: TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w600))),
                          const BalanceVisibilityToggle(color: Colors.white)
                        ]),
                        if (budgets.isEmpty)
                          const Text(
                              'Elige una categoría para fijar tu primer límite.',
                              style: TextStyle(color: Colors.white))
                        else ...[
                          FittedBox(
                              fit: BoxFit.scaleDown,
                              child: MaskedAmount(
                                  moneyTotal(budgets.values
                                      .map((e) => e.monthlyLimit)),
                                  style: const TextStyle(
                                      fontSize: 28,
                                      color: Colors.white,
                                      fontWeight: FontWeight.w700))),
                          const SizedBox(height: 8),
                          Wrap(children: [
                            const Text('Gastado este mes con límite  ',
                                style: TextStyle(color: Colors.white)),
                            MaskedAmount(
                                moneyTotal(
                                    budgets.keys.map((n) => spent[n] ?? 0)),
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold))
                          ])
                        ]
                      ])),
              const SizedBox(height: 18),
              OrganizerFilters(
                  hint: 'Buscar categoría',
                  options: const ['Todos', 'Con límite', 'Sin límite'],
                  results: (i, q) {
                    final rows = names.where((n) =>
                        searchKey(n).contains(q) &&
                        (i == 0 || budgets.containsKey(n) == (i == 1)));
                    if (rows.isEmpty)
                      return NoMatches(q.isNotEmpty
                          ? 'No hay coincidencias.'
                          : i == 1
                              ? 'Elige una categoría en «Sin límite» para empezar.'
                              : 'Todas las categorías tienen límite.');
                    return Column(children: [
                      for (final n in rows) _row(context, n, ratio(n), hidden)
                    ]);
                  })
            ]));
  }

  Widget _row(BuildContext context, String n, double ratio, bool hidden) {
    final color = CategoryColors.forCategory(n);
    final limit = budgets[n]?.monthlyLimit;
    final used = spent[n] ?? 0;
    final tint = ratio >= 1
        ? AppTheme.errorRed
        : ratio >= .8
            ? AppTheme.warningAmberText
            : AppTheme.secondary;
    return Padding(
        key: ValueKey(n),
        padding: const EdgeInsets.only(bottom: 10),
        child: Material(
            color: AppTheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(16),
            child: InteractiveSurface(
                borderRadius: BorderRadius.circular(16),
                onTap: () => edit(n),
                child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(children: [
                            Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                    color: color.withValues(alpha: .13),
                                    borderRadius: BorderRadius.circular(12)),
                                child: Icon(CategoryIconRegistry.iconFor(n),
                                    color: color, size: 20)),
                            const SizedBox(width: 12),
                            Expanded(
                                child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                  Text(n,
                                      style: TextStyle(
                                          color: AppTheme.primary,
                                          fontWeight: FontWeight.w700)),
                                  if (!categories.contains(n))
                                    const Text('Categoría no visible'),
                                  if (limit == null)
                                    Text('Fijar límite',
                                        style: TextStyle(
                                            color: AppTheme.secondary))
                                  else
                                    MaskedAmount(limit,
                                        style: TextStyle(
                                            color: AppTheme.onSurfaceVariant))
                                ])),
                            Icon(
                                limit == null
                                    ? Icons.add_circle_outline
                                    : Icons.edit_outlined,
                                size: 21,
                                color: AppTheme.onSurfaceVariant)
                          ]),
                          if (!hidden && limit != null) ...[
                            const SizedBox(height: 14),
                            TweenAnimationBuilder<double>(
                                duration:
                                    MediaQuery.disableAnimationsOf(context)
                                        ? Duration.zero
                                        : const Duration(milliseconds: 340),
                                curve: Curves.easeOutCubic,
                                tween:
                                    Tween(begin: 0, end: ratio.clamp(0.0, 1.0)),
                                builder: (_, v, __) => LinearProgressIndicator(
                                    value: v,
                                    color: tint,
                                    minHeight: 6,
                                    backgroundColor: AppTheme.surfaceVariant,
                                    borderRadius: BorderRadius.circular(6))),
                            const SizedBox(height: 9),
                            Wrap(
                                alignment: WrapAlignment.spaceBetween,
                                spacing: 10,
                                runSpacing: 4,
                                children: [
                                  Text(
                                      'Gastado ${limit > 0 ? cents(used) * 100 ~/ cents(limit) : 0} %',
                                      style: TextStyle(
                                          color: AppTheme.onSurfaceVariant)),
                                  if (used == limit)
                                    Text('Límite alcanzado',
                                        style: TextStyle(color: tint))
                                  else
                                    Wrap(children: [
                                      Text(
                                          used > limit
                                              ? 'Exceso  '
                                              : 'Disponible  ',
                                          style: TextStyle(color: tint)),
                                      MaskedAmount(
                                          units((cents(limit) - cents(used))
                                              .abs()),
                                          style: TextStyle(
                                              color: tint,
                                              fontWeight: FontWeight.w700))
                                    ])
                                ])
                          ],
                        ])))));
  }
}
