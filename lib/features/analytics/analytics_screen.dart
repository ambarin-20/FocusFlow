import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/snackbars.dart';
import '../../core/utils/time_utils.dart';
import '../../core/widgets/animated_circular_progress_bar.dart';
import '../../core/widgets/aurora_glass_card.dart';
import '../../core/widgets/fade_slide_in.dart';
import '../../core/widgets/hover_scale.dart';
import '../../models/study_session_model.dart';
import '../../models/subject_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/gamification_provider.dart';
import '../../providers/subject_provider.dart';
import '../../providers/task_provider.dart';
import 'analytics_insights.dart';
import 'widgets/best_focus_time_card.dart';
import 'widgets/study_heatmap_card.dart';

enum _AnalyticsRange { daily, weekly, monthly }

class AnalyticsScreen extends StatefulWidget {
  const AnalyticsScreen({super.key});

  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen> {
  _AnalyticsRange _range = _AnalyticsRange.weekly;
  int? _manualSelectedIndex;

  String get _rangeLabel {
    switch (_range) {
      case _AnalyticsRange.daily:
        return 'DAILY';
      case _AnalyticsRange.weekly:
        return 'WEEKLY';
      case _AnalyticsRange.monthly:
        return 'MONTHLY';
    }
  }

  List<String> get _xLabels {
    switch (_range) {
      case _AnalyticsRange.daily:
        return const ['8am', '10am', '12pm', '2pm', '4pm', '6pm', '8pm'];
      case _AnalyticsRange.weekly:
        return const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
      case _AnalyticsRange.monthly:
        return const ['W1', 'W2', 'W3', 'W4'];
    }
  }

  int _defaultSelectedIndex() {
    final now = DateTime.now();
    switch (_range) {
      case _AnalyticsRange.daily:
        if (now.hour < 10) return 0;
        if (now.hour < 12) return 1;
        if (now.hour < 14) return 2;
        if (now.hour < 16) return 3;
        if (now.hour < 18) return 4;
        if (now.hour < 20) return 5;
        return 6;
      case _AnalyticsRange.weekly:
        return (now.weekday - 1).clamp(0, 6);
      case _AnalyticsRange.monthly:
        return ((now.day - 1) ~/ 7).clamp(0, 3);
    }
  }

  List<StudySessionModel> _filteredSessions(List<StudySessionModel> all) {
    final now = DateTime.now();
    final today = startOfDay(now);

    switch (_range) {
      case _AnalyticsRange.daily:
        return all.where((s) => !s.startTime.isBefore(today)).toList();
      case _AnalyticsRange.weekly:
        final weekStart = addDays(today, -(today.weekday - 1));
        return all.where((s) => !s.startTime.isBefore(weekStart)).toList();
      case _AnalyticsRange.monthly:
        final monthStart = DateTime(now.year, now.month, 1);
        return all.where((s) => !s.startTime.isBefore(monthStart)).toList();
    }
  }

  List<int> _buildBucketMinutes(List<StudySessionModel> rangeSessions) {
    switch (_range) {
      case _AnalyticsRange.daily:
        final buckets = List<int>.filled(7, 0);
        for (final s in rangeSessions) {
          final h = s.startTime.hour;
          final idx = h < 10
              ? 0
              : (h < 12
              ? 1
              : (h < 14
              ? 2
              : (h < 16 ? 3 : (h < 18 ? 4 : (h < 20 ? 5 : 6)))));
          buckets[idx] += s.durationMinutes;
        }
        return buckets;

      case _AnalyticsRange.weekly:
        final buckets = List<int>.filled(7, 0);
        for (final s in rangeSessions) {
          final idx = (s.startTime.weekday - 1).clamp(0, 6);
          buckets[idx] += s.durationMinutes;
        }
        return buckets;

      case _AnalyticsRange.monthly:
        final buckets = List<int>.filled(4, 0);
        for (final s in rangeSessions) {
          final idx = ((s.startTime.day - 1) ~/ 7).clamp(0, 3);
          buckets[idx] += s.durationMinutes;
        }
        return buckets;
    }
  }

  int _computeConsistencyScore({
    required GamificationProvider gp,
    required TaskProvider tp,
    required int rangeMinutes,
  }) {
    final targetMinutes = _range == _AnalyticsRange.daily
        ? math.max(1, gp.dailyGoalMinutes)
        : (_range == _AnalyticsRange.weekly
        ? math.max(1, gp.weeklyGoalMinutes)
        : math.max(1, gp.weeklyGoalMinutes * 4));

    final studyScore = ((rangeMinutes / targetMinutes) * 60).clamp(0, 60);
    final taskRatio =
    tp.tasks.isEmpty ? 0.5 : (tp.completedCount / tp.tasks.length);
    final taskScore = (taskRatio * 25).clamp(0, 25);
    final streakScore = math.min(15, gp.currentStreak * 5);

    final total = (studyScore + taskScore + streakScore).round();
    return total.clamp(0, 100);
  }

  String _gradeLabel(int score) {
    if (score >= 90) return 'Grade A+ Scholar';
    if (score >= 75) return 'Grade A Scholar';
    if (score >= 55) return 'Grade B+ Scholar';
    if (score >= 30) return 'Building Momentum';
    return 'Ready to Focus';
  }

  String _computePeakWindow(List<StudySessionModel> sessions) {
    if (sessions.isEmpty) return 'Not enough data';

    final hourTotals = <int, int>{};
    for (final s in sessions) {
      final h = s.startTime.hour;
      hourTotals[h] = (hourTotals[h] ?? 0) + s.durationMinutes;
    }

    var bestHour = 10;
    var bestMins = -1;
    hourTotals.forEach((hour, mins) {
      if (mins > bestMins) {
        bestMins = mins;
        bestHour = hour;
      }
    });

    String fmtHour(int h24) {
      final normalized = h24 % 24;
      final suffix = normalized >= 12 ? 'PM' : 'AM';
      final h12 = normalized % 12 == 0 ? 12 : normalized % 12;
      return '$h12 $suffix';
    }

    return '${fmtHour(bestHour)} – ${fmtHour(bestHour + 2)}';
  }

  Future<void> _exportReport(
      BuildContext context, {
        required GamificationProvider gp,
        required TaskProvider tp,
        required int rangeMinutes,
        required int sessionsCount,
        required int score,
      }) async {
    final summary = 'FocusFlow $_rangeLabel Analytics Report\n'
        '• Consistency Score: $score% (${_gradeLabel(score)})\n'
        '• Focus Logged ($_rangeLabel): ${formatMinutes(rangeMinutes)} ($sessionsCount sessions)\n'
        '• Tasks Completed: ${tp.completedCount} of ${tp.tasks.length}\n'
        '• Current Streak: ${gp.currentStreak} days (Best: ${gp.longestStreak}d)\n'
        '• Total XP: ${gp.totalXp} XP (Level ${gp.level})';

    await Clipboard.setData(ClipboardData(text: summary));
    if (!context.mounted) return;
    showAppSnackBar(context, 'Analytics summary copied to clipboard');
  }

  @override
  Widget build(BuildContext context) {
    final gp = context.watch<GamificationProvider>();
    final tp = context.watch<TaskProvider>();
    final subjects = context.watch<SubjectProvider>().subjects;

    if (gp.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    final allSessions = gp.focusSessions;
    final rangeSessions = _filteredSessions(allSessions);
    final rangeMinutes =
    rangeSessions.fold<int>(0, (sum, s) => sum + s.durationMinutes);

    final labels = _xLabels;
    final bucketMinutes = _buildBucketMinutes(rangeSessions);
    final selectedIdx = (_manualSelectedIndex ?? _defaultSelectedIndex())
        .clamp(0, labels.length - 1);

    final score = _computeConsistencyScore(
      gp: gp,
      tp: tp,
      rangeMinutes: rangeMinutes,
    );

    final completionPercent = tp.tasks.isEmpty
        ? 0
        : ((tp.completedCount / tp.tasks.length) * 100).round();

    final peakWindow = _computePeakWindow(allSessions);

    final targetPerBucket = _range == _AnalyticsRange.daily
        ? math.max(15, (gp.dailyGoalMinutes / 7).round())
        : (_range == _AnalyticsRange.weekly
        ? math.max(30, gp.dailyGoalMinutes)
        : math.max(60, gp.weeklyGoalMinutes));

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Top Module Header + Export Button
        FadeSlideIn(
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: const Text(
                            'ACADEMIC ANALYTICS',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.7,
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.bolt_rounded,
                              size: 14,
                              color: Color(0xFF059669),
                            ),
                            const SizedBox(width: 2),
                            Text(
                              'Level ${gp.level} • ${gp.rankTitle}',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF059669),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Study Performance & Insights',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w900,
                        color: const Color(0xFF1E293B),
                      ),
                    ),
                  ],
                ),
              ),
              HoverScale(
                child: IconButton.filledTonal(
                  tooltip: 'Copy performance report',
                  style: IconButton.styleFrom(
                    backgroundColor: Colors.white.withValues(alpha: 0.85),
                    foregroundColor: AppColors.primary,
                  ),
                  onPressed: () => _exportReport(
                    context,
                    gp: gp,
                    tp: tp,
                    rangeMinutes: rangeMinutes,
                    sessionsCount: rangeSessions.length,
                    score: score,
                  ),
                  icon: const Icon(Icons.ios_share_rounded, size: 20),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Time Interval Segmented Control
        FadeSlideIn(
          delay: const Duration(milliseconds: 40),
          child: Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.84),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: Colors.white.withValues(alpha: 0.9)),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF1E3A5F).withValues(alpha: 0.08),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              children: [
                _RangeTab(
                  label: 'Daily',
                  selected: _range == _AnalyticsRange.daily,
                  onTap: () => setState(() {
                    _range = _AnalyticsRange.daily;
                    _manualSelectedIndex = null;
                  }),
                ),
                _RangeTab(
                  label: 'Weekly',
                  selected: _range == _AnalyticsRange.weekly,
                  onTap: () => setState(() {
                    _range = _AnalyticsRange.weekly;
                    _manualSelectedIndex = null;
                  }),
                ),
                _RangeTab(
                  label: 'Monthly',
                  selected: _range == _AnalyticsRange.monthly,
                  onTap: () => setState(() {
                    _range = _AnalyticsRange.monthly;
                    _manualSelectedIndex = null;
                  }),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),

        // HERO PERFORMANCE SUMMARY CARD WITH ANIMATED CIRCULAR PROGRESS BAR
        FadeSlideIn(
          delay: const Duration(milliseconds: 80),
          child: _ConsistencyHeroCard(
            rangeLabel: _rangeLabel,
            score: score,
            gradeText: _gradeLabel(score),
            focusMinutes: rangeMinutes,
            sessionsCount: rangeSessions.length,
            completedTasks: tp.completedCount,
            totalTasks: tp.tasks.length,
            totalXp: gp.totalXp,
          ),
        ),
        const SizedBox(height: 16),

        // ANIMATED SMOOTH SPLINE TRENDLINE CHART
        FadeSlideIn(
          delay: const Duration(milliseconds: 120),
          child: _SplineTrendCard(
            range: _range,
            labels: labels,
            bucketMinutes: bucketMinutes,
            selectedIndex: selectedIdx,
            onSelectIndex: (idx) => setState(() => _manualSelectedIndex = idx),
          ),
        ),
        const SizedBox(height: 16),

        // DYNAMIC VERTICAL BAR GOAL COMPLETION CHART
        FadeSlideIn(
          delay: const Duration(milliseconds: 160),
          child: _GoalCompletionBarCard(
            labels: labels,
            bucketMinutes: bucketMinutes,
            targetMinutes: targetPerBucket,
            activeIndex: selectedIdx,
            onSelectIndex: (idx) => setState(() => _manualSelectedIndex = idx),
          ),
        ),
        const SizedBox(height: 16),

        // SUBJECT-WISE STUDY TIME BREAKDOWN WITH CIRCULAR RINGS
        FadeSlideIn(
          delay: const Duration(milliseconds: 200),
          child: _SubjectBreakdownCard(
            subjects: subjects,
            sessions: rangeSessions,
            totalMinutes: rangeMinutes,
          ),
        ),
        const SizedBox(height: 16),

        FadeSlideIn(
          delay: const Duration(milliseconds: 220),
          child: StudyHeatmapCard(
            dayMinutes: minutesPerDay(allSessions),
            goalMinutes: gp.dailyGoalMinutes,
          ),
        ),
        const SizedBox(height: 16),
        FadeSlideIn(
          delay: const Duration(milliseconds: 230),
          child: Builder(
            builder: (context) {
              final auth = context.watch<AuthProvider>();
              final profile = auth.profile;
              return BestFocusTimeCard(
                window: bestFocusWindow(allSessions),
                appliedStart: profile?.preferredStudyStart,
                appliedEnd: profile?.preferredStudyEnd,
                onApply: (start, end) async {
                  final ok = await auth.updateProfileFields({
                    'preferredStudyStart': start,
                    'preferredStudyEnd': end,
                  });
                  if (!context.mounted) return;
                  showAppSnackBar(
                    context,
                    ok
                        ? 'Study window updated. The planner will use it.'
                        : (auth.errorMessage ??
                            'Could not update your study window.'),
                    isError: !ok,
                  );
                },
              );
            },
          ),
        ),
        const SizedBox(height: 16),

        // ACADEMIC HABIT & PRODUCTIVITY INSIGHTS (2-COLUMN)
        FadeSlideIn(
          delay: const Duration(milliseconds: 240),
          child: Row(
            children: [
              Expanded(
                child: _InsightGlassTile(
                  eyebrow: 'PEAK HOUR',
                  icon: Icons.wb_sunny_rounded,
                  iconColor: const Color(0xFFFBBF24),
                  accentColor: const Color(0xFF0284C7),
                  secondaryColor: const Color(0xFF38BDF8),
                  headline: peakWindow,
                  subtitle: allSessions.isEmpty
                      ? 'Complete a focus session first'
                      : 'Highest logged focus window',
                  footerIcon: Icons.check_circle_rounded,
                  footerText: allSessions.isEmpty
                      ? 'No data yet'
                      : 'Verified From Logs',
                  footerColor: const Color(0xFF34D399),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _InsightGlassTile(
                  eyebrow: 'COMPLETION',
                  icon: Icons.task_alt_rounded,
                  iconColor: const Color(0xFF34D399),
                  accentColor: const Color(0xFF059669),
                  secondaryColor: const Color(0xFF10B981),
                  headline: '$completionPercent%',
                  subtitle: '${tp.completedCount} of ${tp.tasks.length} tasks done',
                  footerIcon: Icons.local_fire_department_rounded,
                  footerText: '${gp.currentStreak}d Active Streak',
                  footerColor: const Color(0xFFFB923C),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
      ],
    );
  }
}

class _RangeTab extends StatelessWidget {
  const _RangeTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            gradient: selected
                ? const LinearGradient(
              colors: [Color(0xFF284B6E), Color(0xFF38BDF8)],
            )
                : null,
            boxShadow: selected
                ? [
              BoxShadow(
                color: const Color(0xFF38BDF8).withValues(alpha: 0.30),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ]
                : null,
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              fontWeight: selected ? FontWeight.w900 : FontWeight.w700,
              color: selected ? Colors.white : const Color(0xFF475569),
            ),
          ),
        ),
      ),
    );
  }
}

