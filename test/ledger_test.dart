import 'package:monedo/services/ledger_audit_service.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monedo/models/transaction.dart';
import 'package:monedo/models/recurring_transaction.dart';
import 'package:monedo/services/transaction_service.dart';
import 'package:monedo/services/recurring_transaction_service.dart';
import 'package:monedo/services/account_service.dart';
import 'package:monedo/utils/recurrence_calendar.dart';
import 'package:monedo/utils/money.dart';

void main() {
  late FakeFirebaseFirestore db;
  late TransactionService ledger;
  late RecurringTransactionService recurring;
  final start = DateTime(2024, 1, 24);
  TransactionModel item(double amount,
          {String? goal,
          String? operation,
          String? account = 'a',
          String id = '',
          bool income = false}) =>
      TransactionModel(
          id: id,
          userId: 'u',
          title: 'test',
          amount: amount,
          category: 'Otros',
          isIncome: income,
          date: start,
          goalId: goal,
          operation: operation,
          accountId: account);
  RecurringTransactionModel rule(
          {RecurrenceFrequency frequency = RecurrenceFrequency.daily,
          int? day,
          DateTime? end}) =>
      RecurringTransactionModel(
          id: '',
          userId: 'u',
          title: 'Rent',
          amount: 1,
          category: 'Otros',
          isIncome: false,
          accountId: 'a',
          frequency: frequency,
          dayOfMonth: day,
          interval: 1,
          startDate: start,
          endDate: end);
  Future<num> balance([String id = 'a']) async =>
      (await db.collection('accounts').doc(id).get()).get('balance') as num;
  Future<num> saved() async =>
      (await db.collection('goals').doc('g').get()).get('savedAmount') as num;
  Future<List<TransactionModel>> items() => ledger.getTransactions('u').first;
  setUp(() async {
    db = FakeFirebaseFirestore();
    ledger = TransactionService(db: db);
    recurring = RecurringTransactionService(firestore: db, notify: false);
    for (final id in ['a', 'b']) {
      await db.collection('accounts').doc(id).set({
        'userId': 'u',
        'name': id,
        'balance': 1000.0,
        'createdAt': start.toIso8601String()
      });
    }
    await db
        .collection('goals')
        .doc('g')
        .set({'userId': 'u', 'savedAmount': 0.0, 'targetAmount': 250.0});
  });
  test('Deshacer restaura el saldo y conserva movimientos similares', () async {
    final original = await balance();
    final first = await ledger.addTransaction(item(20));
    final second = await ledger.addTransaction(item(20));
    expect(first.id, isNot(second.id));
    await ledger.deleteTransaction(second);
    expect(await balance(), original - 20);
    await ledger.deleteTransaction(first);
    expect(await balance(), original);
  });
  test('Mover un gasto y eliminarlo dos veces solo revierte una vez', () async {
    await ledger.addTransaction(item(20));
    final original = (await items()).single;
    final moved = item(35, account: 'b', id: original.id);
    await ledger.updateTransaction(original, moved);
    expect(await balance(), 1000);
    expect(await balance('b'), 965);
    await expectLater(
        ledger.deleteTransaction(original), throwsA(isA<LedgerError>()));
    await ledger.deleteTransaction(moved);
    await ledger.deleteTransaction(moved);
    expect(await balance('b'), 1000);
    expect(await items(), isEmpty);
  });
  test('Una meta mueve dinero y la compra es el único gasto', () async {
    await ledger.addTransaction(item(200, goal: 'g'));
    expect(await saved(), 200);
    expect(await balance(), 800);
    await expectLater(ledger.addTransaction(item(60, goal: 'g')),
        throwsA(isA<LedgerError>()));
    final first = (await items()).single;
    await expectLater(
        ledger.updateTransaction(first, item(200, id: first.id, income: true)),
        throwsA(isA<LedgerError>()));
    await ledger.addTransaction(
        item(50, goal: 'g', operation: 'withdrawal', income: true));
    await ledger.addTransaction(
        item(100, goal: 'g', operation: 'purchase', account: null));
    expect(await saved(), 50);
    expect(await balance(), 850);
    expect(ledger.calculateIncome(await items()), 0);
    expect(ledger.calculateExpenses(await items()), 100);
    await expectLater(
        ledger.deleteTransaction(first), throwsA(isA<LedgerError>()));
    expect(await saved(), 50);
    expect(await balance(), 850);
  });
  test('Un bolsillo archivado no recibe movimientos parciales', () async {
    await db.collection('accounts').doc('a').update({'archived': true});
    await expectLater(ledger.addTransaction(item(25, goal: 'g')),
        throwsA(isA<LedgerError>()));
    expect(await items(), isEmpty);
    expect(await saved(), 0);
  });
  test(
      'Los ajustes se registran sin inflar los ingresos y rechazan datos obsoletos',
      () async {
    final accounts = AccountService(db: db);
    final a =
        (await accounts.getAccounts('u').first).firstWhere((a) => a.id == 'a');
    await accounts.editAccount(a, 'a', 1100);
    await expectLater(
        accounts.editAccount(a, 'a', 1200), throwsA(isA<LedgerError>()));
    expect(await balance(), 1100);
    expect(ledger.calculateIncome(await items()), 0);
  });
  test('Las fechas no retroceden y el día 31 sobrevive a febrero', () {
    final monthly = rule(frequency: RecurrenceFrequency.monthly, day: 5);
    expect(occurrenceFor(monthly, 0), DateTime(2024, 2, 5));
    final last = rule(frequency: RecurrenceFrequency.monthly, day: 31);
    expect(occurrenceFor(last, 1), DateTime(2024, 2, 29));
    expect(occurrenceFor(last, 2), DateTime(2024, 3, 31));
    expect(
        occurrenceFor(rule(frequency: RecurrenceFrequency.yearly, day: 1), 0),
        DateTime(2025, 1, 1));
  });
  test('Después del día 366 se continúa sin repetir el historial', () {
    final cursor = DateTime(2025, 1, 24);
    expect(
        dueDates(
            rule().copyWith(lastGeneratedDate: cursor), DateTime(2025, 1, 26)),
        [DateTime(2025, 1, 25), DateTime(2025, 1, 26)]);
  });
  test(
      'Reintentar desde un cursor obsoleto no duplica cargos y el fin es inclusivo',
      () async {
    final saved =
        await recurring.addRule(rule(end: DateTime(2024, 1, 26)), now: start);
    for (var n = 0; n < 2; n++) {
      await recurring.generateForRule(saved, now: DateTime(2024, 2, 10));
    }
    expect((await items()).length, 3);
    expect(await balance(), 997);
  });
  test('Los centavos se acumulan sin residuos', () {
    expect(ledger.calculateExpenses([item(.1), item(.2)]), .3);
  });

  test('La migración no vuelve a cobrar una compra de meta', () async {
    final empty = FakeFirebaseFirestore();
    final ref = await empty
        .collection('transactions')
        .add(item(80, operation: 'purchase', goal: 'g', account: null).toMap());
    await empty.collection('transactions').add(item(5, account: null).toMap());
    final id = await AccountService(db: empty)
        .addAccount(userId: 'u', name: 'Caja', initialBalance: 100);
    expect(
        (await empty.collection('accounts').doc(id).get()).get('balance'), 95);
    expect((await ref.get()).data()!['accountId'], isNull);
  });
  test('El diagnóstico detecta duplicados y desfases sin modificar datos',
      () async {
    final audit = LedgerAuditService(firestore: db);
    expect(await audit.check('u'), isEmpty);
    for (var i = 0; i < 2; i++) {
      await db
          .collection('transactions')
          .add({...item(2, goal: 'g').toMap(), 'recurringId': 'r'});
    }
    expect(await audit.check('u'), hasLength(2));
    expect(await audit.check('otro'), isEmpty);
    expect(await saved(), 0);
    expect(await items(), hasLength(2));
  });

  test('Deshacer una transferencia exige fondos y no deja cambios parciales',
      () async {
    final service = AccountService(db: db);
    Future<void> move(String uid) => service.transferBetweenAccounts(
        userId: uid, fromAccountId: 'a', toAccountId: 'b', amount: 80);
    await expectLater(move('otro'), throwsA(isA<LedgerError>()));
    await move('u');
    final transfer = (await items()).single;
    expect(await balance(), 920);
    expect(await balance('b'), 1080);
    await ledger.addTransaction(item(1050, account: 'b'));
    await expectLater(
        ledger.deleteTransaction(transfer), throwsA(isA<LedgerError>()));
    expect(await balance(), 920);
    expect(await balance('b'), 30);
    await ledger
        .deleteTransaction((await items()).firstWhere((t) => !t.isTransfer));
    await ledger.deleteTransaction(transfer);
    expect(await balance(), 1000);
    expect(await balance('b'), 1000);
  });

  test('Abrir y reanudar el día del vencimiento cobra una sola vez', () async {
    final due = DateTime(2024, 1, 24);
    final scheduled = await recurring.addRule(
        rule(frequency: RecurrenceFrequency.monthly, day: 24),
        now: DateTime(2024, 1, 23));
    expect(await items(), isEmpty);
    await recurring.generateDueTransactions('u', now: due);
    final second = RecurringTransactionService(firestore: db, notify: false);
    await second.generateForRule(scheduled, now: DateTime(2024, 1, 24, 23, 59));
    await second.generateDueTransactions('u', now: due);
    expect((await items()).single.recurringId, scheduled.id);
    expect(await balance(), 999);
  });
}
