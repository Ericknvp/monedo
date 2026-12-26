import 'package:monedo/models/transaction.dart';
import 'package:monedo/widgets/budget_editor.dart';
import 'dart:async';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:monedo/screens/transactions_screen.dart';
import 'package:monedo/services/transaction_service.dart';
import 'package:monedo/widgets/section_navigation.dart';
import 'package:monedo/widgets/session_transition.dart';
import 'package:monedo/theme/app_theme.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  test(
      'Las plantillas no arrastran vínculos, fechas, notas ni operaciones especiales',
      () {
    TransactionModel sample(
            {String? recurring,
            String? goal,
            bool transfer = false,
            String? operation}) =>
        TransactionModel(
            id: 'id',
            userId: 'a',
            title: 'Pase',
            category: 'Bus',
            amount: 40,
            isIncome: false,
            date: DateTime(2025),
            accountId: 'old',
            note: 'Privada',
            recurringId: recurring,
            goalId: goal,
            isTransfer: transfer,
            operation: operation);
    expect(sample().template,
        (title: 'Pase', category: 'Bus', amount: 40.0, income: false));
    for (final item in [
      sample(recurring: 'a'),
      sample(goal: 'b'),
      sample(transfer: true),
      sample(operation: 'adjustment')
    ]) {
      expect(item.template, isNull);
    }
  });
  for (final width in [320, 390, 1024]) {
    testWidgets('Movimientos, búsqueda, filtros y navegación a $width',
        (tester) async {
      await tester.binding.setSurfaceSize(Size(width.toDouble(), 740));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final db = FakeFirebaseFirestore();
      for (var i = 0; i < 14; i++) {
        await db.collection('transactions').doc('id$i').set({
          'userId': 'u',
          'title': 'Movimiento largo para probar el ancho $i',
          'date': DateTime(2026, 1, i + 1).toIso8601String(),
          'amount': 123456789012.25,
          'category': 'Comida',
          'isIncome': false,
          'accountId': 'a'
        });
      }
      var index = 1;
      await tester.pumpWidget(MaterialApp(
          theme: width == 390 ? AppTheme.darkTheme : AppTheme.lightTheme,
          home: Scaffold(
              body: TransactionsScreen(
                  service: TransactionService(db: db),
                  userId: 'u',
                  accounts: Stream.value([])),
              bottomNavigationBar:
                  SectionBar(index: index, select: (i) => index = i))));
      await tester.pumpAndSettle();
      expect(find.text('14 movimientos'), findsOneWidget);
      await tester.tap(find.byTooltip('Filtros'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Transferencias'));
      await tester.pumpAndSettle();
      expect(find.text('No hay coincidencias'), findsOneWidget);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Limpiar'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'COMIDA áNcho');
      await tester.pumpAndSettle();
      expect(find.text('14 movimientos'), findsOneWidget);
      await tester.tap(find.text('Metas'));
      expect(index, 3);
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets('Sesión inicial, acceso y salida sin repetir eventos',
      (tester) async {
    final sessions = StreamController<String?>();
    addTearDown(sessions.close);
    await tester.pumpWidget(MaterialApp(
        home: SessionTransition(
            sessions: sessions.stream, child: const Scaffold())));
    sessions.add(null);
    await tester.pump();
    expect(find.text('Hasta pronto'), findsNothing);
    sessions.add('id');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
    expect(find.text('Monedo'), findsNothing);
    expect(find.byType(Image), findsNothing);
    await tester.pumpAndSettle();
    sessions.add('id');
    await tester.pump();
    expect(find.text('Monedo'), findsNothing);
    sessions.add(null);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 180));
    expect(find.text('Hasta pronto'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.text('Hasta pronto'), findsNothing);
  });

  testWidgets(
      'El presupuesto explica el error y deja guardar con teclado abierto',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 530));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    tester.view.viewInsets = const FakeViewPadding(bottom: 260);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpWidget(MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
            body: Builder(
                builder: (context) => TextButton(
                    onPressed: () => showBudgetEditor(context,
                        userId: 'u',
                        category: 'Alimentación y compras de la semana'),
                    child: const Text('Abrir'))))));
    await tester.tap(find.text('Abrir'));
    await tester.pumpAndSettle();
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.text('Escribe un límite mayor que cero.'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '250');
    await tester.pumpAndSettle();
    expect(find.text('Escribe un límite mayor que cero.'), findsNothing);
    await tester.ensureVisible(find.text('Guardar'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
