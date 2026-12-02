import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/widgets/animated_circular_progress_bar.dart';
import '../../../core/widgets/glow_tilt_card.dart';

class GamificationHeroCard extends StatelessWidget {
  const GamificationHeroCard({
    super.key,
    required this.level,
    required this.rankTitle,
    required this.totalXp,
    required this.xpInLevel,
    required this.xpPerLevel,
    required this.levelProgress,
    required this.streak,
    required this.unlockedCount,
    required this.totalBadges,
  });

  final int level;
  final String rankTitle;
  final int totalXp;
  final int xpInLevel;
  final int xpPerLevel;
  final double levelProgress;
  final int streak;
  final int unlockedCount;
  final int totalBadges;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final xpRemaining = math.max(0, xpPerLevel - xpInLevel);

    return GlowTiltCard(
      radius: 26,
      padding: EdgeInsets.zero,
      alwaysComet: true,
      cometHeadColor: const Color(0xFF38BDF8),
      cometTailColor: const Color(0xFFFBBF24),
      child: Container(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFF152638),
              Color(0xFF233E5A),
              Color(0xFF355C7D),
            ],
          ),
          borderRadius: BorderRadius.circular(24),
        ),
        padding: const EdgeInsets.all(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.auto_awesome_rounded,
                        size: 14,
                        color: Color(0xFFFBBF24),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        rankTitle.toUpperCase(),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.9,
                        ),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFFF59E0B), Color(0xFFD97706)],
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.bolt_rounded,
                        size: 16,
                        color: Colors.white,
                      ),
                      const SizedBox(width: 3),
                      Text(
                        '$totalXp XP',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                AnimatedCircularProgressBar(
                  value: xpInLevel.toDouble(),
                  min: 0,
                  max: xpPerLevel.toDouble(),
                  size: 78,
                  strokeWidth: 7,
                  gaugePrimaryColor: const Color(0xFF38BDF8),
                  gaugeSecondaryColor: Colors.white.withValues(alpha: 0.20),
                  centerBuilder: (context, _, _) => Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        'LVL',
                        style: TextStyle(
                          color: Color(0xFFBAE6FD),
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1,
                        ),
                      ),
                      Text(
                        '$level',
                        style: theme.textTheme.titleLarge?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w900,
                          height: 1.05,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Level $level Scholar',
                        style: theme.textTheme.titleLarge?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '$xpRemaining XP needed for Level ${level + 1}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: Colors.white.withValues(alpha: 0.8),
                        ),
                      ),
                      const SizedBox(height: 10),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(99),
                        child: Stack(
                          children: [
                            Container(
                              height: 9,
                              color: Colors.white.withValues(alpha: 0.16),
                            ),
                            TweenAnimationBuilder<double>(
                              tween: Tween(begin: 0, end: levelProgress),
                              duration: const Duration(milliseconds: 850),
                              curve: Curves.easeOutCubic,
                              builder: (_, val, _) => FractionallySizedBox(
                                widthFactor: val,
                                child: Container(
                                  height: 9,
                                  decoration: const BoxDecoration(
                                    gradient: LinearGradient(
                                      colors: [
                                        Color(0xFF38BDF8),
                                        Color(0xFFFBBF24),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                _HeroMetricChip(
                  icon: Icons.local_fire_department_rounded,
                  iconColor: const Color(0xFFFB923C),
                  label: '$streak Day Streak',
                ),
                const SizedBox(width: 10),
                _HeroMetricChip(
                  icon: Icons.emoji_events_rounded,
                  iconColor: const Color(0xFFFBBF24),
                  label: '$unlockedCount / $totalBadges Badges',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _HeroMetricChip extends StatelessWidget {
  const _HeroMetricChip({
    required this.icon,
    required this.iconColor,
    required this.label,
  });

  final IconData icon;
  final Color iconColor;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: iconColor),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
