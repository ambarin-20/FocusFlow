import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/widgets/morphing_block_timer.dart';
import '../../../providers/pomodoro_provider.dart';

/// Mode-based palette (used by ModeSelector & TimerControls).
class ModePalette {
  const ModePalette(this.start, this.end);

  final Color start;
  final Color end;

  List<Color> get colors => [start, end];

  static ModePalette of(PomodoroMode mode) {
    switch (mode) {
      case PomodoroMode.focus:
        return const ModePalette(Color(0xFF00B4D8), Color(0xFF355C7D));
      case PomodoroMode.shortBreak:
        return const ModePalette(Color(0xFF22C55E), Color(0xFF0D9488));
      case PomodoroMode.longBreak:
        return const ModePalette(Color(0xFFF59E0B), Color(0xFFF97316));
    }
  }
}

/// Time-elapsed dynamic palette: Idle (Clean) -> Green -> Orange -> Red.
class TimerPhaseColors {
  const TimerPhaseColors({
    required this.primary,
    required this.secondary,
    required this.cardBgStart,
    required this.cardBgEnd,
    required this.badgeBg,
  });

  final Color primary;
  final Color secondary;
  final Color cardBgStart;
  final Color cardBgEnd;
  final Color badgeBg;

  static TimerPhaseColors fromProgress(double progress, PomodoroStatus status) {
    // 1st stopwatch state: untouched / idle at 0%
    if (status == PomodoroStatus.idle && progress <= 0.001) {
      return const TimerPhaseColors(
        primary: Color(0xFF355C7D),
        secondary: Color(0xFF00B4D8),
        cardBgStart: Color(0xFFFFFFFF),
        cardBgEnd: Color(0xFFF4F8FD),
        badgeBg: Color(0xFFE0F2FE),
      );
    }

    const green = TimerPhaseColors(
      primary: Color(0xFF16A34A),
      secondary: Color(0xFF22C55E),
      cardBgStart: Color(0xFFF3FDF7),
      cardBgEnd: Color(0xFFDCFCE7),
      badgeBg: Color(0xFFDCFCE7),
    );

    const orange = TimerPhaseColors(
      primary: Color(0xFFEA580C),
      secondary: Color(0xFFF97316),
      cardBgStart: Color(0xFFFFF9F2),
      cardBgEnd: Color(0xFFFFEDD5),
      badgeBg: Color(0xFFFFEDD5),
    );

    const red = TimerPhaseColors(
      primary: Color(0xFFDC2626),
      secondary: Color(0xFFEF4444),
      cardBgStart: Color(0xFFFFF5F5),
      cardBgEnd: Color(0xFFFEE2E2),
      badgeBg: Color(0xFFFEE2E2),
    );

    if (progress <= 0.33) {
      return green;
    } else if (progress <= 0.66) {
      final t = ((progress - 0.33) / 0.33).clamp(0.0, 1.0);
      return _lerp(green, orange, t);
    } else {
      final t = ((progress - 0.66) / 0.34).clamp(0.0, 1.0);
      return _lerp(orange, red, t);
    }
  }

  static TimerPhaseColors _lerp(
      TimerPhaseColors a,
      TimerPhaseColors b,
      double t,
      ) {
    return TimerPhaseColors(
      primary: Color.lerp(a.primary, b.primary, t)!,
      secondary: Color.lerp(a.secondary, b.secondary, t)!,
      cardBgStart: Color.lerp(a.cardBgStart, b.cardBgStart, t)!,
      cardBgEnd: Color.lerp(a.cardBgEnd, b.cardBgEnd, t)!,
      badgeBg: Color.lerp(a.badgeBg, b.badgeBg, t)!,
    );
  }
}

String formatClock(int seconds) {
  final m = (seconds ~/ 60).toString().padLeft(2, '0');
  final s = (seconds % 60).toString().padLeft(2, '0');
  return '$m:$s';
}

/// Stopwatch-style dial with top crown, angled peg, dynamic Green->Orange->Red
/// pie wedge & ticks, and floating morphing block-matrix timer pod.
class PomodoroDial extends StatelessWidget {
  const PomodoroDial({
    super.key,
    required this.mode,
    required this.status,
    required this.remainingSeconds,
    required this.progress,
    required this.block,
  });

  final PomodoroMode mode;
  final PomodoroStatus status;
  final int remainingSeconds;
  final double progress;
  final int block;

  String get _badge {
    switch (status) {
      case PomodoroStatus.paused:
        return 'PAUSED';
      case PomodoroStatus.running:
        return mode.isFocus ? 'FOCUS FLOW' : 'ON BREAK';
      case PomodoroStatus.idle:
        return 'READY';
    }
  }

