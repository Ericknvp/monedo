import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:monedo/widgets/coach_mark.dart';
import 'package:monedo/widgets/branded_loading_screen.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  testWidgets('La carga respeta movimiento reducido', (tester) async {
    await tester.pumpWidget(const MaterialApp(
        home: MediaQuery(
      data: MediaQueryData(disableAnimations: true),
      child: BrandedLoadingScreen(),
    )));
    await tester.pumpAndSettle();
    expect(tester.widget<Image>(find.byType(Image)).fit, BoxFit.contain);
    expect(find.bySemanticsLabel('Cargando Monedo'), findsOneWidget);
  });

  for (final size in [
    const Size(320, 640),
    const Size(1280, 800),
    const Size(640, 320)
  ]) {
    testWidgets('Avanzar, volver y cerrar en $size', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.reset);
      final keys = [GlobalKey(), GlobalKey()];
      var done = 0;
      await tester.pumpWidget(MaterialApp(
          home: Scaffold(
              body: SafeArea(
        child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final key in keys) SizedBox.square(key: key, dimension: 56)
            ]),
      ))));
      showCoachMarkTour(
          context: keys.first.currentContext!,
          steps: [
            for (final key in keys)
              CoachStep(
                  key: key,
                  title: 'Mis bolsillos',
                  description: 'Elige un bolsillo para consultar su saldo.'),
          ],
          onDone: () => done++);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
      for (final label in ['Siguiente', 'Atrás']) {
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
      }
      expect(find.text('1 de 2'), findsOneWidget);
      if (size.width == 640) {
        await tester.tap(find.text('Siguiente'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Entendido'));
      } else {
        await tester.tap(find.byTooltip('Cerrar recorrido'));
      }
      await tester.pumpAndSettle();
      expect(done, 1);
    });
  }
}
