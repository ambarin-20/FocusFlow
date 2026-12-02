import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/routes/app_routes.dart';
import '../../core/utils/snackbars.dart';
import '../../core/utils/time_utils.dart';
import '../../core/widgets/animated_circular_progress_bar.dart';
import '../../core/widgets/app_logo.dart';
import '../../core/widgets/fade_slide_in.dart';
import '../../core/widgets/glow_tilt_card.dart';
import '../../core/widgets/notifications_sheet.dart';
import '../../core/widgets/user_avatar_widget.dart';
import '../../models/exam_model.dart';
import '../../models/study_circle_model.dart';
import '../../models/task_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/dashboard_provider.dart';
import '../../providers/exam_provider.dart';
import '../../providers/gamification_provider.dart';
import '../../providers/study_circle_provider.dart';
import '../../providers/task_provider.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  static ({int done, int total}) _todayTasks(
    List<TaskModel> tasks,
    DateTime now,
  ) {
    final today = startOfDay(now);
    final tomorrow = addDays(today, 1);
    var done = 0;
    var total = 0;
    for (final t in tasks) {
      if (t.status == TaskStatus.cancelled) continue;
      final dueToday =
          !t.deadline.isBefore(today) && t.deadline.isBefore(tomorrow);
      final overdue = t.isPending && t.deadline.isBefore(today);
      if (!dueToday && !overdue) continue;
      total++;
      if (t.isCompleted) done++;
    }
    return (done: done, total: total);
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final dashboard = context.watch<DashboardProvider>();
    final taskProvider = context.watch<TaskProvider>();
    final examProvider = context.watch<ExamProvider>();
    final circleProvider = context.watch<StudyCircleProvider>();
    final gamification = context.watch<GamificationProvider>();
    final profile = auth.profile;
    final now = DateTime.now();

    if (profile == null) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _ProfileErrorCard(
            message: auth.profileError ?? 'Your profile is not loaded yet.',
            isBusy: auth.isBusy,
            onRetry: auth.reloadProfile,
          ),
        ],
      );
    }

    final firstName = auth.displayName.trim().split(' ').first;
    final todayTasks = _todayTasks(taskProvider.tasks, now);
    final upcomingExams = examProvider.upcomingExams(limit: 2);
    final upcomingTasks = taskProvider.pendingByDeadline(limit: 2);
    final alertCount = circleProvider.unreadNotificationCount;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
      children: [
        // 1. Top App Header (Drawer trigger, FocusFlow Logo, Notification Bell, Profile Avatar)
        FadeSlideIn(
          child: _HomeTopHeader(
            displayName: auth.displayName,
            alertCount: alertCount,
            onOpenDrawer: () => Scaffold.of(context).openDrawer(),
            onOpenReminders: () => showNotificationsSheet(context),
            onOpenProfile: () => context.go(AppRoutes.profile),
          ),
        ),
        const SizedBox(height: 16),

        // 2. Greeting + Study Desk Artwork
        FadeSlideIn(
          delay: const Duration(milliseconds: 50),
          child: _GreetingBanner(
            greeting: greetingFor(now),
            firstName: firstName,
          ),
        ),
        const SizedBox(height: 14),

        // 3. Today's Progress Card (Keeps existing Pie Chart & GlowTiltCard Hover Border!)
        FadeSlideIn(
          delay: const Duration(milliseconds: 100),
          child: _TodaysProgressCard(
            goalMinutes: profile.dailyStudyGoal,
            doneMinutes: dashboard.todayMinutes,
            tasksDone: todayTasks.done,
            tasksTotal: todayTasks.total,
            isLoading: dashboard.isLoading,
          ),
        ),
        const SizedBox(height: 18),

        // 4. Quick Actions (4 soft pastel GlowTiltCard tiles)
        const FadeSlideIn(
          delay: Duration(milliseconds: 150),
          child: _QuickActionsSection(),
        ),
        const SizedBox(height: 18),

        // 5. Study Circles Spotlight (Real Firestore data)
        FadeSlideIn(
          delay: const Duration(milliseconds: 200),
          child: _StudyCirclesSpotlightSection(
            circle: circleProvider.spotlightCircle,
            currentUid: circleProvider.currentUid,
            isLoading: circleProvider.isLoading,
            onSeeAll: () => context.go(AppRoutes.studyCircles),
            onJoinOrOpen: (circle) async {
              if (circle.isMember(circleProvider.currentUid)) {
                context.go('${AppRoutes.studyCircles}/${circle.id}');
                return;
              }
              final ok = await circleProvider.joinCircle(circle.id);
              if (!context.mounted) return;
              if (ok) {
                showAppSnackBar(context, 'Joined ${circle.name}!');
                context.go('${AppRoutes.studyCircles}/${circle.id}');
              }
            },
          ),
        ),
        const SizedBox(height: 16),

        // 6. Focus Overview + Upcoming Reminders Row
        FadeSlideIn(
          delay: const Duration(milliseconds: 250),
          child: _TwoColumnRow(
            left: _FocusOverviewCard(
              sessions: dashboard.todaySessions,
              totalMinutes: dashboard.todayMinutes,
              streak: dashboard.streak,
              onSeeDetails: () => context.go(AppRoutes.progress),
            ),
            right: _UpcomingRemindersCard(
              exams: upcomingExams,
              tasks: upcomingTasks,
              onTap: () => context.go(
                upcomingExams.isNotEmpty ? AppRoutes.exams : AppRoutes.tasks,
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),

        // 7. Your Study Insights + Achievements Row
        FadeSlideIn(
          delay: const Duration(milliseconds: 300),
          child: _TwoColumnRow(
            left: _StudyInsightsCard(
              weekMinutes: dashboard.weekMinutes,
              dailyGoalMinutes: profile.dailyStudyGoal,
              todayMinutes: dashboard.todayMinutes,
              onViewAnalytics: () => context.go(AppRoutes.progress),
            ),
            right: _AchievementsPreviewCard(
              totalPoints: gamification.totalXp,
              nextLevelPoints:
                  gamification.level * GamificationProvider.xpPerLevel,
              onTap: () => context.go(AppRoutes.achievements),
            ),
          ),
        ),
      ],
    );
  }
}

