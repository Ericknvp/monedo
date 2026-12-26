import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../theme/app_theme.dart';
import '../utils/category_colors.dart';
import '../utils/currency_formatter.dart';

class ExpenseDonut extends StatefulWidget {
  const ExpenseDonut(
      {super.key, required this.categories, required this.total});
  final Map<String, double> categories;
  final double total;

  @override
  State<ExpenseDonut> createState() => _ExpenseDonutState();
}

class _ExpenseDonutState extends State<ExpenseDonut> {
  String? pinned;
  String? hover;

  String? categoryAt(Offset position, double size) {
    final delta = position - Offset(size / 2, size / 2);
    if (delta.distance < size * .30 || delta.distance > size * .5) return null;
    final fraction =
        ((delta.direction + math.pi / 2) % (2 * math.pi)) / (2 * math.pi);
    var end = 0.0;
    for (final entry in widget.categories.entries) {
      end += entry.value / widget.total;
      if (fraction < end) return entry.key;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final selected = hover ?? pinned;
    final value = widget.categories[selected];
    final name = value == null ? 'Total gastado' : selected!;
    final amount = CurrencyFormatter.format(value ?? widget.total);
    final percent = value == null
        ? null
        : '${(100 * value / widget.total).toStringAsFixed(1)} %';
    return AspectRatio(
        aspectRatio: 1,
        child: LayoutBuilder(builder: (context, box) {
          final size = box.maxWidth;
          return Semantics(
              label: [name, amount, if (percent != null) percent].join(', '),
              excludeSemantics: true,
              child: MouseRegion(
                  cursor: SystemMouseCursors.click,
                  onHover: (event) {
                    final hit = categoryAt(event.localPosition, size);
                    if (hit != hover) setState(() => hover = hit);
                  },
                  onExit: (_) {
                    if (hover != null) setState(() => hover = null);
                  },
                  child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTapUp: (event) {
                        final hit = categoryAt(event.localPosition, size);
                        setState(() {
                          hover = null;
                          pinned = pinned == hit ? null : hit;
                        });
                      },
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0, end: 1),
                        duration: MediaQuery.disableAnimationsOf(context)
                            ? Duration.zero
                            : const Duration(milliseconds: 430),
                        curve: Curves.easeOutCubic,
                        builder: (context, progress, child) => CustomPaint(
                            painter: _Ring(widget.categories, widget.total,
                                selected, progress),
                            child: child),
                        child: Center(
                            child: SizedBox(
                                width: size * .56,
                                height: size * .48,
                                child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: SizedBox(
                                        width: 134,
                                        child: Column(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Text(name,
                                                  maxLines: 2,
                                                  textAlign: TextAlign.center,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: GoogleFonts.beVietnamPro(
                                                      fontSize: 13,
                                                      fontWeight:
                                                          FontWeight.w500,
                                                      color: AppTheme
                                                          .onSurfaceVariant)),
                                              const SizedBox(height: 4),
                                              FittedBox(
                                                  fit: BoxFit.scaleDown,
                                                  child: Text(amount,
                                                      maxLines: 1,
                                                      style: GoogleFonts
                                                          .plusJakartaSans(
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w800,
                                                              fontSize: 23,
                                                              letterSpacing:
                                                                  -.6,
                                                              color: AppTheme
                                                                  .primary))),
                                              if (percent != null) ...[
                                                const SizedBox(height: 4),
                                                Text(percent,
                                                    style: GoogleFonts
                                                        .beVietnamPro(
                                                            fontWeight:
                                                                FontWeight.w700,
                                                            color: AppTheme
                                                                .primary))
                                              ]
                                            ]))))),
                      ))));
        }));
  }
}

class _Ring extends CustomPainter {
  _Ring(this.categories, this.total, this.selected, this.progress);
  final Map<String, double> categories;
  final double total, progress;
  final String? selected;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final inner = size.width * .342;
    var start = -math.pi / 2;
    for (final e in categories.entries) {
      final sweep = 2 * math.pi * e.value / total;
      if (sweep <= 0) continue;
      final visible =
          math.min(sweep, progress * math.pi * 2 - math.pi / 2 - start);
      if (visible <= 0) break;
      final active = selected == e.key;
      final outer = size.width * (active ? .495 : .465);
      final color = CategoryColors.forCategory(e.key);
      final paint = Paint()
        ..color =
            selected == null || active ? color : color.withValues(alpha: .42);
      if (categories.length == 1 && progress == 1) {
        canvas.drawCircle(
            center,
            (inner + outer) / 2,
            paint
              ..style = PaintingStyle.stroke
              ..strokeWidth = outer - inner);
        break;
      }
      // Reducir el espacio y el redondeo en porciones pequeñas.
      final gap = math.min(1.5 / inner, visible * .09);
      final a = start + gap, b = start + visible - gap;
      final radius = math.min(4.0, (b - a) * inner * .21);
      Offset point(double angle, double r) =>
          center + Offset.fromDirection(angle, r);
      final path = Path();
      void corner(double angle, double r, Offset end) {
        final control = point(angle, r);
        path.quadraticBezierTo(control.dx, control.dy, end.dx, end.dy);
      }

      path.arcTo(Rect.fromCircle(center: center, radius: outer),
          a + radius / outer, b - a - 2 * radius / outer, true);
      corner(b, outer, point(b, outer - radius));
      final end = point(b, inner + radius);
      path.lineTo(end.dx, end.dy);
      corner(b, inner, point(b - radius / inner, inner));
      path.arcTo(Rect.fromCircle(center: center, radius: inner),
          b - radius / inner, a - b + 2 * radius / inner, false);
      corner(a, inner, point(a, inner + radius));
      final begin = point(a, outer - radius);
      path.lineTo(begin.dx, begin.dy);
      corner(a, outer, point(a + radius / outer, outer));
      canvas.drawPath(path..close(), paint);
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(_Ring old) =>
      old.selected != selected ||
      old.progress != progress ||
      old.categories != categories ||
      old.total != total;
}
