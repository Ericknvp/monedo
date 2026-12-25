import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../theme/app_theme.dart';

class DesktopSidebar extends StatefulWidget {
  const DesktopSidebar(
      {super.key,
      required this.index,
      required this.onSelect,
      required this.username,
      required this.onLogout});
  final String username;
  final int index;
  final ValueChanged<int> onSelect;
  final VoidCallback onLogout;
  @override
  State<DesktopSidebar> createState() => _DesktopSidebarState();
}

class _DesktopSidebarState extends State<DesktopSidebar> {
  static const items = [
    (Icons.space_dashboard_outlined, Icons.space_dashboard_rounded, 'Inicio'),
    (Icons.receipt_long_outlined, Icons.receipt_long_rounded, 'Movimientos'),
    (Icons.query_stats_rounded, Icons.analytics_rounded, 'Estadísticas'),
    (Icons.flag_outlined, Icons.flag_rounded, 'Metas'),
    (
      Icons.account_balance_wallet_outlined,
      Icons.account_balance_wallet_rounded,
      'Bolsillos'
    ),
    (Icons.category_outlined, Icons.category_rounded, 'Categorías'),
    (Icons.pie_chart_outline_rounded, Icons.pie_chart_rounded, 'Presupuestos'),
    (Icons.tune_rounded, Icons.tune_rounded, 'Preferencias'),
    (Icons.info_outline_rounded, Icons.info_rounded, 'Acerca de')
  ];
  bool? compact;
  static const preference = 'monedo.desktop.sidebar.compact';
  @override
  void initState() {
    super.initState();
    _restore();
  }

  Future<void> _restore() async {
    try {
      final value = (await SharedPreferences.getInstance()).getBool(preference);
      if (mounted && compact == null && value != null)
        setState(() => compact = value);
    } catch (_) {/* Sigue disponible el diseño adaptable. */}
  }

  Future<void> _toggle(bool next) async {
    setState(() => compact = next);
    try {
      final prefs = await SharedPreferences.getInstance();
      if (compact == next) await prefs.setBool(preference, next);
    } catch (_) {/* Conserva la elección en esta sesión. */}
  }

