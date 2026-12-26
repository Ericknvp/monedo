import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/transaction.dart';
import '../models/goal.dart';
import '../utils/money.dart';

class TransactionService {
  final FirebaseFirestore _firestore;
  TransactionService({FirebaseFirestore? db})
      : _firestore = db ?? FirebaseFirestore.instance;
  CollectionReference<Map<String, dynamic>> get _transactions =>
      _firestore.collection('transactions');

  Future<TransactionModel> addTransaction(TransactionModel item) async {
    late String id;
    await _firestore.runTransaction(
        (tr) => stage(tr, after: item, onCreated: (value) => id = value));
    return TransactionModel.fromMap(item.toMap(), id);
  }

  // Las lecturas preceden a todas las escrituras, incluido el cursor recurrente.
  Future<void> stage(Transaction tr,
      {void Function(String)? onCreated,
      TransactionModel? before,
      TransactionModel? after,
      GoalModel? expectedGoal}) async {
    final item = after ?? before!;
    if (after != null &&
        (cents(after.amount) <= 0 ||
            (after.accountId == null && after.kind != MovementKind.purchase))) {
      throw const LedgerError('Revisa el monto y el bolsillo.');
    }
    final correctingGoal = expectedGoal != null &&
        before != null &&
        after != null &&
        before.goalId == expectedGoal.id &&
        after.goalId == expectedGoal.id &&
        before.kind == after.kind &&
        before.isIncome == after.isIncome &&
        [MovementKind.saving, MovementKind.purchase, MovementKind.withdrawal]
            .contains(before.kind);
    if (before != null &&
        after != null &&
        ((!correctingGoal && (!before.editable || !after.editable)) ||
            before.id != after.id ||
            before.userId != after.userId)) {
      throw const LedgerError('Este movimiento no admite edición directa.');
    }
    final ref =
        before == null ? _transactions.doc() : _transactions.doc(before.id);
    if (before != null) {
      final snap = await tr.get(ref);
      if (!snap.exists) {
        if (after != null)
          throw const LedgerError('Este movimiento ya no existe.');
        return;
      }
      final actual = TransactionModel.fromMap(snap.data()!, snap.id);
      final expected = before.toMap();
      if (actual
          .toMap()
          .entries
          .any((entry) => expected[entry.key] != entry.value)) {
        throw const LedgerError('El movimiento cambió. Vuelve a abrirlo.');
      }
    }
    final deltas = <String, int>{};
    int goalDelta = 0;
    void apply(TransactionModel t, int direction) {
      final amount = cents(t.amount) * direction;
      final id = t.accountId;
      if (id != null)
        deltas[id] = (deltas[id] ?? 0) + (t.isIncome ? amount : -amount);
      if (t.isTransfer) {
        final dest = t.transferAccountId;
        if (dest == null || dest == id)
          throw const LedgerError('Revisa los bolsillos de la transferencia.');
        deltas[dest] = (deltas[dest] ?? 0) + amount;
      }
      if (t.goalId != null)
        goalDelta += t.kind == MovementKind.saving ? amount : -amount;
    }

    if (before != null) apply(before, -1);
    if (after != null) apply(after, 1);
    final balances = <DocumentReference<Map<String, dynamic>>, double>{};
    for (final entry in deltas.entries) {
      final account = _firestore.collection('accounts').doc(entry.key);
      final data = (await tr.get(account)).data();
      if (data == null ||
          data['userId'] != item.userId ||
          data['archived'] == true)
        throw const LedgerError(
            'El bolsillo ya no está disponible. Restáuralo antes de continuar.');
      final balance = cents(data['balance'] as num) + entry.value;
      if (balance < 0 &&
          entry.value < 0 &&
          (before?.isTransfer == true ||
              before?.kind == MovementKind.withdrawal)) {
        throw const LedgerError(
            'Saldo insuficiente para deshacer esta operación.');
      }
      if (after?.kind == MovementKind.saving && entry.value < 0 && balance < 0)
        throw const LedgerError('Saldo insuficiente para ahorrar.');
      balances[account] = units(balance);
    }
    if (item.goalId != null) {
      final goal = _firestore.collection('goals').doc(item.goalId);
      final data = (await tr.get(goal)).data();
      if (data == null ||
          data['archived'] == true ||
          data['userId'] != item.userId)
        throw const LedgerError('La meta ya no está disponible.');
      final current = cents(data['savedAmount'] as num);
      if (expectedGoal != null &&
          (expectedGoal.id != item.goalId ||
              expectedGoal.userId != item.userId ||
              current != cents(expectedGoal.savedAmount) ||
              cents(data['targetAmount'] as num) !=
                  cents(expectedGoal.targetAmount))) {
        throw const LedgerError(
            'El saldo o el objetivo cambió. Vuelve a abrir el formulario para ver los valores actuales.');
      }
      final total = current + goalDelta;
      if (total < 0)
        throw const LedgerError(
            'La meta no tiene suficiente dinero disponible.');
      if (goalDelta > 0 && total > cents(data['targetAmount'] as num))
        throw const LedgerError('El importe supera lo que falta para la meta.');
      tr.update(goal, {'savedAmount': units(total)});
    }
    for (final entry in balances.entries) {
      tr.update(entry.key, {'balance': entry.value});
    }
    if (after == null) {
      tr.delete(ref);
    } else if (before == null) {
      tr.set(ref, after.toMap());
      onCreated?.call(ref.id);
    } else {
      tr.update(ref, after.toMap());
    }
  }

