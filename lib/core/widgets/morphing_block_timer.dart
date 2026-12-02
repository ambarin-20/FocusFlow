import 'package:flutter/material.dart';

/// Renders an MM:SS (or HH:MM:SS) countdown using the 3x5 morphing block-matrix
/// animation where 13 rounded blocks glide horizontally between columns to form
/// digits 0–9.
class MorphingBlockTimer extends StatelessWidget {
  const MorphingBlockTimer({
    super.key,
    required this.remainingSeconds,
    this.blockSize = 7.5,
    this.gap = 3.0,
    this.activeColor = const Color(0xFF7DD3FC),
    this.glowColor = const Color(0xFF38BDF8),
    this.digitSpacing = 10.0,
    this.duration = const Duration(milliseconds: 420),
  });

  final int remainingSeconds;
  final double blockSize;
  final double gap;
  final Color activeColor;
  final Color glowColor;
  final double digitSpacing;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    final safeSeconds = remainingSeconds < 0 ? 0 : remainingSeconds;
    final hours = safeSeconds ~/ 3600;
    final minutes = (safeSeconds % 3600) ~/ 60;
    final seconds = safeSeconds % 60;

    final m1 = (minutes ~/ 10) % 10;
    final m2 = minutes % 10;
    final s1 = seconds ~/ 10;
    final s2 = seconds % 10;

    // Slightly compact blocks if hours > 0 so HH:MM:SS fits cleanly in the circle
    final effectiveBlock = hours > 0 ? blockSize * 0.78 : blockSize;
    final effectiveGap = hours > 0 ? gap * 0.78 : gap;
    final effectiveSpacing = hours > 0 ? digitSpacing * 0.72 : digitSpacing;

    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        if (hours > 0) ...[
          MorphingBlockDigit(
            digit: hours % 10,
            blockSize: effectiveBlock,
            gap: effectiveGap,
            color: activeColor,
            glowColor: glowColor,
            duration: duration,
          ),
          _BlockColon(
            blockSize: effectiveBlock,
            gap: effectiveGap,
            color: activeColor,
            glowColor: glowColor,
            horizontalPadding: effectiveSpacing * 0.75,
            isEvenSecond: seconds.isEven,
          ),
        ],
        MorphingBlockDigit(
          digit: m1,
          blockSize: effectiveBlock,
          gap: effectiveGap,
          color: activeColor,
          glowColor: glowColor,
          duration: duration,
        ),
        SizedBox(width: effectiveSpacing),
        MorphingBlockDigit(
          digit: m2,
          blockSize: effectiveBlock,
          gap: effectiveGap,
          color: activeColor,
          glowColor: glowColor,
          duration: duration,
        ),
        _BlockColon(
          blockSize: effectiveBlock,
          gap: effectiveGap,
          color: activeColor,
          glowColor: glowColor,
          horizontalPadding: effectiveSpacing * 0.85,
          isEvenSecond: seconds.isEven,
        ),
        MorphingBlockDigit(
          digit: s1,
          blockSize: effectiveBlock,
          gap: effectiveGap,
          color: activeColor,
          glowColor: glowColor,
          duration: duration,
        ),
        SizedBox(width: effectiveSpacing),
        MorphingBlockDigit(
          digit: s2,
          blockSize: effectiveBlock,
          gap: effectiveGap,
          color: activeColor,
          glowColor: glowColor,
          duration: duration,
        ),
      ],
    );
  }
}

class _BlockColon extends StatelessWidget {
  const _BlockColon({
    required this.blockSize,
    required this.gap,
    required this.color,
    required this.glowColor,
    required this.horizontalPadding,
    required this.isEvenSecond,
  });

  final double blockSize;
  final double gap;
  final Color color;
  final Color glowColor;
  final double horizontalPadding;
  final bool isEvenSecond;

  @override
  Widget build(BuildContext context) {
    final totalHeight = (blockSize * 5) + (gap * 4);
    final pitch = blockSize + gap;

    Widget dot(double top) {
      return Positioned(
        top: top,
        left: 0,
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 280),
          opacity: isEvenSecond ? 1.0 : 0.45,
          child: Container(
            width: blockSize,
            height: blockSize,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(blockSize * 0.24),
              boxShadow: [
                BoxShadow(
                  color: glowColor.withValues(alpha: 0.45),
                  blurRadius: blockSize * 0.8,
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
      child: SizedBox(
        width: blockSize,
        height: totalHeight,
        child: Stack(
          children: [
            dot(pitch * 1.15),
            dot(pitch * 2.85),
          ],
        ),
      ),
    );
  }
}

/// Single 3x5 block-matrix digit (0–9) with smooth horizontal block morphing.
class MorphingBlockDigit extends StatelessWidget {
  const MorphingBlockDigit({
    super.key,
    required this.digit,
    this.blockSize = 7.5,
    this.gap = 3.0,
    this.color = const Color(0xFF7DD3FC),
    this.glowColor = const Color(0xFF38BDF8),
    this.duration = const Duration(milliseconds: 420),
  });

  final int digit;
  final double blockSize;
  final double gap;
  final Color color;
  final Color glowColor;
  final Duration duration;

  // Row index (0..4) for each of the 13 active blocks in the 3x5 grid
  // (grid cells [1,1] and [3,1] are intentionally omitted just like div5/div11).
  static const List<int> _blockRows = [
    0, 0, 0, // top row: left, mid, right
    1, 1, // upper-mid row: left, right
    2, 2, 2, // center row: left, mid, right
    3, 3, // lower-mid row: left, right
    4, 4, 4, // bottom row: left, mid, right
  ];

  // Target column (0, 1, or 2) for each of the 13 blocks per digit (0–9).
  static const List<List<int>> _digitColumns = [
    [0, 1, 2, 0, 2, 0, 2, 2, 0, 2, 0, 1, 2], // 0
    [2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2], // 1
    [0, 1, 2, 2, 2, 0, 1, 2, 0, 0, 0, 1, 2], // 2
    [0, 1, 2, 2, 2, 0, 1, 2, 2, 2, 0, 1, 2], // 3
    [0, 2, 2, 0, 2, 0, 1, 2, 2, 2, 2, 2, 2], // 4
    [0, 1, 2, 0, 0, 0, 1, 2, 2, 2, 0, 1, 2], // 5
    [0, 1, 2, 0, 0, 0, 1, 2, 0, 2, 0, 1, 2], // 6
    [0, 1, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2], // 7
    [0, 1, 2, 0, 2, 0, 1, 2, 0, 2, 0, 1, 2], // 8
    [0, 1, 2, 0, 2, 0, 1, 2, 2, 2, 0, 1, 2], // 9
  ];

  @override
  Widget build(BuildContext context) {
    final safeDigit = digit.clamp(0, 9);
    final cols = _digitColumns[safeDigit];
    final pitch = blockSize + gap;
    final width = (blockSize * 3) + (gap * 2);
    final height = (blockSize * 5) + (gap * 4);
    final radius = BorderRadius.circular(blockSize * 0.24);

    return SizedBox(
      width: width,
      height: height,
      child: Stack(
        children: [
          for (var i = 0; i < _blockRows.length; i++)
            AnimatedPositioned(
              key: ValueKey(i),
              duration: duration,
              curve: Curves.easeInOutCubic,
              left: cols[i] * pitch,
              top: _blockRows[i] * pitch,
              child: Container(
                width: blockSize,
                height: blockSize,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: radius,
                  boxShadow: [
                    BoxShadow(
                      color: glowColor.withValues(alpha: 0.35),
                      blurRadius: blockSize * 0.7,
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}