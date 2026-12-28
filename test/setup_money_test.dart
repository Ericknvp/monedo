import 'package:flutter_test/flutter_test.dart';
import 'package:monedo/utils/currency_formatter.dart';
import 'package:monedo/widgets/setup/currency_search.dart';
import 'package:monedo/widgets/setup/goal_draft.dart';

void main() {
  test('Buscar sin tildes y previsualizar otras monedas', () {
    final current = CurrencyFormatter.current;
    expect(findCurrencies('dolar').map((c) => c.code), contains('USD'));
    final cop = findCurrencies(' cop ').single;
    expect(CurrencyFormatter.formatNumber(12500, currency: cop),
        startsWith('12.500'));
    expect(CurrencyFormatter.current, current);
    expect(findCurrencies('xyz'), isEmpty);
  });
  test('Cambiar de moneda conserva el valor y valida el ahorro inicial', () {
    final current = CurrencyFormatter.current;
    addTearDown(() => CurrencyFormatter.setCurrency(current.code));
    CurrencyFormatter.setCurrency('USD');
    final d = SetupGoalDraft()
      ..title = 'Viaje'
      ..target = '1,250.50'
      ..saved = '2,000';
    expect(d.valid, isFalse);
    d.saved = '250';
    expect(d.valid, isTrue);
    d.changeCurrency(findCurrencies('EUR').single);
    CurrencyFormatter.setCurrency('EUR');
    expect(d.create('u').targetAmount, 1250.5);
    expect(d.progress, closeTo(.2, .001));
    d.saved = '-10';
    expect(d.valid, isFalse);
  });
}
