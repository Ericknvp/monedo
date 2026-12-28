import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monedo/screens/onboarding_screen.dart';

void main() {
  testWidgets('El teclado conserva la búsqueda y el foco', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 700);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
        home: OnboardingScreen(
            showWelcome: false, showCurrency: true, onFinish: () {})));
    await tester.pumpAndSettle();
    expect(find.text('Paso 1 de 2'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'cop');
    tester.view.viewInsets = const FakeViewPadding(bottom: 320);
    await tester.pumpAndSettle();
    expect(find.text('cop'), findsOneWidget);
    expect(tester.testTextInput.isVisible, isTrue);
    expect(find.text('USD'), findsNothing);
    await tester.ensureVisible(find.text('COP'));
    await tester.tap(find.text('COP'));
    tester.view.resetViewInsets();
    await tester.pumpAndSettle();
    expect(find.text('Ejemplo en COP'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