  @override
  Widget build(BuildContext context) {
    final mini = compact ?? MediaQuery.sizeOf(context).width < 1080;
    final short = MediaQuery.sizeOf(context).height < 840;
    final still = MediaQuery.disableAnimationsOf(context);
    final speed = Duration(milliseconds: still ? 0 : 180);
    final username =
        widget.username.trim().isEmpty ? 'Usuario' : widget.username;
    return TweenAnimationBuilder<double>(
        tween: Tween(end: mini ? 0 : 1),
        curve: Curves.easeOutCubic,
        duration: Duration(milliseconds: still ? 0 : 230),
        builder: (context, t, _) {
          Widget label(String text,
                  {Color? color,
                  double size = 14,
                  FontWeight weight = FontWeight.w500}) =>
              Expanded(
                  child: Opacity(
                      opacity: t,
                      child: Text(text,
                          overflow: TextOverflow.ellipsis,
                          maxLines: 1,
                          style: GoogleFonts.beVietnamPro(
                              fontSize: size,
                              fontWeight: weight,
                              color: color ?? AppTheme.primary))));
          Widget item(int i) {
            final active = widget.index == i;
            final (icon, filled, title) = items[i];
            final tint = active
                ? AppTheme.onSecondaryContainer
                : AppTheme.onSurfaceVariant;
            return Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Tooltip(
                    message: mini ? title : '',
                    preferBelow: false,
                    child: Semantics(
                        button: true,
                        selected: active,
                        label: title,
                        excludeSemantics: true,
                        onTap: () => widget.onSelect(i),
                        child: Material(
                            color: active
                                ? AppTheme.secondaryContainer
                                : Colors.transparent,
                            animationDuration: speed,
                            borderRadius: BorderRadius.circular(14),
                            child: InkWell(
                                borderRadius: BorderRadius.circular(14),
                                hoverColor:
                                    AppTheme.secondary.withValues(alpha: .07),
                                onTap: () => widget.onSelect(i),
                                child: SizedBox(
                                    height: short ? 40 : 46,
                                    child: Row(children: [
                                      SizedBox(
                                          width: 48,
                                          child: AnimatedScale(
                                              scale:
                                                  active && !still ? 1.08 : 1,
                                              duration: speed,
                                              curve: Curves.easeOutCubic,
                                              child: AnimatedSwitcher(
                                                  duration: speed,
                                                  child: Icon(
                                                      active ? filled : icon,
                                                      key: ValueKey(active),
                                                      color: tint,
                                                      size: 21)))),
                                      label(title,
                                          color: tint,
                                          weight: active
                                              ? FontWeight.w700
                                              : FontWeight.w500),
                                      if (t > .65)
                                        AnimatedOpacity(
                                            duration: speed,
                                            opacity: active ? t : 0,
                                            child: Padding(
                                                padding: const EdgeInsets.only(
                                                    right: 13),
                                                child: Icon(Icons.circle,
                                                    size: 6,
                                                    color: AppTheme.secondary)))
                                    ])))))));
          }

          return Material(
              color: AppTheme.surfaceContainerLowest,
              child: Container(
                  width: 76 + 172 * t,
                  padding: const EdgeInsets.symmetric(horizontal: 13),
                  decoration: BoxDecoration(
                      border: Border(
                          right: BorderSide(color: AppTheme.surfaceVariant))),
                  child: SafeArea(
                      child: Column(children: [
                    SizedBox(
                        height: 72,
                        child: Row(children: [
                          if (t > .35) ...[
                            Opacity(
                                opacity: ((t - .35) / .65).clamp(0, 1),
                                child: Container(
                                    width: 36,
                                    height: 36,
                                    margin: const EdgeInsets.symmetric(
                                        horizontal: 2),
                                    decoration: BoxDecoration(
                                        color: AppTheme.surfaceContainerLowest,
                                        borderRadius:
                                            BorderRadius.circular(12)),
                                    child: Image.asset(
                                        'assets/images/logomonedo_new.png'))),
                            label('Monedo', size: 19, weight: FontWeight.w800)
                          ],
                          IconButton(
                              tooltip: mini ? 'Expandir menú' : 'Plegar menú',
                              onPressed: () => _toggle(!mini),
                              icon: AnimatedRotation(
                                  turns: mini ? .5 : 0,
                                  duration: speed,
                                  child: Icon(Icons.menu_open_rounded,
                                      color: AppTheme.onSurfaceVariant)))
                        ])),
                    Expanded(
                        child: ScrollConfiguration(
                            behavior: ScrollConfiguration.of(context)
                                .copyWith(scrollbars: false),
                            child: ListView(
                                primary: false,
                                padding:
                                    const EdgeInsets.only(top: 10, bottom: 12),
                                children: [
                                  for (final group in [
                                    ('Actividad', 0, 4),
                                    ('Organización', 4, 7),
                                    ('Cuenta', 7, 9)
                                  ]) ...[
                                    SizedBox(
                                        height: mini
                                            ? 14
                                            : short
                                                ? 26
                                                : 34,
                                        child: mini
                                            ? Divider(
                                                indent: 10,
                                                endIndent: 10,
                                                color: AppTheme.surfaceVariant)
                                            : Row(children: [
                                                const SizedBox(width: 13),
                                                label(group.$1,
                                                    color: AppTheme
                                                        .onSurfaceVariant,
                                                    size: 12,
                                                    weight: FontWeight.w600)
                                              ])),
                                    for (int i = group.$2; i < group.$3; i++)
                                      item(i),
                                    SizedBox(height: short ? 4 : 10)
                                  ]
                                ]))),
                    Divider(height: 1, color: AppTheme.surfaceVariant),
                    SizedBox(
                        height: 76,
                        child: Row(children: [
                          if (t > .35) ...[
                            SizedBox(
                                width: 48,
                                child: Center(
                                    child: CircleAvatar(
                                        radius: 17,
                                        backgroundColor:
                                            AppTheme.secondaryContainer,
                                        child: Text(
                                            username.characters.first
                                                .toUpperCase(),
                                            style: TextStyle(
                                                color: AppTheme
                                                    .onSecondaryContainer,
                                                fontWeight:
                                                    FontWeight.w700))))),
                            label(username, size: 13, weight: FontWeight.w600)
                          ],
                          IconButton(
                              tooltip: 'Cerrar sesión',
                              onPressed: widget.onLogout,
                              icon: Icon(Icons.logout_rounded,
                                  color: AppTheme.onSurfaceVariant, size: 20))
                        ]))
                  ]))));
        });
  }
}
