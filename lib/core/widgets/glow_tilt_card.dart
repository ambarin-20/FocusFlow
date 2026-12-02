import 'dart:math' as math;

import 'package:flutter/gestures.dart' show PointerHoverEvent;
import 'package:flutter/material.dart';

/// Card that tilts in 3D towards the mouse, pops up with a glow on hover,
/// and shows a normal border by default with an animated comet light beam
/// on hover (or permanently when [alwaysComet] is true).
class GlowTiltCard extends StatefulWidget {
  const GlowTiltCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(24),
    this.radius = 20,
    this.backgroundColor,
    this.gradient,
    this.borderColor,
    this.hoverBorderColor,
    this.cometHeadColor,
    this.cometTailColor,
    this.hoverScale = 1.016,
    this.hoverLift = 4.0,
    this.tiltIntensity = 1.0,
    this.alwaysComet = false,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final Color? backgroundColor;
  final Gradient? gradient;
  final Color? borderColor;
  final Color? hoverBorderColor;
  final Color? cometHeadColor;
  final Color? cometTailColor;
  final double hoverScale;
  final double hoverLift;
  final double tiltIntensity;
  final bool alwaysComet;
  final VoidCallback? onTap;

  @override
  State<GlowTiltCard> createState() => _GlowTiltCardState();
}

class _GlowTiltCardState extends State<GlowTiltCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _beam = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 4),
  );

  Offset _tilt = Offset.zero;
  bool _hovered = false;

  bool get _shouldAnimate => _hovered;

  @override
  void initState() {
    super.initState();
    if (_shouldAnimate) {
      _beam.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant GlowTiltCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.alwaysComet != widget.alwaysComet) {
      _syncAnimation();
    }
  }

  void _syncAnimation() {
    if (_shouldAnimate) {
      if (!_beam.isAnimating) {
        _beam.repeat();
      }
    } else {
      if (_beam.isAnimating) {
        _beam.stop();
      }
    }
  }

  @override
  void dispose() {
    _beam.dispose();
    super.dispose();
  }

  void _setHovered(bool value) {
    if (_hovered == value) return;
    setState(() {
      _hovered = value;
      if (!value) _tilt = Offset.zero;
    });
    _syncAnimation();
  }

  void _onHover(PointerHoverEvent event) {
    if (_hovered) return;
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    final size = box.size;
    final dx = ((event.localPosition.dx / size.width) - 0.5) * 2;
    final dy = ((event.localPosition.dy / size.height) - 0.5) * 2;
    setState(() {
      _hovered = true;
      _tilt = Offset(
        dx.clamp(-1.0, 1.0).toDouble(),
        dy.clamp(-1.0, 1.0).toDouble(),
      );
    });
    _syncAnimation();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final headColor = widget.cometHeadColor ?? scheme.primary;
    final tailColor =
        widget.cometTailColor ?? widget.cometHeadColor ?? scheme.secondary;

    final borderRadius = BorderRadius.circular(widget.radius);
    final baseBorder =
        widget.borderColor ?? headColor.withValues(alpha: 0.22);
    final activeBorder = widget.hoverBorderColor ?? headColor;
    final showComet = _hovered;

    final innerContent = widget.onTap != null
        ? Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: borderRadius,
              onTap: widget.onTap,
              child: Padding(padding: widget.padding, child: widget.child),
            ),
          )
        : Padding(padding: widget.padding, child: widget.child);

    final card = AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        color: widget.gradient == null
            ? (widget.backgroundColor ?? scheme.surface.withValues(alpha: 0.94))
            : null,
        gradient: widget.gradient,
        borderRadius: borderRadius,
        border: Border.all(
          color: _hovered ? activeBorder : baseBorder,
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: headColor.withValues(alpha: _hovered ? 0.28 : 0.10),
            blurRadius: _hovered ? 30 : 14,
            spreadRadius: _hovered ? 1 : 0,
            offset: Offset(0, _hovered ? 12 : 6),
          ),
        ],
      ),
      child: CustomPaint(
        foregroundPainter: _BeamPainter(
          animation: _beam,
          radius: widget.radius,
          head: headColor,
          tail: tailColor,
          hovered: _hovered,
          showComet: showComet,
        ),
        child: innerContent,
      ),
    );

    const maxAngle = 0.0;

    return MouseRegion(
      cursor: widget.onTap != null
          ? SystemMouseCursors.click
          : MouseCursor.defer,
      onEnter: (_) => _setHovered(true),
      onHover: _onHover,
      onExit: (_) => _setHovered(false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        transform: Matrix4.translationValues(
          0,
          _hovered ? -widget.hoverLift : 0,
          0,
        ),
        child: AnimatedScale(
          scale: _hovered ? widget.hoverScale : 1.0,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          child: TweenAnimationBuilder<Offset>(
            tween: Tween<Offset>(end: _tilt),
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOut,
            child: card,
            builder: (context, tilt, child) {
              if (maxAngle == 0) return child!;
              return Transform(
                alignment: Alignment.center,
                transform: Matrix4.identity()
                  ..setEntry(3, 2, 0.0012)
                  ..rotateX(-tilt.dy * maxAngle)
                  ..rotateY(tilt.dx * maxAngle),
                child: child,
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Draws a glowing comet that runs around the rounded border when [showComet] is true.
class _BeamPainter extends CustomPainter {
  _BeamPainter({
    required this.animation,
    required this.radius,
    required this.head,
    required this.tail,
    required this.hovered,
    required this.showComet,
  }) : super(repaint: animation);

  final Animation<double> animation;
  final double radius;
  final Color head;
  final Color tail;
  final bool hovered;
  final bool showComet;

  @override
  void paint(Canvas canvas, Size size) {
    if (!showComet || size.isEmpty) return;

    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(
      rect.deflate(1),
      Radius.circular(radius),
    );

    final shader = SweepGradient(
      colors: [
        tail.withValues(alpha: 0),
        tail.withValues(alpha: 0),
        tail.withValues(alpha: hovered ? 1.0 : 0.88),
        head,
        tail.withValues(alpha: 0),
      ],
      stops: const [0.0, 0.55, 0.8, 0.95, 1.0],
      transform: GradientRotation(animation.value * 2 * math.pi),
    ).createShader(rect);

    final glow = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = hovered ? 7 : 5.5
      ..shader = shader
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, hovered ? 7 : 5.5);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = hovered ? 2.8 : 2.3
      ..shader = shader;

    canvas.drawRRect(rrect, glow);
    canvas.drawRRect(rrect, line);
  }

  @override
  bool shouldRepaint(covariant _BeamPainter oldDelegate) =>
      oldDelegate.radius != radius ||
      oldDelegate.head != head ||
      oldDelegate.tail != tail ||
      oldDelegate.hovered != hovered ||
      oldDelegate.showComet != showComet;
}
