import '../widgets/interactive_surface.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_theme.dart';
import '../utils/modal_motion.dart';
import 'organizer_filters.dart';

class QuickAction {
  const QuickAction(this.icon, this.title, this.run, [this.keywords = '']);
  final IconData icon;
  final String title, keywords;
  final VoidCallback run;
}

Future<void> showQuickActions(
    BuildContext context, List<QuickAction> actions) async {
  final desktop = MediaQuery.sizeOf(context).width >= 900;
  final result = desktop
      ? await showDialog<QuickAction>(
          context: context,
          animationStyle: modalMotion(context),
          builder: (_) => Dialog(
              backgroundColor: AppTheme.surfaceContainerLowest,
              clipBehavior: Clip.antiAlias,
              child: ConstrainedBox(
                  constraints:
                      const BoxConstraints(maxWidth: 520, maxHeight: 510),
                  child: _Picker(actions, true))))
      : await showModalBottomSheet<QuickAction>(
          context: context,
          isScrollControlled: true,
          useSafeArea: true,
          sheetAnimationStyle: modalMotion(context, sheet: true),
          backgroundColor: AppTheme.surfaceContainerLowest,
          builder: (context) => Padding(
              padding: EdgeInsets.only(
                  bottom: MediaQuery.viewInsetsOf(context).bottom),
              child: SafeArea(
                  top: false,
                  child: SizedBox(
                      height: MediaQuery.sizeOf(context).height * .76,
                      child: _Picker(actions, false)))));
  if (context.mounted && result != null) result.run();
}

class QuickActionShortcuts extends StatelessWidget {
  const QuickActionShortcuts(
      {super.key, required this.open, required this.child});
  final VoidCallback open;
  final Widget child;
  @override
  Widget build(BuildContext context) => CallbackShortcuts(bindings: {
        const SingleActivator(LogicalKeyboardKey.f2, includeRepeats: false):
            open,
        const SingleActivator(LogicalKeyboardKey.keyK,
            control: true, includeRepeats: false): open,
        const SingleActivator(LogicalKeyboardKey.keyK,
            meta: true, includeRepeats: false): open,
      }, child: Focus(autofocus: true, skipTraversal: true, child: child));
}

class _Picker extends StatefulWidget {
  const _Picker(this.actions, this.desktop);
  final List<QuickAction> actions;
  final bool desktop;
  @override
  State<_Picker> createState() => _PickerState();
}

class _PickerState extends State<_Picker> {
  final scroll = ScrollController();
  final input = TextEditingController();
  int selected = 0;
  bool closing = false;
  @override
  void dispose() {
    scroll.dispose();
    input.dispose();
    super.dispose();
  }

  void choose(QuickAction item) {
    if (closing) return;
    closing = true;
    Navigator.pop(context, item);
  }

  @override
  Widget build(BuildContext context) {
    final terms = searchKey(input.text).split(RegExp(r'\s+'));
    final matches = widget.actions
        .where(
            (a) => terms.every(searchKey(a.title + ' ' + a.keywords).contains))
        .toList();
    final still = MediaQuery.disableAnimationsOf(context);
    final duration = Duration(milliseconds: still ? 0 : 135);
    final extent = MediaQuery.textScalerOf(context).scale(16) * 2 + 26;
    void move(int delta) {
      if (matches.isEmpty) return;
      setState(() => selected = (selected + delta) % matches.length);
      if (!scroll.hasClients) return;
      final y = selected * extent;
      final bottom = y + extent - scroll.position.viewportDimension;
      final target = y < scroll.offset
          ? y
          : bottom > scroll.offset
              ? bottom
              : scroll.offset;
      if (still) {
        scroll.jumpTo(target);
      } else {
        scroll.animateTo(target,
            duration: duration, curve: Curves.easeOutCubic);
      }
    }

    void filter(String value) {
      setState(() => selected = 0);
      if (scroll.hasClients) scroll.jumpTo(0);
    }

    return Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
        child: Column(children: [
          Row(children: [
            Expanded(
                child: Text('Acciones rápidas',
                    style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.primary))),
            IconButton(
                tooltip: 'Cerrar',
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close_rounded))
          ]),
          if (MediaQuery.sizeOf(context).height -
                  MediaQuery.viewInsetsOf(context).bottom >
              190)
            CallbackShortcuts(
                bindings: {
                  const SingleActivator(LogicalKeyboardKey.arrowUp): () =>
                      move(-1),
                  const SingleActivator(LogicalKeyboardKey.arrowDown): () =>
                      move(1)
                },
                child: TextField(
                    controller: input,
                    autofocus: widget.desktop,
                    onChanged: filter,
                    textInputAction: TextInputAction.search,
                    onSubmitted: (_) {
                      if (matches.isNotEmpty) choose(matches[selected]);
                    },
                    decoration: InputDecoration(
                        hintText: 'Buscar una acción',
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffixIcon: input.text.isEmpty
                            ? null
                            : IconButton(
                                tooltip: 'Limpiar búsqueda',
                                icon: const Icon(Icons.close_rounded),
                                onPressed: () {
                                  input.clear();
                                  filter('');
                                }),
                        filled: true,
                        fillColor: AppTheme.surfaceContainerLow,
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide.none)))),
          const SizedBox(height: 8),
          Expanded(
              child: matches.isEmpty
                  ? const Center(child: Text('Sin coincidencias'))
                  : ListView.builder(
                      controller: scroll,
                      itemCount: matches.length,
                      itemExtent: extent,
                      itemBuilder: (context, i) {
                        final a = matches[i];
                        final active =
                            (widget.desktop || input.text.isNotEmpty) &&
                                selected == i;
                        return Semantics(
                            selected: active,
                            button: true,
                            child: Material(
                                animationDuration: duration,
                                color: active
                                    ? AppTheme.secondaryContainer
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(14),
                                child: InteractiveSurface(
                                    borderRadius: BorderRadius.circular(14),
                                    onTap: () => choose(a),
                                    child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 12),
                                        child: Row(children: [
                                          Icon(a.icon,
                                              color: active
                                                  ? AppTheme
                                                      .onSecondaryContainer
                                                  : AppTheme.secondary,
                                              size: 21),
                                          const SizedBox(width: 12),
                                          Expanded(
                                              child: Text(a.title,
                                                  maxLines: 2,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                      fontWeight:
                                                          FontWeight.w600,
                                                      color: active
                                                          ? AppTheme
                                                              .onSecondaryContainer
                                                          : AppTheme.primary))),
                                          Icon(
                                              active && widget.desktop
                                                  ? Icons
                                                      .keyboard_return_rounded
                                                  : Icons.chevron_right_rounded,
                                              color: AppTheme.onSurfaceVariant,
                                              size: 18)
                                        ])))));
                      })),
          if (widget.desktop)
            Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text('↑ ↓  Elegir     Enter  Abrir     Esc  Cerrar',
                    style: TextStyle(
                        fontSize: 12, color: AppTheme.onSurfaceVariant)))
        ]));
  }
}