class _HomeTopHeader extends StatelessWidget {
  const _HomeTopHeader({
    required this.displayName,
    required this.alertCount,
    required this.onOpenDrawer,
    required this.onOpenReminders,
    required this.onOpenProfile,
  });

  final String displayName;
  final int alertCount;
  final VoidCallback onOpenDrawer;
  final VoidCallback onOpenReminders;
  final VoidCallback onOpenProfile;

  @override
  Widget build(BuildContext context) {

    return Row(
      children: [
        InkWell(
          onTap: onOpenDrawer,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.85),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.white),
            ),
            child: const Icon(
              Icons.menu_rounded,
              color: Color(0xFF1E3A8A),
              size: 22,
            ),
          ),
        ),
        const SizedBox(width: 10),
        const AppLogo(size: 18),
        const SizedBox(width: 10),
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'FocusFlow',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  color: Color(0xFF1E3A8A),
                  height: 1.1,
                ),
              ),
              Text(
                'Smart Study Planner',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF64748B),
                ),
              ),
            ],
          ),
        ),
        InkWell(
          onTap: onOpenReminders,
          borderRadius: BorderRadius.circular(99),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.85),
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white),
                ),
                child: const Icon(
                  Icons.notifications_none_rounded,
                  size: 21,
                  color: Color(0xFF1E293B),
                ),
              ),
              if (alertCount > 0)
                Positioned(
                  right: -2,
                  top: -2,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 1.5,
                    ),
                    decoration: const BoxDecoration(
                      color: Color(0xFFEF4444),
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      alertCount > 9 ? '9+' : '$alertCount',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        InkWell(
          onTap: onOpenProfile,
          borderRadius: BorderRadius.circular(99),
          child: Builder(
            builder: (context) {
              final auth = context.watch<AuthProvider>();
              return UserAvatarWidget(
                name: displayName,
                photoBase64: auth.photoBase64,
                photoUrl: auth.photoUrl,
                avatarId: auth.profile?.avatarId,
                radius: 19,
                borderWidth: 2,
                borderColor: Colors.white,
              );
            },
          ),
        ),
      ],
    );
  }
}

class _GreetingBanner extends StatelessWidget {
  const _GreetingBanner({
    required this.greeting,
    required this.firstName,
  });

