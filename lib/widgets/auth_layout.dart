import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../theme/app_theme.dart';
import 'google_logo.dart';

String? authEmailError(String input) {
  final email = input.trim();
  if (email.isEmpty) return 'Ingresa tu correo';
  return RegExp(r'^[^@\s]+@[^@\s]+$').hasMatch(email)
      ? null
      : 'Revisa el correo. Ejemplo: nombre@dominio.com';
}

class AuthLayout extends StatelessWidget {
  const AuthLayout(
      {super.key,
      required this.register,
      required this.fields,
      required this.submit,
      required this.google,
      required this.switchScreen,
      required this.loading,
      required this.usingGoogle});

  final bool register, loading, usingGoogle;
  final Widget fields;
  final VoidCallback submit, google, switchScreen;

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final shape =
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(12));
    final label =
        GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w700, fontSize: 15);
    Widget feedback(Widget child) => AnimatedSwitcher(
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 160),
        switchInCurve: Curves.easeOutCubic,
        child: child);
    final progress = SizedBox.square(
        dimension: 20,
        child: CircularProgressIndicator(
            strokeWidth: 2.4,
            color: AppTheme.secondary,
            semanticsLabel: 'Cargando'));
    final form =
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (!wide) ...[
        ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: ColoredBox(
                color: AppTheme.navyFixed,
                child: Stack(children: [
                  if (MediaQuery.textScalerOf(context).scale(24) <= 26 &&
                      MediaQuery.sizeOf(context).width >= 355)
                    const Positioned(
                        right: 0,
                        bottom: 0,
                        top: 0,
                        width: 116,
                        child: _ChartReveal()),
                  const Padding(
                      padding:
                          EdgeInsets.symmetric(horizontal: 16, vertical: 15),
                      child: _Brand(inverse: true)),
                ]))),
        const SizedBox(height: 22)
      ],
      Semantics(
          header: true,
          child: Text(register ? 'Crea tu cuenta' : 'Inicia sesión',
              style: GoogleFonts.plusJakartaSans(
                  color: AppTheme.primary,
                  fontSize: 32,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -1.1))),
      const SizedBox(height: 6),
      Text(
          register
              ? 'Registra tus ingresos y gastos gratis.'
              : 'Accede a tus cuentas y movimientos.',
          style: GoogleFonts.beVietnamPro(
              color: AppTheme.onSurfaceVariant, fontSize: 14)),
      const SizedBox(height: 24),
      OutlinedButton.icon(
          onPressed: loading ? null : google,
          style: OutlinedButton.styleFrom(
              shape: shape,
              minimumSize: const Size(0, 52),
              foregroundColor: AppTheme.primary,
              side: BorderSide(color: AppTheme.outlineVariant),
              textStyle: label),
          icon: feedback(
              loading && usingGoogle ? progress : const GoogleLogo(size: 20)),
          label:
              const Text('Continuar con Google', textAlign: TextAlign.center)),
      Padding(
          padding: const EdgeInsets.symmetric(vertical: 15),
          child: Row(children: [
            Expanded(
                child: Divider(
                    color: AppTheme.outlineVariant.withValues(alpha: .55),
                    thickness: 1)),
            Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Text('o con tu correo',
                    style: GoogleFonts.beVietnamPro(
                        fontSize: 13, color: AppTheme.onSurfaceVariant))),
            Expanded(
                child: Divider(
                    color: AppTheme.outlineVariant.withValues(alpha: .55),
                    thickness: 1)),
          ])),
      AbsorbPointer(absorbing: loading, child: AutofillGroup(child: fields)),
      SizedBox(height: register ? 20 : 8),
      FilledButton(
          onPressed: loading ? null : submit,
          style: FilledButton.styleFrom(
              shape: shape,
              backgroundColor: AppTheme.successFixed,
              foregroundColor: Colors.white,
              minimumSize: const Size(0, 54),
              textStyle: label),
          child: feedback(loading && !usingGoogle
              ? progress
              : Text(register ? 'Crear cuenta' : 'Iniciar sesión'))),
      const SizedBox(height: 12),
      Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(register ? '¿Ya tienes cuenta?' : '¿No tienes cuenta?',
                style: GoogleFonts.beVietnamPro(
                    color: AppTheme.onSurfaceVariant, fontSize: 14)),
            TextButton(
                onPressed: loading ? null : switchScreen,
                style: TextButton.styleFrom(
                    foregroundColor: AppTheme.secondary, textStyle: label),
                child: Text(register ? 'Inicia sesión' : 'Regístrate gratis')),
          ]),
    ]);
    return Scaffold(
        backgroundColor: AppTheme.surfaceContainerLowest,
        body: Row(children: [
          if (wide) const Expanded(flex: 46, child: _BrandPanel()),
          Expanded(
              flex: 54,
              child: SafeArea(
                  child: Center(
                      child: SingleChildScrollView(
                padding:
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 410),
                    child: TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0, end: 1),
                        duration: MediaQuery.disableAnimationsOf(context)
                            ? Duration.zero
                            : const Duration(milliseconds: 350),
                        curve: Curves.easeOutCubic,
                        builder: (_, value, child) => Opacity(
                            opacity: value,
                            child: Transform.translate(
                                offset: Offset(0, 12 * (1 - value)),
                                child: child)),
                        child: form)),
              )))),
        ]));
  }
}

