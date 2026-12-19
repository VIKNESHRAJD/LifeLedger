import 'prism_style.dart';

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'luna_store.dart';

int? recordedCycleDay(List<LunaPeriod> periods, String day) {
  String? start;
  for (final p in periods) {
    if (p.start.compareTo(day) <= 0 &&
        (start == null || p.start.compareTo(start) > 0)) {
      start = p.start;
    }
  }
  return start == null
      ? null
      : lunaDate(day).difference(lunaDate(start)).inDays + 1;
}

class CycleGuide extends StatelessWidget {
  final LunaData data;
  final String day;
  const CycleGuide({super.key, required this.data, required this.day});
  @override
  Widget build(BuildContext context) {
    final n = recordedCycleDay(data.periods, day);
    final logged = data.periods.any(
      (p) =>
          p.start == day ||
          (p.end != null &&
              p.start.compareTo(day) <= 0 &&
              p.end!.compareTo(day) >= 0),
    );
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(day, style: theme.textTheme.labelLarge),
        Text(
          n == null ? 'No previous start logged' : 'Cycle day $n',
          style: theme.textTheme.headlineMedium,
        ),
        if (logged) const Text('Recorded period'),
        const SizedBox(height: 8),
        const Text(
          'Count from the most recent logged start. A missing period entry can change this count. Dates alone cannot confirm ovulation.',
        ),
        const Divider(height: 32),
        for (final stage in const [
          (
            '01',
            'Menstruation',
            'Day 1 is the first day of your period. As oestrogen and progesterone fall, the uterus sheds its lining. Record flow, cramps and the last day of bleeding. Log spotting separately.',
          ),
          (
            '02',
            'Follicular phase',
            'This also begins on Day 1. Follicle-stimulating hormone helps follicles grow in the ovaries. Rising oestrogen rebuilds the uterine lining. This phase ends at ovulation and can vary in length.',
          ),
          (
            '03',
            'Ovulation',
            'A surge of luteinising hormone triggers egg release. You may notice clearer, slippery discharge or no changes at all. Ovulation can happen earlier or later than Day 14, or may not occur.',
          ),
          (
            '04',
            'Luteal phase',
            'After ovulation, progesterone helps maintain the lining. You may notice breast tenderness, bloating or mood changes. If pregnancy does not occur, hormone levels usually fall and the next period begins a new Day 1.',
          ),
        ])
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: const Color(0xFFBD004D),
                  foregroundColor: Colors.white,
                  child: Text(stage.$1),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(stage.$2, style: theme.textTheme.titleMedium),
                      const SizedBox(height: 4),
                      Text(stage.$3, style: const TextStyle(height: 1.45)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        const Text(
          'This guide describes a typical ovulatory cycle. Hormonal contraception can change these patterns. Do not use these estimates for birth control.',
        ),
        const SizedBox(height: 12),
        const Text('Sources · Cleveland Clinic and Office on Women’s Health'),
      ],
    );
  }
}

class RoseTouch extends StatefulWidget {
  final Widget child;
  const RoseTouch({super.key, required this.child});
  @override
  State<RoseTouch> createState() => _RoseTouchState();
}

class _RoseTouchState extends State<RoseTouch>
    with SingleTickerProviderStateMixin {
  late final pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 680),
    value: 1,
  );
  Offset origin = Offset.zero;
  @override
  void dispose() {
    pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final quiet =
        (!PrismAppearance.style.value.motion ||
            MediaQuery.disableAnimationsOf(context)) ||
        MediaQuery.highContrastOf(context);
    return Listener(
      onPointerDown: (e) {
        if (!quiet) {
          origin = e.localPosition;
          pulse.forward(from: 0);
        }
      },
      child: Stack(
        fit: StackFit.expand,
        children: [
          widget.child,
          if (!quiet)
            IgnorePointer(
              child: RepaintBoundary(
                child: CustomPaint(painter: _Bloom(pulse, () => origin)),
              ),
            ),
        ],
      ),
    );
  }
}

class _Bloom extends CustomPainter {
  final Animation<double> pulse;
  final Offset Function() point;
  _Bloom(this.pulse, this.point) : super(repaint: pulse);
  @override
  void paint(Canvas c, Size size) {
    final t = pulse.value;
    if (t >= 1) {
      return;
    }
    final o = point(), fade = 1 - t;
    final glow = Rect.fromCircle(center: o, radius: 46 + 48 * t);
    c.drawOval(
      glow,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFFFF1493).withValues(alpha: .42 * fade),
            const Color(0x00FF245C),
          ],
        ).createShader(glow),
    );
    final brush = Paint();
    for (var i = 0; i < 19; i++) {
      final a = i * 2.4, r = (34 + i % 6 * 12) * (1 - fade * fade);
      c.save();
      c.translate(o.dx + math.cos(a) * r, o.dy + math.sin(a) * r + 24 * t * t);
      c.rotate(a + t * 3);
      brush.color = const [
        Color(0xFFFF1493),
        Color(0xFFFF245C),
        Color(0xFFFFB5DA),
        Color(0xFFFFEDAA),
      ][i % 4].withValues(alpha: fade);
      if (i.isEven) {
        c.drawPath(
          Path()
            ..moveTo(0, 7)
            ..cubicTo(-11, -3, -3, -10, 0, -5)
            ..cubicTo(5, -10, 9, -2, 0, 7),
          brush,
        );
      } else {
        c.drawPath(
          Path()
            ..moveTo(0, -6)
            ..lineTo(1, -1)
            ..lineTo(5, 0)
            ..lineTo(1, 1)
            ..lineTo(0, 6)
            ..lineTo(-1, 1)
            ..lineTo(-5, 0)
            ..lineTo(-1, -1)
            ..close(),
          brush,
        );
      }
      c.restore();
    }
  }

  @override
  bool shouldRepaint(_Bloom old) => old.pulse != pulse;
}
