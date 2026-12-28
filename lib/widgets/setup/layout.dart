import 'package:flutter/material.dart';
import 'stage.dart';
import 'stage_body.dart';
import 'progress.dart';

class SetupLayout extends StatelessWidget {
  const SetupLayout(
      {super.key,
      required this.steps,
      required this.index,
      required this.reverse,
      required this.preview,
      required this.content,
      required this.actions,
      this.title});
  final List<SetupStage> steps;
  final int index;
  final bool reverse;
  final Widget Function(bool wide) preview;
  final Widget content, actions;
  final String? title;
  @override
  Widget build(BuildContext context) {
    final stage = steps[index];
    final theme = Theme.of(context);
    return Scaffold(body: SafeArea(child: LayoutBuilder(builder: (_, box) {
      final wide = box.maxWidth >= 940 && box.maxHeight >= 520;
      final short = box.maxHeight < 460 ||
          MediaQuery.textScalerOf(context).scale(100) > 160;
      final body =
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (!wide && !short) ...[preview(false), const SizedBox(height: 22)],
        Semantics(
            header: true,
            liveRegion: true,
            child: Text(title ?? stage.title,
                style: theme.textTheme.headlineMedium?.copyWith(
                    fontSize: wide ? 35 : 27,
                    height: 1.12,
                    letterSpacing: -.9,
                    fontWeight: FontWeight.w800))),
        const SizedBox(height: 10),
        Text(stage.description,
            style: theme.textTheme.bodyMedium?.copyWith(
                height: 1.5, color: theme.colorScheme.onSurfaceVariant)),
        const SizedBox(height: 22),
        KeyedSubtree(key: ValueKey(stage), child: content),
        if (short) actions
      ]);
      return Center(
          child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1170, maxHeight: 860),
              child: Padding(
                  padding: EdgeInsets.symmetric(
                      horizontal: wide ? 40 : 20, vertical: wide ? 32 : 8),
                  child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (wide) ...[
                          Expanded(flex: 9, child: preview(true)),
                          const SizedBox(width: 60)
                        ],
                        Expanded(
                            key: const ValueKey('setup-column'),
                            flex: 11,
                            child: Center(
                                child: ConstrainedBox(
                                    constraints:
                                        const BoxConstraints(maxWidth: 560),
                                    child: Column(children: [
                                      if (!short)
                                        const Padding(
                                            padding: EdgeInsets.only(
                                                bottom: 16, top: 4),
                                            child: Row(children: [
                                              Icon(Icons
                                                  .account_balance_wallet_rounded),
                                              SizedBox(width: 7),
                                              Text('Monedo',
                                                  style: TextStyle(
                                                      fontSize: 20,
                                                      fontWeight:
                                                          FontWeight.w900,
                                                      letterSpacing: -.7))
                                            ])),
                                      if (steps.length > 1)
                                        SetupProgress(
                                            index: index,
                                            total: steps.length,
                                            label: stage.label),
                                      Expanded(
                                          key: const ValueKey('setup-body'),
                                          child: SetupBody(
                                              stage: stage,
                                              reverse: reverse,
                                              child: body)),
                                      if (!short) actions
                                    ]))))
                      ]))));
    })));
  }
}
