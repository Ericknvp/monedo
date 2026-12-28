import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monedo/screens/onboarding_screen.dart';
import 'package:monedo/widgets/setup/summary.dart';

void main() {
  for (final width in [320.0, 390.0, 1280.0]) {
    testWidgets('Meta opcional y regreso al resumen a $width', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 800);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
          theme: width == 390 ? ThemeData.dark() : ThemeData.light(),
          home: OnboardingScreen(
              showWelcome: false,
              newAccount: true,
              displayName: 'Ana',
              onFinish: () {})));
      await tester.pumpAndSettle();
      expect(find.text('Paso 1 de 3'), findsOneWidget);
      Future<void> tap(String label) async {
        final f = find.text(label);
        await tester.ensureVisible(f);
        await tester.tap(f);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }

      await tap('Empezar');
      await tap('Dejar para después');
      expect(find.text('Paso 3 de 3'), findsOneWidget);
      await tap('Para después');
      await tap('Viaje');
      await tester.enterText(find.byType(TextFormField).first, '100');
      await tester.pumpAndSettle();
      await tap('Volver al resumen');
      expect(find.byType(SetupSummary), findsOneWidget);
      await tap('Meta opcional');
      await tester.enterText(find.byType(TextFormField).first, '');
      await tester.tap(find.byTooltip('Volver'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Viaje'), findsOneWidget);
    });
  }
}
