import 'dart:ui';

import 'package:flutter/material.dart';

class FeatureCardPalette {
  const FeatureCardPalette({
    required this.accent,
    required this.glowLight,
    required this.pillBg,
    required this.gradientColors,
  });

  final Color accent;
  final Color glowLight;
  final Color pillBg;
  final List<Color> gradientColors;

  static const orange = FeatureCardPalette(
    accent: Color(0xFFEA580C),
    glowLight: Color(0xFFFED7AA),
    pillBg: Color(0xFFFFF7ED),
    gradientColors: [Color(0xFFFB923C), Color(0xFFEA580C)],
  );

  static const purple = FeatureCardPalette(
    accent: Color(0xFF9333EA),
    glowLight: Color(0xFFE9D5FF),
    pillBg: Color(0xFFFAF5FF),
    gradientColors: [Color(0xFFC084FC), Color(0xFF7E22CE)],
  );

  static const blue = FeatureCardPalette(
    accent: Color(0xFF2563EB),
    glowLight: Color(0xFFBFDBFE),
    pillBg: Color(0xFFEFF6FF),
    gradientColors: [Color(0xFF60A5FA), Color(0xFF1D4ED8)],
  );

  static const teal = FeatureCardPalette(
    accent: Color(0xFF0D9488),
    glowLight: Color(0xFF99F6E4),
    pillBg: Color(0xFFF0FDFA),
    gradientColors: [Color(0xFF2DD4BF), Color(0xFF0F766E)],
  );

  static const indigo = FeatureCardPalette(
    accent: Color(0xFF4F46E5),
    glowLight: Color(0xFFC7D2FE),
    pillBg: Color(0xFFEEF2FF),
    gradientColors: [Color(0xFF818CF8), Color(0xFF4338CA)],
  );

  static const slate = FeatureCardPalette(
    accent: Color(0xFF334155),
    glowLight: Color(0xFFCBD5E1),
    pillBg: Color(0xFFF1F5F9),
    gradientColors: [Color(0xFF64748B), Color(0xFF1E293B)],
  );
}

class AnimatedFeatureCard extends StatefulWidget {
  const AnimatedFeatureCard({
    super.key,
    required this.index,
    required this.tag,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.palette,
    required this.onTap,
  });

  final String index;
  final String tag;
  final String title;
  final String subtitle;
  final IconData icon;
  final FeatureCardPalette palette;
  final VoidCallback onTap;

  @override
  State<AnimatedFeatureCard> createState() => _AnimatedFeatureCardState();
}

class _AnimatedFeatureCardState extends State<AnimatedFeatureCard> {
  bool _hovered = false;
  bool _pressed = false;

  bool get _active => _hovered || _pressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final p = widget.palette;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) {
          setState(() => _pressed = false);
          widget.onTap();
        },
        onTapCancel: () => setState(() => _pressed = false),
        child: TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: 0, end: _active ? 1.0 : 0.0),
          duration: const Duration(milliseconds: 340),
          curve: Curves.easeOutBack,
          builder: (context, t, _) {
            final liftY = -7.0 * t;
            final iconScale = 1.0 + (0.22 * t);
            final iconLiftY = -12.0 * t;
            final clampedT = t.clamp(0.0, 1.0);

            return Transform.translate(
              offset: Offset(0, liftY),
              child: Container(
                decoration: BoxDecoration(
                  color: isDark ? theme.colorScheme.surface : Colors.white,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(
                    color: Color.lerp(
                      isDark
                          ? Colors.white.withValues(alpha: 0.08)
                          : const Color(0xFFE2E8F0),
                      p.accent.withValues(alpha: 0.45),
                      clampedT,
                    )!,
                    width: 1.4,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: p.accent.withValues(
                        alpha: 0.06 + (0.12 * clampedT),
                      ),
                      blurRadius: 14 + (14 * clampedT),
                      offset: Offset(0, 6 + (6 * clampedT)),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(21),
                  child: Stack(
                    children: [
                      // 1. Radial Gradient Spotlight Background
                      Positioned.fill(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: RadialGradient(
                              center: const Alignment(0, -0.35),
                              radius: 0.85,
                              colors: [
                                p.glowLight.withValues(
                                  alpha: isDark
                                      ? (0.18 + 0.12 * clampedT)
                                      : (0.55 + 0.25 * clampedT),
                                ),
                                Colors.transparent,
                              ],
                            ),
                          ),
                        ),
                      ),

                      // 2. Top-Left Monospace Index Number
                      Positioned(
                        top: 14,
                        left: 16,
                        child: Text(
                          widget.index,
                          style: TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.8,
                            color: isDark
                                ? Colors.white54
                                : const Color(0xFF94A3B8),
                          ),
                        ),
                      ),

                      // Top-Right Subtle Arrow Indicator
                      Positioned(
                        top: 13,
                        right: 14,
                        child: Transform.translate(
                          offset: Offset(3 * clampedT, -2 * clampedT),
                          child: Icon(
                            Icons.arrow_outward_rounded,
                            size: 17,
                            color: Color.lerp(
                              const Color(0xFF94A3B8),
                              p.accent,
                              clampedT,
                            ),
                          ),
                        ),
                      ),

                      // 3. Center Floating 3D-Style Emblem
                      Positioned(
                        top: 28,
                        left: 0,
                        right: 0,
                        child: Transform.translate(
                          offset: Offset(0, iconLiftY),
                          child: Transform.scale(
                            scale: iconScale,
                            child: Center(
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  Container(
                                    width: 72,
                                    height: 72,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: p.accent.withValues(
                                        alpha: 0.10 + (0.08 * clampedT),
                                      ),
                                    ),
                                  ),
                                  Container(
                                    width: 54,
                                    height: 54,
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(18),
                                      gradient: LinearGradient(
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                        colors: p.gradientColors,
                                      ),
                                      boxShadow: [
                                        BoxShadow(
                                          color: p.accent.withValues(
                                            alpha: 0.35,
                                          ),
                                          blurRadius: 14,
                                          offset: const Offset(0, 6),
                                        ),
                                      ],
                                    ),
                                    child: Icon(
                                      widget.icon,
                                      color: Colors.white,
                                      size: 27,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),

                      // 4. Frosted Glass Bottom Content Panel
                      Positioned(
                        left: 10,
                        right: 10,
                        bottom: 10,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: BackdropFilter(
                            filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
                            child: Container(
                              padding: const EdgeInsets.fromLTRB(
                                12,
                                10,
                                12,
                                10,
                              ),
                              decoration: BoxDecoration(
                                color: isDark
                                    ? theme.colorScheme.surface
                                        .withValues(alpha: 0.78)
                                    : Colors.white.withValues(alpha: 0.84),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: isDark
                                      ? Colors.white.withValues(alpha: 0.08)
                                      : Colors.white.withValues(alpha: 0.95),
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 2.5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isDark
                                          ? p.accent.withValues(alpha: 0.22)
                                          : p.pillBg,
                                      borderRadius: BorderRadius.circular(99),
                                    ),
                                    child: Text(
                                      widget.tag,
                                      style: TextStyle(
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w900,
                                        letterSpacing: 0.6,
                                        color: p.accent,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 5),
                                  Text(
                                    widget.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w900,
                                      color: isDark
                                          ? Colors.white
                                          : const Color(0xFF0F172A),
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    widget.subtitle,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w500,
                                      color: isDark
                                          ? Colors.white70
                                          : const Color(0xFF64748B),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
