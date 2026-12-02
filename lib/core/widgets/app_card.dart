import 'package:flutter/material.dart';

/// White card with a soft blue shadow. On hover it lifts, grows slightly,
/// gets a blue border and a bigger shadow. On press it shrinks a little.
class AppCard extends StatefulWidget {
  const AppCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(20),
    this.interactive = true,
    this.radius = 16,
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;

  /// Set to false for cards that contain forms (no hover pop).
  final bool interactive;
  final double radius;

  @override
  State<AppCard> createState() => _AppCardState();
}

class _AppCardState extends State<AppCard> {
  bool _hovered = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final lifted = widget.interactive && _hovered;
    final radius = BorderRadius.circular(widget.radius);

    Widget content = Padding(padding: widget.padding, child: widget.child);
    if (widget.onTap != null) {
      content = Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: radius,
          onTap: widget.onTap,
          onHighlightChanged: (value) => setState(() => _pressed = value),
          child: content,
        ),
      );
    }

    return MouseRegion(
      cursor:
      widget.onTap != null ? SystemMouseCursors.click : MouseCursor.defer,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedSlide(
        offset: Offset(0, lifted ? -0.015 : 0),
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        child: AnimatedScale(
          scale: _pressed ? 0.98 : (lifted ? 1.02 : 1.0),
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            decoration: BoxDecoration(
              color: scheme.surface,
              borderRadius: radius,
              border: Border.all(
                color: lifted ? scheme.secondary : Colors.transparent,
                width: 1.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: scheme.primary.withValues(alpha: lifted ? 0.28 : 0.10),
                  blurRadius: lifted ? 28 : 12,
                  offset: Offset(0, lifted ? 12 : 4),
                ),
              ],
            ),
            child: content,
          ),
        ),
      ),
    );
  }
}