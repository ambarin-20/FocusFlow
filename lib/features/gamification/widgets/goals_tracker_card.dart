import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/utils/snackbars.dart';
import '../../../core/utils/time_utils.dart';
import '../../../core/widgets/animated_circular_progress_bar.dart';
import '../../../core/widgets/aurora_glass_card.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/gamification_provider.dart';

class GoalsTrackerCard extends StatelessWidget {
  const GoalsTrackerCard({
    super.key,
    required this.todayMinutes,
    required this.dailyGoalMinutes,
    required this.weekMinutes,
    required this.weeklyGoalMinutes,
  });

  final int todayMinutes;
  final int dailyGoalMinutes;
  final int weekMinutes;
  final int weeklyGoalMinutes;

  Future<void> _editGoals(BuildContext context) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _EditGoalsDialog(
        initialDaily: dailyGoalMinutes,
        initialWeekly: weeklyGoalMinutes,
      ),
    );
    if (saved == true && context.mounted) {
      await context.read<AuthProvider>().reloadProfile();
      if (context.mounted) {
        showAppSnackBar(context, 'Study goals updated');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AuroraGlassCard(
      accentColor: const Color(0xFF38BDF8),
      secondaryColor: const Color(0xFF10B981),
      tintColor: const Color(0xFF0EA5E9),
      opacity: 0.90,
      radius: 24,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF00B4D8), Color(0xFF2563EB)],
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.flag_rounded,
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
                      'Study Targets',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                    Text(
                      'Tracked automatically from completed Pomodoro sessions',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: const Color(0xFFCBD5E1),
                      ),
                    ),
                  ],
                ),
              ),
              TextButton.icon(
                onPressed: () => _editGoals(context),
                style: TextButton.styleFrom(
                  foregroundColor: const Color(0xFF38BDF8),
                ),
                icon: const Icon(Icons.tune_rounded, size: 18),
                label: const Text(
                  'Edit',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          _GoalMeter(
            label: 'Daily Focus Goal',
            doneMinutes: todayMinutes,
            targetMinutes: dailyGoalMinutes,
            colors: const [Color(0xFF38BDF8), Color(0xFF3B82F6)],
            badgeTextColor: const Color(0xFF7DD3FC),
          ),
          const SizedBox(height: 16),
          _GoalMeter(
            label: 'Weekly Focus Goal',
            doneMinutes: weekMinutes,
            targetMinutes: weeklyGoalMinutes,
            colors: const [Color(0xFF34D399), Color(0xFF10B981)],
            badgeTextColor: const Color(0xFF6EE7B7),
          ),
        ],
      ),
    );
  }
}

class _GoalMeter extends StatelessWidget {
  const _GoalMeter({
    required this.label,
    required this.doneMinutes,
    required this.targetMinutes,
    required this.colors,
    required this.badgeTextColor,
  });

  final String label;
  final int doneMinutes;
  final int targetMinutes;
  final List<Color> colors;
  final Color badgeTextColor;

  @override
  Widget build(BuildContext context) {
    final ratio = targetMinutes <= 0
        ? 0.0
        : (doneMinutes / targetMinutes).clamp(0.0, 1.0).toDouble();
    final percent =
    targetMinutes <= 0 ? 0 : ((doneMinutes / targetMinutes) * 100).round();
    final completed = targetMinutes > 0 && doneMinutes >= targetMinutes;

    return Row(
      children: [
        AnimatedCircularProgressBar(
          value: percent.toDouble(),
          size: 52,
          strokeWidth: 5.2,
          gaugePrimaryColor: completed ? const Color(0xFF34D399) : colors.first,
          gaugeSecondaryColor: Colors.white.withValues(alpha: 0.16),
          textStyle: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w900,
            color: Colors.white,
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '${formatMinutes(doneMinutes)} / ${formatMinutes(targetMinutes)}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFFE2E8F0),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: Stack(
                  children: [
                    Container(
                      height: 10,
                      color: Colors.white.withValues(alpha: 0.14),
                    ),
                    TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: ratio),
                      duration: const Duration(milliseconds: 800),
                      curve: Curves.easeOutCubic,
                      builder: (_, val, _) => FractionallySizedBox(
                        widthFactor: val,
                        child: Container(
                          height: 10,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(colors: colors),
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
    );
  }
}

class _EditGoalsDialog extends StatefulWidget {
  const _EditGoalsDialog({
    required this.initialDaily,
    required this.initialWeekly,
  });

  final int initialDaily;
  final int initialWeekly;

  @override
  State<_EditGoalsDialog> createState() => _EditGoalsDialogState();
}

class _EditGoalsDialogState extends State<_EditGoalsDialog> {
  late int _daily;
  late int _weekly;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _daily = widget.initialDaily.clamp(30, 600);
    _weekly = widget.initialWeekly.clamp(120, 3600);
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    final ok = await context.read<GamificationProvider>().updateStudyGoals(
      dailyMinutes: _daily,
      weeklyMinutes: _weekly,
    );
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop(true);
    } else {
      setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Customize Study Goals'),
      content: SizedBox(
        width: 380,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Daily Target: ${formatMinutes(_daily)}',
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            Slider(
              value: _daily.toDouble(),
              min: 30,
              max: 480,
              divisions: 15,
              label: formatMinutes(_daily),
              onChanged: (v) {
                final nextDaily = v.round();
                setState(() {
                  _daily = nextDaily;
                  if (_weekly < _daily) _weekly = _daily * 5;
                });
              },
            ),
            const SizedBox(height: 12),
            Text(
              'Weekly Target: ${formatMinutes(_weekly)}',
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            Slider(
              value: _weekly.toDouble(),
              min: 120,
              max: 3000,
              divisions: 24,
              label: formatMinutes(_weekly),
              onChanged: (v) => setState(() => _weekly = v.round()),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _busy ? null : _save,
          child: Text(_busy ? 'Saving...' : 'Save Goals'),
        ),
      ],
    );
  }
}