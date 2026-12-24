/// Firestore conserva las unidades históricas. Los cálculos usan centésimas
/// enteras incluso cuando la moneda de visualización no muestra decimales.
int cents(num value) {
  if (!value.isFinite || value.abs() > 45035996273704)
    throw const FormatException('Importe fuera de rango');
  return (value * 100).round();
}

double units(int value) {
  if (value.abs() > 4503599627370400)
    throw const FormatException('Total fuera de rango');
  return value / 100;
}

double moneyTotal(Iterable<double> amounts) =>
    units(amounts.fold<int>(0, (total, v) => total + cents(v)));

class LedgerError implements Exception {
  final String message;
  const LedgerError(this.message);
  @override
  String toString() => message;
}