  String get _caption {
    switch (mode) {
      case PomodoroMode.focus:
        return 'Session $block of ${PomodoroProvider.blocksPerCycle} • ${mode.minutes}m';
      case PomodoroMode.shortBreak:
        return 'Short break • ${mode.minutes}m';
      case PomodoroMode.longBreak:
        return 'Long break • ${mode.minutes}m';
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final phase = TimerPhaseColors.fromProgress(progress, status);
    final xpEarned = mode.isFocus ? mode.minutes : 5;
    final digitColor =
    Color.lerp(phase.primary, const Color(0xFF0F172A), 0.16)!;

    return LayoutBuilder(
      builder: (context, constraints) {
        final dialSize = math.min(constraints.maxWidth, 286.0);
        const topCrownHeight = 20.0;
        final pod = dialSize * 0.62;

        return Center(
          child: SizedBox(
            width: dialSize,
            height: dialSize + topCrownHeight,
            child: Stack(
              alignment: Alignment.bottomCenter,
              children: [
                // Stopwatch crown + dial face + pie wedge
                CustomPaint(
                  size: Size(dialSize, dialSize + topCrownHeight),
                  painter: _StopwatchDialPainter(
                    progress: progress,
                    phase: phase,
                    topOffset: topCrownHeight,
                  ),
                ),

                // Floating central morphing-block digital display pod
                Positioned(
                  bottom: (dialSize - pod) / 2,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 350),
                    width: pod,
                    height: pod,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.96),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: phase.secondary.withValues(alpha: 0.25),
                        width: 1.5,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: phase.primary.withValues(alpha: 0.20),
                          blurRadius: 22,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    padding: EdgeInsets.all(pod * 0.08),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // Status pill
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: phase.badgeBg,
                              borderRadius: BorderRadius.circular(99),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 6,
                                  height: 6,
                                  decoration: BoxDecoration(
                                    color: phase.primary,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  _badge,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: phase.primary,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 1.0,
                                    fontSize: 10,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 8),

                          // 3x5 Morphing Block Countdown Digits
                          MorphingBlockTimer(
                            remainingSeconds: remainingSeconds,
                            blockSize: pod * 0.034,
                            gap: pod * 0.012,
                            digitSpacing: pod * 0.042,
                            activeColor: digitColor,
                            glowColor: phase.secondary,
                          ),
                          const SizedBox(height: 4),

                          // Splitter notch
                          Container(
                            width: pod * 0.48,
                            height: 1,
                            margin: const EdgeInsets.symmetric(vertical: 4),
                            color: const Color(0xFFCBD5E1),
                          ),

                          // Session info
                          Text(
                            _caption,
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontWeight: FontWeight.w700,
                              fontSize: 11,
                              color: const Color(0xFF606F86),
                            ),
                          ),
                          const SizedBox(height: 5),

                          // Study XP Pill
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFFFBEB),
                              borderRadius: BorderRadius.circular(99),
                              border: Border.all(
                                color: const Color(0xFFFDE68A),
                              ),
                            ),
                            child: Text(
                              '🔥 +$xpEarned Study XP',
                              style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF92400E),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _StopwatchDialPainter extends CustomPainter {
  const _StopwatchDialPainter({
    required this.progress,
    required this.phase,
    required this.topOffset,
  });

  final double progress;
  final TimerPhaseColors phase;
  final double topOffset;

  static const int _ticks = 60;

  @override
  void paint(Canvas canvas, Size size) {
    const casing = Color(0xFF2C4863);
    final dialDiameter = size.height - topOffset;
    final radius = dialDiameter / 2;
    final center = Offset(size.width / 2, topOffset + radius);

    // 1. Top Stopwatch Crown Button & Neck
    final neckRect = Rect.fromCenter(
      center: Offset(center.dx, topOffset - 2),
      width: 16,
      height: 10,
    );
    canvas.drawRect(neckRect, Paint()..color = const Color(0xFF1E3347));

    final crownRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(center.dx, topOffset - 10),
        width: 38,
        height: 11,
      ),
      const Radius.circular(4),
    );
    canvas.drawRRect(crownRect, Paint()..color = casing);

    // 2. Angled Top-Right Lap Trigger Peg
    canvas.save();
    const pegAngle = -math.pi / 4; // 45 deg top-right
    final pegDistance = radius + 3;
    final pegCenter = Offset(
      center.dx + math.cos(pegAngle) * pegDistance,
      center.dy + math.sin(pegAngle) * pegDistance,
    );
    canvas.translate(pegCenter.dx, pegCenter.dy);
    canvas.rotate(math.pi / 4);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset.zero, width: 22, height: 11),
        const Radius.circular(3),
      ),
      Paint()..color = casing,
    );
    canvas.restore();

    // 3. Outer Dial Casing & Shadow
    final face = Path()
      ..addOval(Rect.fromCircle(center: center, radius: radius - 2));
    canvas.drawShadow(face, phase.primary.withValues(alpha: 0.45), 12, true);
    canvas.drawCircle(center, radius - 2, Paint()..color = Colors.white);
    canvas.drawCircle(
      center,
      radius - 2,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.5
        ..color = casing,
    );

    // 4. Elapsed Stopwatch Pie Wedge (Green -> Orange -> Red)
    final wedgeRadius = radius - 10;
    if (progress > 0) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: wedgeRadius),
        -math.pi / 2,
        2 * math.pi * progress,
        true,
        Paint()..color = phase.secondary.withValues(alpha: 0.34),
      );
    }

    // 5. Outer Cyber Radial Ticks Ring
    final tickOuter = radius - 12;
    final tickInner = radius - 26;
    final lit = (progress * _ticks).round();
    for (var i = 0; i < _ticks; i++) {
      final angle = -math.pi / 2 + i * 2 * math.pi / _ticks;
      final dir = Offset(math.cos(angle), math.sin(angle));
      final paint = Paint()
        ..strokeCap = StrokeCap.round
        ..strokeWidth = i % 5 == 0 ? 3.8 : 2.2
        ..color = i < lit
            ? Color.lerp(phase.secondary, phase.primary, i / _ticks)!
            : const Color(0xFFE2ECF6);
      canvas.drawLine(
        center + dir * tickInner,
        center + dir * tickOuter,
        paint,
      );
    }

    // 6. Stopwatch Precision Hand
    final handAngle = -math.pi / 2 + 2 * math.pi * progress;
    canvas.drawLine(
      center,
      center +
          Offset(math.cos(handAngle), math.sin(handAngle)) * (tickInner - 2),
      Paint()
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 3.2
        ..color = casing,
    );
  }

  @override
  bool shouldRepaint(_StopwatchDialPainter old) =>
      old.progress != progress || old.phase != phase;
}