import 'package:flutter/material.dart';

import '../core/routes/app_routes.dart';

class AppDestination {
  const AppDestination({
    required this.label,
    required this.icon,
    required this.selectedIcon,
    required this.route,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final String route;
}

class DrawerGroup {
  const DrawerGroup({required this.title, required this.items});

  final String title;
  final List<AppDestination> items;
}

/// 5 bottom bar tabs matching the updated FocusFlow layout.
const bottomDestinations = <AppDestination>[
  AppDestination(
    label: 'Home',
    icon: Icons.home_outlined,
    selectedIcon: Icons.home_rounded,
    route: AppRoutes.home,
  ),
  AppDestination(
    label: 'Planner',
    icon: Icons.calendar_month_outlined,
    selectedIcon: Icons.calendar_month_rounded,
    route: AppRoutes.planner,
  ),
  AppDestination(
    label: 'Focus',
    icon: Icons.play_arrow_rounded,
    selectedIcon: Icons.play_arrow_rounded,
    route: AppRoutes.focus,
  ),
  AppDestination(
    label: 'Community',
    icon: Icons.groups_outlined,
    selectedIcon: Icons.groups_rounded,
    route: AppRoutes.studyCircles,
  ),
  AppDestination(
    label: 'Profile',
    icon: Icons.person_outline_rounded,
    selectedIcon: Icons.person_rounded,
    route: AppRoutes.profile,
  ),
];

const drawerGroups = <DrawerGroup>[
  DrawerGroup(
    title: 'Main Workspace',
    items: [
      AppDestination(
        label: 'Home',
        icon: Icons.home_outlined,
        selectedIcon: Icons.home_rounded,
        route: AppRoutes.home,
      ),
      AppDestination(
        label: 'Study Planner',
        icon: Icons.calendar_month_outlined,
        selectedIcon: Icons.calendar_month_rounded,
        route: AppRoutes.planner,
      ),
      AppDestination(
        label: 'Focus Timer',
        icon: Icons.play_circle_outline_rounded,
        selectedIcon: Icons.play_circle_rounded,
        route: AppRoutes.focus,
      ),
      AppDestination(
        label: 'Study Circles',
        icon: Icons.groups_outlined,
        selectedIcon: Icons.groups_rounded,
        route: AppRoutes.studyCircles,
      ),
      AppDestination(
        label: 'Notes',
        icon: Icons.note_alt_outlined,
        selectedIcon: Icons.note_alt_rounded,
        route: AppRoutes.notes,
      ),
      AppDestination(
        label: 'Library',
        icon: Icons.local_library_outlined,
        selectedIcon: Icons.local_library_rounded,
        route: AppRoutes.library,
      ),
      AppDestination(
        label: 'Mistake Log',
        icon: Icons.psychology_alt_outlined,
        selectedIcon: Icons.psychology_alt_rounded,
        route: AppRoutes.mistakes,
      ),
      AppDestination(
        label: 'Analytics',
        icon: Icons.bar_chart_outlined,
        selectedIcon: Icons.bar_chart_rounded,
        route: AppRoutes.progress,
      ),
      AppDestination(
        label: 'Achievements',
        icon: Icons.emoji_events_outlined,
        selectedIcon: Icons.emoji_events_rounded,
        route: AppRoutes.achievements,
      ),
    ],
  ),
  DrawerGroup(
    title: 'Academic Modules',
    items: [
      AppDestination(
        label: 'My Subjects',
        icon: Icons.menu_book_outlined,
        selectedIcon: Icons.menu_book_rounded,
        route: AppRoutes.subjects,
      ),
      AppDestination(
        label: 'Tasks & Assignments',
        icon: Icons.task_alt_outlined,
        selectedIcon: Icons.task_alt_rounded,
        route: AppRoutes.tasks,
      ),
      AppDestination(
        label: 'Exams & Routine',
        icon: Icons.event_note_outlined,
        selectedIcon: Icons.event_note_rounded,
        route: AppRoutes.exams,
      ),
      AppDestination(
        label: 'AI Assistant',
        icon: Icons.auto_awesome_outlined,
        selectedIcon: Icons.auto_awesome_rounded,
        route: AppRoutes.aiAssistant,
      ),
      AppDestination(
        label: 'Reminders',
        icon: Icons.notifications_outlined,
        selectedIcon: Icons.notifications_rounded,
        route: AppRoutes.reminders,
      ),
    ],
  ),
  DrawerGroup(
    title: 'System & Settings',
    items: [
      AppDestination(
        label: 'My Profile',
        icon: Icons.person_outline_rounded,
        selectedIcon: Icons.person_rounded,
        route: AppRoutes.profile,
      ),
      AppDestination(
        label: 'Settings',
        icon: Icons.settings_outlined,
        selectedIcon: Icons.settings_rounded,
        route: AppRoutes.settings,
      ),
    ],
  ),
];

List<AppDestination> get allDestinations => [
      ...bottomDestinations,
      for (final group in drawerGroups) ...group.items,
    ];

String titleForLocation(String location) {
  for (final d in allDestinations) {
    if (location.startsWith(d.route)) return d.label;
  }
  return 'FocusFlow';
}
