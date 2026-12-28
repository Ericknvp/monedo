import 'package:flutter/material.dart';
import 'stage.dart';
import 'motion.dart';

class WalletArt extends StatelessWidget {
  const WalletArt({super.key, required this.stage, required this.symbol});
  final SetupStage stage;
  final String symbol;
  @override
  Widget build(BuildContext context) {
    const ink = Color(0xff0c3547);
    Widget card(double tilt, Color a, Color b, Widget content) =>
        Transform.rotate(
            angle: tilt,
            child: Container(
                width: 190,
                height: 120,
                padding: const EdgeInsets.all(19),
                decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [a, b]),
                    border: Border.all(color: Colors.white38),
                    boxShadow: const [
                      BoxShadow(
                          color: Color(0x38001c26),
                          blurRadius: 20,
                          offset: Offset(0, 12))
                    ]),
                child: content));
    return ExcludeSemantics(
        child: FittedBox(
            child: SizedBox(
                width: 300,
                height: 235,
                child: Stack(alignment: Alignment.center, children: [
                  Positioned(
                      top: 36,
                      left: 32,
                      child: card(
                          -.23,
                          const Color(0xff6887ff),
                          const Color(0xff37469c),
                          const Align(
                              alignment: Alignment.topLeft,
                              child: Icon(Icons.contactless_outlined,
                                  color: Colors.white)))),
                  Positioned(
                      top: 82,
                      left: 61,
                      child: card(
                          .11,
                          const Color(0xffc3ffe0),
                          const Color(0xff53d6ad),
                          Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text('Monedo',
                                    style: TextStyle(
                                        color: ink,
                                        fontSize: 19,
                                        fontWeight: FontWeight.w900,
                                        letterSpacing: -1)),
                                Row(children: [
                                  for (int i = 0; i < 4; i++)
                                    const Padding(
                                        padding: EdgeInsets.only(right: 5),
                                        child: CircleAvatar(
                                            radius: 3, backgroundColor: ink)),
                                  const Spacer(),
                                  const Icon(Icons.contactless_rounded,
                                      color: ink)
                                ])
                              ]))),
                  Positioned(
                      top: 15,
                      right: 22,
                      child: AnimatedSwitcher(
                          duration: setupTime(context, 240),
                          transitionBuilder: (child, a) => ScaleTransition(
                              scale: Tween(begin: .8, end: 1.0).animate(
                                  CurvedAnimation(
                                      parent: a, curve: setupCurve)),
                              child: FadeTransition(opacity: a, child: child)),
                          child: Container(
                              key: ValueKey((stage, symbol)),
                              width: 78,
                              height: 78,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: const Color(0xffffd47b),
                                  border: Border.all(
                                      width: 5, color: const Color(0xffffe7ad)),
                                  boxShadow: const [
                                    BoxShadow(
                                        color: Color(0xffcf8937),
                                        offset: Offset(0, 5))
                                  ]),
                              child: stage == SetupStage.currency
                                  ? Text(symbol,
                                      style: const TextStyle(
                                          color: ink,
                                          fontWeight: FontWeight.w900,
                                          fontSize: 28))
                                  : Icon(
                                      switch (stage) {
                                        SetupStage.goal => Icons.flag_rounded,
                                        SetupStage.categories =>
                                          Icons.widgets_rounded,
                                        SetupStage.summary =>
                                          Icons.done_rounded,
                                        SetupStage.accounts =>
                                          Icons.wallet_rounded,
                                        _ => Icons.star_rounded
                                      },
                                      color: ink,
                                      size: 35)))),
                  const Positioned(
                      left: 15,
                      bottom: 52,
                      child: Icon(Icons.auto_awesome,
                          color: Colors.white, size: 29)),
                ]))));
  }
}
