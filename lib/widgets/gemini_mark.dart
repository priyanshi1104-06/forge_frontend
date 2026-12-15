import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Google Gemini spark: four-colour gradient with a soft, slowly breathing glow.
class GeminiMark extends StatefulWidget {
  final double size;
  final bool glow;
  const GeminiMark({super.key, this.size = 16, this.glow = true});

  @override
  State<GeminiMark> createState() => _GeminiMarkState();
}

class _GeminiMarkState extends State<GeminiMark> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 2200))..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (_, __) => CustomPaint(
        size: Size.square(widget.size),
        painter: _GeminiPainter(widget.glow ? 0.35 + 0.35 * Curves.easeInOut.transform(_c.value) : 0),
      ),
    );
  }
}

class _GeminiPainter extends CustomPainter {
  final double glow;
  _GeminiPainter(this.glow);

  Path _spark(Size size) {
    final s = size.width / 24;
    final r = Radius.circular(14.3 * s);
    return Path()
      ..moveTo(12 * s, 24 * s)
      ..arcToPoint(Offset(0, 12 * s), radius: r, clockwise: false)
      ..arcToPoint(Offset(12 * s, 0), radius: r, clockwise: false)
      ..arcToPoint(Offset(24 * s, 12 * s), radius: r, clockwise: false)
      ..arcToPoint(Offset(12 * s, 24 * s), radius: r, clockwise: false)
      ..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    // right = blue, bottom = green, left = yellow, top = red (like the Gemini spark)
    const shader = SweepGradient(
      startAngle: 0,
      endAngle: 2 * math.pi,
      colors: [
        Color(0xFF4285F4),
        Color(0xFF34A853),
        Color(0xFFFBBC04),
        Color(0xFFEA4335),
        Color(0xFF4285F4),
      ],
      stops: [0.0, 0.25, 0.5, 0.75, 1.0],
    );
    final path = _spark(size);
    if (glow > 0) {
      canvas.drawPath(
        path,
        Paint()
          ..shader = shader.createShader(rect)
          ..colorFilter = ColorFilter.mode(Colors.white.withValues(alpha: glow), BlendMode.modulate)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, size.width * 0.35),
      );
    }
    canvas.drawPath(path, Paint()..shader = shader.createShader(rect));
  }

  @override
  bool shouldRepaint(covariant _GeminiPainter old) => old.glow != glow;
}
