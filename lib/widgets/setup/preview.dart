import 'package:flutter/material.dart';
import 'contours.dart';
import 'wallet_art.dart';
import 'stage.dart';
import 'money_sample.dart';

class SetupPreview extends StatelessWidget {
  const SetupPreview(
      {super.key,
      required this.stage,
      required this.symbol,
      required this.caption,
      required this.value,
      required this.wide});
  final SetupStage stage;
  final String symbol, caption, value;
  final bool wide;
  @override
  Widget build(BuildContext context) {
    final art = MediaQuery.withNoTextScaling(
      child: WalletArt(stage: stage, symbol: symbol),
    );
    final info = Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment:
            wide ? CrossAxisAlignment.center : CrossAxisAlignment.start,
        children: [
          Text(caption,
              style: const TextStyle(
                  color: Color(0xffbbdfdc),
                  fontWeight: FontWeight.w500,
                  fontSize: 14)),
          const SizedBox(height: 4),
          MoneySample(value)
        ]);
    return ClipRRect(
        borderRadius: BorderRadius.circular(wide ? 32 : 20),
        child: DecoratedBox(
            decoration: const BoxDecoration(
                gradient: RadialGradient(
                    radius: 1,
                    center: Alignment(.5, -.45),
                    colors: [Color(0xff155666), Color(0xff092c40)])),
            child: CustomPaint(
                painter: const SetupContours(),
                child: Padding(
                    padding: EdgeInsets.all(wide ? 32 : 14),
                    child: wide
                        ? Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                                Flexible(child: art),
                                const SizedBox(height: 32),
                                info
                              ])
                        : Row(children: [
                            SizedBox(width: 90, height: 80, child: art),
                            const SizedBox(width: 12),
                            Expanded(child: info)
                          ])))));
  }
}
