import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';

class AuroraGlassCard extends StatefulWidget {
  const AuroraGlassCard({
    super.key,
    required this.child,
    this.accentColor = const Color(0xFF38BDF8),
    this.secondaryColor,
    this.tintColor,
    this.opacity = 0.78,
    this.radius = 22,
    this.padding = const EdgeInsets.all(18),
    this.margin,
    this.onTap,
  });

  final Widget child;
  final Color accentColor;
  final Color? secondaryColor;
  final Color? tintColor;
  final double opacity;
  final double radius;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final VoidCallback? onTap;

  @override
  State<AuroraGlassCard> createState() => _AuroraGlassCardState();
}

class _AuroraGlassCardState extends State<AuroraGlassCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _isHovered = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _setHovered(bool value) {
    if (_isHovered == value) return;
    setState(() => _isHovered = value);
    if (value) {
      _controller.repeat();
    } else {
      _controller.stop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final tint = widget.tintColor ?? widget.accentColor;
    final secondary = widget.secondaryColor ?? const Color(0xFF38BDF8);
    final baseAlpha = (widget.opacity * 0.84).clamp(0.70, 0.79);
    final borderRadius = BorderRadius.circular(widget.radius);

    return Container(
      margin: widget.margin,
      child: MouseRegion(
        onEnter: (_) => _setHovered(true),
        onExit: (_) => _setHovered(false),
        cursor: widget.onTap != null
            ? SystemMouseCursors.click
            : SystemMouseCursors.basic,
        child: AnimatedScale(
          scale: _isHovered && widget.onTap != null ? 1.015 : 1.0,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            decoration: BoxDecoration(
              borderRadius: borderRadius,
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF132A46).withValues(
                    alpha: _isHovered ? 0.24 : 0.15,
                  ),
                  blurRadius: _isHovered ? 22 : 14,
                  offset: Offset(0, _isHovered ? 10 : 6),
                ),
                if (_isHovered)
                  BoxShadow(
                    color: widget.accentColor.withValues(alpha: 0.28),
                    blurRadius: 18,
                    spreadRadius: 1,
                  ),
              ],
            ),
            child: ClipRRect(
              borderRadius: borderRadius,
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                child: AnimatedBuilder(
                  animation: _controller,
                  builder: (context, child) {
                    return CustomPaint(
                      foregroundPainter: _CometBorderPainter(
                        progress: _controller.value,
                        radius: widget.radius,
                        accentColor: widget.accentColor,
                        secondaryColor: secondary,
                        isHovered: _isHovered,
                      ),
                      child: child,
                    );
                  },
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: widget.onTap,
                      borderRadius: borderRadius,
                      splashColor: widget.accentColor.withValues(alpha: 0.20),
                      highlightColor: widget.accentColor.withValues(alpha: 0.12),
                      child: Container(
                        padding: widget.padding,
                        decoration: BoxDecoration(
                          borderRadius: borderRadius,
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              Color.alphaBlend(
                                tint.withValues(alpha: _isHovered ? 0.44 : 0.36),
                                const Color(0xFF264A6E).withValues(alpha: baseAlpha),
                              ),
                              Color.alphaBlend(
                                secondary.withValues(alpha: _isHovered ? 0.36 : 0.28),
                                const Color(0xFF345E88).withValues(alpha: baseAlpha),
                              ),
                            ],
                          ),
                        ),
                        child: widget.child,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CometBorderPainter extends CustomPainter {
  _CometBorderPainter({
    required this.progress,
    required this.radius,
    required this.accentColor,
    required this.secondaryColor,
    required this.isHovered,
  });

  final double progress;
  final double radius;
  final Color accentColor;
  final Color secondaryColor;
  final bool isHovered;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(
      rect.deflate(0.8),
      Radius.circular(radius),
    );

    final basePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Colors.white.withValues(alpha: isHovered ? 0.60 : 0.40),
          accentColor.withValues(alpha: isHovered ? 0.72 : 0.46),
          secondaryColor.withValues(alpha: isHovered ? 0.66 : 0.38),
        ],
      ).createShader(rect);

    canvas.drawRRect(rrect, basePaint);

    if (!isHovered) return;

    final angle = progress * 2 * math.pi;
    final cometShader = SweepGradient(
      startAngle: 0,
      endAngle: 2 * math.pi,
      colors: [
        Colors.transparent,
        secondaryColor.withValues(alpha: 0.45),
        accentColor,
        Colors.white,
        Colors.transparent,
      ],
      stops: const [0.0, 0.65, 0.85, 0.96, 1.0],
      transform: GradientRotation(angle),
    ).createShader(rect);

    final glowPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.2
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5)
      ..shader = cometShader;

    final beamPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..shader = cometShader;

    canvas.drawRRect(rrect, glowPaint);
    canvas.drawRRect(rrect, beamPaint);
  }

  @override
  bool shouldRepaint(covariant _CometBorderPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.isHovered != isHovered ||
        oldDelegate.accentColor != accentColor ||
        oldDelegate.secondaryColor != secondaryColor;
  }
}