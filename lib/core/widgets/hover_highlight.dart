import 'dart:async';

import 'package:flutter/material.dart';

/// Put several [HoverHighlightItem]s inside this group. A soft highlight sits
/// behind them and glides to whichever item the mouse is over.
class HoverHighlightGroup extends StatefulWidget {
  const HoverHighlightGroup({
    super.key,
    required this.child,
    this.color,
    this.radius = 14,
    this.inflate = 0,
    this.glow = false,
  });

  final Widget child;
  final Color? color;
  final double radius;

  /// How far the highlight extends beyond the item (use > 0 for white cards).
  final double inflate;
  final bool glow;

  @override
  State<HoverHighlightGroup> createState() => _HoverHighlightGroupState();
}

class _HoverHighlightGroupState extends State<HoverHighlightGroup> {
  Rect? _rect;
  bool _visible = false;
  int _epoch = 0;
  Timer? _clearTimer;

  void _highlight(RenderBox itemBox) {
    _clearTimer?.cancel();
    final groupBox = context.findRenderObject() as RenderBox?;
    if (groupBox == null ||
        !groupBox.attached ||
        !itemBox.attached ||
        !itemBox.hasSize) {
      return;
    }
    final topLeft = groupBox.globalToLocal(itemBox.localToGlobal(Offset.zero));
    final next = (topLeft & itemBox.size).inflate(widget.inflate);
    setState(() {
      // A fresh key makes the highlight appear in place instead of flying in
      // from the last position.
      if (!_visible) _epoch++;
      _rect = next;
      _visible = true;
    });
  }

  void _clear() {
    _clearTimer?.cancel();
    // Small delay so moving between two items keeps the highlight alive.
    _clearTimer = Timer(const Duration(milliseconds: 150), () {
      if (mounted) setState(() => _visible = false);
    });
  }

  @override
  void dispose() {
    _clearTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = widget.color ?? scheme.secondary.withValues(alpha: 0.30);
    final rect = _rect;

    return _HoverHighlightScope(
      highlight: _highlight,
      clear: _clear,
      child: Stack(
        fit: StackFit.passthrough,
        clipBehavior: Clip.none,
        children: [
          if (rect != null)
            AnimatedPositioned(
              key: ValueKey(_epoch),
              duration: const Duration(milliseconds: 380),
              curve: Curves.easeOutBack,
              left: rect.left,
              top: rect.top,
              width: rect.width,
              height: rect.height,
              child: IgnorePointer(
                child: AnimatedOpacity(
                  opacity: _visible ? 1 : 0,
                  duration: const Duration(milliseconds: 220),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius: BorderRadius.circular(widget.radius),
                      boxShadow: widget.glow
                          ? [
                        BoxShadow(
                          color: scheme.secondary.withValues(alpha: 0.35),
                          blurRadius: 22,
                        ),
                      ]
                          : null,
                    ),
                  ),
                ),
              ),
            ),
          widget.child,
        ],
      ),
    );
  }
}

class HoverHighlightItem extends StatelessWidget {
  const HoverHighlightItem({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scope =
    context.getInheritedWidgetOfExactType<_HoverHighlightScope>();
    if (scope == null) return child;

    return MouseRegion(
      onEnter: (_) {
        final box = context.findRenderObject() as RenderBox?;
        if (box != null) scope.highlight(box);
      },
      onExit: (_) => scope.clear(),
      child: child,
    );
  }
}

class _HoverHighlightScope extends InheritedWidget {
  const _HoverHighlightScope({
    required this.highlight,
    required this.clear,
    required super.child,
  });

  final void Function(RenderBox itemBox) highlight;
  final VoidCallback clear;

  @override
  bool updateShouldNotify(_HoverHighlightScope oldWidget) => false;
}