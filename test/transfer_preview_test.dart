import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:monedo/models/account.dart';
import 'package:monedo/utils/balance_visibility.dart';
import 'package:monedo/widgets/masked_balance.dart';
import 'package:monedo/widgets/transfer_preview.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  AccountModel account(String id, double balance) => AccountModel(
      id: id,
      userId: 'demo',
      name: id,
      balance: balance,
      createdAt: DateTime(2026));
  Widget preview(double? amount, {bool same = false}) => MaterialApp(
      home: Scaffold(
          body: SizedBox(
              width: 270,
              child: TransferPreview(
                  from: account('Efectivo', 100),
                  to: account(same ? 'Efectivo' : 'Cuenta de ahorro', 20),
                  amount: amount))));

  testWidgets('Calcula ambos saldos y los oculta en modo privado',
      (tester) async {
    addTearDown(() => BalanceVisibility.hiddenNotifier.value = false);
    await tester.pumpWidget(preview(35));
    expect(
        tester
            .widgetList<MaskedAmount>(find.byType(MaskedAmount))
            .map((w) => w.amount),
        [65, 55]);
    BalanceVisibility.hiddenNotifier.value = true;
    await tester.pump();
    expect(find.text(BalanceVisibility.mask), findsNWidgets(2));
  });
  testWidgets(
      'Advierte si falta saldo y admite transferir exactamente el saldo disponible',
      (tester) async {
    await tester.pumpWidget(preview(101));
    expect(find.text('Saldo insuficiente en Efectivo'), findsOneWidget);
    expect(find.byType(MaskedAmount), findsNothing);
    await tester.pumpWidget(preview(100));
    expect(
        tester
            .widgetList<MaskedAmount>(find.byType(MaskedAmount))
            .map((w) => w.amount),
        [0, 120]);
  });
  testWidgets('Omite saldos para montos inválidos o bolsillos iguales',
      (tester) async {
    for (final value in <double?>[null, 0, -1, double.nan, double.infinity]) {
      await tester.pumpWidget(preview(value));
      expect(find.byType(MaskedAmount), findsNothing);
    }
    await tester.pumpWidget(preview(10, same: true));
    expect(find.byType(MaskedAmount), findsNothing);
  });
}
