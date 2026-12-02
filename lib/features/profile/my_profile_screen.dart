import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/routes/app_routes.dart';
import '../../core/widgets/fade_slide_in.dart';
import '../../core/widgets/user_avatar_widget.dart';
import '../../providers/auth_provider.dart';
import '../../providers/dashboard_provider.dart';
import '../../providers/gamification_provider.dart';
import 'account_privacy_screen.dart';
import 'edit_profile_screen.dart';
import 'my_stats_achievements_screen.dart';
import 'study_preferences_screen.dart';
import 'theme_settings_screen.dart';
import 'widgets/animated_feature_card.dart';

class MyProfileScreen extends StatelessWidget {
  const MyProfileScreen({super.key});

  void _openSettingsMenu(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (sheetCtx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'Profile & Settings',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 12),
              _SettingsMenuTile(
                icon: Icons.tune_rounded,
                iconBg: const Color(0xFFDBEAFE),
                iconColor: const Color(0xFF2563EB),
                title: 'Study Preferences',
                subtitle: 'Daily goal, Pomodoro & reminders',
                onTap: () {
                  Navigator.pop(sheetCtx);
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const StudyPreferencesScreen(),
                    ),
                  );
                },
              ),
              _SettingsMenuTile(
                icon: Icons.shield_outlined,
                iconBg: const Color(0xFFE0E7FF),
                iconColor: const Color(0xFF4F46E5),
                title: 'Account & Privacy',
                subtitle: 'Password, visibility & account',
                onTap: () {
                  Navigator.pop(sheetCtx);
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const AccountPrivacyScreen(),
                    ),
                  );
                },
              ),
              _SettingsMenuTile(
                icon: Icons.palette_outlined,
                iconBg: const Color(0xFFF3E8FF),
                iconColor: const Color(0xFF9333EA),
                title: 'Theme Settings',
                subtitle: 'Choose your FocusFlow accent color',
                onTap: () {
                  Navigator.pop(sheetCtx);
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const ThemeSettingsScreen(),
                    ),
                  );
                },
              ),
              const Divider(height: 16),
              _SettingsMenuTile(
                icon: Icons.logout_rounded,
                iconBg: const Color(0xFFFEE2E2),
                iconColor: const Color(0xFFDC2626),
                title: 'Logout',
                subtitle: 'Sign out of your account',
                onTap: () async {
                  Navigator.pop(sheetCtx);
                  await context.read<AuthProvider>().signOut();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final auth = context.watch<AuthProvider>();
    final dashboard = context.watch<DashboardProvider>();
    final gamification = context.watch<GamificationProvider>();
    final profile = auth.profile;

    final name = auth.displayName;
    final subtitle = profile?.subtitleLabel.trim().isNotEmpty == true
        ? profile!.subtitleLabel
        : 'FocusFlow Scholar';
    final points = gamification.totalXp;
    final streak = dashboard.streak;
    final badgeCount = gamification.unlockedCount;

    final weeklyGoalMinutes = (profile?.dailyStudyGoal ?? 120) * 7;
    final weeklyDoneMinutes = dashboard.weekTotalMinutes;
    final weeklyPct = weeklyGoalMinutes <= 0
        ? 0.0
        : (weeklyDoneMinutes / weeklyGoalMinutes).clamp(0.0, 1.0);
    final weeklyPercentInt = (weeklyPct * 100).round();

    final featureCards = [
      (
        index: '001',
        tag: 'IDENTITY',
        title: 'Edit Profile',
        subtitle: 'Photo, bio & academic info',
        icon: Icons.edit_rounded,
        palette: FeatureCardPalette.blue,
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const EditProfileScreen()),
        ),
      ),
      (
        index: '002',
        tag: 'ANALYTICS',
        title: 'Study Stats',
        subtitle: 'Focus hours & daily insights',
        icon: Icons.bar_chart_rounded,
        palette: FeatureCardPalette.teal,
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => const MyStatsAchievementsScreen(initialTab: 0),
          ),
        ),
      ),
      (
        index: '003',
        tag: 'REWARDS',
        title: 'Achievements',
        subtitle: 'Badges, streaks & XP rank',
        icon: Icons.emoji_events_rounded,
        palette: FeatureCardPalette.orange,
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => const MyStatsAchievementsScreen(initialTab: 1),
          ),
        ),
      ),
      (
        index: '004',
        tag: 'COMMUNITY',
        title: 'My Circles',
        subtitle: 'Group study & Q&A rooms',
        icon: Icons.groups_rounded,
        palette: FeatureCardPalette.indigo,
        onTap: () => context.go(AppRoutes.studyCircles),
      ),
      (
        index: '005',
        tag: 'STUDY VAULT',
        title: 'Notes',
        subtitle: 'Summaries & lecture notes',
        icon: Icons.menu_book_rounded,
        palette: FeatureCardPalette.purple,
        onTap: () => context.go(AppRoutes.notes),
      ),
      (
        index: '006',
        tag: 'SYSTEM',
        title: 'Settings',
        subtitle: 'Pomodoro, theme & privacy',
        icon: Icons.settings_rounded,
        palette: FeatureCardPalette.slate,
        onTap: () => _openSettingsMenu(context),
      ),
    ];

    return Container(
      decoration: BoxDecoration(
        gradient: isDark
            ? null
            : const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0xFFDCEBFF),
                  Color(0xFFEEF5FF),
                  Color(0xFFF8FAFC),
                ],
                stops: [0.0, 0.34, 0.72],
              ),
      ),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
        children: [
          // Top Header Bar
          Row(
            children: [
              Text(
                'My Profile',
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w900,
                  color: isDark ? Colors.white : const Color(0xFF14243B),
                ),
              ),
              const Spacer(),
              InkWell(
                borderRadius: BorderRadius.circular(99),
                onTap: () => _openSettingsMenu(context),
                child: Container(
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.08)
                        : Colors.white.withValues(alpha: 0.75),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.settings_outlined,
                    size: 22,
                    color: isDark ? Colors.white : const Color(0xFF1E3A5F),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Center Avatar + Crown + Camera Button + Name + Verified + Active Pill
          FadeSlideIn(
            child: Column(
              children: [
                GestureDetector(
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const EditProfileScreen(),
                    ),
                  ),
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      UserAvatarWidget(
                        name: name,
                        photoBase64: auth.photoBase64,
                        photoUrl: auth.photoUrl,
                        avatarId: profile?.avatarId,
                        radius: 48,
                        borderWidth: 4,
                        borderColor: Colors.white,
                      ),
                      Positioned(
                        top: -8,
                        left: -4,
                        child: Transform.rotate(
                          angle: -0.35,
                          child: const Icon(
                            Icons.workspace_premium_rounded,
                            color: Color(0xFFF59E0B),
                            size: 28,
                          ),
                        ),
                      ),
                      Positioned(
                        right: -2,
                        bottom: 0,
                        child: Container(
                          padding: const EdgeInsets.all(7),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.primary,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 2.5),
                            boxShadow: [
                              BoxShadow(
                                color: theme.colorScheme.primary
                                    .withValues(alpha: 0.35),
                                blurRadius: 8,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.camera_alt_rounded,
                            color: Colors.white,
                            size: 15,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Flexible(
                      child: Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w900,
                          color:
                              isDark ? Colors.white : const Color(0xFF0F172A),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Icon(
                      Icons.verified_rounded,
                      color: theme.colorScheme.primary,
                      size: 20,
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: isDark
                        ? Colors.white70
                        : const Color(0xFF475569),
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFDCFCE7),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.circle,
                        size: 7,
                        color: Color(0xFF16A34A),
                      ),
                      SizedBox(width: 6),
                      Text(
                        'Active Learner',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF15803D),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          // 3 Stat Cards Row: Points | Day Streak | Badges
          FadeSlideIn(
            delay: const Duration(milliseconds: 60),
            child: Row(
              children: [
                Expanded(
                  child: _ProfileStatCard(
                    icon: Icons.emoji_events_rounded,
                    iconColor: const Color(0xFFF59E0B),
                    value: NumberFormat.decimalPattern().format(points),
                    label: 'Points',
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _ProfileStatCard(
                    icon: Icons.local_fire_department_rounded,
                    iconColor: const Color(0xFFEA580C),
                    value: '$streak',
                    label: 'Day Streak',
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _ProfileStatCard(
                    icon: Icons.verified_user_rounded,
                    iconColor: const Color(0xFF16A34A),
                    value: '$badgeCount',
                    label: 'Badges',
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // My Learning Journey Card
          FadeSlideIn(
            delay: const Duration(milliseconds: 110),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: isDark ? theme.colorScheme.surface : Colors.white,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF1E3A5F).withValues(alpha: 0.06),
                    blurRadius: 14,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'My Learning Journey',
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                      Text(
                        '$weeklyPercentInt%',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Weekly Study Goal (${(weeklyDoneMinutes / 60).toStringAsFixed(1)}h / ${(weeklyGoalMinutes / 60).toStringAsFixed(0)}h)',
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF64748B),
                    ),
                  ),
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(99),
                    child: LinearProgressIndicator(
                      value: weeklyPct,
                      minHeight: 9,
                      backgroundColor: const Color(0xFFE2E8F0),
                      valueColor: AlwaysStoppedAnimation<Color>(
                        theme.colorScheme.primary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),

          // Premium Quick Access Section
          Row(
            children: [
              const Text(
                'Quick Access',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  '6 Shortcuts',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: theme.colorScheme.primary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          FadeSlideIn(
            delay: const Duration(milliseconds: 160),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final columns = constraints.maxWidth >= 640 ? 3 : 2;
                return GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: featureCards.length,
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: columns,
                    mainAxisSpacing: 14,
                    crossAxisSpacing: 14,
                    mainAxisExtent: 235,
                  ),
                  itemBuilder: (context, idx) {
                    final item = featureCards[idx];
                    return AnimatedFeatureCard(
                      index: item.index,
                      tag: item.tag,
                      title: item.title,
                      subtitle: item.subtitle,
                      icon: item.icon,
                      palette: item.palette,
                      onTap: item.onTap,
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfileStatCard extends StatelessWidget {
  const _ProfileStatCard({
    required this.icon,
    required this.iconColor,
    required this.value,
    required this.label,
  });

  final IconData icon;
  final Color iconColor;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
      decoration: BoxDecoration(
        color: isDark ? Theme.of(context).colorScheme.surface : Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF1E3A5F).withValues(alpha: 0.05),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Icon(icon, color: iconColor, size: 22),
          const SizedBox(height: 6),
          Text(
            value,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: Color(0xFF64748B),
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingsMenuTile extends StatelessWidget {
  const _SettingsMenuTile({
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      leading: Container(
        padding: const EdgeInsets.all(9),
        decoration: BoxDecoration(
          color: iconBg,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, color: iconColor, size: 20),
      ),
      title: Text(
        title,
        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
      ),
      subtitle: Text(
        subtitle,
        style: const TextStyle(fontSize: 12),
      ),
      trailing: const Icon(Icons.chevron_right_rounded),
      onTap: onTap,
    );
  }
}
