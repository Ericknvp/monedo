import 'package:flutter_test/flutter_test.dart';
import 'package:monedo/utils/movement_preferences.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('El bolsillo se configura por usuario y se puede quitar', () async {
    SharedPreferences.setMockInitialValues({});
    final a = await MovementPreferences.load('a');
    final b = await MovementPreferences.load('b');
    expect(a.initialAccount([]), isNull);
    expect(a.initialAccount(['1']), '1');
    expect(a.initialAccount(['1', '2']), isNull);
    await a.choose('2');
    expect(
        (await MovementPreferences.load('a')).initialAccount(['1', '2']), '2');
    expect(b.initialAccount(['1', '2']), isNull);
    expect(a.initialAccount(['1', '3']), isNull);
    expect(a.initialAccount(['1']), '1');
    await a.choose(null);
    expect(a.initialAccount(['1', '2']), isNull);
  });
}
