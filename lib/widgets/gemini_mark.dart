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
    final w = size.width;
    final rect = Offset.zero & size;
    final path = _spark(size);

    if (glow > 0) {
      canvas.drawPath(
        path,
        Paint()
          ..color = const Color(0xFF4285F4).withValues(alpha: glow)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, w * 0.35),
      );
    }

    // Blue body with soft red / yellow / green fades from the top, left and bottom tips.
    canvas.save();
    canvas.clipPath(path);
    canvas.drawRect(rect, Paint()..color = const Color(0xFF4285F4));
    void fade(Offset at, Color c) => canvas.drawRect(
          rect,
          Paint()
            ..shader = RadialGradient(
              colors: [c, c.withValues(alpha: 0)],
              stops: const [0.0, 1.0],
            ).createShader(Rect.fromCircle(center: at, radius: w * 0.55)),
        );
    fade(Offset(w * 0.5, 0), const Color(0xFFEA4335)); // top: red
    fade(Offset(0, w * 0.5), const Color(0xFFFBBC04)); // left: yellow
    fade(Offset(w * 0.5, w), const Color(0xFF34A853)); // bottom: green
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _GeminiPainter old) => old.glow != glow;
}
