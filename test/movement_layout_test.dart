import 'package:monedo/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:monedo/screens/add_transaction_screen.dart';
import 'package:monedo/models/account.dart';
import 'package:monedo/widgets/movement_keypad.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  for (final dark in [false, true]) {
    for (final width in [320, 390, 900, 1280]) {
      testWidgets(
          'Fijar y recuperar el bolsillo al abrir el formulario a $width (oscuro: $dark)',
          (tester) async {
        AppTheme.isDarkNotifier.value = dark;
        addTearDown(() => AppTheme.isDarkNotifier.value = false);
        if (width == 390 || width == 900) {
          tester.binding.platformDispatcher.accessibilityFeaturesTestValue =
              const FakeAccessibilityFeatures(disableAnimations: true);
          addTearDown(tester
              .binding.platformDispatcher.clearAccessibilityFeaturesTestValue);
        }
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width.toDouble(), 780);
        addTearDown(tester.view.reset);
        SharedPreferences.setMockInitialValues({});
        final accounts = [
          for (final name in ['Nequi', 'Efectivo'])
            AccountModel(
                id: name,
                userId: 'u',
                name: name,
                balance: 500,
                createdAt: DateTime(2026))
        ];
        Future<void> open() async {
          final form = AddTransactionScreen(
              key: UniqueKey(),
              owner: 'u',
              accounts: Stream.value(accounts),
              isDialog: width >= 900);
          await tester.pumpWidget(MaterialApp(
              theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
              home: width >= 900 ? Scaffold(body: form) : form));
          await tester.pumpAndSettle();
        }

        await open();
        if (width >= 900) {
          expect(find.byType(MovementKeypad), findsOneWidget);
          await tester.tap(find.text('5'));
          await tester.pumpAndSettle();
          expect(
              tester
                  .widget<TextField>(find.byType(TextField).first)
                  .controller!
                  .text,
              '5');
        } else {
          expect(find.byType(MovementKeypad), findsNothing);
        }
        final picker =
            find.byWidgetPredicate((w) => w is DropdownButton<String>);
        await tester.ensureVisible(picker);
        await tester.pumpAndSettle();
        await tester.tap(picker);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Nequi').last);
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('Fijar bolsillo'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Fijar bolsillo'));
        await tester.pumpAndSettle();
        await tester.pump(const Duration(seconds: 4));
        await tester.pumpAndSettle();
        await open();
        expect(tester.widget<DropdownButton<String>>(picker).value, 'Nequi');
        expect(find.text('Predeterminado'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
