import 'package:material_ui/material_ui.dart';

/// One short stroke-reveal; no image assets, shaders, or looping particles.
class LedgerOpening extends StatelessWidget {
  final Object? error;
  final VoidCallback retry;
  const LedgerOpening({super.key, this.error, required this.retry});
  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F7),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'LIFE / SYNAPSE',
                  style: TextStyle(
                    color: Color(0xFF0058B8),
                    fontSize: 11,
                    letterSpacing: 3,
                  ),
                ),
                const SizedBox(height: 24),
                RepaintBoundary(
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: 1),
                    duration: reduce
                        ? Duration.zero
                        : const Duration(milliseconds: 480),
                    curve: Curves.easeOutCubic,
                    builder: (_, value, _) => SizedBox.square(
                      dimension: 112,
                      child: CustomPaint(painter: LedgerMarkPainter(value)),
                    ),
                  ),
                ),
                const SizedBox(height: 22),
                const Text(
                  'LifeLedger',
                  style: TextStyle(
                    color: Color(0xFF1D1D1F),
                    fontSize: 40,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -2,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Make room for what matters.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Color(0xFF0058B8), fontSize: 15),
                ),
                const SizedBox(height: 36),
                if (error == null) ...[
                  SizedBox(
                    width: 72,
                    child: LinearProgressIndicator(
                      value: reduce ? 0.5 : null,
                      minHeight: 2,
                      color: const Color(0xFF0058B8),
                      backgroundColor: const Color(0xFFD2D5DD),
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Opening local records',
                    style: TextStyle(color: Color(0xFF0058B8), fontSize: 12),
                  ),
                ] else ...[
                  const Text(
                    'Could not open local storage.',
                    style: TextStyle(color: Color(0xFF1D1D1F)),
                  ),
                  TextButton(
                    onPressed: retry,
                    child: const Text(
                      'Try again',
                      style: TextStyle(color: Color(0xFF0058B8)),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class LedgerMarkPainter extends CustomPainter {
  final double progress;
  LedgerMarkPainter(this.progress);
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * .055
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = const Color(0xFF1D1D1F);
    final guide = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = const Color(0xFFD2D5DD);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(1, 1, w - 2, h - 2),
        const Radius.circular(24),
      ),
      guide,
    );
    final paths = [
      Path()
        ..moveTo(w * .24, h * .20)
        ..lineTo(w * .24, h * .77)
        ..lineTo(w * .78, h * .77),
      Path()
        ..moveTo(w * .42, h * .20)
        ..lineTo(w * .42, h * .57)
        ..lineTo(w * .78, h * .57),
    ];
    for (var i = 0; i < paths.length; i++) {
      final metric = paths[i].computeMetrics().first;
      final p = (progress * 1.35 - i * .25).clamp(0.0, 1.0).toDouble();
      canvas.drawPath(metric.extractPath(0, metric.length * p), line);
    }
    final dot = ((progress - .65) / .35).clamp(0.0, 1.0).toDouble();
    canvas.drawCircle(
      Offset(w * .74, h * .27),
      w * .064 * dot,
      Paint()..color = const Color(0xFF6EDDC1),
    );
  }

  @override
  bool shouldRepaint(covariant LedgerMarkPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

/// Keep Android predictive-back/default transitions for other pages; use a
/// restrained fade/slide only for the new report route.
Route<void> reportRoute(Widget page) => PageRouteBuilder<void>(
  pageBuilder: (_, _, _) => page,
  transitionDuration: const Duration(milliseconds: 240),
  reverseTransitionDuration: const Duration(milliseconds: 180),
  transitionsBuilder: (context, animation, secondary, child) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return child;
    }
    final eased = animation.drive(CurveTween(curve: Curves.easeOutCubic));
    return FadeTransition(
      opacity: eased,
      child: SlideTransition(
        position: eased.drive(
          Tween(begin: const Offset(0, .035), end: Offset.zero),
        ),
        child: child,
      ),
    );
  },
);
