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
                        balance: 1234567890, income: 150000, expenses: 180000),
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
      BalanceVisibility.hiddenNotifier.value = true;
      await tester.pumpAndSettle();
      expect(find.text(BalanceVisibility.mask), findsNWidgets(5));
      expect(tester.takeException(), isNull);
    });
  }
}
