import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monedo/widgets/budget_panel.dart';
import 'package:monedo/models/budget.dart';
import 'package:monedo/utils/balance_visibility.dart';
import 'package:monedo/theme/app_theme.dart';

void main() {
  for (final dark in [false, true]) {
    testWidgets('Límites, búsqueda y privacidad en móvil oscuro=$dark',
        (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 900);
      AppTheme.isDarkNotifier.value = dark;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        AppTheme.isDarkNotifier.value = false;
        BalanceVisibility.hiddenNotifier.value = false;
      });
      String? edited;
      await tester.pumpWidget(MaterialApp(
          theme: dark ? ThemeData.dark() : ThemeData.light(),
          home: Scaffold(
              body: SingleChildScrollView(
                  padding: const EdgeInsets.all(18),
                  child: BudgetPanel(categories: const [
                    'Café',
                    'Ocio',
                    'Transporte'
                  ], budgets: {
                    for (final n in ['Café', 'Ocio', 'Anterior'])
                      n: BudgetModel(
                          id: n,
                          userId: 'u',
                          category: n,
                          monthlyLimit: 100,
                          createdAt: DateTime(2026))
                  }, spent: const {
                    'Café': 29,
                    'Anterior': 120,
                    'Ocio': 100
                  }, edit: (n) => edited = n)))));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Gastado 29 %'), findsOneWidget);
      expect(find.text('Límite alcanzado'), findsOneWidget);
      expect(find.text('Categoría no visible'), findsOneWidget);
      expect(find.text('Gastado 120 %'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'cafe');
      await tester.pumpAndSettle();
      expect(find.text('Ocio'), findsNothing);
      await tester.tap(find.text('Café'));
      expect(edited, 'Café');
      BalanceVisibility.hiddenNotifier.value = true;
      await tester.pumpAndSettle();
      expect(find.byType(LinearProgressIndicator), findsNothing);
      await tester.tap(find.byTooltip('Limpiar búsqueda'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sin límite'));
      await tester.pumpAndSettle();
      expect(find.text('Fijar límite'), findsOneWidget);
      expect(find.text('Café'), findsNothing);
    });
  }
}
