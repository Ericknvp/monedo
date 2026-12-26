import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:tutorial_coach_mark/tutorial_coach_mark.dart';
import '../theme/app_theme.dart';

/// Un paso de un recorrido guiado: qué widget señalar y qué explicarle al
/// usuario sobre él.
class CoachStep {
  const CoachStep({
    required this.key,
    required this.title,
    required this.description,
    this.shape = ShapeLightFocus.RRect,
    this.radius = 16,
    this.align = ContentAlign.bottom,
    this.customPosition,
  }) : assert(align != ContentAlign.custom || customPosition != null);

  final GlobalKey key;
  final String title;
  final String description;
  final ShapeLightFocus shape;
  final double radius;
  final ContentAlign align;

  /// Requerido cuando [align] es [ContentAlign.custom]: posición fija en
  /// pantalla, independiente del tamaño del widget señalado. Se usa para
  /// objetivos muy grandes (p. ej. toda la barra lateral de escritorio),
  /// donde el cálculo automático arriba/abajo relativo al "halo" del
  /// objetivo termina empujando la burbuja fuera de la pantalla.
  final CustomTargetContentPosition? customPosition;
}

bool _tourActive = false;

/// Lanza un recorrido de tooltips con spotlight sobre [steps], en el mismo
/// estilo en toda la app: progreso, navegación y
/// "Siguiente"/"Entendido". Si ya hay un recorrido activo (p. ej. el
/// usuario cambió de pestaña a mitad de otro), no hace nada.
///
/// [onDone] se llama una sola vez —al terminar el recorrido o al saltarlo—
/// para que el llamador marque esa sección como ya vista.
void showCoachMarkTour({
  required BuildContext context,
  required List<CoachStep> steps,
  required VoidCallback onDone,
}) {
  if (_tourActive || steps.isEmpty) return;
  _tourActive = true;

  var done = false;
  void finishOnce() {
    if (done) return;
    done = true;
    _tourActive = false;
    onDone();
  }

  final targets = <TargetFocus>[
    for (var i = 0; i < steps.length; i++)
      TargetFocus(
        identify: 'coach_$i',
        keyTarget: steps[i].key,
        shape: steps[i].shape,
        radius: steps[i].radius,
        contents: [
          TargetContent(
            align: steps[i].align,
            customPosition: steps[i].customPosition,
            padding: const EdgeInsets.all(16),
            builder: (context, controller) => _CoachBubble(
              step: steps[i],
              index: i,
              total: steps.length,
              onSkip: controller.skip,
              onNext: controller.next,
              onBack: controller.previous,
            ),
          ),
        ],
      ),
  ];

  TutorialCoachMark(
    targets: targets,
    colorShadow: AppTheme.navyFixed,
    opacityShadow: 0.78,
    hideSkip: true,
    pulseEnable: false,
    focusAnimationDuration: const Duration(milliseconds: 420),
    unFocusAnimationDuration: const Duration(milliseconds: 280),
    onFinish: finishOnce,
    onSkip: () {
      finishOnce();
      return true;
    },
  ).show(context: context);
}

class _CoachBubble extends StatelessWidget {
  const _CoachBubble({
    required this.step,
    required this.index,
    required this.total,
    required this.onSkip,
    required this.onNext,
    required this.onBack,
  });

  final CoachStep step;
  final int index;
  final int total;
  final VoidCallback onSkip;
  final VoidCallback onNext;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final isLast = index == total - 1;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final accent = dark ? const Color(0xff81e6bc) : AppTheme.successFixed;
    final ink = dark ? Colors.white : AppTheme.navyFixed;
    final muted = dark ? const Color(0xffc4d6db) : const Color(0xff47616a);
    return Center(
        child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 364),
            child: Material(
                color: dark ? const Color(0xff123340) : Colors.white,
                elevation: 12,
                shadowColor: Colors.black38,
                borderRadius: BorderRadius.circular(24),
                child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(22, 10, 16, 18),
                    child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(children: [
                            if (total > 1) ...[
                              Text('${index + 1} de $total',
                                  style: TextStyle(
                                      color: accent,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13)),
                              const SizedBox(width: 12),
                              Flexible(
                                  child: LinearProgressIndicator(
                                      value: (index + 1) / total,
                                      color: accent,
                                      backgroundColor:
                                          accent.withValues(alpha: .15),
                                      borderRadius: BorderRadius.circular(4))),
                            ] else
                              Icon(Icons.flag_outlined,
                                  color: accent, size: 20),
                            const Spacer(),
                            IconButton(
                                tooltip: 'Cerrar recorrido',
                                onPressed: onSkip,
                                icon: Icon(Icons.close_rounded,
                                    color: muted, size: 21)),
                          ]),
                          Semantics(
                              header: true,
                              liveRegion: true,
                              child: Text(step.title,
                                  style: GoogleFonts.plusJakartaSans(
                                      color: ink,
                                      fontSize: 21,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: -.5))),
                          const SizedBox(height: 8),
                          Text(step.description,
                              style: GoogleFonts.beVietnamPro(
                                  color: muted, fontSize: 14, height: 1.55)),
                          const SizedBox(height: 18),
                          OverflowBar(
                              alignment: index > 0
                                  ? MainAxisAlignment.spaceBetween
                                  : MainAxisAlignment.end,
                              overflowAlignment: OverflowBarAlignment.end,
                              children: [
                                if (index > 0)
                                  TextButton.icon(
                                      onPressed: onBack,
                                      style: TextButton.styleFrom(
                                          foregroundColor: muted),
                                      icon: const Icon(Icons.arrow_back_rounded,
                                          size: 18),
                                      label: const Text('Atrás')),
                                FilledButton.icon(
                                    onPressed: onNext,
                                    style: FilledButton.styleFrom(
                                        backgroundColor: accent,
                                        foregroundColor: dark
                                            ? AppTheme.navyFixed
                                            : Colors.white,
                                        minimumSize: const Size(0, 46)),
                                    iconAlignment: IconAlignment.end,
                                    icon: Icon(
                                        isLast
                                            ? Icons.check_rounded
                                            : Icons.arrow_forward_rounded,
                                        size: 18),
                                    label: Text(
                                        isLast ? 'Entendido' : 'Siguiente'))
                              ])
                        ])))));
  }
}
