import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/transaction.dart';
import '../models/recurring_transaction.dart';
import '../utils/money.dart';

/// Lectura bajo demanda. No intenta reconstruir saldos iniciales desconocidos.
class LedgerAuditService {
  final FirebaseFirestore db;
  LedgerAuditService({FirebaseFirestore? firestore})
      : db = firestore ?? FirebaseFirestore.instance;
  Future<List<String>> check(String uid) async {
    if (uid.isEmpty) throw const LedgerError('Inicia sesión.');
    final results = await Future.wait([
      for (final table in [
        'accounts',
        'goals',
        'recurringTransactions',
        'transactions'
      ])
        db.collection(table).where('userId', isEqualTo: uid).get()
    ]);
    final accounts = {for (final d in results[0].docs) d.id: d.data()};
    final goals = {for (final d in results[1].docs) d.id: d.data()};
    final findings = <String>[];
    final amounts = <String, int>{};
    final occurrences = <String>{};
    final relevant = <String>{};
    for (final doc in results[2].docs) {
      try {
        final rule = RecurringTransactionModel.fromMap(doc.data(), doc.id);
        if (rule.interval < 1 ||
            rule.amount <= 0 ||
            rule.endDate?.isBefore(DateTime(rule.startDate.year,
                    rule.startDate.month, rule.startDate.day)) ==
                true)
          findings
              .add('Revisa las fechas o el monto de la regla «${rule.title}».');
        if (!rule.paused &&
            (!accounts.containsKey(rule.accountId) ||
                accounts[rule.accountId]?['archived'] == true))
          findings.add('Regla sin bolsillo activo · ${rule.title}');
      } catch (_) {
        findings.add('Regla ilegible · ${doc.id}');
      }
    }
    for (final doc in results[3].docs) {
      try {
        final t = TransactionModel.fromMap(doc.data(), doc.id);
        final tag = '${t.title} · ${t.date.day}/${t.date.month}/${t.date.year}';
        if (cents(t.amount) <= 0) findings.add('Monto inválido · $tag');
        if (t.kind != MovementKind.purchase &&
            !accounts.containsKey(t.accountId))
          findings.add('Sin bolsillo de origen · $tag');
        if (t.isTransfer &&
            (!accounts.containsKey(t.transferAccountId) ||
                t.accountId == t.transferAccountId))
          findings.add('Destino inválido · $tag');
        final goal = t.goalId;
        if (goal != null) {
          if (!goals.containsKey(goal)) findings.add('Meta ausente · $tag');
          if (t.kind == MovementKind.saving && t.isIncome)
            findings.add('Aporte registrado como ingreso · $tag');
          amounts[goal] = (amounts[goal] ?? 0) +
              (t.kind == MovementKind.saving ? 1 : -1) * cents(t.amount);
        }
        if (t.recurringId != null) {
          final key =
              '${t.recurringId}/${t.date.year}/${t.date.month}/${t.date.day}';
          if (!occurrences.add(key) && relevant.add(key))
            findings.add('Posible repetición en la misma fecha · $tag');
        }
      } catch (_) {
        findings.add('Movimiento ilegible · ${doc.id}');
      }
    }
    for (final entry in goals.entries) {
      final data = entry.value;
      final title = data['title'] ?? entry.key;
      try {
        final total = cents(data['savedAmount'] as num);
        final target = cents(data['targetAmount'] as num);
        if (total < 0 || target <= 0 || total > target)
          findings.add('Revisa el objetivo y el saldo de «$title».');
        final difference = total - (amounts[entry.key] ?? 0);
        if (data['initialSaved'] != null
            ? difference != cents(data['initialSaved'] as num)
            : difference < 0) {
          findings.add('El historial no coincide con el saldo de «$title».');
        } else if (data['initialSaved'] == null && difference > 0) {
          findings.add(
              '«$title» tiene saldo previo sin desglose. Puede ser ahorro inicial.');
        }
      } catch (_) {
        findings.add('Meta ilegible · $title');
      }
    }
    return findings;
  }
}
