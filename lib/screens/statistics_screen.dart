import '../widgets/expense_donut.dart';
import '../utils/money.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/budget.dart';
import '../models/report.dart';
import '../models/transaction.dart';
import '../services/budget_service.dart';
import '../services/transaction_service.dart';
import '../theme/app_theme.dart';
import '../utils/balance_visibility.dart';
import '../utils/category_colors.dart';
import '../utils/category_icons.dart';
import '../utils/currency_formatter.dart';
import '../utils/onboarding_tour.dart';
import '../utils/report_periods.dart';
import '../widgets/app_date_picker.dart';
import '../widgets/budget_editor.dart';
import '../widgets/masked_balance.dart';
import '../widgets/report_chart.dart';
import 'budgets_screen.dart';
import 'transactions_detail_screen.dart';

class StatisticsScreen extends StatefulWidget {
  const StatisticsScreen(
      {super.key, this.transactions, this.budgets, this.today});
  final Stream<List<TransactionModel>>? transactions;
  final Stream<List<BudgetModel>>? budgets;
  final DateTime? today;
  @override
  State<StatisticsScreen> createState() => _StatisticsScreenState();
}

class _StatisticsScreenState extends State<StatisticsScreen> {
  static const months = [
    'Enero',
    'Febrero',
    'Marzo',
    'Abril',
    'Mayo',
    'Junio',
    'Julio',
    'Agosto',
    'Septiembre',
    'Octubre',
    'Noviembre',
    'Diciembre'
  ];
  static const days = [
    'lunes',
    'martes',
    'miércoles',
    'jueves',
    'viernes',
    'sábado',
    'domingo'
  ];
  DateTime get today => DateUtils.dateOnly(widget.today ?? DateTime.now());
  late final uid = FirebaseAuth.instance.currentUser!.uid;
  late Stream<List<TransactionModel>> movements =
      widget.transactions ?? TransactionService().getTransactions(uid);
  late Stream<List<BudgetModel>> limits =
      widget.budgets ?? BudgetService().getBudgets(uid);
  ReportRange range = ReportRange.month;
  DateTime? anchor;
  bool expanded = false;
  bool cumulative = false;
  bool hidden = false;
  String money(double amount) =>
      hidden ? BalanceVisibility.mask : CurrencyFormatter.format(amount);
  String short(DateTime d) =>
      '${d.day} ${months[d.month - 1].substring(0, 3).toLowerCase()}';
  String month(DateTime d) => '${months[d.month - 1]} ${d.year}';
  String dates(DateTime a, DateTime b) {
    final last = dayShift(b, -1);
    return a == last
        ? '${short(a)} ${a.year}'
        : '${short(a)}${a.year == last.year ? "" : " ${a.year}"} – ${short(last)} ${last.year}';
  }

  Duration speed(int ms) =>
      Duration(milliseconds: MediaQuery.disableAnimationsOf(context) ? 0 : ms);
  void change(ReportRange r, DateTime? date) {
    setState(() {
      range = r;
      final p = ReportPeriod(r, date ?? today, today);
      anchor = p.end.isAfter(today) ? null : date;
      expanded = false;
    });
  }