  final String greeting;
  final String firstName;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$greeting,',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF1E293B),
                  height: 1.15,
                ),
              ),
              Text(
                '$firstName! 👋',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w900,
                  color: Color(0xFF0F172A),
                  height: 1.15,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                "Keep going! You're doing great today!",
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  color: Color(0xFF475569),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        const _StudyBooksIllustration(),
      ],
    );
  }
}

class _StudyBooksIllustration extends StatelessWidget {
  const _StudyBooksIllustration();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 112,
      height: 82,
      child: Stack(
        alignment: Alignment.bottomCenter,
        children: [
          Positioned(
            left: 10,
            top: 8,
            child: Icon(
              Icons.auto_awesome,
              size: 16,
              color: const Color(0xFF3B82F6).withValues(alpha: 0.65),
            ),
          ),
          // Stack of books
          Positioned(
            left: 8,
            bottom: 8,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Transform.rotate(
                  angle: -0.18,
                  child: Container(
                    width: 58,
                    height: 12,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF3B82F6), Color(0xFF60A5FA)],
                      ),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(height: 3),
                Container(
                  width: 66,
                  height: 13,
                  decoration: BoxDecoration(
                    color: const Color(0xFF2563EB),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                const SizedBox(height: 2),
                Container(
                  width: 72,
                  height: 14,
                  decoration: BoxDecoration(
                    color: const Color(0xFF93C5FD),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ],
            ),
          ),
          // Pen cup
          Positioned(
            right: 8,
            bottom: 8,
            child: Column(
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Transform.rotate(
                      angle: -0.15,
                      child: Container(
                        width: 4,
                        height: 18,
                        decoration: BoxDecoration(
                          color: const Color(0xFF1E3A8A),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(width: 3),
                    Transform.rotate(
                      angle: 0.15,
                      child: Container(
                        width: 4,
                        height: 20,
                        decoration: BoxDecoration(
                          color: const Color(0xFFF59E0B),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                  ],
                ),
                Container(
                  width: 24,
                  height: 26,
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0xFF3B82F6), Color(0xFF1D4ED8)],
                    ),
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(3),
                      bottom: Radius.circular(8),
                    ),
                  ),
                ),
              ],
            ),
          ),
          // Desk surface line
          Positioned(
            left: 2,
            right: 2,
            bottom: 5,
            child: Container(
              height: 4,
              decoration: BoxDecoration(
                color: const Color(0xFF93C5FD).withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(99),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Preserves the user's exact Circular Progress Pie Chart and GlowTiltCard Hover Border!
class _TodaysProgressCard extends StatelessWidget {
  const _TodaysProgressCard({
    required this.goalMinutes,
    required this.doneMinutes,
    required this.tasksDone,
    required this.tasksTotal,
    required this.isLoading,
  });

  final int goalMinutes;
  final int doneMinutes;
  final int tasksDone;
  final int tasksTotal;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    final studyRatio =
        goalMinutes <= 0 ? 0.0 : (doneMinutes / goalMinutes).clamp(0.0, 1.0);
    final taskRatio =
        tasksTotal <= 0 ? studyRatio : (tasksDone / tasksTotal).clamp(0.0, 1.0);
    final displayPercent =
        (tasksTotal > 0 ? taskRatio : studyRatio) * 100.0;

    final badgeText = displayPercent >= 70
        ? 'Great Work! 🎉'
        : (displayPercent > 0 ? 'Keep Going! 💪' : 'Start Today 🚀');

    const accentCyan = Color(0xFF38BDF8);

    return GlowTiltCard(
      radius: 24,
      padding: const EdgeInsets.all(16),
      tiltIntensity: 0.3,
      hoverScale: 1.012,
      alwaysComet: true,
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF1B3045), Color(0xFF2A4866), Color(0xFF3B6188)],
      ),
      borderColor: accentCyan.withValues(alpha: 0.32),
      hoverBorderColor: accentCyan,
      cometHeadColor: accentCyan,
      cometTailColor: const Color(0xFF6C9BCF),
      onTap: () => context.go(AppRoutes.focus),
      child: Row(
        children: [
          AnimatedCircularProgressBar(
            value: isLoading ? 0 : displayPercent,
            min: 0,
            max: 100,
            size: 86,
            strokeWidth: 9,
            gaugePrimaryColor: accentCyan,
            gaugeSecondaryColor: Colors.white.withValues(alpha: 0.18),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        "Today's Progress",
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: accentCyan.withValues(alpha: 0.20),
                        borderRadius: BorderRadius.circular(99),
                        border: Border.all(
                          color: accentCyan.withValues(alpha: 0.45),
                        ),
                      ),
                      child: Text(
                        badgeText,
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF7DD3FC),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  tasksTotal > 0
                      ? '$tasksDone of $tasksTotal tasks completed • ${formatMinutes(doneMinutes)} focused'
                      : '${formatMinutes(doneMinutes)} of ${formatMinutes(goalMinutes)} focus goal',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Colors.white.withValues(alpha: 0.85),
                  ),
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: LinearProgressIndicator(
                    value: isLoading ? 0 : (displayPercent / 100.0),
                    minHeight: 8,
                    backgroundColor: Colors.white.withValues(alpha: 0.18),
                    valueColor: const AlwaysStoppedAnimation<Color>(
                      accentCyan,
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
class _QuickActionItem {
  const _QuickActionItem({
    required this.label,
    required this.icon,
    required this.route,
    required this.bgColor,
    required this.accentColor,
  });

  final String label;
  final IconData icon;
  final String route;
  final Color bgColor;
  final Color accentColor;
}

const _quickActionItems = <_QuickActionItem>[
  _QuickActionItem(
    label: 'Add\nTask',
    icon: Icons.event_available_rounded,
    route: AppRoutes.tasks,
    bgColor: Color(0xFFEBF3FE),
    accentColor: Color(0xFF2563EB),
  ),
  _QuickActionItem(
    label: 'Focus\nTimer',
    icon: Icons.timer_outlined,
    route: AppRoutes.focus,
    bgColor: Color(0xFFF3E8FF),
    accentColor: Color(0xFF7C3AED),
  ),
  _QuickActionItem(
    label: 'Create\nNote',
    icon: Icons.description_rounded,
    route: AppRoutes.notes,
    bgColor: Color(0xFFDCFCE7),
    accentColor: Color(0xFF059669),
  ),
  _QuickActionItem(
    label: 'Study\nCircles',
    icon: Icons.groups_rounded,
    route: AppRoutes.studyCircles,
    bgColor: Color(0xFFFFE4E6),
    accentColor: Color(0xFFE11D48),
  ),
];

class _QuickActionsSection extends StatelessWidget {
  const _QuickActionsSection();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          children: [
            const Icon(
              Icons.bolt_rounded,
              color: Color(0xFF2563EB),
              size: 21,
            ),
            const SizedBox(width: 6),
            const Expanded(
              child: Text(
                'Quick Actions',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                  color: Color(0xFF0F172A),
                ),
              ),
            ),
            InkWell(
              onTap: () => context.go(AppRoutes.subjects),
              borderRadius: BorderRadius.circular(8),
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'See All',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF2563EB),
                      ),
                    ),
                    SizedBox(width: 3),
                    Icon(
                      Icons.arrow_forward_rounded,
                      size: 14,
                      color: Color(0xFF2563EB),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            for (var i = 0; i < _quickActionItems.length; i++) ...[
              if (i > 0) const SizedBox(width: 10),
              Expanded(
                child: _QuickActionTile(item: _quickActionItems[i]),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

class _QuickActionTile extends StatelessWidget {
  const _QuickActionTile({required this.item});

  final _QuickActionItem item;

  @override
  Widget build(BuildContext context) {
    return GlowTiltCard(
      radius: 18,
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
      hoverScale: 1.045,
      hoverLift: 4.5,
      tiltIntensity: 0.5,
      backgroundColor: item.bgColor,
      borderColor: item.accentColor.withValues(alpha: 0.25),
      hoverBorderColor: item.accentColor,
      cometHeadColor: item.accentColor,
      cometTailColor: item.accentColor.withValues(alpha: 0.5),
      onTap: () => context.go(item.route),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: item.accentColor,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(item.icon, color: Colors.white, size: 21),
          ),
          const SizedBox(height: 7),
          Text(
            item.label,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              color: Color(0xFF1E293B),
              height: 1.2,
            ),
          ),
        ],
      ),
    );
  }
}

class _StudyCirclesSpotlightSection extends StatelessWidget {
  const _StudyCirclesSpotlightSection({
    required this.circle,
    required this.currentUid,
    required this.isLoading,
    required this.onSeeAll,
    required this.onJoinOrOpen,
  });

  final StudyCircleModel? circle;
  final String? currentUid;
  final bool isLoading;
  final VoidCallback onSeeAll;
  final ValueChanged<StudyCircleModel> onJoinOrOpen;

  @override
  Widget build(BuildContext context) {
    final joined = circle?.isMember(currentUid) ?? false;
    final members = circle?.displayMembers ?? const ['S', 'A', 'R'];

    return Column(
      children: [
        Row(
          children: [
            const Icon(
              Icons.groups_rounded,
              color: Color(0xFF2563EB),
              size: 21,
            ),
            const SizedBox(width: 7),
            const Expanded(
              child: Text(
                'Study Circles Spotlight',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                  color: Color(0xFF0F172A),
                ),
              ),
            ),
            InkWell(
              onTap: onSeeAll,
              borderRadius: BorderRadius.circular(8),
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'See All',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF2563EB),
                      ),
                    ),
                    SizedBox(width: 3),
                    Icon(
                      Icons.arrow_forward_rounded,
                      size: 14,
                      color: Color(0xFF2563EB),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        GlowTiltCard(
          radius: 22,
          padding: const EdgeInsets.all(16),
          tiltIntensity: 0.3,
          backgroundColor: Colors.white.withValues(alpha: 0.94),
          borderColor: const Color(0xFF2563EB).withValues(alpha: 0.25),
          hoverBorderColor: const Color(0xFF2563EB),
          cometHeadColor: const Color(0xFF2563EB),
          cometTailColor: const Color(0xFF60A5FA),
          onTap: circle == null ? onSeeAll : () => onJoinOrOpen(circle!),
          child: Row(
            children: [
              Column(
                children: [
                  _MiniAvatarCluster(names: members),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2.5,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFDCFCE7),
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 6,
                          height: 6,
                          decoration: const BoxDecoration(
                            color: Color(0xFF16A34A),
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          circle == null
                              ? 'Active'
                              : '${circle!.memberCount} active',
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF15803D),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isLoading
                          ? 'Loading Study Circles...'
                          : (circle?.name ?? 'Start a Study Circle'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      circle?.description.isNotEmpty == true
                          ? circle!.description
                          : 'Solve problems together & share goals!',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF475569),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Align(
                      alignment: Alignment.centerRight,
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF2563EB),
                          foregroundColor: Colors.white,
                          minimumSize: const Size(0, 34),
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(99),
                          ),
                        ),
                        onPressed: circle == null
                            ? onSeeAll
                            : () => onJoinOrOpen(circle!),
                        icon: Icon(
                          circle == null
                              ? Icons.add_rounded
                              : (joined
                                  ? Icons.forum_rounded
                                  : Icons.arrow_forward_rounded),
                          size: 15,
                        ),
                        label: Text(
                          circle == null
                              ? 'Create Circle'
                              : (joined ? 'Open Circle' : 'Join Now'),
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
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

class _MiniAvatarCluster extends StatelessWidget {
  const _MiniAvatarCluster({required this.names});

  final List<String> names;

  @override
  Widget build(BuildContext context) {
    final visible = names.take(4).toList();
    const palette = [
      Color(0xFF2563EB),
      Color(0xFF7C3AED),
      Color(0xFF059669),
      Color(0xFFD97706),
    ];

    return SizedBox(
      width: 82,
      height: 30,
      child: Stack(
        children: [
          for (var i = 0; i < visible.length; i++)
            Positioned(
              left: i * 17.0,
              child: Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: palette[i % palette.length],
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2),
                ),
                alignment: Alignment.center,
                child: Text(
                  visible[i][0].toUpperCase(),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _TwoColumnRow extends StatelessWidget {
  const _TwoColumnRow({required this.left, required this.right});

  final Widget left;
  final Widget right;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 340) {
          return Column(
            children: [
              left,
              const SizedBox(height: 12),
              right,
            ],
          );
        }
        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: left),
              const SizedBox(width: 12),
              Expanded(child: right),
            ],
          ),
        );
      },
    );
  }
}

class _FocusOverviewCard extends StatelessWidget {
  const _FocusOverviewCard({
    required this.sessions,
    required this.totalMinutes,
    required this.streak,
    required this.onSeeDetails,
  });

  final int sessions;
  final int totalMinutes;
  final int streak;
  final VoidCallback onSeeDetails;

  @override
  Widget build(BuildContext context) {
    return GlowTiltCard(
      radius: 22,
      padding: const EdgeInsets.all(14),
      tiltIntensity: 0.25,
      backgroundColor: Colors.white.withValues(alpha: 0.94),
      borderColor: const Color(0xFF7C3AED).withValues(alpha: 0.22),
      hoverBorderColor: const Color(0xFF7C3AED),
      cometHeadColor: const Color(0xFF7C3AED),
      cometTailColor: const Color(0xFF2563EB),
      onTap: onSeeDetails,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              const Icon(
                Icons.track_changes_rounded,
                size: 16,
                color: Color(0xFFEF4444),
              ),
              const SizedBox(width: 5),
              const Expanded(
                child: Text(
                  'Focus Overview',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF0F172A),
                  ),
                ),
              ),
              const Text(
                'Details →',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF2563EB),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _MiniMetric(
                icon: Icons.timer_outlined,
                iconBg: const Color(0xFFF3E8FF),
                iconColor: const Color(0xFF7C3AED),
                value: '$sessions',
                label: 'Sessions',
              ),
              _MiniMetric(
                icon: Icons.schedule_rounded,
                iconBg: const Color(0xFFE0F2FE),
                iconColor: const Color(0xFF0284C7),
                value: formatMinutes(totalMinutes),
                label: 'Total Time',
              ),
              _MiniMetric(
                icon: Icons.local_fire_department_rounded,
                iconBg: const Color(0xFFFFEDD5),
                iconColor: const Color(0xFFEA580C),
                value: '$streak d',
                label: 'Streak',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MiniMetric extends StatelessWidget {
  const _MiniMetric({
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.value,
    required this.label,
  });

  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Flexible(
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: iconBg,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 15, color: iconColor),
          ),
          const SizedBox(height: 5),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w900,
              color: Color(0xFF0F172A),
            ),
          ),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: Color(0xFF64748B),
            ),
          ),
        ],
      ),
    );
  }
}

class _UpcomingRemindersCard extends StatelessWidget {
  const _UpcomingRemindersCard({
    required this.exams,
    required this.tasks,
    required this.onTap,
  });

  final List<ExamModel> exams;
  final List<TaskModel> tasks;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final items = <({String title, String when, Color dot})>[
      for (final e in exams.take(2))
        (
          title: e.title,
          when: DateFormat('MMM d, h:mm a').format(e.examDate),
          dot: const Color(0xFFEF4444),
        ),
      if (exams.length < 2)
        for (final t in tasks.take(2 - exams.length))
          (
            title: t.title,
            when: DateFormat('MMM d, y').format(t.deadline),
            dot: const Color(0xFF2563EB),
          ),
    ];

    return GlowTiltCard(
      radius: 22,
      padding: const EdgeInsets.all(14),
      tiltIntensity: 0.25,
      backgroundColor: Colors.white.withValues(alpha: 0.94),
      borderColor: const Color(0xFFF59E0B).withValues(alpha: 0.25),
      hoverBorderColor: const Color(0xFFF59E0B),
      cometHeadColor: const Color(0xFFF59E0B),
      cometTailColor: const Color(0xFFEF4444),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          const Row(
            children: [
              Icon(
                Icons.notifications_active_rounded,
                size: 16,
                color: Color(0xFFF59E0B),
              ),
              SizedBox(width: 5),
              Expanded(
                child: Text(
                  'Upcoming',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF0F172A),
                  ),
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                size: 17,
                color: Color(0xFF64748B),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (items.isEmpty)
            const Text(
              'No upcoming exams or deadlines.',
              style: TextStyle(
                fontSize: 11,
                color: Color(0xFF64748B),
              ),
            )
          else
            for (final item in items) ...[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 7,
                    height: 7,
                    margin: const EdgeInsets.only(top: 4),
                    decoration: BoxDecoration(
                      color: item.dot,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF1E293B),
                          ),
                        ),
                        Text(
                          item.when,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 10,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
            ],
        ],
      ),
    );
  }
}

