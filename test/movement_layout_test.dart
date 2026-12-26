import 'package:monedo/widgets/app_text_field.dart';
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
        void checkAlignment() {
          if (width < 900) return;
          Rect field(IconData icon) => tester.getRect(find
              .byWidgetPredicate((w) => w is AppFieldShell && w.icon == icon));
          final date = field(Icons.calendar_today_outlined);
          final account = field(Icons.account_balance_wallet_outlined);
          expect(date.top, closeTo(account.top, .01));
          expect(date.bottom, closeTo(account.bottom, .01));
        }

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
        checkAlignment();
        if (width >= 900) {
          expect(find.byType(MovementKeypad), findsOneWidget);
          await tester.tap(find.text('Ingreso'));
          await tester.pumpAndSettle();
          expect(find.text('Bolsillo de destino'), findsOneWidget);
          checkAlignment();
          await tester.tap(find.text('Gasto'));
          await tester.pumpAndSettle();
          checkAlignment();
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
        checkAlignment();
        await tester.ensureVisible(find.text('Fijar bolsillo'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Fijar bolsillo'));
        await tester.pumpAndSettle();
        await tester.pump(const Duration(seconds: 4));
        await tester.pumpAndSettle();
        await open();
        checkAlignment();
        expect(tester.widget<DropdownButton<String>>(picker).value, 'Nequi');
        expect(find.text('Predeterminado'), findsOneWidget);
        final repeat = find.text('Repetir gasto');
        await tester.ensureVisible(repeat);
        await tester.pumpAndSettle();
        await tester.tap(repeat);
        await tester.pumpAndSettle();
        expect(find.text('Repetir cada'), findsOneWidget);
        expect(find.text('Fecha de inicio'), findsOneWidget);
        expect(find.text('Programar movimiento'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
