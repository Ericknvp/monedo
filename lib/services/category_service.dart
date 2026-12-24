import '../utils/money.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/category.dart';
import 'enabled_categories_service.dart';

class CategoryService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  CollectionReference get _categories => _firestore.collection('categories');

  // ---- Obtiene las categorías personalizadas del usuario en tiempo real ----
  Stream<List<CategoryModel>> getCategories(String userId) {
    return _categories
        .where('userId', isEqualTo: userId)
        .snapshots()
        .map((snapshot) {
      final list = snapshot.docs
          .map((doc) =>
              CategoryModel.fromMap(doc.data() as Map<String, dynamic>, doc.id))
          .toList();
      list.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      return list;
    });
  }

  // ---- Crea una nueva categoría personalizada ----
  Future<void> addCategory({
    required String userId,
    required String name,
    required int iconCodePoint,
  }) async {
    await _categories.add(CategoryModel(
      id: '',
      userId: userId,
      name: name,
      iconCodePoint: iconCodePoint,
      createdAt: DateTime.now(),
    ).toMap());

    await EnabledCategoriesService().publish(userId);
  }

  // ---- Edita una categoría personalizada existente ----
  //
  // Si cambia el nombre, migra los movimientos, el color elegido y el
  // presupuesto (si tenía alguno) que ya usaban el nombre anterior, para
  // que no queden huérfanos ni descuadrados en Estadísticas.
  Future<void> updateCategory({
    required String id,
    required String userId,
    required String oldName,
    required String newName,
    required int iconCodePoint,
  }) async {
    final batch = _firestore.batch();
    batch.update(
        _categories.doc(id), {'name': newName, 'iconCodePoint': iconCodePoint});
    if (oldName != newName) {
      for (final table in [
        'transactions',
        'recurringTransactions',
        'budgets',
        'categoryColors',
        'disabledCategories'
      ]) {
        for (final doc in await _linked(table, userId, oldName)) {
          batch.update(doc.reference, {'category': newName});
        }
      }
    }
    await batch.commit();
    await EnabledCategoriesService().publish(userId);
  }

  Future<List<QueryDocumentSnapshot<Map<String, dynamic>>>> _linked(
          String table, String uid, String category) async =>
      (await _firestore
              .collection(table)
              .where('userId', isEqualTo: uid)
              .where('category', isEqualTo: category)
              .get())
          .docs;
  Future<void> deleteCategory(
      {required String id,
      required String userId,
      required String name,
      required bool moveHistory}) async {
    final batch = _firestore.batch();
    final ref = _categories.doc(id);
    if (((await ref.get()).data() as Map?)?['name'] != name)
      throw const LedgerError('La categoría cambió. Revisa los datos.');
    final budgets = await _linked('budgets', userId, name);
    if (budgets.isNotEmpty &&
        (await _linked('budgets', userId, 'Otros')).isNotEmpty)
      throw const LedgerError(
          'Ya existe un presupuesto para Otros. Revisa ambos presupuestos antes de eliminar.');
    for (final doc in budgets) {
      batch.update(doc.reference, {'category': 'Otros'});
    }
    for (final table in [
      'recurringTransactions',
      if (moveHistory) 'transactions'
    ]) {
      for (final doc in await _linked(table, userId, name)) {
        batch.update(doc.reference, {'category': 'Otros'});
      }
    }
    for (final table in ['categoryColors', 'disabledCategories']) {
      for (final doc in await _linked(table, userId, name)) {
        batch.delete(doc.reference);
      }
    }
    batch.delete(ref);
    await batch.commit();
    await EnabledCategoriesService().publish(userId);
  }
}
