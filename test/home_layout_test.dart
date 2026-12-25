import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:monedo/models/account.dart';
import 'package:monedo/utils/balance_visibility.dart';
import 'package:monedo/widgets/accounts_summary.dart';
import 'package:monedo/widgets/balance_card.dart';
import 'package:monedo/widgets/masked_balance.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  testWidgets('Los atajos dependen del número de bolsillos', (tester) async {
    int taps = 0;
    for (final count in [0, 1, 2]) {
      await tester.pumpWidget(MaterialApp(
          home: Scaffold(
              body: AccountsSummaryCard(
                  onAdd: () => taps++,
                  accounts: List.generate(
                      count,
                      (i) => AccountModel(
                          id: i.toString(),
                          userId: 'demo',
                          name: 'Cuenta',
                          balance: 1,
                          createdAt: DateTime(2026)))))));
      await tester.pumpAndSettle();
      expect(
          find.text('Transferir'), count >= 2 ? findsOneWidget : findsNothing);
      expect(find.byIcon(Icons.edit_outlined), findsNWidgets(count));
      await tester.tap(find
          .text(count == 0 ? 'Agrega tu primer bolsillo' : 'Nuevo bolsillo'));
      expect(taps, count + 1);
    }
  });
  testWidgets('Las flechas del inicio recorren los bolsillos sin arrastrar',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: SizedBox(
                width: 310,
                child: AccountsSummaryCard(
                    onAdd: () {},
                    accounts: List.generate(
                        4,
                        (i) => AccountModel(
                            id: '$i',
                            name: 'Cuenta $i',
                            balance: 100,
                            userId: 'demo',
                            createdAt: DateTime(2026))))))));
    await tester.pumpAndSettle();
    final scroll = tester.state<ScrollableState>(find.byType(Scrollable));
    expect(scroll.position.pixels, 0);
    await tester.tap(find.byTooltip('Bolsillo siguiente'));
    await tester.pumpAndSettle();
    expect(scroll.position.pixels, greaterThan(0));
    await tester.tap(find.byTooltip('Bolsillo anterior'));
    await tester.pumpAndSettle();
    expect(scroll.position.pixels, 0);
  });
  for (final width in [320, 375, 412, 1024]) {
    testWidgets('Resumen a $width px con importes y nombres largos',
        (tester) async {
      await tester.binding.setSurfaceSize(Size(width.toDouble(), 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      addTearDown(() => BalanceVisibility.hiddenNotifier.value = false);
      await tester.pumpWidget(MaterialApp(
          theme: ThemeData(platform: TargetPlatform.android),
          home: Scaffold(
              body: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(children: [
                    const BalanceCard(
                        breakdown: MaskedAmount(245),
                        balance: 1234567890,
                        income: 150000,
                        expenses: 180000),
                    AccountsSummaryCard(onAdd: () {}, accounts: [
                      AccountModel(
                          id: '1',
                          userId: 'demo',
                          name: 'Bolsillo con un nombre muy largo',
                          balance: 1234567890,
                          createdAt: DateTime(2026))
                    ])
                  ])))));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(
          tester
              .widgetList<MaskedAmount>(find.byType(MaskedAmount))
              .map((w) => w.amount),
          contains(-30000));
      await tester.tap(find.text('Ver patrimonio y ahorro'));
      await tester.pumpAndSettle();
      BalanceVisibility.hiddenNotifier.value = true;
      await tester.pumpAndSettle();
      expect(find.text(BalanceVisibility.mask), findsNWidgets(6));
      expect(tester.takeException(), isNull);
    });
  }
}
