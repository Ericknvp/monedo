import 'package:flutter_test/flutter_test.dart';
import 'package:monedo/utils/report_periods.dart';

void main() {
  test(
      'El resultado que se acerca a cero mejora y una base nula no da porcentaje',
      () {
    expect(percentChange(-20, -40), 50);
    expect(percentChange(-60, -40), -50);
    expect(percentChange(20, 0), isNull);
  });
  test('El mes en curso compara días equivalentes sin salir del mes anterior',
      () {
    expect(comparisonEnd(DateTime(2026, 1), DateTime(2026, 1, 4)),
        DateTime(2025, 12, 5));
    expect(comparisonEnd(DateTime(2024, 3), DateTime(2024, 3, 31)),
        DateTime(2024, 3));
    expect(comparisonEnd(DateTime(2024, 3), DateTime(2026, 3, 4)),
        DateTime(2024, 3));
  });
}
