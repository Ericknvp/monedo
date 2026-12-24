import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import '../models/recurring_transaction.dart';
import '../models/transaction.dart';
import '../utils/money.dart';
import '../utils/recurrence_calendar.dart';
import '../utils/currency_formatter.dart';
import 'budget_alert_service.dart';
import 'notification_service.dart';

class RecurringTransactionService {
  final FirebaseFirestore db;
  final bool notify;
  RecurringTransactionService(
      {FirebaseFirestore? firestore, this.notify = true})
      : db = firestore ?? FirebaseFirestore.instance;
  CollectionReference<Map<String, dynamic>> get _rules =>
      db.collection('recurringTransactions');
  Stream<List<RecurringTransactionModel>> getRules(String uid) =>
      _rules.where('userId', isEqualTo: uid).snapshots().map((snap) {
        final rules = <RecurringTransactionModel>[];
        for (final doc in snap.docs) {
          try {
            rules.add(RecurringTransactionModel.fromMap(doc.data(), doc.id));
          } catch (_) {
            continue;
          }
        }
        return rules..sort((a, b) => b.startDate.compareTo(a.startDate));
      });
  Future<void> deleteRule(String id) => _rules.doc(id).delete();
  void _validate(RecurringTransactionModel rule) {
    if (rule.accountId == null ||
        rule.interval < 1 ||
        cents(rule.amount) <= 0 ||
        rule.endDate != null &&
            calendarDate(rule.endDate!).isBefore(calendarDate(rule.startDate)))
      throw const LedgerError('Revisa el bolsillo, el importe y las fechas.');
  }

  Future<RecurringTransactionModel> addRule(RecurringTransactionModel rule,
      {DateTime? now}) async {
    _validate(rule);
    final ref = _rules.doc();
    final created = RecurringTransactionModel.fromMap(rule.toMap(), ref.id);
    await _process(created, now ?? DateTime.now(), create: true);
    return created;
  }

  Future<void> updateRule(RecurringTransactionModel rule) async {
    _validate(rule);
    await db.runTransaction((tr) async {
      final ref = _rules.doc(rule.id);
      final live = (await tr.get(ref)).data()!;
      final pocket =
          (await tr.get(db.collection('accounts').doc(rule.accountId!))).data();
      if (pocket == null ||
          pocket['archived'] == true ||
          pocket['userId'] != rule.userId)
        throw const LedgerError('Selecciona un bolsillo activo.');
      final updates = rule.toMap()..remove('lastGeneratedDate');
      if (live['paused'] == true && !rule.paused) {
        updates['lastGeneratedDate'] =
            calendarDate(DateTime.now()).toIso8601String();
      }
      tr.update(ref, updates);
    });
  }

  Future<void> generateForRule(RecurringTransactionModel rule,
          {DateTime? now}) =>
      _process(rule, now ?? DateTime.now());
  Future<void> _process(RecurringTransactionModel seed, DateTime now,
      {bool create = false}) async {
    final ref = _rules.doc(seed.id);
    final today = calendarDate(now);
    var initial = create;
    do {
      late final (RecurringTransactionModel, List<DateTime>) result;
      try {
        result = await db
            .runTransaction<(RecurringTransactionModel, List<DateTime>)>(
                (tr) async {
          final rule = initial
              ? seed
              : RecurringTransactionModel.fromMap(
                  (await tr.get(ref)).data()!, ref.id);
          _validate(rule);
          final dates = dueDates(rule, today);
          if (dates.isEmpty && !initial) return (rule, dates);
          final account = db.collection('accounts').doc(rule.accountId!);
          final data = (await tr.get(account)).data();
          if (data == null ||
              data['archived'] == true ||
              data['userId'] != rule.userId) {
            if (initial)
              throw const LedgerError('Selecciona un bolsillo activo.');
            tr.update(ref, {'paused': true});
            return (rule, <DateTime>[]);
          }
          for (final day in dates) {
            final item = TransactionModel(
                id: '',
                userId: rule.userId,
                title: rule.title,
                amount: rule.amount,
                category: rule.category,
                isIncome: rule.isIncome,
                date: day,
                note: rule.note,
                accountId: rule.accountId,
                recurringId: rule.id);
            tr.set(db.collection('transactions').doc(), item.toMap());
          }
          if (dates.isNotEmpty) {
            final delta =
                cents(rule.amount) * dates.length * (rule.isIncome ? 1 : -1);
            tr.update(account,
                {'balance': units(cents(data['balance'] as num) + delta)});
          }
          final cursor = dates.isEmpty ? rule.lastGeneratedDate : dates.last;
          if (initial) {
            tr.set(ref, rule.copyWith(lastGeneratedDate: cursor).toMap());
          } else {
            tr.update(ref, {'lastGeneratedDate': cursor!.toIso8601String()});
          }
          return (rule, dates);
        });
      } on FirebaseException {
        // Una regla ya creada continuará desde el último lote confirmado.
        if (initial || !create) rethrow;
        return;
      }
      initial = false;
      final (rule, dates) = result;
      if (dates.contains(today) && notify && !kIsWeb) {
        try {
          if (!rule.isIncome)
            await BudgetAlertService().checkAfterExpense(
                userId: rule.userId, category: rule.category, date: today);
          await NotificationService().showNow(
              key: 'recurring_${rule.id}_${today.toIso8601String()}',
              title: rule.isIncome
                  ? 'Ingreso recurrente registrado'
                  : 'Gasto recurrente registrado',
              body: '${rule.title} · ${CurrencyFormatter.format(rule.amount)}');
        } catch (_) {/* La operación ya se confirmó. */}
      }
      if (dates.length < 100) return;
    } while (true);
  }

  Future<void> generateDueTransactions(String userId, {DateTime? now}) async {
    final when = now ?? DateTime.now();
    final rules = await getRules(userId).first;
    for (final rule in rules) {
      try {
        if (!rule.paused && dueDates(rule, when, limit: 1).isNotEmpty)
          await generateForRule(rule, now: when);
      } catch (_) {
        continue;
      }
    }
  }
}
