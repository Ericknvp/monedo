import 'package:flutter/material.dart';
import '../models/recurring_transaction.dart';
import '../theme/app_theme.dart';
import '../utils/recurrence_calendar.dart';
import 'app_date_picker.dart';
import 'app_text_field.dart';
import 'form_kit.dart';

const _days = [
  'Lunes',
  'Martes',
  'Miércoles',
  'Jueves',
  'Viernes',
  'Sábado',
  'Domingo'
];
const _months = [
  'ene',
  'feb',
  'mar',
  'abr',
  'may',
  'jun',
  'jul',
  'ago',
  'sep',
  'oct',
  'nov',
  'dic'
];

String scheduleDate(DateTime date) =>
    '${date.day} ${_months[date.month - 1]} ${date.year}';

class RecurrenceFields extends StatelessWidget {
  const RecurrenceFields(
      {super.key,
      required this.rule,
      required this.onChanged,
      this.onStart,
      this.resuming = false});
  final RecurringTransactionModel rule;
  final ValueChanged<RecurringTransactionModel> onChanged;
  final ValueChanged<DateTime>? onStart;
  final bool resuming;

  Future<void> _pick(BuildContext context, bool start) async {
    final first =
        start ? calendarDate(DateTime.now()) : calendarDate(rule.startDate);
    final initial =
        start ? rule.startDate : rule.endDate ?? nextOccurrence(rule) ?? first;
    final picked = await showAppDatePicker(context,
        initialDate: initial.isBefore(first) ? first : initial,
        firstDate: first,
        lastDate: DateTime(
            (initial.year > first.year ? initial.year : first.year) + 20,
            12,
            31));
    if (!context.mounted || picked == null) return;
    if (start) {
      onStart?.call(picked);
    } else {
      onChanged(rule.copyWith(endDate: picked));
    }
  }

