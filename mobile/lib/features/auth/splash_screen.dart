import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import '../../core/theme/app_theme.dart';

/// Animated startup splash screen with sweeping lime ring & staggered brand entrance.
class StartupSplashScreen extends StatefulWidget {
  final VoidCallback onFinished;

  const StartupSplashScreen({super.key, required this.onFinished});

  @override
  State<StartupSplashScreen> createState() => _StartupSplashScreenState();
}

class _StartupSplashScreenState extends State<StartupSplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _ringSweep;
  late final Animation<double> _logoScale;
  late final Animation<double> _textFade;
  late final Animation<Offset> _textSlide;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1350),
    );

    _ringSweep = CurvedAnimation(
      parent: _ctrl,
      curve: const Interval(0.0, 0.65, curve: Curves.easeOutCubic),
    );
    _logoScale = Tween<double>(begin: 0.72, end: 1.0).animate(
      CurvedAnimation(
        parent: _ctrl,
        curve: const Interval(0.05, 0.55, curve: Curves.easeOutBack),
      ),
    );
    _textFade = CurvedAnimation(
      parent: _ctrl,
      curve: const Interval(0.35, 0.80, curve: Curves.easeOut),
    );
    _textSlide = Tween<Offset>(
      begin: const Offset(0, 0.25),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _ctrl,
        curve: const Interval(0.35, 0.80, curve: Curves.easeOutCubic),
      ),
    );

    _ctrl.forward().then((_) async {
      await Future<void>.delayed(const Duration(milliseconds: 220));
      if (mounted) widget.onFinished();
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AcadColors.darkCanvas,
      body: Container(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(0.0, -0.25),
            radius: 0.95,
            colors: [AcadColors.darkGlowTop, AcadColors.darkCanvas],
          ),
        ),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedBuilder(
                animation: _ctrl,
                builder: (context, _) {
                  return Transform.scale(
                    scale: _logoScale.value,
                    child: SizedBox(
                      width: 108,
                      height: 108,
                      child: CustomPaint(
                        painter: _SplashRingPainter(_ringSweep.value),
                        child: Center(
                          child: Container(
                            width: 78,
                            height: 78,
                            decoration: const BoxDecoration(
                              color: AcadColors.darkCard,
                              shape: BoxShape.circle,
                            ),
                            alignment: Alignment.center,
                            child: const Text(
                              'AT',
                              style: TextStyle(
                                color: AcadColors.lime,
                                fontSize: 28,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -1.0,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 22),
              FadeTransition(
                opacity: _textFade,
                child: SlideTransition(
                  position: _textSlide,
                  child: const Column(
                    children: [
                      Text(
                        'AcadTrack',
                        style: TextStyle(
                          color: AcadColors.darkTextPrimary,
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.8,
                        ),
                      ),
                      SizedBox(height: 6),
                      Text(
                        'ATTENDANCE • MARKS • ELIGIBILITY',
                        style: TextStyle(
                          color: AcadColors.darkTextMuted,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.6,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SplashRingPainter extends CustomPainter {
  final double progress;
  _SplashRingPainter(this.progress);

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 4.5;
    final rect = Offset(stroke / 2, stroke / 2) &
        Size(size.width - stroke, size.height - stroke);

    final track = Paint()
      ..color = AcadColors.darkBorder
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;

    final sweep = Paint()
      ..color = AcadColors.lime
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(rect, 0, math.pi * 2, false, track);
    canvas.drawArc(
      rect,
      -math.pi / 2,
      math.pi * 2 * progress.clamp(0.0, 1.0),
      false,
      sweep,
    );
  }

  @override
  bool shouldRepaint(covariant _SplashRingPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