class _ConsistencyHeroCard extends StatelessWidget {
  const _ConsistencyHeroCard({
    required this.rangeLabel,
    required this.score,
    required this.gradeText,
    required this.focusMinutes,
    required this.sessionsCount,
    required this.completedTasks,
    required this.totalTasks,
    required this.totalXp,
  });

  final String rangeLabel;
  final int score;
  final String gradeText;
  final int focusMinutes;
  final int sessionsCount;
  final int completedTasks;
  final int totalTasks;
  final int totalXp;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF1C364F), Color(0xFF2F5475), Color(0xFF436C93)],
        ),
        borderRadius: BorderRadius.circular(26),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF1C364F).withValues(alpha: 0.34),
            blurRadius: 26,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(26),
        child: Stack(
          children: [
            Positioned(
              right: -30,
              top: -30,
              child: Container(
                width: 140,
                height: 140,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFF38BDF8).withValues(alpha: 0.20),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '$rangeLabel EFFICIENCY RATING',
                              style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 0.9,
                                color: Color(0xFF7DD3FC),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '$score% Consistency',
                              style: theme.textTheme.headlineSmall?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '$gradeText. ${formatMinutes(focusMinutes)} logged across $sessionsCount ${sessionsCount == 1 ? 'session' : 'sessions'}.',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: Colors.white.withValues(alpha: 0.84),
                                height: 1.4,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 14),
                      AnimatedCircularProgressBar(
                        value: score.toDouble(),
                        min: 0,
                        max: 100,
                        size: 86,
                        gaugePrimaryColor: const Color(0xFF38BDF8),
                        gaugeSecondaryColor:
                        Colors.white.withValues(alpha: 0.22),
                        subtitle: 'SCORE',
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.only(top: 14),
                    decoration: BoxDecoration(
                      border: Border(
                        top: BorderSide(
                          color: Colors.white.withValues(alpha: 0.16),
                        ),
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: _HeroBottomMetric(
                            label: 'TOTAL FOCUS',
                            value: formatMinutes(focusMinutes),
                            valueColor: Colors.white,
                          ),
                        ),
                        Container(
                          width: 1,
                          height: 30,
                          color: Colors.white.withValues(alpha: 0.16),
                        ),
                        Expanded(
                          child: _HeroBottomMetric(
                            label: 'TASKS DONE',
                            value: totalTasks == 0
                                ? '$completedTasks Done'
                                : '$completedTasks of $totalTasks',
                            valueColor: const Color(0xFF7DD3FC),
                          ),
                        ),
                        Container(
                          width: 1,
                          height: 30,
                          color: Colors.white.withValues(alpha: 0.16),
                        ),
                        Expanded(
                          child: _HeroBottomMetric(
                            label: 'XP EARNED',
                            value: '+$totalXp XP',
                            valueColor: const Color(0xFFFCD34D),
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
      ),
    );
  }
}

class _HeroBottomMetric extends StatelessWidget {
  const _HeroBottomMetric({
    required this.label,
    required this.value,
    required this.valueColor,
  });

  final String label;
  final String value;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w700,
            color: Colors.white.withValues(alpha: 0.72),
          ),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w900,
            color: valueColor,
          ),
        ),
      ],
    );
  }
}

