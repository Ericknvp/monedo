import 'package:monedo/widgets/expense_donut.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:monedo/models/transaction.dart';
import 'package:monedo/models/report.dart';
import 'package:monedo/models/budget.dart';
import 'package:monedo/widgets/desktop_sidebar.dart';
import 'package:monedo/screens/statistics_screen.dart';
import 'package:monedo/theme/app_theme.dart';
import 'package:monedo/utils/balance_visibility.dart';
import 'package:monedo/widgets/report_chart.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  testWidgets(
      'La dona distingue categorías, fija una porción y vuelve al total',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
            body: Center(
                child: SizedBox(
                    width: 220,
                    child: ExpenseDonut(
                        categories: {'Transporte': 75, 'Hogar': 25},
                        total: 100))))));
    await tester.pumpAndSettle();
    final center = tester.getCenter(find.byType(ExpenseDonut));
    expect(find.text('Total gastado'), findsOneWidget);
    await tester.tapAt(center + const Offset(90, 0));
    await tester.pumpAndSettle();
    expect(find.text('75.0 %'), findsOneWidget);
    await tester.tapAt(center + const Offset(-64, -64));
    await tester.pumpAndSettle();
    expect(find.text('Hogar'), findsOneWidget);
    expect(find.text('25.0 %'), findsOneWidget);
    await tester.tapAt(center);
    await tester.pumpAndSettle();
    expect(find.text('Total gastado'), findsOneWidget);
  });
  final now = DateTime(2026, 12, 24);
  TransactionModel item(int day, double amount,
          {bool income = false, String? operation, String? goal}) =>
      TransactionModel(
          id: '$day',
          title: 'Test',
          isIncome: income,
          category: 'Transporte y desplazamientos muy largos',
          date: DateTime(2026, 12, day, 18),
          amount: amount,
          userId: 'u',
          operation: operation,
          goalId: goal);
  final data = [
    item(1, 123456789012.5, income: true),
    item(24, 200),
    item(12, 40, goal: 'g'),
    item(15, 60, operation: 'purchase', goal: 'g'),
    item(14, 60, operation: 'adjustment'),
    item(25, 800)
  ];
  test(
      'Los periodos son inclusivos hasta hoy y los ahorros no cuentan como gastos',
      () {
    final p = ReportPeriod(ReportRange.month, now, now);
    final result = ReportTotals(data, p.start, p.end);
    expect(result.expenses, 260);
    expect(result.categories.values.single, 260);
    expect(result.net, 123456788752.5);
    expect(p.previousEnd, DateTime(2026, 11, 25));
    final week = ReportPeriod(ReportRange.week, now, now);
    expect(week.start, DateTime(2026, 12, 21));
    expect(week.previousEnd, DateTime(2026, 12, 18));
    expect(ReportTotals(data, week.start, week.end).expenses, 200);
  });
  for (final width in [320, 390, 760, 1024, 1440]) {
    testWidgets('Informe y navegación a $width', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width.toDouble(), 660);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      AppTheme.isDarkNotifier.value = width == 390;
      addTearDown(() => AppTheme.isDarkNotifier.value = false);
      addTearDown(() => BalanceVisibility.hiddenNotifier.value = false);
      SharedPreferences.setMockInitialValues({});
      final side = width >= 900;
      int index = 2;
      await tester.pumpWidget(MaterialApp(
          theme: width == 390 ? AppTheme.darkTheme : AppTheme.lightTheme,
          home: Scaffold(
              body: Row(children: [
            if (side)
              DesktopSidebar(
                  index: index,
                  onSelect: (i) => index = i,
                  username: 'Nombre extremadamente largo para la prueba',
                  onLogout: () {}),
            Expanded(
                child: StatisticsScreen(
                    transactions: Stream.value(data),
                    budgets: Stream.value([
                      BudgetModel(
                          id: 'a',
                          userId: 'u',
                          category: data.first.category,
                          monthlyLimit: 150,
                          createdAt: now)
                    ]),
                    today: now))
          ]))));
      await tester.pumpAndSettle();
      expect(find.byType(ExpenseDonut), findsOneWidget);
      expect(find.widgetWithText(TextButton, 'Diciembre 2026'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.text('Acumulado'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Acumulado'));
      await tester.pumpAndSettle();
      final daily = tester.widget<ReportChart>(find.byType(ReportChart).first);
      expect(daily.points.last.expenses, 260);
      expect(daily.points.last.income, 123456789012.5);
      await tester.ensureVisible(find.text('Semana'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Semana'));
      await tester.pumpAndSettle();
      expect(find.text('Comparado con 14 dic – 17 dic 2026'), findsOneWidget);
      await tester.tap(find.byTooltip('Periodo anterior'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Volver al periodo actual'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Día'));
      await tester.pumpAndSettle();
      expect(find.text('Últimos siete días'), findsOneWidget);
      if (side) {
        await tester.tap(
            find.byTooltip(width < 1080 ? 'Expandir menú' : 'Plegar menú'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 60));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
      BalanceVisibility.hiddenNotifier.value = true;
      await tester.pumpAndSettle();
      expect(find.byType(ExpenseDonut), findsNothing);
      expect(find.byType(ReportChart), findsNothing);
      expect(find.text(BalanceVisibility.mask), findsWidgets);
      expect(tester.takeException(), isNull);
    });
  }
}
