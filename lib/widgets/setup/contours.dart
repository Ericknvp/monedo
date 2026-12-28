import 'package:flutter/material.dart';

class SetupContours extends CustomPainter {
  const SetupContours();
  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()
      ..color = const Color(0x1896f6c8)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (int i = 0; i < 18; i++) {
      final y = size.height * .53 + i * 9;
      canvas.drawPath(
          Path()
            ..moveTo(0, y)
            ..cubicTo(size.width * .48, y - 190, size.width * .53, y + 120,
                size.width, y - 90),
          pen);
    }
  }

  @override
  bool shouldRepaint(SetupContours oldDelegate) => false;
}
