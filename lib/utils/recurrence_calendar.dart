import '../models/recurring_transaction.dart';

DateTime calendarDate(DateTime d) => DateTime(d.year, d.month, d.day);
DateTime occurrenceFor(RecurringTransactionModel rule, int k) {
  final anchor = calendarDate(rule.startDate);
  final step = rule.interval;
  if (step <= 0 || k < 0) throw const FormatException('Intervalo inválido');
  switch (rule.frequency) {
    case RecurrenceFrequency.daily:
      return DateTime(anchor.year, anchor.month, anchor.day + k * step);
    case RecurrenceFrequency.weekly:
      final shift = ((rule.dayOfWeek ?? anchor.weekday) - anchor.weekday) % 7;
      return DateTime(
          anchor.year, anchor.month, anchor.day + shift + 7 * k * step);
    case RecurrenceFrequency.monthly:
    case RecurrenceFrequency.yearly:
      final stride = rule.frequency == RecurrenceFrequency.yearly ? 12 : 1;
      DateTime at(int index) {
        final month = anchor.month + stride * step * index;
        final day = (rule.dayOfMonth ?? anchor.day)
            .clamp(1, DateTime(anchor.year, month + 1, 0).day);
        return DateTime(anchor.year, month, day);
      }
      return at(at(0).isBefore(anchor) ? k + 1 : k);
  }
}

DateTime? nextOccurrence(RecurringTransactionModel rule) {
  final cursor = rule.lastGeneratedDate;
  int low = 0, high = 1;
  if (cursor != null) {
    final last = calendarDate(cursor);
    while (!occurrenceFor(rule, high).isAfter(last)) {
      high *= 2;
    }
    while (low < high) {
      final mid = (low + high) ~/ 2;
      if (occurrenceFor(rule, mid).isAfter(last)) {
        high = mid;
      } else {
        low = mid + 1;
      }
    }
  }
  final next = occurrenceFor(rule, low);
  if (rule.endDate != null && next.isAfter(calendarDate(rule.endDate!)))
    return null;
  return next;
}

List<DateTime> dueDates(RecurringTransactionModel rule, DateTime now,
    {int limit = 100}) {
  if (rule.paused) return [];
  final result = <DateTime>[];
  var current = rule;
  while (result.length < limit) {
    final next = nextOccurrence(current);
    if (next == null || next.isAfter(calendarDate(now))) break;
    result.add(next);
    current = rule.copyWith(lastGeneratedDate: next);
  }
  return result;
}
