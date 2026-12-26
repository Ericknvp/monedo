import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../theme/app_theme.dart';

/// Mantiene el arranque HTML hasta que Flutter tenga una pantalla lista.
class WebStartup {
  static Timer? _fallback;

  static void begin() {
    WidgetsBinding.instance.deferFirstFrame();
    // Si el arranque falla, permite mostrar errores de Flutter.
    _fallback = Timer(const Duration(seconds: 15), finish);
  }

  static void finish() {
    if (_fallback == null) return;
    _fallback!.cancel();
    _fallback = null;
    WidgetsBinding.instance.allowFirstFrame();
  }
}

class BrandedLoadingScreen extends StatelessWidget {
  const BrandedLoadingScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return Scaffold(
        backgroundColor: AppTheme.navyFixed,
        body: DecoratedBox(
            decoration: const BoxDecoration(
                gradient: RadialGradient(
                    radius: .72,
                    center: Alignment(0, -.16),
                    colors: [Color(0xff084c50), AppTheme.navyFixed])),
            child: Center(
                child: Semantics(
                    label: 'Cargando Monedo',
                    liveRegion: true,
                    excludeSemantics: true,
                    child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child:
                            Column(mainAxisSize: MainAxisSize.min, children: [
                          Container(
                              width: 84,
                              height: 84,
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(25),
                                  boxShadow: const [
                                    BoxShadow(
                                        color: Color(0x33001120),
                                        blurRadius: 28,
                                        offset: Offset(0, 12))
                                  ]),
                              child: Image.asset(
                                  'assets/images/logomonedo_new.png',
                                  fit: BoxFit.contain)),
                          const SizedBox(height: 16),
                          Text('Monedo',
                              style: GoogleFonts.plusJakartaSans(
                                  fontSize: 32,
                                  height: 1.25,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -1.2,
                                  color: Colors.white)),
                          const SizedBox(height: 28),
                          SizedBox(
                              width: 116,
                              height: 3,
                              child: still
                                  ? const ColoredBox(color: Color(0xff84edc1))
                                  : LinearProgressIndicator(
                                      color: const Color(0xff84edc1),
                                      backgroundColor: Colors.white24,
                                      borderRadius: BorderRadius.circular(4)))
                        ]))))));
  }
}

/// Versión chica del loader de marca, para usar dentro de una pantalla que
/// ya está montada (una pestaña, una lista) mientras llega su propia data —
/// el logo de Monedo respirando en vez del círculo verde genérico.
class BrandedInlineLoader extends StatefulWidget {
  final double size;

  const BrandedInlineLoader({super.key, this.size = 40});

  @override
  State<BrandedInlineLoader> createState() => _BrandedInlineLoaderState();
}

class _BrandedInlineLoaderState extends State<BrandedInlineLoader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat(reverse: true);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _pulse.value = .5;
    } else if (!_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _pulse,
      child: Image.asset('assets/images/logomonedo_new.png',
          width: widget.size,
          height: widget.size,
          fit: BoxFit.contain,
          semanticLabel: 'Cargando'),
      builder: (context, logo) {
        final t = Curves.easeInOut.transform(_pulse.value);
        return Opacity(
          opacity: 0.45 + 0.55 * t,
          child: Transform.scale(
            scale: 0.9 + 0.1 * t,
            child: logo,
          ),
        );
      },
    );
  }
}