  Widget _choice<T>(T value, Map<T, String> options, ValueChanged<T> select) {
    return DropdownButtonFormField<T>(
        key: ValueKey(value),
        menuMaxHeight: 280,
        initialValue: value,
        isExpanded: true,
        decoration: InputDecoration(
            isDense: true,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
            enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: AppTheme.outlineVariant)),
            border:
                OutlineInputBorder(borderRadius: BorderRadius.circular(12))),
        style: TextStyle(
            fontWeight: FontWeight.w600, fontSize: 14, color: AppTheme.primary),
        items: [
          for (final entry in options.entries)
            DropdownMenuItem(
                value: entry.key,
                child: Text(entry.value, overflow: TextOverflow.ellipsis))
        ],
        onChanged: (v) {
          if (v != null) select(v);
        });
  }

  @override
  Widget build(BuildContext context) {
    AppTheme.watch(context);
    final frequency = rule.frequency;
    final n = rule.interval;
    final monthly = frequency == RecurrenceFrequency.monthly;
    final yearly = frequency == RecurrenceFrequency.yearly;
    final day = rule.dayOfMonth ?? rule.startDate.day;
    final units = {
      RecurrenceFrequency.daily: n == 1 ? 'día' : 'días',
      RecurrenceFrequency.weekly: n == 1 ? 'semana' : 'semanas',
      RecurrenceFrequency.monthly: n == 1 ? 'mes' : 'meses',
      RecurrenceFrequency.yearly: n == 1 ? 'año' : 'años',
    };
    const gap = SizedBox(height: 14);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (onStart != null) ...[
        const FormFieldLabel('Fecha de inicio'),
        AppFieldShell(
            icon: Icons.calendar_today_outlined,
            onTap: () => _pick(context, true),
            child: Text(scheduleDate(rule.startDate))),
        gap,
      ] else if (rule.id.isNotEmpty) ...[
        Text('Inicio de la serie · ${scheduleDate(rule.startDate)}',
            style: TextStyle(color: AppTheme.onSurfaceVariant)),
        gap,
      ],
      const FormFieldLabel('Repetir cada'),
      Row(children: [
        SizedBox(
            width: 86,
            child: _choice(n, {for (var i = 1; i <= 99; i++) i: '$i'},
                (v) => onChanged(rule.copyWith(interval: v)))),
        const SizedBox(width: 10),
        Expanded(
            child: _choice(frequency, units,
                (f) => onChanged(rule.copyWith(frequency: f))))
      ]),
      if (frequency == RecurrenceFrequency.weekly) ...[
        gap,
        const FormFieldLabel('Día de la semana'),
        _choice(
            rule.dayOfWeek ?? rule.startDate.weekday,
            {for (var i = 1; i <= 7; i++) i: _days[i - 1]},
            (d) => onChanged(rule.copyWith(dayOfWeek: d)))
      ],
      if (monthly || yearly) ...[
        gap,
        FormFieldLabel(yearly
            ? 'Día de ${_months[rule.startDate.month - 1]}'
            : 'Día del mes'),
        _choice(day, {for (var d = 1; d <= 31; d++) d: 'Día $d'},
            (v) => onChanged(rule.copyWith(dayOfMonth: v))),
        if (day > 28)
          Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text('Si el mes no tiene ese día, se usará el último.',
                  style: TextStyle(
                      color: AppTheme.onSurfaceVariant, fontSize: 13)))
      ],
      SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          title: const Text('Definir fecha de fin',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
          value: rule.endDate != null,
          onChanged: (v) {
            if (v) {
              _pick(context, false);
            } else {
              onChanged(rule.copyWith(clearEndDate: true));
            }
          }),
      if (rule.endDate != null) ...[
        AppFieldShell(
            icon: Icons.event_outlined,
            onTap: () => _pick(context, false),
            child: Text('Hasta el ${scheduleDate(rule.endDate!)}')),
        gap
      ],
      _preview(context),
    ]);
  }

  Widget _preview(BuildContext context) {
    final today = calendarDate(DateTime.now());
    var cursor = resuming ? rule.copyWith(lastGeneratedDate: today) : rule;
    final pending =
        rule.id.isEmpty ? dueDates(cursor, today, limit: 101) : <DateTime>[];
    final dates = <DateTime>[];
    if (!rule.paused) {
      for (var i = 0; i < 3; i++) {
        final date = nextOccurrence(cursor);
        if (date == null) break;
        dates.add(date);
        cursor = cursor.copyWith(lastGeneratedDate: date);
      }
    }
    final title = rule.paused
        ? 'Programación en pausa'
        : dates.isEmpty
            ? 'Sin fechas en este periodo'
            : pending.length > 1
                ? 'Al guardar se registrarán ${pending.length > 100 ? "más de 100" : pending.length} movimientos'
                : pending.length == 1
                    ? 'Se registrará un movimiento al guardar'
                    : dates.length == 1
                        ? 'Fecha de registro'
                        : 'Próximos registros';
    final body = rule.paused
        ? 'Al reanudar, se omitirán las fechas de la pausa.'
        : dates.isEmpty
            ? 'Revisa el día elegido y la fecha de fin.'
            : pending.length > 1
                ? 'La fecha de inicio está en el pasado. Cambia el inicio si solo quieres registrar movimientos futuros.'
                : dates.map(scheduleDate).join('  ·  ');
    final warning = !rule.paused && (dates.isEmpty || pending.length > 1);
    final tone = warning ? AppTheme.warningAmberText : AppTheme.incomeInk;
    return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
            color: tone.withValues(alpha: .08),
            borderRadius: BorderRadius.circular(14)),
        child: Semantics(
            liveRegion: true,
            child: AnimatedSwitcher(
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 170),
                child: Column(
                    key: ValueKey((title, body)),
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(title,
                          style: TextStyle(
                              color: tone,
                              fontWeight: FontWeight.w700,
                              fontSize: 14)),
                      const SizedBox(height: 6),
                      Text(body,
                          style: TextStyle(
                              color: AppTheme.primary,
                              height: 1.45,
                              fontSize: 13)),
                    ]))));
  }
}
