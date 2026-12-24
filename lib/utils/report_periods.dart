double? percentChange(double current, double previous) =>
    previous == 0 ? null : 100 * (current - previous) / previous.abs();
DateTime comparisonEnd(DateTime month, DateTime today) {
  final previous = DateTime(month.year, month.month, 0);
  if (month.month != today.month ||
      month.year != today.year ||
      today.day >= previous.day) return DateTime(month.year, month.month);
  return DateTime(previous.year, previous.month, today.day + 1);
}
