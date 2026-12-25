import 'account_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../utils/money.dart';
import '../models/goal.dart';
import '../models/transaction.dart';
import 'goal_milestone_service.dart';
import 'transaction_service.dart';

class GoalService {
  GoalService({FirebaseFirestore? db})
      : _firestore = db ?? FirebaseFirestore.instance,
        _transactionService = TransactionService(db: db);
  final FirebaseFirestore _firestore;
  late final accounts = AccountService(db: _firestore);
  final TransactionService _transactionService;
  final GoalMilestoneService _milestoneService = GoalMilestoneService();

  CollectionReference get _goals => _firestore.collection('goals');

  // ---- Crea una nueva meta ----
  Future<void> addGoal(GoalModel goal) async {
    if (goal.title.trim().isEmpty ||
        cents(goal.targetAmount) <= 0 ||
        goal.savedAmount < 0 ||
        cents(goal.savedAmount) > cents(goal.targetAmount))
      throw const LedgerError('Revisa el ahorro inicial.');
    await _goals.add({...goal.toMap(), 'initialSaved': goal.savedAmount});
  }

  // ---- Obtiene todas las metas del usuario en tiempo real ----
  Stream<List<GoalModel>> getGoals(String userId,
      {bool includeArchived = false}) {
    return _goals
        .where('userId', isEqualTo: userId)
        .snapshots()
        .map((snapshot) {
      final list = snapshot.docs
          .where((doc) =>
              includeArchived || (doc.data() as Map)['archived'] != true)
          .map((doc) {
        return GoalModel.fromMap(doc.data() as Map<String, dynamic>, doc.id);
      }).toList();
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    });
  }

  Future<void> addSavingsToGoal(
      {required GoalModel goal,
      required double amount,
      required String? accountId,
      String operation = 'saving'}) async {
    if (!['saving', 'purchase', 'withdrawal'].contains(operation))
      throw const LedgerError('Operación de meta no válida.');
    final purchase = operation == 'purchase';
    final withdrawal = operation == 'withdrawal';
    final label = purchase
        ? 'Compra'
        : withdrawal
            ? 'Retiro'
            : 'Aporte';
    final movement = TransactionModel(
        id: '',
        userId: goal.userId,
        title: '${label} · ${goal.title}',
        amount: amount,
        category: purchase ? 'Compras' : 'Ahorro',
        isIncome: withdrawal,
        date: DateTime.now(),
        goalId: goal.id,
        operation: operation,
        accountId: purchase ? null : accountId);
    await _firestore.runTransaction((tr) =>
        _transactionService.stage(tr, after: movement, expectedGoal: goal));
    if (!withdrawal && !purchase)
      await _milestoneService.checkMilestone(
          goal: goal, newSaved: units(cents(goal.savedAmount) + cents(amount)));
  }

  Future<void> editOperation(
      {required GoalModel goal,
      required TransactionModel before,
      required double amount,
      required String? accountId}) {
    if (before.userId != goal.userId ||
        before.goalId != goal.id ||
        (before.kind != MovementKind.purchase && before.accountId == null))
      throw const LedgerError('Revisa el origen de este movimiento.');
    final after = TransactionModel.fromMap({
      ...before.toMap(),
      'amount': units(cents(amount)),
      'accountId': before.kind == MovementKind.purchase ? null : accountId
    }, before.id);
    return _firestore.runTransaction((tr) => _transactionService.stage(tr,
        before: before, after: after, expectedGoal: goal));
  }

  Future<void> deleteGoal(String id) => _firestore.runTransaction((tr) async {
        final ref = _goals.doc(id);
        final data = (await tr.get(ref)).data() as Map?;
        if (data == null) return;
        if (cents(data['savedAmount'] as num) != 0)
          throw const LedgerError(
              'Retira o utiliza el ahorro antes de archivar la meta.');
        tr.update(ref, {'archived': true});
      });
  Future<void> restore(GoalModel goal) => _firestore.runTransaction((tr) async {
        final ref = _goals.doc(goal.id);
        final data = (await tr.get(ref)).data() as Map?;
        if (data == null || data['userId'] != goal.userId)
          throw const LedgerError('Meta no disponible.');
        tr.update(ref, {'archived': false});
      });
  Future<void> updateGoal(GoalModel goal, {GoalModel? original}) =>
      _firestore.runTransaction((tr) async {
        final ref = _goals.doc(goal.id);
        final data = (await tr.get(ref)).data() as Map?;
        if (data == null ||
            data['userId'] != goal.userId ||
            goal.title.trim().isEmpty ||
            cents(goal.targetAmount) <= 0)
          throw const LedgerError('Revisa el nombre y el monto objetivo.');
        if (original != null &&
            (original.id != goal.id ||
                original.title != data['title'] ||
                cents(original.targetAmount) !=
                    cents(data['targetAmount'] as num) ||
                original.note != data['note'] ||
                original.imageUrl != data['imageUrl'] ||
                original.deadline !=
                    DateTime.tryParse(data['deadline']?.toString() ?? '')))
          throw const LedgerError(
              'La meta cambió. Vuelve a abrirla para editar la última versión.');
        if (data['archived'] == true ||
            cents(goal.targetAmount) < cents(data['savedAmount'] as num))
          throw const LedgerError('El objetivo debe cubrir el ahorro actual.');
        tr.update(ref, {
          'title': goal.title,
          'deadline': goal.deadline?.toIso8601String(),
          'targetAmount': goal.targetAmount,
          'imageUrl': goal.imageUrl,
          'note': goal.note
        });
      });
}
