import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monedo/widgets/setup/layout.dart';
import 'package:monedo/widgets/setup/preview.dart';
import 'package:monedo/widgets/setup/navigation.dart';
import 'package:monedo/widgets/setup/stage.dart';
import 'package:monedo/widgets/setup/category_grid.dart';
import 'package:monedo/utils/category_icons.dart';

void main() {
  for (final size in [
    const Size(320, 568),
    const Size(844, 320),
    const Size(1024, 700),
    const Size(1440, 900)
  ]) {
    testWidgets('Configuración accesible $size', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.reset);
      for (final s in SetupStage.values) {
        await tester.pumpWidget(MaterialApp(
            home: MediaQuery(
                data: MediaQueryData(
                    size: size,
                    disableAnimations: true,
                    textScaler: TextScaler.linear(1.4)),
                child: SetupLayout(
                    steps: SetupStage.values,
                    index: s.index,
                    reverse: false,
                    preview: (wide) => SetupPreview(
                        stage: s,
                        symbol: 'S/',
                        caption: 'Saldo total',
                        value: '123.456.789',
                        wide: wide),
                    content: SetupCategoryGrid(
                        items: kDefaultCategoryIcons,
                        enabled: const {},
                        toggle: (_) => () {}),
                    actions: SetupNavigation(
                        next: () {},
                        label: 'Continuar',
                        back: () {},
                        saving: false)))));
        await tester.pumpAndSettle();
        expect(find.text('Paso ${s.index + 1} de 6'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    });
  }
}
