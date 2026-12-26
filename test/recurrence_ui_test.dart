import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:monedo/models/account.dart';
import 'package:monedo/models/recurring_transaction.dart';
import 'package:monedo/theme/app_theme.dart';
import 'package:monedo/utils/movement_preferences.dart';
import 'package:monedo/widgets/recurrence_fields.dart';
import 'package:monedo/widgets/recurring_editor.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  final year = DateTime.now().year + 1;
  final start = DateTime(year, 1, 31);
  RecurringTransactionModel rule({String id = ''}) => RecurringTransactionModel(
      id: id,
      userId: 'u',
      title: 'Arriendo',
      accountId: 'Banco',
      amount: 50,
      category: 'Hogar',
      isIncome: false,
      frequency: RecurrenceFrequency.monthly,
      interval: 1,
      startDate: start,
      dayOfMonth: 31);

  testWidgets(
      'Anticipa meses cortos, fin y fechas anteriores al primer registro',
      (tester) async {
    Future<void> show(RecurringTransactionModel model) async {
      await tester.pumpWidget(MaterialApp(
          home: Scaffold(
              body: SingleChildScrollView(
                  child: RecurrenceFields(rule: model, onChanged: (_) {})))));
      await tester.pumpAndSettle();
    }

    await show(rule());
    expect(find.textContaining(scheduleDate(DateTime(year, 3, 0))),
        findsOneWidget);
    await show(rule().copyWith(endDate: start));
    expect(find.text('Fecha de registro'), findsOneWidget);
    await show(rule().copyWith(endDate: DateTime(year, 1, 30)));
    expect(find.text('Sin fechas en este periodo'), findsOneWidget);
  });
  for (final width in [320, 390, 900, 1280]) {
    testWidgets('Crear y editar programación a $width', (tester) async {
      final dark = width == 390 || width == 900;
      AppTheme.isDarkNotifier.value = dark;
      addTearDown(() => AppTheme.isDarkNotifier.value = false);
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width.toDouble(), 720);
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({});
      await (await MovementPreferences.load('u')).choose('Efectivo');
      final accounts = [
        for (final name in ['Banco', 'Efectivo'])
          AccountModel(
              id: name, userId: 'u', name: name, balance: 500, createdAt: start)
      ];
      await tester.pumpWidget(MaterialApp(
          theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
          home: const Scaffold(body: Text('Abrir'))));
      for (final edit in [false, true]) {
        final context = tester.element(find.text('Abrir'));
        showRecurringEditor(context,
            userId: 'u',
            accounts: Stream.value(accounts),
            current: edit ? rule(id: '1') : null);
        await tester.pumpAndSettle();
        expect(find.text('Repetir cada'), findsOneWidget);
        final picker =
            find.byWidgetPredicate((w) => w is DropdownButton<String>);
        expect(tester.widget<DropdownButton<String>>(picker).value,
            edit ? 'Banco' : 'Efectivo');
        await tester.ensureVisible(find.text('Ingreso'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Ingreso'));
        await tester.pumpAndSettle();
        expect(find.text('Bolsillo de destino'), findsOneWidget);
        final frequency = find.byWidgetPredicate(
            (w) => w is DropdownButtonFormField<RecurrenceFrequency>);
        await tester.ensureVisible(frequency);
        await tester.pumpAndSettle();
        await tester.tap(frequency);
        await tester.pumpAndSettle();
        await tester.tap(find.text('semana').last);
        await tester.pumpAndSettle();
        expect(find.text('Día de la semana'), findsOneWidget);
        expect(find.text('Día del mes'), findsNothing);
        await tester.ensureVisible(find.text('Definir fecha de fin'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        Navigator.of(context).pop();
        await tester.pumpAndSettle();
      }
    });
  }
}
