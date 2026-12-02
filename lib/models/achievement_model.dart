import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

enum AchievementCategory {
  focus('Focus Mastery'),
  streak('Consistency'),
  goals('Goal Crusher'),
  academics('Academic Flow');

  const AchievementCategory(this.label);
  final String label;
}

class AchievementDefinition {
  const AchievementDefinition({
    required this.id,
    required this.title,
    required this.description,
    required this.icon,
    required this.category,
    required this.target,
    required this.unit,
    required this.xpReward,
    required this.colors,
  });

  final String id;
  final String title;
  final String description;
  final IconData icon;
  final AchievementCategory category;
  final int target;
  final String unit;
  final int xpReward;
  final List<Color> colors;

  static const List<AchievementDefinition> catalog = [
    AchievementDefinition(
      id: 'first_focus',
      title: 'First Spark',
      description: 'Complete your very first Pomodoro focus session.',
      icon: Icons.bolt_rounded,
      category: AchievementCategory.focus,
      target: 1,
      unit: 'session',
      xpReward: 100,
      colors: [Color(0xFF00B4D8), Color(0xFF355C7D)],
    ),
    AchievementDefinition(
      id: 'deep_diver',
      title: 'Deep Diver',
      description: 'Accumulate 5 hours (300 mins) of total focus time.',
      icon: Icons.scuba_diving_rounded,
      category: AchievementCategory.focus,
      target: 300,
      unit: 'mins',
      xpReward: 150,
      colors: [Color(0xFF2563EB), Color(0xFF1D4ED8)],
    ),
    AchievementDefinition(
      id: 'marathon_mind',
      title: 'Marathon Mind',
      description: 'Reach 20 hours (1,200 mins) of deep focus study.',
      icon: Icons.psychology_rounded,
      category: AchievementCategory.focus,
      target: 1200,
      unit: 'mins',
      xpReward: 300,
      colors: [Color(0xFF7C3AED), Color(0xFF4F46E5)],
    ),
    AchievementDefinition(
      id: 'streak_3',
      title: 'Momentum Builder',
      description: 'Maintain a 3-day consecutive study streak.',
      icon: Icons.local_fire_department_rounded,
      category: AchievementCategory.streak,
      target: 3,
      unit: 'days',
      xpReward: 120,
      colors: [Color(0xFFF97316), Color(0xFFEA580C)],
    ),
    AchievementDefinition(
      id: 'streak_7',
      title: 'Unstoppable Week',
      description: 'Study for 7 consecutive days without breaking the chain.',
      icon: Icons.whatshot_rounded,
      category: AchievementCategory.streak,
      target: 7,
      unit: 'days',
      xpReward: 250,
      colors: [Color(0xFFEF4444), Color(0xFFDC2626)],
    ),
    AchievementDefinition(
      id: 'daily_champion',
      title: 'Daily Champion',
      description: 'Hit 100% of your daily study goal in a single day.',
      icon: Icons.check_circle_rounded,
      category: AchievementCategory.goals,
      target: 1,
      unit: 'goal',
      xpReward: 100,
      colors: [Color(0xFF10B981), Color(0xFF059669)],
    ),
    AchievementDefinition(
      id: 'weekly_warrior',
      title: 'Weekly Warrior',
      description: 'Reach 100% of your weekly study target.',
      icon: Icons.shield_rounded,
      category: AchievementCategory.goals,
      target: 1,
      unit: 'goal',
      xpReward: 200,
      colors: [Color(0xFF0D9488), Color(0xFF0F766E)],
    ),
    AchievementDefinition(
      id: 'task_finisher',
      title: 'Task Finisher',
      description: 'Complete 10 academic assignments or study tasks.',
      icon: Icons.task_alt_rounded,
      category: AchievementCategory.academics,
      target: 10,
      unit: 'tasks',
      xpReward: 150,
      colors: [Color(0xFF0284C7), Color(0xFF0369A1)],
    ),
    AchievementDefinition(
      id: 'knowledge_keeper',
      title: 'Knowledge Keeper',
      description: 'Write and organize 5 study notes in your vault.',
      icon: Icons.auto_stories_rounded,
      category: AchievementCategory.academics,
      target: 5,
      unit: 'notes',
      xpReward: 120,
      colors: [Color(0xFF6366F1), Color(0xFF4338CA)],
    ),
    AchievementDefinition(
      id: 'exam_conqueror',
      title: 'Exam Conqueror',
      description: 'Complete 100% of an exam preparation checklist.',
      icon: Icons.emoji_events_rounded,
      category: AchievementCategory.academics,
      target: 1,
      unit: 'exam',
      xpReward: 200,
      colors: [Color(0xFFF59E0B), Color(0xFFD97706)],
    ),
  ];
}

class UnlockedAchievementRecord {
  const UnlockedAchievementRecord({
    required this.id,
    required this.unlockedAt,
    required this.xpAwarded,
  });

  final String id;
  final DateTime? unlockedAt;
  final int xpAwarded;

  factory UnlockedAchievementRecord.fromMap(
      String id,
      Map<String, dynamic> map,
      ) {
    return UnlockedAchievementRecord(
      id: id,
      unlockedAt: (map['unlockedAt'] as Timestamp?)?.toDate(),
      xpAwarded: (map['xpAwarded'] as num?)?.toInt() ?? 100,
    );
  }
}

class AchievementProgress {
  const AchievementProgress({
    required this.definition,
    required this.currentValue,
    required this.record,
  });

  final AchievementDefinition definition;
  final int currentValue;
  final UnlockedAchievementRecord? record;

  bool get isUnlocked => record != null || currentValue >= definition.target;

  double get ratio => definition.target <= 0
      ? 1.0
      : (currentValue / definition.target).clamp(0.0, 1.0).toDouble();

  int get percent => (ratio * 100).round();
}