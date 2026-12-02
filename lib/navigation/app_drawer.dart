import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../core/routes/app_routes.dart';
import '../core/widgets/app_logo.dart';
import '../core/widgets/hover_highlight.dart';
import '../core/widgets/user_avatar_widget.dart';
import '../providers/auth_provider.dart';
import '../providers/dashboard_provider.dart';
import '../providers/gamification_provider.dart';
import '../providers/mistake_provider.dart';
import '../providers/study_circle_provider.dart';
import '../providers/subject_provider.dart';
import '../providers/task_provider.dart';
import 'app_destinations.dart';

class AppDrawer extends StatelessWidget {
  const AppDrawer({super.key, required this.location});

  final String location;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final auth = context.watch<AuthProvider>();
    final dashboard = context.watch<DashboardProvider>();
    final gamification = context.watch<GamificationProvider>();
    final subjectCount = context.watch<SubjectProvider>().subjects.length;
    final pendingTasks = context.watch<TaskProvider>().pendingCount;
    final circleCount = context.watch<StudyCircleProvider>().myCircles.length;
    final reviewMistakes = context.watch<MistakeProvider>().needsReviewCount;

    final badges = <String, String>{
      if (circleCount > 0)
        AppRoutes.studyCircles: '$circleCount Joined',
      if (reviewMistakes > 0)
        AppRoutes.mistakes: '$reviewMistakes Review',
      if (subjectCount > 0)
        AppRoutes.subjects:
            '$subjectCount ${subjectCount == 1 ? 'Course' : 'Courses'}',
      if (pendingTasks > 0) AppRoutes.tasks: '$pendingTasks Pending',
    };

    return Drawer(
      backgroundColor: const Color(0xFFF6F9FE),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: HoverHighlightGroup(
            color: const Color(0xFF2563EB).withValues(alpha: 0.10),
            radius: 14,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 10),
                  child: Row(
                    children: [
                      const AppLogo(size: 20),
                      const SizedBox(width: 12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'FocusFlow',
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w900,
                              color: const Color(0xFF1E3A8A),
                              height: 1.1,
                            ),
                          ),
                          const Text(
                            'Smart Study Planner',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF64748B),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                _DrawerProfileCard(
                  name: auth.displayName,
                  email: auth.email,
                  photoBase64: auth.photoBase64,
                  photoUrl: auth.photoUrl,
                  avatarId: auth.profile?.avatarId,
                  points: gamification.totalXp,
                  streak: dashboard.streak,
                  onEditProfile: () {
                    Navigator.of(context).pop();
                    context.go(AppRoutes.profile);
                  },
                ),
                for (final group in drawerGroups) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(22, 14, 22, 6),
                    child: Text(
                      group.title.toUpperCase(),
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: const Color(0xFF64748B),
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.9,
                      ),
                    ),
                  ),
                  for (final item in group.items)
                    _DrawerItem(
                      item: item,
                      selected: location.startsWith(item.route),
                      badge: badges[item.route],
                    ),
                ],
                const SizedBox(height: 12),
                const _LogoutButton(),
                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DrawerProfileCard extends StatelessWidget {
  const _DrawerProfileCard({
    required this.name,
    required this.email,
    required this.photoBase64,
    this.photoUrl,
    this.avatarId,
    required this.points,
    required this.streak,
    required this.onEditProfile,
  });

  final String name;
  final String email;
  final String photoBase64;
  final String? photoUrl;
  final String? avatarId;
  final int points;
  final int streak;
  final VoidCallback onEditProfile;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFE0ECFF), Color(0xFFEDF4FF)],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white, width: 1.5),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF2563EB).withValues(alpha: 0.10),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          UserAvatarWidget(
            name: name,
            photoBase64: photoBase64,
            photoUrl: photoUrl,
            avatarId: avatarId,
            radius: 26,
            borderWidth: 2.5,
            borderColor: Colors.white,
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
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                    ),
                    InkWell(
                      onTap: onEditProfile,
                      borderRadius: BorderRadius.circular(8),
                      child: const Padding(
                        padding: EdgeInsets.all(4),
                        child: Icon(
                          Icons.edit_outlined,
                          size: 16,
                          color: Color(0xFF2563EB),
                        ),
                      ),
                    ),
                  ],
                ),
                Text(
                  email,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    color: Color(0xFF475569),
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    _MiniBadge(
                      icon: Icons.star_rounded,
                      iconColor: const Color(0xFFF59E0B),
                      text: '${NumberFormat('#,###').format(points)} pts',
                    ),
                    _MiniBadge(
                      icon: Icons.local_fire_department_rounded,
                      iconColor: const Color(0xFFEF4444),
                      text: '$streak ${streak == 1 ? 'day' : 'days'}',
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

class _MiniBadge extends StatelessWidget {
  const _MiniBadge({
    required this.icon,
    required this.iconColor,
    required this.text,
  });

  final IconData icon;
  final Color iconColor;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: iconColor),
          const SizedBox(width: 4),
          Text(
            text,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: Color(0xFF1E293B),
            ),
          ),
        ],
      ),
    );
  }
}

class _DrawerItem extends StatelessWidget {
  const _DrawerItem({
    required this.item,
    required this.selected,
    this.badge,
  });

  final AppDestination item;
  final bool selected;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    const activeBlue = Color(0xFF2563EB);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 1),
      child: HoverHighlightItem(
        child: ListTile(
          dense: true,
          selected: selected,
          selectedColor: activeBlue,
          selectedTileColor: activeBlue.withValues(alpha: 0.12),
          hoverColor: Colors.transparent,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          leading: Icon(
            selected ? item.selectedIcon : item.icon,
            color: selected ? activeBlue : const Color(0xFF2563EB),
            size: 21,
          ),
          title: Text(
            item.label,
            style: TextStyle(
              fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
              color: selected ? activeBlue : const Color(0xFF1E293B),
            ),
          ),
          trailing: badge != null
              ? Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: activeBlue.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    badge!,
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: activeBlue,
                    ),
                  ),
                )
              : const Icon(
                  Icons.chevron_right_rounded,
                  size: 18,
                  color: Color(0xFF94A3B8),
                ),
          onTap: () {
            Navigator.of(context).pop();
            context.go(item.route);
          },
        ),
      ),
    );
  }
}

class _LogoutButton extends StatelessWidget {
  const _LogoutButton();

  Future<void> _confirmLogout(BuildContext context) async {
    final navigator = Navigator.of(context);
    final auth = context.read<AuthProvider>();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Log out?'),
        content: const Text(
          'You will need to log in again to access your study data.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Log out'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      navigator.pop();
      await auth.signOut();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: OutlinedButton.icon(
        style: OutlinedButton.styleFrom(
          foregroundColor: const Color(0xFFDC2626),
          backgroundColor: const Color(0xFFFEF2F2),
          side: const BorderSide(color: Color(0xFFFECACA)),
          padding: const EdgeInsets.symmetric(vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        onPressed: () => _confirmLogout(context),
        icon: const Icon(Icons.logout_rounded, size: 18),
        label: const Text(
          'Logout',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
    );
  }
}
