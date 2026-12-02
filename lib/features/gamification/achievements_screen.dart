import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/time_utils.dart';
import '../../core/widgets/aurora_glass_card.dart';
import '../../core/widgets/fade_slide_in.dart';
import '../../models/achievement_model.dart';
import '../../providers/gamification_provider.dart';
import 'widgets/badge_card.dart';
import 'widgets/gamification_hero_card.dart';
import 'widgets/goals_tracker_card.dart';

enum _BadgeFilter { all, unlocked, inProgress }

class AchievementsScreen extends StatefulWidget {
  const AchievementsScreen({super.key});

  @override
  State<AchievementsScreen> createState() => _AchievementsScreenState();
}

class _AchievementsScreenState extends State<AchievementsScreen> {
  _BadgeFilter _filter = _BadgeFilter.all;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final gp = context.watch<GamificationProvider>();

    if (gp.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    final visibleBadges = gp.achievements.where((item) {
      switch (_filter) {
        case _BadgeFilter.all:
          return true;
        case _BadgeFilter.unlocked:
          return item.isUnlocked;
        case _BadgeFilter.inProgress:
          return !item.isUnlocked;
      }
    }).toList();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        FadeSlideIn(
          child: GamificationHeroCard(
            level: gp.level,
            rankTitle: gp.rankTitle,
            totalXp: gp.totalXp,
            xpInLevel: gp.xpInCurrentLevel,
            xpPerLevel: GamificationProvider.xpPerLevel,
            levelProgress: gp.levelProgress,
            streak: gp.currentStreak,
            unlockedCount: gp.unlockedCount,
            totalBadges: AchievementDefinition.catalog.length,
          ),
        ),
        const SizedBox(height: 16),
        FadeSlideIn(
          delay: const Duration(milliseconds: 60),
          child: Row(
            children: [
              Expanded(
                child: _ColorfulStatBox(
                  icon: Icons.timer_rounded,
                  value: formatMinutes(gp.totalFocusMinutes),
                  label: 'Total Focus',
                  accentColor: const Color(0xFF0284C7),
                  secondaryColor: const Color(0xFF38BDF8),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _ColorfulStatBox(
                  icon: Icons.local_fire_department_rounded,
                  value: '${gp.longestStreak}d',
                  label: 'Best Streak',
                  accentColor: const Color(0xFFEA580C),
                  secondaryColor: const Color(0xFFFB923C),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _ColorfulStatBox(
                  icon: Icons.task_alt_rounded,
                  value: '${gp.completedTasksCount}',
                  label: 'Tasks Done',
                  accentColor: const Color(0xFF059669),
                  secondaryColor: const Color(0xFF34D399),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        FadeSlideIn(
          delay: const Duration(milliseconds: 120),
          child: GoalsTrackerCard(
            todayMinutes: gp.todayMinutes,
            dailyGoalMinutes: gp.dailyGoalMinutes,
            weekMinutes: gp.weekMinutes,
            weeklyGoalMinutes: gp.weeklyGoalMinutes,
          ),
        ),
        const SizedBox(height: 22),
        FadeSlideIn(
          delay: const Duration(milliseconds: 180),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Trophy Room',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w900,
                ),
              ),
              Text(
                'Earn XP from focus sessions, tasks, notes, and milestones',
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        FadeSlideIn(
          delay: const Duration(milliseconds: 200),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ChoiceChip(
                label: Text('All (${gp.achievements.length})'),
                selected: _filter == _BadgeFilter.all,
                showCheckmark: false,
                backgroundColor: Colors.white.withValues(alpha: 0.80),
                selectedColor: AppColors.primary.withValues(alpha: 0.24),
                onSelected: (_) => setState(() => _filter = _BadgeFilter.all),
              ),
              ChoiceChip(
                label: Text('Unlocked (${gp.unlockedCount})'),
                selected: _filter == _BadgeFilter.unlocked,
                showCheckmark: false,
                backgroundColor: Colors.white.withValues(alpha: 0.80),
                selectedColor: AppColors.primary.withValues(alpha: 0.24),
                onSelected: (_) =>
                    setState(() => _filter = _BadgeFilter.unlocked),
              ),
              ChoiceChip(
                label: Text(
                  'In Progress (${gp.achievements.length - gp.unlockedCount})',
                ),
                selected: _filter == _BadgeFilter.inProgress,
                showCheckmark: false,
                backgroundColor: Colors.white.withValues(alpha: 0.80),
                selectedColor: AppColors.primary.withValues(alpha: 0.24),
                onSelected: (_) =>
                    setState(() => _filter = _BadgeFilter.inProgress),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final columns = width >= 920 ? 2 : 1;
            const spacing = 14.0;
            final itemWidth =
            ((width - spacing * (columns - 1)) / columns).floorToDouble();

            return Wrap(
              spacing: spacing,
              runSpacing: spacing,
              children: [
                for (var i = 0; i < visibleBadges.length; i++)
                  SizedBox(
                    width: itemWidth,
                    child: FadeSlideIn(
                      delay: Duration(milliseconds: math.min(i, 6) * 50),
                      child: BadgeCard(item: visibleBadges[i]),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _ColorfulStatBox extends StatelessWidget {
  const _ColorfulStatBox({
    required this.icon,
    required this.value,
    required this.label,
    required this.accentColor,
    required this.secondaryColor,
  });

  final IconData icon;
  final String value;
  final String label;
  final Color accentColor;
  final Color secondaryColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AuroraGlassCard(
      accentColor: accentColor,
      secondaryColor: secondaryColor,
      opacity: 0.90,
      radius: 20,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
      child: Column(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [secondaryColor, accentColor],
              ),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.35),
                width: 1.2,
              ),
              boxShadow: [
                BoxShadow(
                  color: secondaryColor.withValues(alpha: 0.45),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Icon(
              icon,
              color: Colors.white,
              size: 24,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w900,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              fontWeight: FontWeight.w700,
              color: const Color(0xFFCBD5E1),
            ),
          ),
        ],
      ),
    );
  }
}