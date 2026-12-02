import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Flutter equivalent of the segmented-gap AnimatedCircularProgressBar.
class AnimatedCircularProgressBar extends StatelessWidget {
  const AnimatedCircularProgressBar({
    super.key,
    required this.value,
    this.min = 0,
    this.max = 100,
    this.gaugePrimaryColor = const Color(0xFF38BDF8),
    this.gaugeSecondaryColor = const Color(0x2EFFFFFF),
    this.size = 96,
    this.strokeWidth,
    this.duration = const Duration(milliseconds: 1000),
    this.showPercentSign = true,
    this.textStyle,
    this.subtitle,
    this.subtitleStyle,
    this.centerBuilder,
  });

  final double value;
  final double min;
  final double max;
  final Color gaugePrimaryColor;
  final Color gaugeSecondaryColor;
  final double size;
  final double? strokeWidth;
  final Duration duration;
  final bool showPercentSign;
  final TextStyle? textStyle;
  final String? subtitle;
  final TextStyle? subtitleStyle;
  final Widget Function(
      BuildContext context,
      double animatedValue,
      double percent,
      )? centerBuilder;

  @override
  Widget build(BuildContext context) {
    final span = (max - min) <= 0 ? 1.0 : (max - min);
    final targetPercent = (((value - min) / span) * 100).clamp(0.0, 100.0);
    final resolvedStroke = strokeWidth ?? (size * 0.10);

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: targetPercent),
      duration: duration,
      curve: Curves.easeOutCubic,
      builder: (context, animatedPercent, _) {
        final animatedValue = min + (animatedPercent / 100.0) * span;
        final displayInt = animatedPercent.round();

        return SizedBox(
          width: size,
          height: size,
          child: CustomPaint(
            painter: _SegmentedCircularGaugePainter(
              percent: animatedPercent,
              primaryColor: gaugePrimaryColor,
              secondaryColor: gaugeSecondaryColor,
              strokeWidth: resolvedStroke,
            ),
            child: Center(
              child: centerBuilder != null
                  ? centerBuilder!(context, animatedValue, animatedPercent)
                  : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    showPercentSign ? '$displayInt%' : '$displayInt',
                    style: textStyle ??
                        TextStyle(
                          color: Colors.white,
                          fontSize: size * 0.21,
                          fontWeight: FontWeight.w900,
                          height: 1.05,
                        ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      style: subtitleStyle ??
                          TextStyle(
                            color: const Color(0xFFBAE6FD),
                            fontSize: math.max(8, size * 0.095),
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.7,
                          ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _SegmentedCircularGaugePainter extends CustomPainter {
  _SegmentedCircularGaugePainter({
    required this.percent,
    required this.primaryColor,
    required this.secondaryColor,
    required this.strokeWidth,
  });

  final double percent;
  final Color primaryColor;
  final Color secondaryColor;
  final double strokeWidth;

  static const double _gapPercent = 5.0;

  double _degToRad(double deg) => deg * math.pi / 180.0;
  double _percentToRad(double p) => _degToRad(p * 3.6);

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width - strokeWidth) / 2;
    if (radius <= 0) return;

    final rect = Rect.fromCircle(center: center, radius: radius);

    // Secondary track arc with 5% rounded gaps when percent <= 90
    if (percent <= 90 && percent >= 0) {
      final secondaryPercent = 90.0 - percent;
      if (secondaryPercent > 0) {
        final secondaryPaint = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth
          ..strokeCap = StrokeCap.round
          ..color = secondaryColor;

        final startAngle = _degToRad(-90.0 - (_gapPercent * 3.6));
        final sweepAngle = -_percentToRad(secondaryPercent);
        canvas.drawArc(rect, startAngle, sweepAngle, false, secondaryPaint);
      }
    }

    // Primary progress arc
    if (percent > 0) {
      final primaryPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round
        ..color = primaryColor;

      final startAngle = _degToRad(-90.0);
      final sweepAngle = _percentToRad(percent);
      canvas.drawArc(rect, startAngle, sweepAngle, false, primaryPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _SegmentedCircularGaugePainter oldDelegate) {
    return oldDelegate.percent != percent ||
        oldDelegate.primaryColor != primaryColor ||
        oldDelegate.secondaryColor != secondaryColor ||
        oldDelegate.strokeWidth != strokeWidth;
  }
}