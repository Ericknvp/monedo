import '../utils/money.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/account.dart';

class InsufficientBalance implements Exception {
  const InsufficientBalance();
}

class AccountService {
  final FirebaseFirestore _firestore;
  AccountService({FirebaseFirestore? db})
      : _firestore = db ?? FirebaseFirestore.instance;

  CollectionReference get _accounts => _firestore.collection('accounts');
  CollectionReference get _transactions =>
      _firestore.collection('transactions');

  // ---- Obtiene los bolsillos del usuario en tiempo real ----
  Stream<List<AccountModel>> getAccounts(String userId,
      {bool includeArchived = false}) {
    return _accounts
        .where('userId', isEqualTo: userId)
        .snapshots()
        .map((snapshot) {
      final list = snapshot.docs
          .where(
              (d) => includeArchived || (d.data() as Map)['archived'] != true)
          .map((doc) =>
              AccountModel.fromMap(doc.data() as Map<String, dynamic>, doc.id))
          .toList();
      list.sort((a, b) => a.createdAt.compareTo(b.createdAt));
      return list;
    });
  }

  // ---- Indica si el usuario ya tiene un bolsillo con ese nombre (sin distinguir
  // mayúsculas/espacios); `excludeId` se usa al renombrar para no chocar consigo misma ----
  Future<bool> nameExists(String userId, String name,
      {String? excludeId}) async {
    final target = name.trim().toLowerCase();
    final snap = await _accounts.where('userId', isEqualTo: userId).get();
    return snap.docs.any((d) {
      if (excludeId != null && d.id == excludeId) return false;
      final data = d.data() as Map<String, dynamic>;
      final existingName = (data['name'] ?? '').toString().trim().toLowerCase();
      return existingName == target;
    });
  }

  // ---- Crea un nuevo bolsillo con su saldo inicial; devuelve su id ----
  //
  // Si es el PRIMER bolsillo del usuario, migra automáticamente el saldo de
  // los movimientos que ya existían antes de esta función (sin bolsillo
  // asignado) para que no "desaparezca" dinero, y les asigna este bolsillo.
  Future<String> addAccount({
    required String userId,
    required String name,
    required double initialBalance,
  }) async {
    final existing = await _accounts.where('userId', isEqualTo: userId).get();
    var startingBalance = initialBalance;
    List<QueryDocumentSnapshot>? orphanedTx;

    if (existing.docs.isEmpty) {
      final txSnap =
          await _transactions.where('userId', isEqualTo: userId).get();
      orphanedTx = txSnap.docs.where((d) {
        final data = d.data() as Map<String, dynamic>;
        return data['accountId'] == null &&
            data['operation'] != 'purchase' &&
            data['transferAccountId'] == null;
      }).toList();

      var legacyBalance = 0;
      for (final d in orphanedTx) {
        final data = d.data() as Map<String, dynamic>;
        final amount = cents(data['amount'] as num);
        final isIncome = data['isIncome'] ?? false;
        legacyBalance += isIncome ? amount : -amount;
      }
      startingBalance = units(cents(initialBalance) + legacyBalance);
    }

    final doc = _accounts.doc();
    final batch = _firestore.batch();
    batch.set(
        doc,
        AccountModel(
          id: '',
          userId: userId,
          name: name,
          balance: units(cents(startingBalance)),
          createdAt: DateTime.now(),
        ).toMap());

    if (orphanedTx != null && orphanedTx.isNotEmpty) {
      for (final d in orphanedTx) {
        batch.update(d.reference, {'accountId': doc.id});
      }
    }
    await batch.commit();
    return doc.id;
  }

  // ---- Renombra un bolsillo (no toca el saldo) ----
  Future<void> renameAccount(String id, String name) async {
    await _accounts.doc(id).update({'name': name});
  }

  // ---- Cambia el color elegido para un bolsillo ----
  Future<void> setColor(String id, int colorValue) async {
    await _accounts.doc(id).update({'color': colorValue});
  }

