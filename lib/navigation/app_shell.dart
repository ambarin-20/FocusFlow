import 'package:flutter/material.dart';
import '../core/utils/reminder_seen.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../core/routes/app_routes.dart';
import '../core/widgets/app_background.dart';
import '../core/widgets/max_width_container.dart';
import '../core/widgets/minute_ticker.dart';
import '../core/widgets/notifications_sheet.dart';
import '../features/reminders/reminder_items.dart';
import '../providers/exam_provider.dart';
import '../providers/reminder_provider.dart';
import '../providers/study_circle_provider.dart';
import '../providers/task_provider.dart';
import '../providers/dashboard_provider.dart';
import 'app_destinations.dart';
import 'app_drawer.dart';
import 'bottom_navigation.dart';

class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.location, required this.child});

  final String location;
  final Widget child;

  int? get _tabIndex {
    final index = bottomDestinations.indexWhere(
      (d) => location.startsWith(d.route),
    );
    return index == -1 ? null : index;
  }

  @override
  Widget build(BuildContext context) {
    final tabIndex = _tabIndex;
    final title = titleForLocation(location);
    final isHome = location == AppRoutes.home;

    void goToTab(int index) => context.go(bottomDestinations[index].route);

    return AppBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: isHome
            ? null
            : AppBar(
                title: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 250),
                  layoutBuilder: (current, previous) => Stack(
                    alignment: Alignment.centerLeft,
                    children: [...previous, ?current],
                  ),
                  transitionBuilder: (child, animation) => FadeTransition(
                    opacity: animation,
                    child: SlideTransition(
                      position: Tween<Offset>(
                        begin: const Offset(0, 0.3),
                        end: Offset.zero,
                      ).animate(animation),
                      child: child,
                    ),
                  ),
                  child: Text(title, key: ValueKey(title)),
                ),
                actions: [
                  const _StreakChip(),
                  const _ReminderBell(),
                  const SizedBox(width: 4),
                ],
              ),
        drawer: AppDrawer(location: location),
        body: SafeArea(
          top: isHome,
          bottom: false,
          child: MaxWidthContainer(child: child),
        ),
        bottomNavigationBar: AppBottomNavigation(
          selectedIndex: tabIndex,
          onSelected: goToTab,
        ),
      ),
    );
  }
}

class _StreakChip extends StatelessWidget {
  const _StreakChip();

  @override
  Widget build(BuildContext context) {
    final streak = context.watch<DashboardProvider>().streak;

    return Tooltip(
      message: 'Study streak',
      child: Container(
        margin: const EdgeInsets.only(right: 4),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: const Color(0xFFFFF3E0),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.local_fire_department_rounded,
              size: 18,
              color: Color(0xFFFF6B35),
            ),
            const SizedBox(width: 4),
            Text(
              '${streak}d',
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                color: Color(0xFF3A2A1A),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReminderBell extends StatelessWidget {
  const _ReminderBell();

  @override
  Widget build(BuildContext context) {
    final reminders = context.watch<ReminderProvider>().reminders;
    final tasks = context.watch<TaskProvider>().tasks;
    final exams = context.watch<ExamProvider>().exams;
    final circleUnread =
        context.watch<StudyCircleProvider>().unreadNotificationCount;
    final onRemindersPage =
        GoRouterState.of(context).uri.path == AppRoutes.reminders;

    return MinuteTicker(
      builder: (context, now) {
        final urgent = urgentReminderCount(
          reminders: reminders,
          tasks: tasks,
          exams: exams,
          now: now,
        );
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (onRemindersPage) {
            ReminderSeen.markSeen(urgent);
          } else {
            ReminderSeen.clamp(urgent);
          }
        });
        return ValueListenableBuilder<int>(
          valueListenable: ReminderSeen.seenCount,
          builder: (context, seen, _) {
            final unseenReminders = onRemindersPage ? 0 : (urgent - seen);
            final reminderBadge = unseenReminders > 0 ? unseenReminders : 0;
            final count = circleUnread + reminderBadge;
            return IconButton(
              tooltip: 'Notifications',
              icon: Badge(
                isLabelVisible: count > 0,
                label: Text(count > 9 ? '9+' : '$count'),
                child: const Icon(Icons.notifications_none_rounded),
              ),
              onPressed: () => showNotificationsSheet(context),
            );
          },
        );
      },
    );
  }
}