class _Brand extends StatelessWidget {
  const _Brand({this.inverse = false});
  final bool inverse;
  @override
  Widget build(BuildContext context) => Row(children: [
        Image.asset('assets/images/logomonedo_new.png',
            width: 40, height: 40, excludeFromSemantics: true),
        const SizedBox(width: 10),
        Flexible(
            child: Text('Monedo',
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 24,
                    letterSpacing: -.8,
                    fontWeight: FontWeight.w800,
                    color: inverse ? Colors.white : AppTheme.primary))),
      ]);
}

class _BrandPanel extends StatelessWidget {
  const _BrandPanel();
  @override
  Widget build(BuildContext context) => ColoredBox(
      color: AppTheme.navyFixed,
      child: LayoutBuilder(builder: (context, box) {
        final inset = box.maxWidth * .11;
        return Column(children: [
          Flexible(
              flex: 7,
              fit: FlexFit.tight,
              child: SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(
                      inset, box.maxHeight * .08, inset, 12),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const _Brand(inverse: true),
                        SizedBox(height: box.maxHeight * .105),
                        Text.rich(
                            const TextSpan(text: 'Tu dinero,\n', children: [
                              TextSpan(
                                  text: 'en perspectiva.',
                                  style: TextStyle(
                                      color: AppTheme.secondaryFixed)),
                            ]),
                            style: GoogleFonts.plusJakartaSans(
                                fontSize: (box.maxWidth * .095)
                                    .clamp(36, 68)
                                    .toDouble(),
                                fontWeight: FontWeight.w800,
                                height: 1.14,
                                letterSpacing: -1.6,
                                color: Colors.white)),
                        const SizedBox(height: 20),
                        Text('Revisa tus saldos y gastos del mes.',
                            style: GoogleFonts.beVietnamPro(
                                fontSize: 17,
                                height: 1.6,
                                color: const Color(0xffc2d6dc))),
                      ]))),
          if (box.maxHeight > 550)
            const Expanded(
                flex: 4, child: SizedBox.expand(child: _ChartReveal())),
        ]);
      }));
}

class _ChartReveal extends StatelessWidget {
  const _ChartReveal();
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 720),
      curve: Curves.easeOutCubic,
      builder: (_, value, child) => CustomPaint(painter: _BalanceChart(value)));
}

class _BalanceChart extends CustomPainter {
  const _BalanceChart(this.progress);
  final double progress;
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, 0, w * progress, h));
    final line = Path()
      ..moveTo(0, h * .8)
      ..cubicTo(w * .16, h * .78, w * .22, h * .36, w * .38, h * .52)
      ..cubicTo(w * .55, h * .7, w * .62, h * .25, w * .78, h * .25)
      ..cubicTo(w * .88, h * .25, w * .94, h * .34, w, h * .15);
    final fill = Path.from(line)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(
        fill,
        Paint()
          ..shader = const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x5096f6c8), Color(0x0096f6c8)])
              .createShader(Offset.zero & size));
    final paint = Paint()
      ..color = AppTheme.secondaryFixed
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke;
    canvas.drawPath(line, paint);
    final point = Offset(w * .78, h * .25);
    canvas.drawCircle(point, 17, Paint()..color = const Color(0x3396f6c8));
    canvas.drawCircle(point, 7, Paint()..color = AppTheme.navyFixed);
    canvas.drawCircle(point, 7, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_BalanceChart oldDelegate) =>
      oldDelegate.progress != progress;
}

Route<void> authRoute(BuildContext context, Widget screen) {
  final duration = MediaQuery.disableAnimationsOf(context)
      ? Duration.zero
      : const Duration(milliseconds: 220);
  return PageRouteBuilder<void>(
      transitionDuration: duration,
      reverseTransitionDuration: duration,
      pageBuilder: (_, animation, secondary) => screen,
      transitionsBuilder: (_, animation, secondary, child) =>
          FadeTransition(opacity: animation, child: child));
}