  // ---- Obtiene todas las transacciones de un usuario ----
  Stream<List<TransactionModel>> getTransactions(String userId) {
    return _transactions
        .where('userId', isEqualTo: userId)
        .snapshots()
        .map((snapshot) {
      // Un movimiento malformado no puede dejar el listado en blanco:
      // se salta ese documento y se muestran los demas. Antes, un solo
      // documento con un campo raro (por ejemplo, una fecha que no se
      // puede parsear) hacia fallar el stream entero y el usuario se
      // quedaba sin ver ni un solo movimiento.
      final list = <TransactionModel>[];
      for (final doc in snapshot.docs) {
        try {
          list.add(TransactionModel.fromMap(
            doc.data(),
            doc.id,
          ));
        } catch (_) {
          // Documento ilegible: se ignora en lugar de romper la lista.
        }
      }
      list.sort((a, b) => b.date.compareTo(a.date));
      return list;
    });
  }

  // ---- Obtiene transacciones de un mes específico ----
  Stream<List<TransactionModel>> getTransactionsByMonth(
      String userId, int year, int month) {
    return getTransactions(userId).map((transactions) {
      return transactions.where((t) {
        return t.date.year == year && t.date.month == month;
      }).toList();
    });
  }

  // ---- Obtiene el historial de aportes de una meta de ahorro ----
  Stream<List<TransactionModel>> getGoalContributions(
      String userId, String goalId) {
    return getTransactions(userId).map((transactions) =>
        transactions.where((t) => t.goalId == goalId).toList());
  }

  // ---- Obtiene transacciones dentro de un rango [start, end) ----
  Stream<List<TransactionModel>> getTransactionsByDateRange(
      String userId, DateTime start, DateTime end) {
    return getTransactions(userId).map((transactions) {
      return transactions
          .where((t) => !t.date.isBefore(start) && t.date.isBefore(end))
          .toList();
    });
  }

  // ---- Agrupa ingresos y gastos por día para gráficas de barras diarias ----
  // [start] es el primer día del rango; se generan [days] cubetas consecutivas
  // (incluso sin movimientos) para que la gráfica siempre tenga el mismo ancho.
  Map<DateTime, Map<String, double>> getDailyTotals(
      List<TransactionModel> transactions, DateTime start, int days) {
    final result = <DateTime, Map<String, double>>{};
    for (var i = 0; i < days; i++) {
      result[DateTime(start.year, start.month, start.day + i)] = {
        'income': 0.0,
        'expenses': 0.0,
      };
    }
    for (var t
        in transactions.where((t) => t.countsAsIncome || t.countsAsExpense)) {
      final day = DateTime(t.date.year, t.date.month, t.date.day);
      final bucket = result[day];
      if (bucket == null) continue;
      final key = t.countsAsIncome ? 'income' : 'expenses';
      bucket[key] = units(cents(bucket[key] ?? 0) + cents(t.amount));
    }
    return result;
  }

  // ---- Edita una transacción existente y corrige el saldo del/los bolsillo(s) ----

  Future<void> updateTransaction(
          TransactionModel oldTransaction, TransactionModel newTransaction) =>
      _firestore.runTransaction(
          (tr) => stage(tr, before: oldTransaction, after: newTransaction));
  Future<void> deleteTransaction(TransactionModel transaction) =>
      _firestore.runTransaction((tr) => stage(tr, before: transaction));
  double calculateBalance(List<TransactionModel> items) =>
      units(cents(calculateIncome(items)) - cents(calculateExpenses(items)));
  double calculateIncome(List<TransactionModel> items) =>
      moneyTotal(items.where((t) => t.countsAsIncome).map((t) => t.amount));
  double calculateExpenses(List<TransactionModel> items) =>
      moneyTotal(items.where((t) => t.countsAsExpense).map((t) => t.amount));
  Map<String, double> getExpensesByCategory(List<TransactionModel> items) {
    final totals = <String, double>{};
    for (final t in items.where((t) => t.countsAsExpense)) {
      totals[t.category] =
          units(cents(totals[t.category] ?? 0) + cents(t.amount));
    }
    return totals;
  }
}
