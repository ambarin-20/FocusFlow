import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/routes/app_routes.dart';
import '../../providers/dashboard_provider.dart';
import '../../providers/gamification_provider.dart';
import '../../providers/task_provider.dart';

class MyStatsAchievementsScreen extends StatefulWidget {
  const MyStatsAchievementsScreen({super.key, this.initialTab = 0});

  final int initialTab;

  @override
  State<MyStatsAchievementsScreen> createState() =>
      _MyStatsAchievementsScreenState();
}

class _MyStatsAchievementsScreenState extends State<MyStatsAchievementsScreen> {
  late int _tabIndex;

  @override
  void initState() {
    super.initState();
    _tabIndex = widget.initialTab.clamp(0, 2);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final dashboard = context.watch<DashboardProvider>();
    final gamification = context.watch<GamificationProvider>();
    final taskProvider = context.watch<TaskProvider>();

    final totalHours = (gamification.totalFocusMinutes / 60).round();
    final tasksDone =
        taskProvider.tasks.where((t) => t.isCompleted).length;
    final pomodoroSessions = gamification.totalFocusSessions;
    final badges = gamification.achievements;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'My Stats & Achievements',
          style: TextStyle(fontWeight: FontWeight.w900),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          // Segmented Pill Tabs: Overview | Achievements | Insights
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.08)
                  : const Color(0xFFE2E8F0),
              borderRadius: BorderRadius.circular(99),
            ),
            child: Row(
              children: [
                _SegmentPill(
                  label: 'Overview',
                  selected: _tabIndex == 0,
                  onTap: () => setState(() => _tabIndex = 0),
                ),
                _SegmentPill(
                  label: 'Achievements',
                  selected: _tabIndex == 1,
                  onTap: () => setState(() => _tabIndex = 1),
                ),
                _SegmentPill(
                  label: 'Insights',
                  selected: _tabIndex == 2,
                  onTap: () => setState(() => _tabIndex = 2),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Hero Points + Streak Card
          Container(
            padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 16),
            decoration: BoxDecoration(
              color: isDark ? theme.colorScheme.surface : Colors.white,
              borderRadius: BorderRadius.circular(22),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 14,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              children: [
                Expanded(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.bar_chart_rounded,
                        color: theme.colorScheme.primary,
                        size: 28,
                      ),
                      const SizedBox(width: 10),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            NumberFormat.decimalPattern()
                                .format(gamification.totalXp),
                            style: const TextStyle(
                              fontSize: 21,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const Text(
                            'Total Points',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: Color(0xFF64748B),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Container(
                  width: 1,
                  height: 36,
                  color: Colors.grey.withValues(alpha: 0.25),
                ),
                Expanded(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.local_fire_department_rounded,
                        color: Color(0xFFEA580C),
                        size: 28,
                      ),
                      const SizedBox(width: 10),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${dashboard.streak}',
                            style: const TextStyle(
                              fontSize: 21,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const Text(
                            'Day Streak',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: Color(0xFF64748B),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          if (_tabIndex == 0) ...[
            // Study Statistics
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Study Statistics',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
                  ),
                ),
                TextButton(
                  onPressed: () => context.go(AppRoutes.progress),
                  child: const Text('View Details ->'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _MiniStatBox(
                    icon: Icons.access_time_filled_rounded,
                    iconColor: const Color(0xFF2563EB),
                    bgColor: const Color(0xFFDBEAFE),
                    value: '${totalHours}h',
                    label: 'Total Study Time',
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _MiniStatBox(
                    icon: Icons.check_circle_rounded,
                    iconColor: const Color(0xFF16A34A),
                    bgColor: const Color(0xFFDCFCE7),
                    value: '$tasksDone',
                    label: 'Tasks Done',
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _MiniStatBox(
                    icon: Icons.play_circle_fill_rounded,
                    iconColor: const Color(0xFF9333EA),
                    bgColor: const Color(0xFFF3E8FF),
                    value: '$pomodoroSessions',
                    label: 'Pomodoro Sessions',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),

            // My Badges
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'My Badges',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
                  ),
                ),
                TextButton(
                  onPressed: () => setState(() => _tabIndex = 1),
                  child: const Text('See All ->'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: badges.length > 4 ? 4 : badges.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 4,
                childAspectRatio: 0.78,
                crossAxisSpacing: 8,
              ),
              itemBuilder: (context, index) {
                final b = badges[index];
                return Column(
                  children: [
                    Container(
                      width: 54,
                      height: 54,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          colors: b.isUnlocked
                              ? const [Color(0xFFF59E0B), Color(0xFF2563EB)]
                              : [Colors.grey.shade400, Colors.grey.shade500],
                        ),
                      ),
                      child: Icon(b.definition.icon, color: Colors.white, size: 26),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      b.definition.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                );
              },
            ),
          ] else if (_tabIndex == 1) ...[
            // Full Achievements List
            for (final b in badges)
              Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: isDark ? theme.colorScheme.surface : Colors.white,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 22,
                      backgroundColor: b.isUnlocked
                          ? const Color(0xFFFEF3C7)
                          : Colors.grey.withValues(alpha: 0.15),
                      child: Icon(
                        b.definition.icon,
                        color: b.isUnlocked
                            ? const Color(0xFFD97706)
                            : Colors.grey,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            b.definition.title,
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                          Text(
                            b.definition.description,
                            style: const TextStyle(
                              fontSize: 12,
                              color: Color(0xFF64748B),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      b.isUnlocked
                          ? Icons.verified_rounded
                          : Icons.lock_outline_rounded,
                      color: b.isUnlocked ? const Color(0xFF16A34A) : Colors.grey,
                    ),
                  ],
                ),
              ),
          ] else ...[
            // Insights Tab
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: isDark ? theme.colorScheme.surface : Colors.white,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Weekly Focus Summary',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'You studied ${(dashboard.weekTotalMinutes / 60).toStringAsFixed(1)} hours this week across ${dashboard.todaySessions} sessions today. Keep your ${dashboard.streak}-day streak alive!',
                    style: const TextStyle(height: 1.4),
                  ),
                  const SizedBox(height: 14),
                  FilledButton.tonalIcon(
                    onPressed: () => context.go(AppRoutes.progress),
                    icon: const Icon(Icons.insights_rounded),
                    label: const Text('Open Full Analytics'),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SegmentPill extends StatelessWidget {
  const _SegmentPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            color: selected ? primary : Colors.transparent,
            borderRadius: BorderRadius.circular(99),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
              color: selected ? Colors.white : null,
            ),
          ),
        ),
      ),
    );
  }
}

class _MiniStatBox extends StatelessWidget {
  const _MiniStatBox({
    required this.icon,
    required this.iconColor,
    required this.bgColor,
    required this.value,
    required this.label,
  });

  final IconData icon;
  final Color iconColor;
  final Color bgColor;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
      decoration: BoxDecoration(
        color: isDark
            ? Theme.of(context).colorScheme.surface
            : bgColor.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: [
          Icon(icon, color: iconColor, size: 22),
          const SizedBox(height: 6),
          Text(
            value,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 10.5, color: Color(0xFF475569)),
          ),
        ],
      ),
    );
  }
}
