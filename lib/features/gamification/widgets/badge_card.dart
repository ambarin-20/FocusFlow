import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/widgets/animated_circular_progress_bar.dart';
import '../../../core/widgets/aurora_glass_card.dart';
import '../../../models/achievement_model.dart';

class BadgeCard extends StatelessWidget {
  const BadgeCard({super.key, required this.item});

  final AchievementProgress item;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final def = item.definition;
    final unlocked = item.isUnlocked;
    final primaryColor = def.colors.first;
    final secondaryColor = def.colors.last;
    final brightPrimary = Color.lerp(primaryColor, Colors.white, 0.45)!;
    final unlockedDate = item.record?.unlockedAt;

    return AuroraGlassCard(
      accentColor: primaryColor,
      secondaryColor: secondaryColor,
      tintColor: primaryColor,
      opacity: unlocked ? 0.92 : 0.86,
      radius: 22,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              // Colorful Medal Icon
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: unlocked
                        ? def.colors
                        : [
                      primaryColor.withValues(alpha: 0.55),
                      secondaryColor.withValues(alpha: 0.45),
                    ],
                  ),
                  boxShadow: unlocked
                      ? [
                    BoxShadow(
                      color: primaryColor.withValues(alpha: 0.40),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ]
                      : null,
                ),
                child: Icon(
                  def.icon,
                  size: 26,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      def.category.label.toUpperCase(),
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.7,
                        color: brightPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      def.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              AnimatedCircularProgressBar(
                value: unlocked ? 100 : item.percent.toDouble(),
                size: 44,
                strokeWidth: 4.5,
                gaugePrimaryColor:
                unlocked ? const Color(0xFF34D399) : brightPrimary,
                gaugeSecondaryColor: Colors.white.withValues(alpha: 0.16),
                textStyle: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            def.description,
            style: theme.textTheme.bodySmall?.copyWith(
              color: const Color(0xFFE2E8F0),
              height: 1.4,
            ),
          ),
          const SizedBox(height: 14),

          // Progress Bar + Status Footer
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: Stack(
              children: [
                Container(
                  height: 7,
                  color: Colors.white.withValues(alpha: 0.14),
                ),
                FractionallySizedBox(
                  widthFactor: unlocked ? 1.0 : item.ratio,
                  child: Container(
                    height: 7,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(colors: def.colors),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(
                unlocked ? Icons.verified_rounded : Icons.lock_outline_rounded,
                size: 14,
                color: unlocked ? const Color(0xFF34D399) : brightPrimary,
              ),
              const SizedBox(width: 5),
              Text(
                unlocked
                    ? (unlockedDate == null
                    ? 'Unlocked • +${def.xpReward} XP'
                    : 'Unlocked ${DateFormat('MMM d, y').format(unlockedDate)}')
                    : '${item.currentValue.clamp(0, def.target)} / ${def.target} ${def.unit}',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: unlocked
                      ? const Color(0xFF34D399)
                      : const Color(0xFFCBD5E1),
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: (unlocked ? const Color(0xFFF59E0B) : primaryColor)
                      .withValues(alpha: 0.22),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  '+${def.xpReward} XP',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                    color: unlocked ? const Color(0xFFFCD34D) : brightPrimary,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}