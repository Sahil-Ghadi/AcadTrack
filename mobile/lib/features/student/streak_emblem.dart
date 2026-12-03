import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// A short ignition on entry or score change. The resting frame stays still.
class StreakEmblem extends StatelessWidget {
  const StreakEmblem({super.key, required this.sessions, required this.size});
  final int sessions;
  final double size;

  @override
  Widget build(BuildContext context) {
    final animate = sessions > 0 && !MediaQuery.disableAnimationsOf(context);
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: TweenAnimationBuilder<double>(
          key: ValueKey((sessions, animate)),
          tween: Tween(begin: animate ? 0.0 : 1.0, end: 1.0),
          duration: animate
              ? const Duration(milliseconds: 1050)
              : Duration.zero,
          builder: (_, phase, _) => CustomPaint(
            size: Size.square(size),
            painter: _FlamePainter(phase, sessions > 0),
          ),
        ),
      ),
    );
  }
}

class _FlamePainter extends CustomPainter {
  const _FlamePainter(this.phase, this.lit);
  final double phase;
  final bool lit;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 100);
    const amber = Color(0xFFFFBE62);
    final paint = Paint();
    const center = Offset(50, 54);
    canvas.drawCircle(center, 39, paint..color = const Color(0xFF373145));
    paint
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..color = lit ? const Color(0xFF906646) : const Color(0xFF585568);
    canvas.drawCircle(center, 39, paint);
    paint.style = PaintingStyle.fill;
    canvas.save();
    final pulse = math.sin(phase * math.pi * 3) * (1 - phase);
    canvas.translate(50, 76);
    canvas.scale(1 - .09 * pulse, 1 + .18 * pulse);
    canvas.translate(-50, -76);
    final flame = Path()
      ..moveTo(50, 79)
      ..cubicTo(28, 78, 27, 58, 39, 44)
      ..quadraticBezierTo(39, 51, 43, 54)
      ..cubicTo(49, 47, 55, 34, 51, 22)
      ..cubicTo(74, 37, 61, 48, 66, 54)
      ..quadraticBezierTo(70, 52, 71, 47)
      ..cubicTo(81, 67, 65, 81, 50, 79);
    canvas.drawPath(
      flame,
      paint..color = lit ? const Color(0xFFFF8751) : const Color(0xFF81798E),
    );
    final core = Path()
      ..moveTo(51, 76)
      ..cubicTo(43, 75, 39, 69, 45, 61)
      ..quadraticBezierTo(52, 53, 54, 46)
      ..cubicTo(56, 55, 68, 68, 56, 75)
      ..close();
    canvas.drawPath(core, paint..color = lit ? amber : const Color(0xFFACA4B7));
    canvas.restore();
    if (lit) {
      for (final point in const [
        Offset(22, 29),
        Offset(77, 23),
        Offset(84, 39),
      ]) {
        final y = point.dy + 9 * (1 - phase);
        final star = Path()
          ..moveTo(point.dx, y - 4)
          ..lineTo(point.dx + 2.3, y)
          ..lineTo(point.dx, y + 4)
          ..lineTo(point.dx - 2.3, y)
          ..close();
        canvas.drawPath(star, paint..color = amber.withValues(alpha: phase));
      }
    }
  }

  @override
  bool shouldRepaint(_FlamePainter old) => phase != old.phase || lit != old.lit;
}
