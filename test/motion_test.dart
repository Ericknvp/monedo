import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:monedo/widgets/quick_actions.dart';
import 'package:monedo/widgets/undo_toast.dart';
import 'package:monedo/widgets/section_stack.dart';
import 'package:monedo/utils/motion_preferences.dart';
import 'package:monedo/theme/app_theme.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  testWidgets('Deshacer conserva el plazo completo con movimiento reducido',
      (tester) async {
    tester.binding.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(
        tester.binding.platformDispatcher.clearAccessibilityFeaturesTestValue);
    var confirmed = 0, undo = 0;
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Builder(
                builder: (context) => TextButton(
                    onPressed: () => showUndoToast(context,
                            message: 'Pendiente', onConfirmed: () async {
                          confirmed++;
                        }, onUndo: () {
                          undo++;
                        }),
                    child: const Text('Quitar'))))));
    await tester.tap(find.text('Quitar'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 3600));
    expect(confirmed, 0);
    await tester.tap(find.text('DESHACER'));
    await tester.pumpAndSettle();
    expect(undo, 1);
    expect(confirmed, 0);
    await tester.tap(find.text('Quitar'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(confirmed, 1);
  });
  testWidgets(
      'Cambiar de sección conserva el borrador y respeta la opción local',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    addTearDown(() => MotionPreferences.reduced.value = false);
    Widget build(int i) => MaterialApp(
        home: MotionPreferences(
            child: Scaffold(
                body: SectionStack(
                    index: i, children: const [TextField(), Text('Otra')]))));
    await tester.pumpWidget(build(0));
    await tester.enterText(find.byType(TextField), 'borrador');
    await tester.pumpWidget(build(1));
    await tester.pumpAndSettle();
    expect(find.text('Otra'), findsOneWidget);
    await MotionPreferences.setReduced(true);
    await tester.pumpWidget(build(0));
    expect(find.text('borrador'), findsOneWidget);
    expect(
        MediaQuery.disableAnimationsOf(tester.element(find.byType(TextField))),
        isTrue);
  });
  for (final width in [320, 1200]) {
    testWidgets('Acciones rápidas a $width con teclado y toque',
        (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width.toDouble(), 650);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      var value = 0;
      await tester.pumpWidget(MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(body: Builder(builder: (context) {
            void open() => showQuickActions(context, [
                  QuickAction(Icons.add, 'Gasto', () => value = 1),
                  QuickAction(Icons.add, 'Categoría', () => value = 2)
                ]);
            return QuickActionShortcuts(
                open: open,
                child:
                    IconButton(onPressed: open, icon: const Icon(Icons.bolt)));
          }))));
      await tester.pumpAndSettle();
      if (width > 900) {
        await tester.sendKeyEvent(LogicalKeyboardKey.f2);
      } else {
        await tester.tap(find.byIcon(Icons.bolt));
      }
      await tester.pumpAndSettle();
      expect(find.text('Acciones rápidas'), findsOneWidget);
      if (width > 900) {
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.pumpAndSettle();
        await tester.testTextInput.receiveAction(TextInputAction.search);
      } else {
        await tester.enterText(find.byType(TextField), 'categoria');
        await tester.pumpAndSettle();
        expect(find.text('Gasto'), findsNothing);
        await tester.tap(find.text('Categoría'));
      }
      await tester.pumpAndSettle();
      expect(value, 2);
      expect(tester.takeException(), isNull);
    });
  }
}
