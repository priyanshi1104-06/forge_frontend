import 'package:flutter/material.dart';

/// Google Gemini sparkle mark, drawn in code (no image asset needed).
class GeminiMark extends StatelessWidget {
  final double size;
  const GeminiMark({super.key, this.size = 16});

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _GeminiPainter());
}

class _GeminiPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24;
    final r = Radius.circular(14.3 * s);
    final path = Path()
      ..moveTo(12 * s, 24 * s)
      ..arcToPoint(Offset(0, 12 * s), radius: r, clockwise: false)
      ..arcToPoint(Offset(12 * s, 0), radius: r, clockwise: false)
      ..arcToPoint(Offset(24 * s, 12 * s), radius: r, clockwise: false)
      ..arcToPoint(Offset(12 * s, 24 * s), radius: r, clockwise: false)
      ..close();
    final paint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.bottomLeft,
        end: Alignment.topRight,
        colors: [Color(0xFF1BA1E3), Color(0xFF5489D6), Color(0xFF9B72CB), Color(0xFFD96570)],
        stops: [0.0, 0.4, 0.75, 1.0],
      ).createShader(Offset.zero & size);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
