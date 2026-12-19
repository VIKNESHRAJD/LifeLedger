import 'dart:math';

import 'package:material_ui/material_ui.dart';

/// A single short, non-interactive overlay. Randomness is stable per frame.
class ScholarGlitter extends StatelessWidget {
  final Animation<double> animation;
  final Offset origin;
  const ScholarGlitter({
    super.key,
    required this.animation,
    required this.origin,
  });
  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: RepaintBoundary(
      child: CustomPaint(
        painter: _GlitterPainter(animation, origin),
        size: Size.infinite,
      ),
    ),
  );
}

class _GlitterPainter extends CustomPainter {
  final Animation<double> animation;
  final Offset origin;
  _GlitterPainter(this.animation, this.origin) : super(repaint: animation);
  static const colors = [
    Color(0xFFFFC857),
    Color(0xFF83D7BA),
    Color(0xFF75B5FF),
    Color(0xFFD9A3FF),
    Color(0xFFFF8B79),
    Color(0xFFF6F0C6),
  ];
  @override
  void paint(Canvas canvas, Size size) {
    final random = Random(27);
    final t = animation.value;
    if (t <= 0 || t >= 1) {
      return;
    }
    final fade = (1 - t).clamp(0.0, 1.0).toDouble();
    for (var i = 0; i < 62; i++) {
      final angle = -pi * random.nextDouble();
      final velocity = 110 + random.nextDouble() * 470;
      final radius = 2 + random.nextDouble() * 4;
      final x = origin.dx + cos(angle) * velocity * t;
      final y = origin.dy + sin(angle) * velocity * t + 340 * t * t;
      final paint = Paint()
        ..color = colors[i % colors.length].withValues(alpha: fade);
      if (i % 4 == 0) {
        canvas.save();
        canvas.translate(x, y);
        canvas.rotate(angle + t * 5);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset.zero,
              width: radius * 1.3,
              height: radius * 2.4,
            ),
            const Radius.circular(1),
          ),
          paint,
        );
        canvas.restore();
      } else {
        canvas.drawCircle(Offset(x, y), radius, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _GlitterPainter oldDelegate) =>
      oldDelegate.origin != origin || oldDelegate.animation != animation;
}
