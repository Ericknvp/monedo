import '../widgets/interactive_surface.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/goal.dart';
import '../theme/app_theme.dart';
import '../utils/balance_visibility.dart';
import '../widgets/masked_balance.dart';

String goalDate(DateTime date) {
  const names = [
    'ene',
    'feb',
    'mar',
    'abr',
    'may',
    'jun',
    'jul',
    'ago',
    'sep',
    'oct',
    'nov',
    'dic'
  ];
  return '${date.day} ${names[date.month - 1]} ${date.year}';
}

class GoalProgress extends StatelessWidget {
  const GoalProgress(this.goal, {super.key});
  final GoalModel goal;
  @override
  Widget build(BuildContext context) {
    final complete = goal.isCompleted;
    return ValueListenableBuilder<bool>(
        valueListenable: BalanceVisibility.hiddenNotifier,
        builder: (context, hidden, _) =>
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Flexible(
                    child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: MaskedAmount(goal.savedAmount,
                            style: GoogleFonts.plusJakartaSans(
                                color: AppTheme.primary,
                                fontWeight: FontWeight.w800,
                                fontSize: 21)))),
                Text('  de  ',
                    style: TextStyle(
                        color: AppTheme.onSurfaceVariant, fontSize: 12)),
                Flexible(
                    child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: MaskedAmount(goal.targetAmount,
                            style: TextStyle(
                                color: AppTheme.onSurfaceVariant,
                                fontSize: 14)))),
              ]),
              if (!hidden) ...[
                const SizedBox(height: 10),
                TweenAnimationBuilder<double>(
                    duration: Duration(
                        milliseconds:
                            MediaQuery.disableAnimationsOf(context) ? 0 : 240),
                    curve: Curves.easeOutCubic,
                    tween: Tween(begin: 0, end: goal.progressPercent),
                    builder: (_, v, child) => LinearProgressIndicator(
                        value: v,
                        semanticsLabel: 'Progreso de la meta',
                        borderRadius: BorderRadius.circular(6),
                        minHeight: 7,
                        color: AppTheme.secondary,
                        backgroundColor: AppTheme.surfaceContainerHigh)),
                const SizedBox(height: 8),
                Row(children: [
                  if (complete)
                    Icon(Icons.check_circle_rounded,
                        color: AppTheme.secondary, size: 16),
                  if (complete) const SizedBox(width: 5),
                  if (complete)
                    Expanded(
                        child: Text('Objetivo alcanzado',
                            style: TextStyle(
                                color: AppTheme.secondary,
                                fontWeight: FontWeight.w600)))
                  else ...[
                    Text('Faltan ',
                        style: TextStyle(
                            color: AppTheme.onSurfaceVariant, fontSize: 13)),
                    Expanded(
                        child: Align(
                            alignment: Alignment.centerLeft,
                            child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: MaskedAmount(goal.remaining,
                                    style: TextStyle(
                                        color: AppTheme.primary,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600)))))
                  ],
                  const SizedBox(width: 6),
                  Text(goal.progressLabel,
                      style: TextStyle(
                          color: AppTheme.secondary,
                          fontWeight: FontWeight.w700,
                          fontSize: 13))
                ])
              ]
            ]));
  }
}

class GoalTile extends StatelessWidget {
  final GoalModel goal;
  final VoidCallback detail, action;
  const GoalTile(
      {super.key,
      required this.goal,
      required this.detail,
      required this.action});
  @override
  Widget build(BuildContext context) {
    final g = goal;
    final date = g.deadline;
    final overdue = date != null &&
        date.isBefore(DateUtils.dateOnly(DateTime.now())) &&
        !g.isCompleted;
    final thumb = ColoredBox(
        color: AppTheme.secondaryContainer,
        child: Icon(
            g.archived
                ? Icons.archive_outlined
                : g.isCompleted
                    ? Icons.emoji_events_outlined
                    : Icons.flag_outlined,
            color: AppTheme.onSecondaryContainer,
            size: 26));
    return Material(
        color: AppTheme.surfaceContainerLowest,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(color: AppTheme.surfaceVariant)),
        child: InteractiveSurface(
            onTap: detail,
            child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        ClipRRect(
                            borderRadius: BorderRadius.circular(15),
                            child: SizedBox.square(
                                dimension: 50,
                                child: g.imageUrl?.isNotEmpty == true
                                    ? Image.network(g.imageUrl!,
                                        fit: BoxFit.cover,
                                        errorBuilder: (_, __, ___) => thumb)
                                    : thumb)),
                        const SizedBox(width: 12),
                        Expanded(
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                              Text(g.title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.plusJakartaSans(
                                      color: AppTheme.primary,
                                      fontSize: 17,
                                      fontWeight: FontWeight.w700)),
                              Text(
                                  g.archived
                                      ? 'Archivada'
                                      : g.isCompleted
                                          ? 'Completada'
                                          : date != null
                                              ? (overdue
                                                      ? 'Fecha pasada · '
                                                      : 'Para el ') +
                                                  goalDate(date)
                                              : 'En curso',
                                  style: TextStyle(
                                      color: overdue
                                          ? AppTheme.warningAmberText
                                          : AppTheme.onSurfaceVariant,
                                      fontSize: 12))
                            ])),
                        Icon(Icons.chevron_right_rounded,
                            color: AppTheme.outline)
                      ]),
                      if (!g.archived) ...[
                        const SizedBox(height: 16),
                        GoalProgress(g)
                      ],
                      const SizedBox(height: 12),
                      Row(children: [
                        Expanded(
                            child: TextButton(
                                onPressed: detail,
                                style: TextButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 5)),
                                child: const FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text('Ver detalle')))),
                        const SizedBox(width: 8),
                        Expanded(
                            flex: 1,
                            child: FilledButton.tonal(
                                onPressed: action,
                                style: FilledButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8)),
                                child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                              g.archived
                                                  ? Icons.unarchive_outlined
                                                  : g.isCompleted
                                                      ? Icons
                                                          .shopping_bag_outlined
                                                      : Icons.add_rounded,
                                              size: 17),
                                          const SizedBox(width: 4),
                                          Text(g.archived
                                              ? 'Restaurar'
                                              : g.isCompleted
                                                  ? 'Usar ahorro'
                                                  : 'Aportar')
                                        ]))))
                      ])
                    ]))));
  }
}
