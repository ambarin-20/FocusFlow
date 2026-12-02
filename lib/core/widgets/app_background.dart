import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

class _Blob {
  const _Blob(
      this.color,
      this.size,
      this.cx,
      this.cy,
      this.rx,
      this.ry,
      this.speed,
      this.phase,
      this.alpha,
      );

  final Color color;
  final double size; // fraction of the larger screen side
  final double cx; // centre, fraction of width
  final double cy; // centre, fraction of height
  final double rx; // movement radius, fraction of width
  final double ry; // movement radius, fraction of height
  final int speed; // full cycles per loop
  final double phase;
  final double alpha;
}

// Resting blobs stay in the blue family of the app theme.
const _blobs = <_Blob>[
  _Blob(Color(0xFF6C9BCF), 0.85, 0.20, 0.25, 0.18, 0.12, 1, 0.0, 0.55),
  _Blob(Color(0xFF7FD6EE), 0.75, 0.80, 0.30, 0.16, 0.15, 2, 1.6, 0.60),
  _Blob(Color(0xFF355C7D), 0.70, 0.70, 0.85, 0.20, 0.10, 1, 3.1, 0.22),
  _Blob(Color(0xFF9DB7F2), 0.65, 0.15, 0.85, 0.15, 0.12, 3, 4.4, 0.50),
  _Blob(Color(0xFFFFFFFF), 0.55, 0.50, 0.50, 0.25, 0.20, 2, 5.2, 0.45),
];

// Colours that follow the mouse and slowly change: pink, orange, yellow.
const _warm = <Color>[
  Color(0xFFFF6FA5),
  Color(0xFFFF9A3D),
  Color(0xFFFFD43B),
];

Color _cycle(double v) {
  final scaled = (v % 1.0) * _warm.length;
  final i = scaled.floor() % _warm.length;
  final next = (i + 1) % _warm.length;
  return Color.lerp(_warm[i], _warm[next], scaled - scaled.floor())!;
}

class _Trail {
  const _Trail(this.size, this.follow, this.alpha, this.cycles, this.offset);

  final double size; // fraction of the larger screen side
  final double follow; // how fast it chases the one in front (0..1)
  final double alpha;
  final int cycles; // colour cycles per background loop
  final double offset;
}

const _trails = <_Trail>[
  _Trail(0.36, 0.10, 0.42, 3, 0.0),
  _Trail(0.30, 0.10, 0.40, 4, 0.33),
  _Trail(0.25, 0.10, 0.38, 5, 0.66),
];

/// Pastel gradient with slowly moving blue blobs. On a mouse device a deep blue
/// blob follows the pointer, with pink, orange and yellow blobs trailing it.
/// Put a transparent Scaffold inside it.
class AppBackground extends StatefulWidget {
  const AppBackground({super.key, required this.child});

  final Widget child;

  @override
  State<AppBackground> createState() => _AppBackgroundState();
}

class _AppBackgroundState extends State<AppBackground>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 30),
  );

  Offset? _target;
  Offset? _current;
  final List<Offset?> _trail = List<Offset?>.filled(_trails.length, null);
  bool _pointerSeen = false;
  double _fade = 0;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_smoothPointer);
  }

  void _smoothPointer() {
    _fade += ((_pointerSeen ? 1.0 : 0.0) - _fade) * 0.05;

    final target = _target;
    final current = _current;
    if (target == null || current == null) return;

    final moved = Offset.lerp(current, target, 0.08)!;
    _current = moved;

    // Each coloured blob chases the one in front of it.
    var leader = moved;
    for (var i = 0; i < _trails.length; i++) {
      final previous = _trail[i] ?? leader;
      final next = Offset.lerp(previous, leader, _trails[i].follow)!;
      _trail[i] = next;
      leader = next;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Widget _blob({
    required Color color,
    required double diameter,
    required double left,
    required double top,
    required double alpha,
  }) {
    return Positioned(
      left: left,
      top: top,
      child: Container(
        width: diameter,
        height: diameter,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [color.withValues(alpha: alpha), color.withValues(alpha: 0)],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final gradient = dark
        ? const [
      AppColors.darkBackgroundLight,
      AppColors.darkBackground,
      AppColors.darkBackgroundDeep,
    ]
        : const [
      AppColors.backgroundLight,
      AppColors.background,
      AppColors.backgroundDeep,
    ];
    final strength = dark ? 0.4 : 1.0;

    return MouseRegion(
      opaque: false,
      onHover: (event) {
        _pointerSeen = true;
        _target = event.localPosition;
      },
      child: Stack(
        fit: StackFit.expand,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: gradient,
              ),
            ),
          ),
          IgnorePointer(
            child: RepaintBoundary(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final size = constraints.biggest;
                  final longest = math.max(size.width, size.height);
                  _target ??= Offset(size.width / 2, size.height / 2);
                  _current ??= _target;

                  return AnimatedBuilder(
                    animation: _controller,
                    builder: (context, _) {
                      final loop = _controller.value;
                      final t = loop * 2 * math.pi;
                      final pointer = _current ?? _target!;
                      final pointerSize = longest * 0.5;

                      return Stack(
                        children: [
                          for (final b in _blobs)
                            _blob(
                              color: b.color,
                              diameter: b.size * longest,
                              left: (b.cx +
                                  math.sin(t * b.speed + b.phase) *
                                      b.rx) *
                                  size.width -
                                  b.size * longest / 2,
                              top: (b.cy +
                                  math.cos(t * b.speed + b.phase) *
                                      b.ry) *
                                  size.height -
                                  b.size * longest / 2,
                              alpha: b.alpha * strength,
                            ),
                          // Deep blue blob that follows the mouse.
                          _blob(
                            color: const Color(0xFF2F6FE0),
                            diameter: pointerSize,
                            left: pointer.dx - pointerSize / 2,
                            top: pointer.dy - pointerSize / 2,
                            alpha: 0.0,
                          ),
                          // Pink / orange / yellow blobs trailing the mouse.
                          for (var i = 0; i < _trails.length; i++)
                            if (_trail[i] != null && _fade > 0.01)
                              _blob(
                                color: _cycle(
                                  loop * _trails[i].cycles + _trails[i].offset,
                                ),
                                diameter: _trails[i].size * longest,
                                left: _trail[i]!.dx -
                                    _trails[i].size * longest / 2,
                                top: _trail[i]!.dy -
                                    _trails[i].size * longest / 2,
                                alpha: _trails[i].alpha * strength * _fade,
                              ),
                        ],
                      );
                    },
                  );
                },
              ),
            ),
          ),
          widget.child,
        ],
      ),
    );
  }
}