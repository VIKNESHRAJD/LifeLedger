part of 'main.dart';

class BrandMark extends StatelessWidget {
  final double size;
  final Color color;
  const BrandMark({super.key, this.size = 40, this.color = ink});
  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: CustomPaint(painter: _Mark(color)),
  );
}

class _Mark extends CustomPainter {
  final Color color;
  _Mark(this.color);
  @override
  void paint(Canvas c, Size s) {
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = s.width * .065
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final w = s.width;
    c.drawPath(
      Path()
        ..moveTo(w * .21, w * .15)
        ..lineTo(w * .21, w * .77)
        ..lineTo(w * .79, w * .77),
      p,
    );
    c.drawPath(
      Path()
        ..moveTo(w * .39, w * .15)
        ..lineTo(w * .39, w * .58)
        ..lineTo(w * .79, w * .58),
      p,
    );
    c.drawCircle(
      Offset(w * .72, w * .29),
      w * .10,
      Paint()..color = const Color(0xFFBF8050),
    );
  }

  @override
  bool shouldRepaint(covariant _Mark old) => old.color != color;
}

class Splash extends StatelessWidget {
  final Object? error;
  final VoidCallback retry;
  const Splash({super.key, this.error, required this.retry});
  @override
  Widget build(BuildContext context) =>
      LedgerOpening(error: error, retry: retry);
}