  Widget caption(String text) => Text(text,
      style: GoogleFonts.beVietnamPro(
          fontSize: 12, height: 1.45, color: AppTheme.onSurfaceVariant));
  Widget title(String text) => Text(text,
      style: GoogleFonts.plusJakartaSans(
          fontSize: 17, fontWeight: FontWeight.w700, color: AppTheme.primary));
  Widget panel(List<Widget> children) => Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
          color: AppTheme.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppTheme.surfaceVariant)),
      child: Column(
          crossAxisAlignment: CrossAxisAlignment.start, children: children));
  Widget amount(double value, {double size = 15, Color? color}) => FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Text(money(value),
          maxLines: 1,
          style: GoogleFonts.plusJakartaSans(
              color: color ?? AppTheme.primary,
              fontWeight: FontWeight.w700,
              fontSize: size)));
  Widget toolbar(ReportPeriod p, bool wide) {
    final labels = ['Mes', 'Semana', 'Día'];
    final period =
        range == ReportRange.month ? month(p.start) : dates(p.start, p.end);
    final tabs = Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
            color: AppTheme.surfaceContainer,
            borderRadius: BorderRadius.circular(15)),
        child: Stack(children: [
          Positioned.fill(
              child: AnimatedAlign(
                  alignment: Alignment(range.index - 1.0, 0),
                  duration: speed(200),
                  curve: Curves.easeOutCubic,
                  child: FractionallySizedBox(
                      widthFactor: 1 / 3,
                      heightFactor: 1,
                      child: DecoratedBox(
                          decoration: BoxDecoration(
                              color: AppTheme.surfaceContainerLowest,
                              borderRadius: BorderRadius.circular(12),
                              boxShadow: const [
                            BoxShadow(
                                color: Color(0x13001F2D),
                                blurRadius: 5,
                                offset: Offset(0, 2))
                          ]))))),
          Row(children: [
            for (final r in ReportRange.values)
              Expanded(
                  child: Semantics(
                      selected: r == range,
                      child: TextButton(
                          onPressed: () => change(r, anchor),
                          child: FittedBox(
                              child: Text(labels[r.index],
                                  style: TextStyle(
                                      fontWeight: r == range
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                      color: r == range
                                          ? AppTheme.secondary
                                          : AppTheme.onSurfaceVariant))))))
          ])
        ]));
    final nav = Row(children: [
      IconButton(
          tooltip: 'Periodo anterior',
          onPressed: () => change(range, p.shift(-1)),
          icon: const Icon(Icons.chevron_left_rounded)),
      Expanded(
          child: TextButton(
              onPressed: () async {
                final chosen = await showAppDatePicker(context,
                    initialDate: anchor ?? today,
                    firstDate:
                        DateTime(p.start.year < 1900 ? p.start.year : 1900),
                    lastDate: today);
                if (chosen != null && mounted) change(range, chosen);
              },
              child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(children: [
                    const Icon(Icons.calendar_month_outlined, size: 17),
                    const SizedBox(width: 7),
                    AnimatedSwitcher(
                        duration: speed(150),
                        child: Text(period,
                            key: ValueKey(period),
                            style: GoogleFonts.beVietnamPro(
                                color: AppTheme.primary,
                                fontWeight: FontWeight.w600)))
                  ])))),
      IconButton(
          tooltip: 'Periodo siguiente',
          onPressed:
              p.end.isAfter(today) ? null : () => change(range, p.shift(1)),
          icon: const Icon(Icons.chevron_right_rounded)),
      if (anchor != null)
        IconButton(
            tooltip: 'Volver al periodo actual',
            onPressed: () => change(range, null),
            icon: const Icon(Icons.today_rounded))
    ]);
    return KeyedSubtree(
        key: OnboardingTargets.monthSelector,
        child: wide
            ? Row(children: [
                SizedBox(width: 290, child: tabs),
                const Spacer(),
                SizedBox(width: 360, child: nav)
              ])
            : Column(children: [tabs, nav]));
  }

  Widget summary(
      ReportPeriod p, ReportTotals current, ReportTotals previous, bool wide) {
    Widget metric(String label, double value, double old,
        {bool expense = false, bool main = false}) {
      final change = percentChange(value, old);
      final positive = change != null && (expense ? change < 0 : change > 0);
      final tone = change == null || change == 0
          ? Colors.white70
          : positive
              ? AppTheme.secondaryFixed
              : const Color(0xffffb4a5);
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label,
            style: GoogleFonts.beVietnamPro(
                color: main ? AppTheme.secondaryFixed : Colors.white70,
                fontSize: 13,
                fontWeight: FontWeight.w500)),
        const SizedBox(height: 5),
        amount(value, size: main ? 34 : 22, color: Colors.white),
        const SizedBox(height: 4),
        if (!hidden)
          Text(
              change == null
                  ? 'Sin base previa'
                  : change == 0
                      ? 'Sin cambio'
                      : '${change > 0 ? "↑" : "↓"} ${change.abs().toStringAsFixed(1)} %',
              style: TextStyle(
                  color: tone, fontWeight: FontWeight.w600, fontSize: 12))
      ]);
    }

    final result =
        metric('Resultado neto', current.net, previous.net, main: true);
    final flows = Row(children: [
      Expanded(child: metric('Ingresos', current.income, previous.income)),
      const SizedBox(width: 12),
      Expanded(
          child: metric('Gastos', current.expenses, previous.expenses,
              expense: true))
    ]);
    return Container(
        padding: EdgeInsets.all(wide ? 24 : 18),
        decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            gradient: const LinearGradient(
                colors: [AppTheme.navyFixed, Color(0xff104654)],
                end: Alignment.bottomRight)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (wide)
            Row(children: [
              Expanded(flex: 4, child: result),
              const SizedBox(width: 24),
              Expanded(flex: 6, child: flows),
              const BalanceVisibilityToggle(color: AppTheme.secondaryFixed)
            ])
          else ...[
            Row(children: [
              Expanded(child: result),
              const BalanceVisibilityToggle(color: AppTheme.secondaryFixed)
            ]),
            const SizedBox(height: 17),
            flows
          ],
          const Divider(height: 28, color: Colors.white24),
          Text('Comparado con ${dates(p.previousStart, p.previousEnd)}',
              style: const TextStyle(color: Colors.white70, fontSize: 12)),
        ]));
  }

  Widget breakdown(ReportPeriod p, ReportTotals data) {
    final entries = data.categories.entries.toList();
    final details =
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      AnimatedSize(
          duration: speed(210),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: Column(children: [
            for (final e in entries.take(expanded ? entries.length : 5))
              Material(
                  color: Colors.transparent,
                  child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => openCategoryTransactionsScreen(context,
                          category: e.key,
                          transactions: data.items
                              .where((t) =>
                                  t.countsAsExpense && t.category == e.key)
                              .toList(),
                          periodLabel: dates(p.start, p.end)),
                      child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          child: Row(children: [
                            CircleAvatar(
                                radius: 17,
                                backgroundColor:
                                    CategoryColors.forCategory(e.key)
                                        .withValues(alpha: .12),
                                child: Icon(CategoryIconRegistry.iconFor(e.key),
                                    size: 17,
                                    color: CategoryColors.forCategory(e.key))),
                            const SizedBox(width: 9),
                            Expanded(
                                child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                  Text(e.key,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                          color: AppTheme.primary,
                                          fontWeight: FontWeight.w600)),
                                  if (!hidden && data.expenses > 0)
                                    caption(
                                        '${(100 * e.value / data.expenses).toStringAsFixed(1)} %')
                                ])),
                            const SizedBox(width: 6),
                            Flexible(
                                child: Align(
                                    alignment: Alignment.centerRight,
                                    child: amount(e.value))),
                            Icon(Icons.chevron_right_rounded,
                                size: 18, color: AppTheme.outline)
                          ]))))
          ])),
      if (entries.length > 5)
        TextButton(
            onPressed: () => setState(() => expanded = !expanded),
            child: Text(expanded
                ? 'Ver menos'
                : 'Ver las ${entries.length} categorías'))
    ]);
    return KeyedSubtree(
        key: OnboardingTargets.categoryBreakdown,
        child: panel([
          title('Gastos por categoría'),
          const SizedBox(height: 5),
          caption(entries.isEmpty
              ? 'Sin gastos en este periodo'
              : hidden
                  ? 'Selecciona una categoría para ver sus movimientos.'
                  : 'Selecciona una porción para ver su porcentaje o una categoría de la lista para ver sus movimientos.'),
          if (entries.isNotEmpty) ...[
            const SizedBox(height: 14),
            if (hidden || data.expenses <= 0)
              details
            else
              LayoutBuilder(builder: (context, box) {
                final side = box.maxWidth >= 440 &&
                    MediaQuery.textScalerOf(context).scale(14) <= 17;
                final ring = SizedBox(
                    width:
                        side ? (box.maxWidth * .42).clamp(176.0, 238.0) : 224.0,
                    child: ExpenseDonut(
                        key: ValueKey((range, p.start, p.end)),
                        categories: data.categories,
                        total: data.expenses));
                if (side)
                  return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ring,
                        const SizedBox(width: 16),
                        Expanded(child: details)
                      ]);
                return Column(
                    children: [ring, const SizedBox(height: 10), details]);
              }),
          ]
        ]));
  }

  Widget budgets(DateTime date, ReportTotals data) => StreamBuilder<
          List<BudgetModel>>(
      stream: limits,
      builder: (context, snap) {
        final rows = [...?snap.data];
        double ratio(BudgetModel b) => b.monthlyLimit > 0
            ? (data.categories[b.category] ?? 0) / b.monthlyLimit
            : 0;
        rows.sort((a, b) => ratio(b).compareTo(ratio(a)));
        return panel([
          title('Presupuestos mensuales'),
          caption('${month(date)} · Límites vigentes'),
          if (snap.hasError)
            TextButton(
                onPressed: () => setState(() =>
                    limits = widget.budgets ?? BudgetService().getBudgets(uid)),
                child: const Text('Reintentar cargar límites'))
          else if (!snap.hasData)
            const LinearProgressIndicator()
          else if (rows.isEmpty) ...[
            const SizedBox(height: 12),
            caption('Define cuánto quieres gastar al mes en cada categoría.')
          ] else
            for (final b in rows)
              Material(
                  color: Colors.transparent,
                  child: InkWell(
                      onTap: () => showBudgetEditor(context,
                          userId: uid, category: b.category, current: b),
                      child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(children: [
                                  Expanded(
                                      child: Text(b.category,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                              fontWeight: FontWeight.w600))),
                                  if (!hidden)
                                    Text('${(100 * ratio(b)).round()} %'),
                                  const SizedBox(width: 8),
                                  const Icon(Icons.edit_outlined, size: 16)
                                ]),
                                const SizedBox(height: 8),
                                if (!hidden) ...[
                                  LinearProgressIndicator(
                                      value: ratio(b).clamp(0, 1),
                                      minHeight: 6,
                                      borderRadius: BorderRadius.circular(6),
                                      backgroundColor:
                                          AppTheme.surfaceContainer,
                                      color: ratio(b) > 1
                                          ? AppTheme.errorRed
                                          : ratio(b) >= .8
                                              ? AppTheme.warningAmber
                                              : AppTheme.secondary),
                                  const SizedBox(height: 6)
                                ],
                                caption(
                                    '${money(data.categories[b.category] ?? 0)} de ${money(b.monthlyLimit)}'),
                                if (!hidden && ratio(b) > 1)
                                  Text(
                                      'Exceso de ${money((data.categories[b.category] ?? 0) - b.monthlyLimit)}',
                                      style:
                                          TextStyle(color: AppTheme.errorRed))
                              ])))),
          TextButton.icon(
              onPressed: () => openBudgetsScreen(context),
              icon: const Icon(Icons.tune_rounded, size: 17),
              label: Text(
                  rows.isEmpty ? 'Crear presupuesto' : 'Gestionar límites'))
        ]);
      });
  Widget insights(
      ReportPeriod p, ReportTotals data, List<TransactionModel> all) {
    final totals = List<int>.filled(7, 0);
    final start = dayShift(p.end, -56);
    for (final t in all) {
      if (t.countsAsExpense &&
          !t.date.isBefore(start) &&
          t.date.isBefore(p.end)) totals[t.date.weekday - 1] += cents(t.amount);
    }
    final peak = totals.reduce((a, b) => a > b ? a : b);
    final n = DateTime.utc(p.end.year, p.end.month, p.end.day)
        .difference(DateTime.utc(p.start.year, p.start.month, p.start.day))
        .inDays;
    final points = <ReportPoint>[];
    final datesList = <DateTime>[];
    final running = cumulative && range != ReportRange.day;
    int income = 0, expenses = 0;
    for (int i = 0; i < (range == ReportRange.day ? 7 : n); i++) {
      final d = range == ReportRange.day
          ? dayShift(p.start, i - 6)
          : dayShift(p.start, i);
      final bucket = ReportTotals(
          range == ReportRange.day ? all : data.items, d, dayShift(d, 1));
      datesList.add(d);
      income += cents(bucket.income);
      expenses += cents(bucket.expenses);
      points.add((
        label: range == ReportRange.month
            ? d.day.toString()
            : days[d.weekday - 1].substring(0, 2),
        detail: running
            ? 'Hasta el ' + short(d)
            : days[d.weekday - 1] + ' · ' + short(d),
        income: running ? units(income) : bucket.income,
        expenses: running ? units(expenses) : bucket.expenses
      ));
    }
    return panel([
      title(
          range == ReportRange.day ? 'Últimos siete días' : 'Actividad diaria'),
      const SizedBox(height: 5),
      caption(dates(datesList.first, p.end)),
      if (!hidden && range != ReportRange.day)
        Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Wrap(spacing: 8, children: [
              for (final total in [false, true])
                ChoiceChip(
                    label: Text(total ? 'Acumulado' : 'Por día'),
                    selected: cumulative == total,
                    showCheckmark: false,
                    selectedColor: AppTheme.secondaryContainer,
                    onSelected: (_) => setState(() => cumulative = total))
            ])),
      if (hidden)
        caption('Muestra los saldos para consultar la gráfica.')
      else ...[
        ReportChart(
            key: ValueKey((range, p.start)),
            points: points,
            action: running
                ? 'Ver movimientos solo de este día'
                : 'Ver movimientos del día',
            onOpen: (i) {
              final date = datesList[i];
              openDayTransactionsScreen(context,
                  date: date,
                  transactions: all
                      .where((t) =>
                          DateUtils.isSameDay(t.date, date) &&
                          (t.countsAsExpense || t.countsAsIncome))
                      .toList());
            }),
        if (data.items.isNotEmpty && range != ReportRange.day) ...[
          const SizedBox(height: 14),
          caption('Gasto medio diario · ${money(data.expenses / n)}')
        ],
        if (peak > 0 && totals.where((v) => v == peak).length == 1) ...[
          const Divider(height: 26),
          caption(
              'En las ocho semanas hasta el ${short(dayShift(p.end, -1))}, el mayor gasto promedio se registró el ${days[totals.indexOf(peak)]} · ${money(units(peak) / 8)}.')
        ]
      ]
    ]);
  }

  Widget trend(DateTime monthStart, List<TransactionModel> all) {
    final points = <ReportPoint>[];
    final first = DateTime(monthStart.year, monthStart.month - 5);
    for (var i = 0; i < 6; i++) {
      final d = DateTime(first.year, first.month + i);
      final end = DateTime(d.year, d.month + 1);
      final bucket =
          ReportTotals(all, d, end.isAfter(today) ? dayShift(today, 1) : end);
      points.add((
        label: months[d.month - 1].substring(0, 3),
        detail: month(d),
        income: bucket.income,
        expenses: bucket.expenses
      ));
    }
    return panel([
      title('Últimos seis meses'),
      const SizedBox(height: 5),
      caption('${month(first)} – ${month(monthStart)}' +
          (monthStart.year == today.year && monthStart.month == today.month
              ? ' · Mes actual en curso'
              : '')),
      if (!hidden)
        ReportChart(
            key: ValueKey(first),
            points: points,
            action: 'Ver este mes',
            onOpen: (i) {
              change(ReportRange.month, DateTime(first.year, first.month + i));
              if (scroll.hasClients &&
                  MediaQuery.disableAnimationsOf(context)) {
                scroll.jumpTo(0);
              } else if (scroll.hasClients)
                scroll.animateTo(0,
                    duration: const Duration(milliseconds: 240),
                    curve: Curves.easeOutCubic);
            })
      else
        caption('Gráfica oculta por privacidad.')
    ]);
  }

  final scroll = ScrollController();
  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<List<TransactionModel>>(
      stream: movements,
      builder: (context, snap) {
        if (snap.hasError)
          return Center(
              child: OutlinedButton.icon(
                  icon: const Icon(Icons.refresh),
                  label: const Text('Reintentar cargar estadísticas'),
                  onPressed: () => setState(() => movements =
                      widget.transactions ??
                          TransactionService().getTransactions(uid))));
        if (!snap.hasData)
          return const Center(child: CircularProgressIndicator());
        return ValueListenableBuilder<bool>(
            valueListenable: BalanceVisibility.hiddenNotifier,
            builder: (context, private, _) {
              hidden = private;
              final all = snap.data!;
              final p = ReportPeriod(range, anchor ?? today, today);
              final data = ReportTotals(all, p.start, p.end);
              final prev = ReportTotals(all, p.previousStart, p.previousEnd);
              final focus = anchor ?? today;
              final m = DateTime(focus.year, focus.month);
              final monthly = range == ReportRange.month
                  ? data
                  : ReportTotals(
                      all,
                      m,
                      DateTime(focus.year, focus.month + 1).isAfter(today)
                          ? dayShift(today, 1)
                          : DateTime(focus.year, focus.month + 1));
              return LayoutBuilder(builder: (context, box) {
                final wide = box.maxWidth >= 760;
                const gap = SizedBox(height: 16);
                final categories = breakdown(p, data);
                final activity = insights(p, data, all);
                final history = trend(m, all);
                final budget = budgets(m, monthly);
                return SingleChildScrollView(
                    controller: scroll,
                    padding: EdgeInsets.fromLTRB(
                        wide ? 28 : 14, wide ? 20 : 12, wide ? 28 : 14, 32),
                    child: Center(
                        child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 1320),
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  toolbar(p, wide),
                                  if (wide) gap,
                                  summary(p, data, prev, wide),
                                  gap,
                                  if (wide)
                                    Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Expanded(
                                              flex: 6,
                                              child: Column(children: [
                                                activity,
                                                gap,
                                                history
                                              ])),
                                          const SizedBox(width: 16),
                                          Expanded(
                                              flex: 5,
                                              child: Column(children: [
                                                categories,
                                                gap,
                                                budget
                                              ]))
                                        ])
                                  else ...[
                                    categories,
                                    gap,
                                    activity,
                                    gap,
                                    budget,
                                    gap,
                                    history
                                  ]
                                ]))));
              });
            });
      });
}