class _SplineTrendCard extends StatelessWidget {
  const _SplineTrendCard({
    required this.range,
    required this.labels,
    required this.bucketMinutes,
    required this.selectedIndex,
    required this.onSelectIndex,
  });

  final _AnalyticsRange range;
  final List<String> labels;
  final List<int> bucketMinutes;
  final int selectedIndex;
  final ValueChanged<int> onSelectIndex;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    var peakIndex = 0;
    for (var i = 1; i < bucketMinutes.length; i++) {
      if (bucketMinutes[i] > bucketMinutes[peakIndex]) peakIndex = i;
    }
    final peakMins = bucketMinutes[peakIndex];
    final peakLabel = labels[peakIndex];
    final maxMins = math.max(30.0, peakMins * 1.2);

    return AuroraGlassCard(
      accentColor: const Color(0xFF38BDF8),
      secondaryColor: const Color(0xFF6366F1),
      radius: 24,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF38BDF8), Color(0xFF2563EB)],
                  ),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: const Icon(
                  Icons.show_chart_rounded,
                  color: Colors.white,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Focus Trendline',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                    Text(
                      'Tap any point to inspect logged focus time',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: const Color(0xFFCBD5E1),
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFF38BDF8).withValues(alpha: 0.22),
                  borderRadius: BorderRadius.circular(99),
                  border: Border.all(
                    color: const Color(0xFF7DD3FC).withValues(alpha: 0.4),
                  ),
                ),
                child: Text(
                  peakMins == 0
                      ? 'No logs yet'
                      : 'Peak: ${formatMinutes(peakMins)} ($peakLabel)',
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF7DD3FC),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
            decoration: BoxDecoration(
              color: const Color(0xFF0F233A).withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.12),
              ),
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '${formatMinutes(maxMins.round())} Max',
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF94A3B8),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF38BDF8).withValues(alpha: 0.22),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '${labels[selectedIndex]}: ${formatMinutes(bucketMinutes[selectedIndex])}',
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const Text(
                      '0m Base',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF94A3B8),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 135,
                  width: double.infinity,
                  child: TweenAnimationBuilder<double>(
                    key: ValueKey(range),
                    tween: Tween(begin: 0.0, end: 1.0),
                    duration: const Duration(milliseconds: 1100),
                    curve: Curves.easeOutCubic,
                    builder: (context, animProgress, child) {
                      return CustomPaint(
                        painter: _SplineAreaPainter(
                          values: bucketMinutes
                              .map((m) => m.toDouble())
                              .toList(growable: false),
                          maxVal: maxMins,
                          selectedIndex: selectedIndex,
                          peakIndex: peakIndex,
                          progress: animProgress,
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    for (var i = 0; i < labels.length; i++)
                      GestureDetector(
                        onTap: () => onSelectIndex(i),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: i == selectedIndex
                                ? const Color(0xFF38BDF8)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            labels[i],
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: i == selectedIndex ||
                                  (peakMins > 0 && i == peakIndex)
                                  ? FontWeight.w900
                                  : FontWeight.w600,
                              color: i == selectedIndex
                                  ? const Color(0xFF0F172A)
                                  : (peakMins > 0 && i == peakIndex
                                  ? const Color(0xFF7DD3FC)
                                  : const Color(0xFFCBD5E1)),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SplineAreaPainter extends CustomPainter {
  _SplineAreaPainter({
    required this.values,
    required this.maxVal,
    required this.selectedIndex,
    required this.peakIndex,
    required this.progress,
  });

  final List<double> values;
  final double maxVal;
  final int selectedIndex;
  final int peakIndex;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;

    final gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.10)
      ..strokeWidth = 1;
    for (final ratio in [0.2, 0.55, 0.9]) {
      final y = size.height * ratio;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    const padX = 14.0;
    const padTop = 14.0;
    const padBottom = 10.0;
    final usableW = size.width - padX * 2;
    final usableH = size.height - padTop - padBottom;

    final points = <Offset>[];
    for (var i = 0; i < values.length; i++) {
      final x = values.length == 1
          ? size.width / 2
          : padX + (usableW * i / (values.length - 1));
      final norm = (values[i] / maxVal).clamp(0.0, 1.0);
      final y = padTop + usableH * (1.0 - norm);
      points.add(Offset(x, y));
    }

    final strokePath = ui.Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 0; i < points.length - 1; i++) {
      final p0 = points[i];
      final p1 = points[i + 1];
      final midX = (p0.dx + p1.dx) / 2;
      strokePath.cubicTo(midX, p0.dy, midX, p1.dy, p1.dx, p1.dy);
    }

    final animatedPath = ui.Path();
    for (final metric in strokePath.computeMetrics()) {
      animatedPath.addPath(
        metric.extractPath(0, metric.length * progress),
        Offset.zero,
      );
    }

    if (progress > 0.05) {
      final fillPath = ui.Path.from(animatedPath);
      final lastVisibleX = padX + usableW * progress.clamp(0.0, 1.0);
      fillPath.lineTo(lastVisibleX, size.height);
      fillPath.lineTo(points.first.dx, size.height);
      fillPath.close();

      final areaPaint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            const Color(0xFF38BDF8).withValues(alpha: 0.42),
            const Color(0xFF38BDF8).withValues(alpha: 0.02),
          ],
        ).createShader(Offset.zero & size);
      canvas.drawPath(fillPath, areaPaint);
    }

    final glowPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4)
      ..color = const Color(0xFF38BDF8).withValues(alpha: 0.45);

    final linePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round
      ..shader = const LinearGradient(
        colors: [Color(0xFF7DD3FC), Color(0xFF38BDF8), Color(0xFF818CF8)],
      ).createShader(Offset.zero & size);

    canvas.drawPath(animatedPath, glowPaint);
    canvas.drawPath(animatedPath, linePaint);

    final hasPeak = values[peakIndex] > 0;
    final markers = <int>{selectedIndex, if (hasPeak) peakIndex};

    for (final idx in markers) {
      if (idx < 0 || idx >= points.length) continue;
      final threshold = points.length <= 1 ? 0.0 : idx / (points.length - 1);
      if (progress < threshold) continue;

      final pt = points[idx];
      final isPeak = hasPeak && idx == peakIndex;

      canvas.drawCircle(
        pt,
        isPeak ? 9 : 7,
        Paint()
          ..color = (isPeak
              ? const Color(0xFFFBBF24)
              : const Color(0xFF38BDF8))
              .withValues(alpha: 0.32),
      );
      canvas.drawCircle(
        pt,
        4.5,
        Paint()
          ..color = isPeak ? const Color(0xFFFBBF24) : const Color(0xFF38BDF8),
      );
      canvas.drawCircle(
        pt,
        4.5,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = Colors.white,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _SplineAreaPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.selectedIndex != selectedIndex ||
        oldDelegate.values != values;
  }
}

class _GoalCompletionBarCard extends StatelessWidget {
  const _GoalCompletionBarCard({
    required this.labels,
    required this.bucketMinutes,
    required this.targetMinutes,
    required this.activeIndex,
    required this.onSelectIndex,
  });

  final List<String> labels;
  final List<int> bucketMinutes;
  final int targetMinutes;
  final int activeIndex;
  final ValueChanged<int> onSelectIndex;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final peakMins = bucketMinutes.fold<int>(0, (m, v) => math.max(m, v));
    final scaleMax = math.max(targetMinutes, peakMins).toDouble();

    return AuroraGlassCard(
      accentColor: const Color(0xFF0EA5E9),
      secondaryColor: const Color(0xFF10B981),
      radius: 24,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: const Color(0xFF38BDF8).withValues(alpha: 0.22),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: const Icon(
                  Icons.equalizer_rounded,
                  color: Color(0xFF7DD3FC),
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Goal Completion',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                    Text(
                      'Target: ${formatMinutes(targetMinutes)} per slot',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: const Color(0xFFCBD5E1),
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              const Row(
                children: [
                  _LegendDot(color: Color(0xFF38BDF8), label: 'Selected'),
                  SizedBox(width: 10),
                  _LegendDot(color: Color(0xFF34D399), label: 'Goal Met'),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            height: 152,
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
            decoration: BoxDecoration(
              color: const Color(0xFF0F233A).withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var i = 0; i < bucketMinutes.length; i++)
                  Expanded(
                    child: GestureDetector(
                      onTap: () => onSelectIndex(i),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Text(
                            formatMinutes(bucketMinutes[i]),
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: i == activeIndex
                                  ? FontWeight.w900
                                  : FontWeight.w700,
                              color: i == activeIndex
                                  ? const Color(0xFF7DD3FC)
                                  : const Color(0xFFCBD5E1),
                            ),
                          ),
                          const SizedBox(height: 5),
                          TweenAnimationBuilder<double>(
                            tween: Tween(
                              begin: 0.0,
                              end: scaleMax <= 0
                                  ? 0.08
                                  : (bucketMinutes[i] / scaleMax)
                                  .clamp(0.08, 1.0),
                            ),
                            duration: Duration(milliseconds: 600 + i * 70),
                            curve: Curves.easeOutCubic,
                            builder: (context, ratio, child) {
                              final isSelected = i == activeIndex;
                              final metGoal =
                                  bucketMinutes[i] >= targetMinutes &&
                                      bucketMinutes[i] > 0;
                              return Container(
                                width: 20,
                                height: 86 * ratio,
                                decoration: BoxDecoration(
                                  borderRadius: const BorderRadius.vertical(
                                    top: Radius.circular(99),
                                  ),
                                  gradient: LinearGradient(
                                    begin: Alignment.bottomCenter,
                                    end: Alignment.topCenter,
                                    colors: isSelected
                                        ? const [
                                      Color(0xFF2563EB),
                                      Color(0xFF38BDF8),
                                    ]
                                        : (metGoal
                                        ? const [
                                      Color(0xFF059669),
                                      Color(0xFF34D399),
                                    ]
                                        : [
                                      Colors.white
                                          .withValues(alpha: 0.22),
                                      const Color(0xFF7DD3FC)
                                          .withValues(alpha: 0.50),
                                    ]),
                                  ),
                                  boxShadow: isSelected
                                      ? [
                                    BoxShadow(
                                      color: const Color(0xFF38BDF8)
                                          .withValues(alpha: 0.45),
                                      blurRadius: 10,
                                    ),
                                  ]
                                      : null,
                                ),
                              );
                            },
                          ),
                          const SizedBox(height: 6),
                          Text(
                            labels[i],
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: i == activeIndex
                                  ? FontWeight.w900
                                  : FontWeight.w700,
                              color: i == activeIndex
                                  ? const Color(0xFF38BDF8)
                                  : const Color(0xFFCBD5E1),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: const TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w700,
            color: Color(0xFFCBD5E1),
          ),
        ),
      ],
    );
  }
}

class _SubjectBreakdownCard extends StatelessWidget {
  const _SubjectBreakdownCard({
    required this.subjects,
    required this.sessions,
    required this.totalMinutes,
  });

  final List<SubjectModel> subjects;
  final List<StudySessionModel> sessions;
  final int totalMinutes;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final subjectById = <String, SubjectModel>{
      for (final s in subjects) s.id: s,
    };

    final minutesBySubject = <String?, int>{};
    for (final s in sessions) {
      minutesBySubject[s.subjectId] =
          (minutesBySubject[s.subjectId] ?? 0) + s.durationMinutes;
    }

    final items = <_SubjectSlice>[];

    if (minutesBySubject.isEmpty) {
      if (subjects.isEmpty) {
        items.add(
          const _SubjectSlice(
            title: 'General Focus Sessions',
            minutes: 0,
            percent: 0,
            color: Color(0xFF38BDF8),
          ),
        );
      } else {
        for (final s in subjects.take(5)) {
          final label =
          s.courseCode.isEmpty ? s.name : '${s.courseCode} • ${s.name}';
          items.add(
            _SubjectSlice(
              title: label,
              minutes: 0,
              percent: 0,
              color: Color.lerp(s.colorValue, Colors.white, 0.25)!,
            ),
          );
        }
      }
    } else {
      final sortedEntries = minutesBySubject.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));
      final denom = math.max(1, totalMinutes);

      for (final entry in sortedEntries) {
        final sub = entry.key == null ? null : subjectById[entry.key!];
        final title = sub == null
            ? 'General Focus'
            : (sub.courseCode.isEmpty
            ? sub.name
            : '${sub.courseCode} • ${sub.name}');
        final color = sub == null
            ? const Color(0xFF38BDF8)
            : Color.lerp(sub.colorValue, Colors.white, 0.25)!;
        final pct = ((entry.value / denom) * 100).round();

        items.add(
          _SubjectSlice(
            title: title,
            minutes: entry.value,
            percent: pct,
            color: color,
          ),
        );
      }
    }

    return AuroraGlassCard(
      accentColor: const Color(0xFF8B5CF6),
      secondaryColor: const Color(0xFF38BDF8),
      radius: 24,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: const Color(0xFF8B5CF6).withValues(alpha: 0.24),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: const Icon(
                  Icons.pie_chart_rounded,
                  color: Color(0xFFC4B5FD),
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Subject-wise Study Time',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                    Text(
                      'Logged Pomodoro time per course',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: const Color(0xFFCBD5E1),
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                '${formatMinutes(totalMinutes)} Total',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w900,
                  color: Color(0xFF7DD3FC),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const SizedBox(height: 12),
            Row(
              children: [
                AnimatedCircularProgressBar(
                  value: items[i].percent.toDouble(),
                  size: 44,
                  strokeWidth: 4.5,
                  gaugePrimaryColor: items[i].color,
                  gaugeSecondaryColor: Colors.white.withValues(alpha: 0.16),
                  textStyle: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              items[i].title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            formatMinutes(items[i].minutes),
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w900,
                              color: items[i].color,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(99),
                        child: Stack(
                          children: [
                            Container(
                              height: 7,
                              color: Colors.white.withValues(alpha: 0.14),
                            ),
                            TweenAnimationBuilder<double>(
                              tween: Tween(
                                begin: 0,
                                end: items[i].percent <= 0
                                    ? 0.0
                                    : (items[i].percent / 100.0)
                                    .clamp(0.04, 1.0),
                              ),
                              duration: const Duration(milliseconds: 850),
                              curve: Curves.easeOutCubic,
                              builder: (context, val, child) =>
                                  FractionallySizedBox(
                                    widthFactor: val,
                                    child: Container(
                                      height: 7,
                                      decoration: BoxDecoration(
                                        color: items[i].color,
                                        borderRadius: BorderRadius.circular(99),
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
          ],
        ],
      ),
    );
  }
}

class _SubjectSlice {
  const _SubjectSlice({
    required this.title,
    required this.minutes,
    required this.percent,
    required this.color,
  });

  final String title;
  final int minutes;
  final int percent;
  final Color color;
}

class _InsightGlassTile extends StatelessWidget {
  const _InsightGlassTile({
    required this.eyebrow,
    required this.icon,
    required this.iconColor,
    required this.accentColor,
    required this.secondaryColor,
    required this.headline,
    required this.subtitle,
    required this.footerIcon,
    required this.footerText,
    required this.footerColor,
  });

  final String eyebrow;
  final IconData icon;
  final Color iconColor;
  final Color accentColor;
  final Color secondaryColor;
  final String headline;
  final String subtitle;
  final IconData footerIcon;
  final String footerText;
  final Color footerColor;

  @override
  Widget build(BuildContext context) {
    return AuroraGlassCard(
      accentColor: accentColor,
      secondaryColor: secondaryColor,
      radius: 22,
      padding: const EdgeInsets.all(15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                eyebrow,
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.7,
                  color: Color(0xFFCBD5E1),
                ),
              ),
              const Spacer(),
              Icon(icon, size: 18, color: iconColor),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            headline,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w900,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            subtitle,
            style: const TextStyle(
              fontSize: 11,
              color: Color(0xFFCBD5E1),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Icon(footerIcon, size: 13, color: footerColor),
              const SizedBox(width: 4),
              Text(
                footerText,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: footerColor,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}