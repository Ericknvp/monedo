import '../models/transaction.dart';
import '../utils/money.dart';
import '../utils/report_periods.dart';

enum ReportRange { month, week, day }

DateTime dayShift(DateTime d, int n) => DateTime(d.year, d.month, d.day + n);

class ReportPeriod {
  final ReportRange range;
  final DateTime start, end, previousStart, previousEnd;
  const ReportPeriod._(
      this.range, this.start, this.end, this.previousStart, this.previousEnd);
  factory ReportPeriod(ReportRange range, DateTime anchor, DateTime now) {
    final today = dayShift(now, 0);
    final d = anchor.isAfter(today) ? today : dayShift(anchor, 0);
    final tomorrow = dayShift(today, 1);
    DateTime cap(DateTime date) => date.isAfter(tomorrow) ? tomorrow : date;
    switch (range) {
      case ReportRange.month:
        final start = DateTime(d.year, d.month);
        return ReportPeriod._(range, start, cap(DateTime(d.year, d.month + 1)),
            DateTime(d.year, d.month - 1), comparisonEnd(start, today));
      case ReportRange.week:
        final monday = dayShift(d, 1 - d.weekday);
        final end = cap(dayShift(monday, 7));
        return ReportPeriod._(
            range, monday, end, dayShift(monday, -7), dayShift(end, -7));
      case ReportRange.day:
        return ReportPeriod._(range, d, dayShift(d, 1), dayShift(d, -1), d);
    }
  }
  DateTime shift(int delta) => switch (range) {
        ReportRange.month => DateTime(start.year, start.month + delta),
        ReportRange.week => dayShift(start, 7 * delta),
        ReportRange.day => dayShift(start, delta)
      };
}

class ReportTotals {
  final List<TransactionModel> items;
  final double income, expenses;
  final Map<String, double> categories;
  double get net => units(cents(income) - cents(expenses));
  ReportTotals._(this.items, this.income, this.expenses, this.categories);
  factory ReportTotals(
      Iterable<TransactionModel> transactions, DateTime start, DateTime end) {
    final items = <TransactionModel>[];
    final totals = <String, int>{};
    int incoming = 0, outgoing = 0;
    for (final t in transactions) {
      if (t.date.isBefore(start) || !t.date.isBefore(end)) continue;
      if (t.countsAsIncome) {
        incoming += cents(t.amount);
      } else if (t.countsAsExpense) {
        outgoing += cents(t.amount);
        totals.update(t.category, (v) => v + cents(t.amount),
            ifAbsent: () => cents(t.amount));
      } else {
        continue;
      }
      items.add(t);
    }
    final ordered = totals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return ReportTotals._(items, units(incoming), units(outgoing),
        {for (final e in ordered) e.key: units(e.value)});
  }
}
