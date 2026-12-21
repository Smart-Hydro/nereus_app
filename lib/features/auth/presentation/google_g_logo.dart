import 'dart:math' as math;

import 'package:flutter/material.dart';

/// La «G» de Google (cuatro colores) para el botón de inicio de sesión.
class GoogleGLogo extends StatelessWidget {
  const GoogleGLogo({super.key, this.size = 18});

  final double size;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _GPainter());
}

class _GPainter extends CustomPainter {
  static const _blue = Color(0xFF4285F4);
  static const _green = Color(0xFF34A853);
  static const _yellow = Color(0xFFFBBC05);
  static const _red = Color(0xFFEA4335);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final stroke = s * 0.19;
    final rect = Rect.fromCircle(
      center: Offset(s / 2, s / 2),
      radius: (s - stroke) / 2,
    );
    Paint arc(Color c) => Paint()
      ..color = c
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    double deg(double d) => d * math.pi / 180;
    // Ángulos en sentido horario desde las 3 en punto.
    canvas
      ..drawArc(rect, deg(-40), deg(-95), false, arc(_red))
      ..drawArc(rect, deg(-135), deg(-90), false, arc(_yellow))
      ..drawArc(rect, deg(135), deg(-90), false, arc(_green))
      ..drawArc(rect, deg(45), deg(-45), false, arc(_blue));
    // Barra horizontal de la G.
    canvas.drawRect(
      Rect.fromLTWH(s / 2, s / 2 - stroke / 2, s / 2 - stroke * 0.05, stroke),
      Paint()..color = _blue,
    );
  }

  @override
  bool shouldRepaint(_GPainter old) => false;
}
