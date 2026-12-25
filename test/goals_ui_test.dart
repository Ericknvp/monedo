import 'package:monedo/utils/money.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:monedo/models/goal.dart';
import 'package:monedo/services/goal_service.dart';
import 'package:monedo/services/transaction_service.dart';
import 'package:monedo/screens/goals_screen.dart';
import 'package:monedo/theme/app_theme.dart';
import 'package:monedo/utils/balance_visibility.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  late FakeFirebaseFirestore db;
  late GoalService service;
  setUp(() {
    db = FakeFirebaseFirestore();
    service = GoalService(db: db);
  });
  GoalModel goal(double saved) => GoalModel(
      id: '',
      userId: 'demo',
      title: 'Viaje por las montañas con un nombre muy largo',
      targetAmount: 1000,
      savedAmount: saved,
      createdAt: DateTime(2026, 12),
      deadline: DateTime(2027, 2, 10));
  test('La planificación respeta meses, centavos y fechas vencidas', () {
    expect(goal(290).progressLabel, "29 %");
    expect(goal(0).monthlyPlan(DateTime(2026, 12, 30), wholeUnits: true), 334);
    expect(goal(0).monthlyPlan(DateTime(2026, 12, 30)), 333.34);
    expect(goal(999.99).progressLabel, '99 %');
    expect(goal(1).monthlyPlan(DateTime(2027, 2, 11)), isNull);
    expect(goal(1).copyWith(clearDeadline: true).deadline, isNull);
  });
  test('Archivar conserva los datos y restaurar recupera la misma meta',
      () async {
    await service.addGoal(goal(0));
    final first = (await service.getGoals('demo').first).single;
    await service.deleteGoal(first.id);
    expect(await service.getGoals('demo').first, isEmpty);
    final stored =
        (await service.getGoals('demo', includeArchived: true).first).single;
    expect(stored.archived, isTrue);
    await service.restore(stored);
    final restored = (await service.getGoals('demo').first).single;
    expect(restored.id, first.id);
    expect(restored.deadline, first.deadline);
    await service.updateGoal(restored.copyWith(clearDeadline: true));
    expect((await service.getGoals('demo').first).single.deadline, isNull);
  });

  test('No sobreescribe una edición ajena ni acredita un aporte desactualizado',
      () async {
    await service.addGoal(goal(0));
    final original = (await service.getGoals('demo').first).single;
    await service.updateGoal(original.copyWith(title: 'Nombre actualizado'),
        original: original);
    await expectLater(
        service.updateGoal(original.copyWith(note: 'Vieja'),
            original: original),
        throwsA(isA<LedgerError>()));
    final id = await service.accounts
        .addAccount(userId: 'demo', name: 'Cuenta', initialBalance: 500);
    await service.addSavingsToGoal(goal: original, amount: 150, accountId: id);
    await expectLater(
        service.addSavingsToGoal(goal: original, amount: 150, accountId: id),
        throwsA(isA<LedgerError>()));
    expect(
        (await service.accounts.getAccounts('demo').first).single.balance, 350);
  });
  test(
      'Corregir bolsillo y compra conserva el historial y no deja deshacer dinero gastado',
      () async {
    final ledger = TransactionService(db: db);
    await service.addGoal(goal(0));
    Future<GoalModel> live() async =>
        (await service.getGoals('demo').first).single;
    final a = await service.accounts
        .addAccount(userId: 'demo', name: 'A', initialBalance: 400);
    final b = await service.accounts
        .addAccount(userId: 'demo', name: 'B', initialBalance: 500);
    await service.addSavingsToGoal(
        goal: await live(), amount: 150, accountId: a);
    final first = (await ledger.getTransactions('demo').first).single;
    await service.editOperation(
        goal: await live(), before: first, amount: 200, accountId: b);
    final edited = (await ledger.getTransactions('demo').first).single;
    expect(edited.id, first.id);
    expect((await db.collection('accounts').doc(a).get()).get('balance'), 400);
    expect((await db.collection('accounts').doc(b).get()).get('balance'), 300);
    await service.addSavingsToGoal(
        goal: await live(),
        amount: 100,
        accountId: null,
        operation: 'purchase');
    final buy = (await ledger.getTransactions('demo').first)
        .firstWhere((t) => t.operation == 'purchase');
    await service.editOperation(
        goal: await live(), before: buy, amount: 90, accountId: null);
    await expectLater(
        ledger.deleteTransaction(edited), throwsA(isA<LedgerError>()));
    expect((await live()).savedAmount, 110);
    expect((await db.collection('accounts').doc(b).get()).get('balance'), 300);
    expect((await ledger.getTransactions('demo').first).length, 2);
  });
  for (final width in [320, 390, 900, 1440]) {
    testWidgets('Crear, consultar y usar ahorros a $width', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width.toDouble(), 720);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      AppTheme.isDarkNotifier.value = width == 390;
      addTearDown(() => AppTheme.isDarkNotifier.value = false);
      addTearDown(() => BalanceVisibility.hiddenNotifier.value = false);
      await tester.pumpWidget(MaterialApp(
          theme: width == 390 ? AppTheme.darkTheme : AppTheme.lightTheme,
          home: Scaffold(
              body: GoalsScreen(
                  userId: 'demo',
                  service: service,
                  transactions: TransactionService(db: db)))));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Crear meta'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'Viaje');
      await tester.enterText(find.byType(TextField).at(1), '1000');
      if (width < 900) {
        tester.view.viewInsets = const FakeViewPadding(bottom: 290);
        addTearDown(tester.view.resetViewInsets);
        await tester.pumpAndSettle();
      }
      await tester.tap(find.text('Crear meta').last);
      await tester.pumpAndSettle();
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      expect(find.text('Aportar'), findsOneWidget);
      await service.accounts
          .addAccount(userId: 'demo', name: 'Efectivo', initialBalance: 900);
      await tester.ensureVisible(find.text('Aportar'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Aportar'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('25 %'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byType(DropdownButton<String>).first);
      await tester.tap(find.byType(DropdownButton<String>).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Efectivo').last);
      await tester.pumpAndSettle();
      expect(find.textContaining('Saldo del bolsillo después'), findsOneWidget);
      await tester.ensureVisible(find.text('Aportar').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Aportar').last);
      await tester.pumpAndSettle();
      expect((await service.accounts.getAccounts('demo').first).single.balance,
          650);
      expect((await service.getGoals('demo').first).single.savedAmount, 250);
      await tester.ensureVisible(find.text('Ver detalle'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ver detalle'));
      await tester.pumpAndSettle();
      expect(find.text('Historial'), findsOneWidget);
      await tester.ensureVisible(find.text('Aporte').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Aporte').last);
      await tester.pumpAndSettle();
      expect(find.text('Detalle del movimiento'), findsOneWidget);
      await tester.ensureVisible(find.text('Editar'));
      await tester.tap(find.text('Editar'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '200');
      await tester.ensureVisible(find.text('Guardar cambios'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Guardar cambios'));
      await tester.pumpAndSettle();
      expect((await service.accounts.getAccounts('demo').first).single.balance,
          700);
      expect((await service.getGoals('demo').first).single.savedAmount, 200);
      await tester.ensureVisible(find.text('Aporte').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Aporte').last);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Deshacer'));
      await tester.tap(find.text('Deshacer'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Deshacer').last);
      await tester.pumpAndSettle();
      expect((await service.accounts.getAccounts('demo').first).single.balance,
          900);
      expect((await service.getGoals('demo').first).single.savedAmount, 0);
      await tester.tap(find.byTooltip('Cerrar').last);
      await tester.pumpAndSettle();
      await service.addGoal(goal(1000));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Completadas'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Usar ahorro'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Usar ahorro'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('50 %'));
      await tester.pumpAndSettle();
      expect(find.text('Saldo tras el movimiento'), findsOneWidget);
      await tester.ensureVisible(find.text('Registrar compra').last);
      await tester.tap(find.text('Registrar compra').last);
      await tester.pumpAndSettle();
      expect(
          (await service.getGoals('demo').first)
              .any((g) => g.savedAmount == 500),
          isTrue);
      BalanceVisibility.hiddenNotifier.value = true;
      await tester.pumpAndSettle();
      expect(find.text(BalanceVisibility.mask), findsWidgets);
      expect(tester.takeException(), isNull);
    });
  }
}