  Future<void> editAccount(
      AccountModel before, String name, double balance) async {
    final ref = _accounts.doc(before.id);
    final event = _transactions.doc();
    await _firestore.runTransaction((tr) async {
      final data = (await tr.get(ref)).data() as Map;
      if (data['archived'] == true ||
          data['name'] != before.name ||
          cents(data['balance'] as num) != cents(before.balance)) {
        throw const LedgerError(
            'El bolsillo cambió. Revisa el saldo antes de guardar.');
      }
      final delta = cents(balance) - cents(before.balance);
      tr.update(ref,
          {'name': name, if (delta != 0) 'balance': units(cents(balance))});
      if (delta != 0)
        tr.set(event, {
          'userId': before.userId,
          'title': 'Ajuste · $name',
          'amount': units(delta.abs()),
          'category': 'Ajuste',
          'accountId': before.id,
          'operation': 'adjustment',
          'isIncome': delta > 0,
          'date': DateTime.now().toIso8601String()
        });
    });
  }

  Future<void> archiveAccount(String id) =>
      _firestore.runTransaction((tr) async {
        final ref = _accounts.doc(id);
        final data = (await tr.get(ref)).data() as Map;
        if (cents(data['balance'] as num) != 0)
          throw const LedgerError(
              'Transfiere o ajusta el saldo antes de archivar.');
        tr.update(ref, {'archived': true});
      });
  Future<void> restoreAccount(String id) =>
      _accounts.doc(id).update({'archived': false});
  // ---- Transfiere dinero entre dos bolsillos propios, de forma atómica ----
  //
  // Además de ajustar ambos saldos, deja registrado un único movimiento de
  // tipo transferencia (con el bolsillo origen en `accountId` y el destino en
  // `transferAccountId`) para que quede visible en el historial, las
  // estadísticas y las exportaciones, en vez de desaparecer silenciosamente.
  Future<void> transferBetweenAccounts({
    required String userId,
    required String fromAccountId,
    required String toAccountId,
    required double amount,
  }) async {
    if (fromAccountId == toAccountId || cents(amount) <= 0)
      throw const LedgerError('Transferencia inválida.');
    final normalized = units(cents(amount));
    final txRef = _transactions.doc();

    await _firestore.runTransaction((txn) async {
      final fromRef = _accounts.doc(fromAccountId);
      final toRef = _accounts.doc(toAccountId);
      final fromSnap = await txn.get(fromRef);
      final toSnap = await txn.get(toRef);
      final fromData = fromSnap.data() as Map<String, dynamic>?;
      final toData = toSnap.data() as Map<String, dynamic>?;
      if (userId.isEmpty ||
          fromData?['userId'] != userId ||
          toData?['userId'] != userId) {
        throw const LedgerError('Selecciona dos bolsillos de tu cuenta.');
      }
      final fromBalance = (fromData?['balance'] ?? 0).toDouble();
      final toBalance = (toData?['balance'] ?? 0).toDouble();
      if (fromData?['archived'] == true || toData?['archived'] == true)
        throw const LedgerError('Bolsillo archivado.');
      if (cents(amount) > cents(fromBalance)) throw const InsufficientBalance();
      final fromName = fromData?['name'] ?? '';
      final toName = toData?['name'] ?? '';

      txn.update(
          fromRef, {'balance': units(cents(fromBalance) - cents(amount))});
      txn.update(toRef, {'balance': units(cents(toBalance) + cents(amount))});

      txn.set(txRef, {
        'userId': userId,
        'title': 'Transferencia: $fromName → $toName',
        'amount': normalized,
        'category': 'Transferencia',
        'isIncome': false,
        'date': DateTime.now().toIso8601String(),
        'note': null,
        'accountId': fromAccountId,
        'goalId': null,
        'isTransfer': true,
        'transferAccountId': toAccountId,
      });
    });
  }

  double totalBalance(List<AccountModel> accounts) {
    return moneyTotal(accounts.map((a) => a.balance));
  }
}