class _StudyInsightsCard extends StatelessWidget {
  const _StudyInsightsCard({
    required this.weekMinutes,
    required this.dailyGoalMinutes,
    required this.todayMinutes,
    required this.onViewAnalytics,
  });

  final List<int> weekMinutes;
  final int dailyGoalMinutes;
  final int todayMinutes;
  final VoidCallback onViewAnalytics;

  @override
  Widget build(BuildContext context) {
    final peak = weekMinutes.fold<int>(0, (a, b) => a > b ? a : b);
    final scale = [dailyGoalMinutes, peak, 60].reduce((a, b) => a > b ? a : b);
    final productivity = dailyGoalMinutes <= 0
        ? 0
        : ((todayMinutes / dailyGoalMinutes) * 100).round().clamp(0, 100);

    return GlowTiltCard(
      radius: 22,
      padding: const EdgeInsets.all(14),
      tiltIntensity: 0.25,
      backgroundColor: Colors.white.withValues(alpha: 0.94),
      borderColor: const Color(0xFF2563EB).withValues(alpha: 0.22),
      hoverBorderColor: const Color(0xFF2563EB),
      cometHeadColor: const Color(0xFF2563EB),
      cometTailColor: const Color(0xFF38BDF8),
      onTap: onViewAnalytics,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          const Row(
            children: [
              Icon(
                Icons.bar_chart_rounded,
                size: 16,
                color: Color(0xFF2563EB),
              ),
              SizedBox(width: 5),
              Expanded(
                child: Text(
                  'Study Insights',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF0F172A),
                  ),
                ),
              ),
              Text(
                'Analytics →',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF2563EB),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: SizedBox(
                  height: 44,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      for (final m in weekMinutes)
                        Container(
                          width: 7,
                          height: m == 0
                              ? 8
                              : ((m / scale) * 42).clamp(10.0, 42.0),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(99),
                            gradient: LinearGradient(
                              begin: Alignment.bottomCenter,
                              end: Alignment.topCenter,
                              colors: m == 0
                                  ? [
                                      const Color(0xFFCBD5E1),
                                      const Color(0xFFE2E8F0),
                                    ]
                                  : [
                                      const Color(0xFF2563EB),
                                      const Color(0xFF60A5FA),
                                    ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$productivity%',
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      color: Color(0xFF0F172A),
                      height: 1.05,
                    ),
                  ),
                  const Text(
                    'Productivity',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF64748B),
                    ),
                  ),
                  Text(
                    '↑ ${formatMinutes(todayMinutes)}',
                    style: const TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF16A34A),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AchievementsPreviewCard extends StatelessWidget {
  const _AchievementsPreviewCard({
    required this.totalPoints,
    required this.nextLevelPoints,
    required this.onTap,
  });

  final int totalPoints;
  final int nextLevelPoints;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GlowTiltCard(
      radius: 22,
      padding: const EdgeInsets.all(14),
      tiltIntensity: 0.25,
      backgroundColor: Colors.white.withValues(alpha: 0.94),
      borderColor: const Color(0xFFF59E0B).withValues(alpha: 0.28),
      hoverBorderColor: const Color(0xFFF59E0B),
      cometHeadColor: const Color(0xFFF59E0B),
      cometTailColor: const Color(0xFFFBBF24),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          const Row(
            children: [
              Icon(
                Icons.emoji_events_rounded,
                size: 16,
                color: Color(0xFFF59E0B),
              ),
              SizedBox(width: 5),
              Expanded(
                child: Text(
                  'Achievements',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF0F172A),
                  ),
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                size: 17,
                color: Color(0xFF64748B),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const LinearGradient(
                    colors: [Color(0xFFFDE68A), Color(0xFFF59E0B)],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFFF59E0B).withValues(alpha: 0.3),
                      blurRadius: 10,
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.star_rounded,
                  color: Colors.white,
                  size: 24,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      NumberFormat('#,###').format(totalPoints),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFF0F172A),
                        height: 1.05,
                      ),
                    ),
                    const Text(
                      'Total Points',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF64748B),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
            decoration: BoxDecoration(
              color: const Color(0xFFEFF6FF),
              borderRadius: BorderRadius.circular(99),
            ),
            child: Text(
              'Next: ${NumberFormat('#,###').format(nextLevelPoints)} pts',
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w800,
                color: Color(0xFF2563EB),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfileErrorCard extends StatelessWidget {
  const _ProfileErrorCard({
    required this.message,
    required this.isBusy,
    required this.onRetry,
  });

  final String message;
  final bool isBusy;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      color: theme.colorScheme.errorContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              message,
              style: TextStyle(color: theme.colorScheme.onErrorContainer),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: isBusy ? null : onRetry,
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }
}


