import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

String searchKey(String text) {
  var result = text.trim().toLowerCase();
  for (final e in const {
    'á': 'a',
    'é': 'e',
    'í': 'i',
    'ó': 'o',
    'ú': 'u',
    'ü': 'u'
  }.entries) {
    result = result.replaceAll(e.key, e.value);
  }
  return result;
}

class OrganizerFilters extends StatefulWidget {
  final List<String> options;
  final String hint;
  final Widget Function(int, String) results;
  const OrganizerFilters(
      {super.key,
      required this.options,
      required this.hint,
      required this.results});
  @override
  State<OrganizerFilters> createState() => _OrganizerFiltersState();
}

class _OrganizerFiltersState extends State<OrganizerFilters> {
  final query = TextEditingController();
  int selected = 0;
  @override
  void dispose() {
    query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 160);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      TextField(
          controller: query,
          onChanged: (_) => setState(() {}),
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
              hintText: widget.hint,
              filled: true,
              fillColor: AppTheme.surfaceContainerLow,
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: query.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Limpiar búsqueda',
                      onPressed: () => setState(query.clear),
                      icon: const Icon(Icons.close_rounded)),
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none))),
      const SizedBox(height: 12),
      Wrap(spacing: 6, runSpacing: 6, children: [
        for (final (i, label) in widget.options.indexed)
          Semantics(
              selected: i == selected,
              button: true,
              child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => setState(() => selected = i),
                  child: AnimatedContainer(
                      duration: duration,
                      curve: Curves.easeOutCubic,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 13),
                      decoration: BoxDecoration(
                          color: i == selected
                              ? AppTheme.secondaryContainer
                              : AppTheme.surfaceContainerLow,
                          borderRadius: BorderRadius.circular(14)),
                      child: Text(label,
                          style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: i == selected
                                  ? AppTheme.onSecondaryContainer
                                  : AppTheme.onSurfaceVariant)))))
      ]),
      const SizedBox(height: 18),
      widget.results(selected, searchKey(query.text))
    ]);
  }
}

class NoMatches extends StatelessWidget {
  final String message;
  const NoMatches(this.message, {super.key});
  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 26),
      child: Center(
          child: Text(message,
              textAlign: TextAlign.center,
              style: TextStyle(color: AppTheme.onSurfaceVariant))));
}
