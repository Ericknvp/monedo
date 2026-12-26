import '../models/transaction.dart';

class MovementHints {
  final List<TransactionModel> recent;
  final List<String> frequent;
  MovementHints._(this.recent, this.frequent);

  factory MovementHints(Iterable<TransactionModel> history, bool income) {
    final recent = history
        .where((t) =>
            t.kind == (income ? MovementKind.income : MovementKind.expense))
        .take(100)
        .toList();
    final counts = <String, int>{};
    for (final tx in recent) {
      counts.update(tx.category, (n) => n + 1, ifAbsent: () => 1);
    }
    final ranked = counts.keys.toList()
      ..sort((a, b) => counts[b]!.compareTo(counts[a]!));
    return MovementHints._(recent, ranked);
  }

  String? complete(String raw) {
    final query = raw.trim().toLowerCase();
    if (query.length < 2) return null;
    for (final tx in recent) {
      final name = tx.title.trim();
      if (name.length > query.length && name.toLowerCase().startsWith(query))
        return name;
    }
    return null;
  }

  String? suggest(String raw, bool income) {
    final query = raw.trim().toLowerCase();
    if (query.isEmpty) return null;
    for (final tx in recent) {
      if (tx.title.trim().toLowerCase() == query) return tx.category;
    }
    final words = query.split(RegExp('[^a-záéíóúñ]+')).toSet();
    final keywords = income
        ? const {
            'Trabajo': ['sueldo', 'salario', 'nómina', 'nomina']
          }
        : const {
            'Transporte': ['taxi', 'uber', 'didi', 'bus', 'metro'],
            'Alimentación': [
              'almuerzo',
              'desayuno',
              'cena',
              'restaurante',
              'café',
              'mercado'
            ],
            'Entretenimiento': ['cine', 'netflix', 'spotify'],
            'Gasolina': ['gasolina', 'combustible'],
            'Salud': ['farmacia', 'médico', 'medicamentos'],
            'Mascotas': ['veterinario', 'veterinaria'],
            'Hogar': ['arriendo', 'alquiler']
          };
    for (final entry in keywords.entries) {
      if (entry.value.any(words.contains)) return entry.key;
    }
    return null;
  }
}
