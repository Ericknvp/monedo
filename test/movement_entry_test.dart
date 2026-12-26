import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:monedo/models/account.dart';
import 'package:monedo/widgets/form_kit.dart';
import 'package:monedo/widgets/movement_calculator.dart';
import 'package:monedo/utils/currency_formatter.dart';
import 'package:monedo/models/transaction.dart';
import 'package:monedo/utils/movement_hints.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monedo/utils/movement_preferences.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('El bolsillo admite texto ampliado en un formulario estrecho',
      (tester) async {
    GoogleFonts.config.allowRuntimeFetching = false;
    var tapped = false;
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: MediaQuery(
                data: const MediaQueryData(textScaler: TextScaler.linear(1.5)),
                child: SizedBox(
                    width: 245,
                    child: AccountPickerField(
                      owner: 'a',
                      selectedAccountId: '1',
                      showAddAccount: false,
                      source: Stream.value([
                        AccountModel(
                            id: '1',
                            userId: 'a',
                            name: 'Mi bolsillo de gastos cotidianos',
                            balance: 500,
                            createdAt: DateTime(2026))
                      ]),
                      label: 'Pagado con',
                      onChanged: (_) {},
                      accountAction: TextButton.icon(
                          onPressed: () => tapped = true,
                          icon: const Icon(Icons.star_rounded),
                          label: const Text('Predeterminado')),
                    ))))));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Predeterminado'));
    expect(tapped, isTrue);
    expect(tester.takeException(), isNull);
  });

  test('Operar en centésimas con agrupadores locales', () {
    final original = CurrencyFormatter.current.code;
    addTearDown(() => CurrencyFormatter.setCurrency(original));
    CurrencyFormatter.setCurrency('COP');
    expect(movementSum('12.500 + 8.000 + 4.500'), 25000);
    expect(movementSum('1.200−200'), 1000);
    expect(movementSum('100+'), isNull);
    expect(movementSum('2++3'), isNull);
    expect(movementSum('1.23'), isNull);
    CurrencyFormatter.setCurrency('USD');
    expect(movementSum('1,000.10+0.20-1,000'), .3);
  });
  test('Las sugerencias priorizan el historial del tipo elegido', () {
    final tx = TransactionModel(
        id: '1',
        userId: 'u',
        title: 'Uber',
        amount: 1,
        category: 'Trabajo',
        isIncome: false,
        date: DateTime(2026));
    final hints = MovementHints([tx], false);
    expect(hints.complete('ub'), 'Uber');
    expect(hints.suggest('uber', false), 'Trabajo');
    expect(hints.suggest('taxi al aeropuerto', false), 'Transporte');
    expect(MovementHints([tx], true).frequent, isEmpty);
  });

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
