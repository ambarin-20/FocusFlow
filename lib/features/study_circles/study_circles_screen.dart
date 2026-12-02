import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/routes/app_routes.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/snackbars.dart';
import '../../core/widgets/fade_slide_in.dart';
import '../../core/widgets/glow_tilt_card.dart';
import '../../models/study_circle_model.dart';
import '../../providers/study_circle_provider.dart';
import 'widgets/member_propic_morph_pill.dart';

String _relativeTime(DateTime? dt) {
  if (dt == null) return 'Just now';
  final diff = DateTime.now().difference(dt);
  if (diff.inSeconds < 60) return 'Just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
  if (diff.inHours < 24) return '${diff.inHours}h ago';
  return '${diff.inDays}d ago';
}

class StudyCirclesScreen extends StatefulWidget {
  const StudyCirclesScreen({super.key});

  @override
  State<StudyCirclesScreen> createState() => _StudyCirclesScreenState();
}

class _StudyCirclesScreenState extends State<StudyCirclesScreen> {
  final _pageController = PageController(viewportFraction: 0.96);
  int _featuredIndex = 0;
  bool _showAllFeatured = false;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  /// Create Study Circle: only Circle Name and Department!
  Future<void> _openCreateDialog() async {
    final nameCtrl = TextEditingController();
    final deptCtrl = TextEditingController();

    final createdId = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
        ),
        title: const Text(
          'Create Study Circle',
          style: TextStyle(fontWeight: FontWeight.w900),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Circle Name *',
                hintText: 'e.g., CSE Study Hub',
                prefixIcon: Icon(Icons.groups_rounded),
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: deptCtrl,
              decoration: const InputDecoration(
                labelText: 'Department *',
                hintText: 'e.g., Computer Science',
                prefixIcon: Icon(Icons.school_outlined),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF1D3E5E),
            ),
            onPressed: () async {
              if (nameCtrl.text.trim().isEmpty) return;
              final provider = context.read<StudyCircleProvider>();
              final id = await provider.createCircle(
                name: nameCtrl.text,
                department: deptCtrl.text.trim().isEmpty
                    ? 'General'
                    : deptCtrl.text,
              );
              if (dialogContext.mounted) {
                Navigator.of(dialogContext).pop(id);
              }
            },
            icon: const Icon(Icons.add_rounded),
            label: const Text('Create'),
          ),
        ],
      ),
    );

    nameCtrl.dispose();
    deptCtrl.dispose();

    if (createdId != null && mounted) {
      showAppSnackBar(context, 'Study circle created! +100 pts');
      context.go('${AppRoutes.studyCircles}/$createdId');
    }
  }

  Future<void> _joinOrOpen(StudyCircleModel circle, String? uid) async {
    if (circle.isMember(uid)) {
      context.go('${AppRoutes.studyCircles}/${circle.id}');
      return;
    }
    final provider = context.read<StudyCircleProvider>();
    final ok = await provider.joinCircle(circle.id);
    if (!mounted) return;
    if (ok) {
      showAppSnackBar(context, 'Joined ${circle.name}! +25 pts');
      context.go('${AppRoutes.studyCircles}/${circle.id}');
    } else {
      showAppSnackBar(
        context,
        provider.actionError ?? 'Could not join circle.',
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final provider = context.watch<StudyCircleProvider>();
    final uid = provider.currentUid;
    final featured = provider.featuredCircles;
    final myCircles = provider.myCircles;
    final activities = provider.activities;

    final morphMembers = [
      for (final u in provider.directoryUsers)
        MemberPropicItem(
          id: u.uid,
          name: u.uid == uid ? '${u.name} (You)' : u.name,
          avatarId: u.uid == uid ? provider.selectedAvatarId : u.avatarId,
          photoBase64: u.uid == uid ? provider.currentPhotoBase64 : u.photoBase64,
          isActive: u.uid == uid,
        ),
    ];

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        // 1. Top Hero Banner (Deep Slate Ocean Blue + Always Comet Border)
        FadeSlideIn(
          child: GlowTiltCard(
            radius: 26,
            padding: const EdgeInsets.all(20),
            tiltIntensity: 0.22,
            alwaysComet: true,
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xFF1D3E5E),
                Color(0xFF2A547E),
                Color(0xFF396B9C),
              ],
            ),
            cometHeadColor: const Color(0xFF7DD3FC),
            cometTailColor: const Color(0xFF2A547E),
            child: Row(
              children: [
                Expanded(
                  flex: 6,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Join a study circle\nor create your own!',
                        style: theme.textTheme.titleLarge?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w900,
                          height: 1.2,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Add friends by email, chat, share notes\n& solve problems to top the leaderboard.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: Colors.white.withValues(alpha: 0.90),
                          height: 1.35,
                        ),
                      ),
                      const SizedBox(height: 14),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: const Color(0xFF1D3E5E),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 10,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(99),
                          ),
                        ),
                        onPressed: _openCreateDialog,
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Create Circle',
                              style: TextStyle(fontWeight: FontWeight.w800),
                            ),
                            SizedBox(width: 6),
                            Icon(Icons.arrow_forward_rounded, size: 17),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 4,
                  child: _HeroCollaborationIllustration(),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),

        // 2. Morphing Pill-to-Grid Propic Selector
        MemberPropicMorphPill(
          title: 'Active Peers & Your Propic',
          members: morphMembers,
          selectedAvatarId: provider.selectedAvatarId,
          onSelectAvatar: (avatarId) {
            provider.selectPropic(avatarId);
            showAppSnackBar(context, 'Profile picture updated!');
          },
        ),
        const SizedBox(height: 14),

        // 3. Filter Pills Row
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _FilterPill(
                icon: Icons.public_rounded,
                iconColor: const Color(0xFF1D3E5E),
                label: 'All Circles',
                selected: provider.filterTab == CircleFilterTab.all,
                onTap: () => provider.setFilterTab(CircleFilterTab.all),
              ),
              const SizedBox(width: 8),
              _FilterPill(
                icon: Icons.groups_rounded,
                iconColor: const Color(0xFF1D4ED8),
                label: 'My Circles',
                selected: provider.filterTab == CircleFilterTab.my,
                onTap: () => provider.setFilterTab(CircleFilterTab.my),
              ),
              const SizedBox(width: 8),
              _FilterPill(
                icon: Icons.check_circle_rounded,
                iconColor: const Color(0xFF059669),
                label: 'Joined',
                selected: provider.filterTab == CircleFilterTab.joined,
                onTap: () => provider.setFilterTab(CircleFilterTab.joined),
              ),
              const SizedBox(width: 8),
              _FilterPill(
                icon: Icons.local_fire_department_rounded,
                iconColor: const Color(0xFFF97316),
                label: 'Popular',
                selected: provider.filterTab == CircleFilterTab.popular,
                onTap: () => provider.setFilterTab(CircleFilterTab.popular),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),

        // 4. Featured Circles
        Row(
          children: [
            const Icon(
              Icons.star_rounded,
              color: Color(0xFFF59E0B),
              size: 22,
            ),
            const SizedBox(width: 6),
            Text(
              'Featured Circles',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w900,
              ),
            ),
            const Spacer(),
            TextButton(
              onPressed: () {
                setState(() => _showAllFeatured = !_showAllFeatured);
              },
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _showAllFeatured ? 'Carousel' : 'See All',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(width: 4),
                  const Icon(Icons.arrow_forward_rounded, size: 16),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),

        if (provider.isLoading)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 36),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (provider.error != null)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Text(provider.error!),
                  TextButton(
                    onPressed: provider.retry,
                    child: const Text('Retry'),
                  ),
                ],
              ),
            ),
          )
        else if (featured.isEmpty)
          GlowTiltCard(
            radius: 22,
            padding: const EdgeInsets.all(24),
            tiltIntensity: 0.2,
            child: Column(
              children: [
                const Icon(
                  Icons.groups_2_outlined,
                  size: 44,
                  color: AppColors.primary,
                ),
                const SizedBox(height: 10),
                Text(
                  'No study circles yet',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Create a circle with name & department, then add classmates by email!',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 14),
                FilledButton.icon(
                  onPressed: _openCreateDialog,
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Create Circle'),
                ),
              ],
            ),
          )
        else if (_showAllFeatured) ...[
          for (final circle in featured) ...[
            _FeaturedCircleCard(
              circle: circle,
              joined: circle.isMember(uid),
              onTap: () => context.go('${AppRoutes.studyCircles}/${circle.id}'),
              onAction: () => _joinOrOpen(circle, uid),
            ),
            const SizedBox(height: 12),
          ],
        ] else ...[
          SizedBox(
            height: 184,
            child: PageView.builder(
              controller: _pageController,
              itemCount: featured.length,
              onPageChanged: (i) => setState(() => _featuredIndex = i),
              itemBuilder: (context, index) {
                final circle = featured[index];
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: _FeaturedCircleCard(
                    circle: circle,
                    joined: circle.isMember(uid),
                    onTap: () =>
                        context.go('${AppRoutes.studyCircles}/${circle.id}'),
                    onAction: () => _joinOrOpen(circle, uid),
                  ),
                );
              },
            ),
          ),
          if (featured.length > 1) ...[
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < featured.take(5).length; i++)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    margin: const EdgeInsets.symmetric(horizontal: 3.5),
                    width: _featuredIndex == i ? 16 : 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: _featuredIndex == i
                          ? const Color(0xFF1D3E5E)
                          : const Color(0xFFCBD5E1),
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
              ],
            ),
          ],
        ],
        const SizedBox(height: 18),

        // 5. My Circles
        Row(
          children: [
            const Icon(
              Icons.groups_rounded,
              color: Color(0xFF1D3E5E),
              size: 22,
            ),
            const SizedBox(width: 6),
            Text(
              'My Circles',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w900,
              ),
            ),
            const Spacer(),
            TextButton(
              onPressed: () => provider.setFilterTab(CircleFilterTab.my),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'See All',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                  SizedBox(width: 4),
                  Icon(Icons.arrow_forward_rounded, size: 16),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (myCircles.isEmpty)
          GlowTiltCard(
            radius: 20,
            padding: const EdgeInsets.all(16),
            tiltIntensity: 0.2,
            onTap: _openCreateDialog,
            child: Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: const Color(0xFFE0E7FF),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.menu_book_rounded,
                    color: Color(0xFF1D3E5E),
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'No joined circles yet',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Create a circle or join one to chat & solve problems',
                        style: TextStyle(
                          fontSize: 12,
                          color: Color(0xFF64748B),
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded),
              ],
            ),
          )
        else
          for (final circle in myCircles.take(3)) ...[
            _MyCircleRowCard(
              circle: circle,
              isOwner: circle.isOwner(uid),
              onTap: () => context.go('${AppRoutes.studyCircles}/${circle.id}'),
            ),
            const SizedBox(height: 10),
          ],
        const SizedBox(height: 14),

        // 6. Recent Activity
        Row(
          children: [
            const Icon(
              Icons.bolt_rounded,
              color: Color(0xFF1D3E5E),
              size: 22,
            ),
            const SizedBox(width: 4),
            Text(
              'Recent Activity',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        GlowTiltCard(
          radius: 22,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          tiltIntensity: 0.15,
          child: activities.isEmpty
              ? const Padding(
                  padding: EdgeInsets.symmetric(vertical: 14),
                  child: Row(
                    children: [
                      Icon(
                        Icons.auto_awesome_rounded,
                        color: Color(0xFF1D3E5E),
                        size: 20,
                      ),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Join a circle or solve a peer problem to see live activity here!',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF475569),
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              : Column(
                  children: [
                    for (var i = 0; i < activities.take(4).length; i++) ...[
                      _ActivityItemTile(
                        activity: activities[i],
                        currentUid: uid,
                        onTap: activities[i].circleId.isEmpty
                            ? null
                            : () => context.go(
                                  '${AppRoutes.studyCircles}/${activities[i].circleId}',
                                ),
                      ),
                      if (i < activities.take(4).length - 1)
                        const Divider(height: 10, color: Color(0xFFE2E8F0)),
                    ],
                  ],
                ),
        ),
      ],
    );
  }
}

class _HeroCollaborationIllustration extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      height: 122,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned(
            top: 12,
            right: 14,
            child: Icon(
              Icons.auto_awesome_rounded,
              size: 18,
              color: const Color(0xFFFDE047).withValues(alpha: 0.9),
            ),
          ),
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.22),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.school_rounded,
                  size: 32,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFF16304B).withValues(alpha: 0.60),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: const Text(
                  'Peer Study',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final Color iconColor;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(99),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: selected
              ? const Color(0xFFDBEAFE)
              : Colors.white.withValues(alpha: 0.85),
          borderRadius: BorderRadius.circular(99),
          border: Border.all(
            color: selected
                ? const Color(0xFF1D3E5E)
                : const Color(0xFFE2E8F0),
            width: 1.3,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: iconColor),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                color: selected
                    ? const Color(0xFF1D3E5E)
                    : const Color(0xFF334155),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FeaturedCircleCard extends StatelessWidget {
  const _FeaturedCircleCard({
    required this.circle,
    required this.joined,
    required this.onTap,
    required this.onAction,
  });

  final StudyCircleModel circle;
  final bool joined;
  final VoidCallback onTap;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final members = circle.displayMembers;
    final extraCount = circle.memberCount > 4 ? circle.memberCount - 4 : 0;

    return GlowTiltCard(
      radius: 24,
      padding: const EdgeInsets.all(14),
      tiltIntensity: 0.22,
      onTap: onTap,
      child: Row(
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: 78,
                height: 78,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF1D3E5E), Color(0xFF2A547E)],
                  ),
                  border: Border.all(
                    color: const Color(0xFFBFDBFE),
                    width: 3,
                  ),
                ),
                alignment: Alignment.center,
                child: Icon(
                  circle.badgeIcon,
                  color: Colors.white,
                  size: 32,
                ),
              ),
              Positioned(
                top: -4,
                right: -2,
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: const BoxDecoration(
                    color: Color(0xFFFEF3C7),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.workspace_premium_rounded,
                    size: 16,
                    color: Color(0xFFF59E0B),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          Flexible(
                            child: Text(
                              circle.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          const Icon(
                            Icons.verified_rounded,
                            size: 16,
                            color: Color(0xFF1D3E5E),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF7ED),
                        borderRadius: BorderRadius.circular(99),
                        border: Border.all(color: const Color(0xFFFED7AA)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.local_fire_department_rounded,
                            size: 13,
                            color: Color(0xFFF97316),
                          ),
                          const SizedBox(width: 2),
                          Text(
                            '${circle.points} pts',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFFC2410C),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  '${circle.subjectTag} • ${circle.memberCount}${circle.memberCount == 1 ? 'member' : 'members'}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF475569),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  circle.description,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF64748B),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    _MemberAvatarGroup(
                      names: members,
                      extraCount: extraCount,
                    ),
                    const Spacer(),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: joined
                            ? const Color(0xFFDBEAFE)
                            : const Color(0xFF1D3E5E),
                        foregroundColor: joined
                            ? const Color(0xFF1D3E5E)
                            : Colors.white,
                        minimumSize: const Size(0, 34),
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(99),
                        ),
                      ),
                      onPressed: onAction,
                      child: Text(
                        joined ? 'Open Group' : 'Join Circle',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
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

class _MyCircleRowCard extends StatelessWidget {
  const _MyCircleRowCard({
    required this.circle,
    required this.isOwner,
    required this.onTap,
  });

  final StudyCircleModel circle;
  final bool isOwner;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GlowTiltCard(
      radius: 20,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      tiltIntensity: 0.2,
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: const Color(0xFFE0E7FF),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(
              circle.badgeIcon,
              color: const Color(0xFF1D3E5E),
              size: 24,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  circle.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${circle.subjectTag} • ${circle.memberCount} members • ${circle.points} pts',
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF64748B),
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: isOwner
                  ? const Color(0xFFDCFCE7)
                  : const Color(0xFFDBEAFE),
              borderRadius: BorderRadius.circular(99),
            ),
            child: Text(
              isOwner ? 'Owner' : 'Member',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: isOwner
                    ? const Color(0xFF15803D)
                    : const Color(0xFF1D3E5E),
              ),
            ),
          ),
          const SizedBox(width: 6),
          const Icon(
            Icons.chevron_right_rounded,
            color: Color(0xFF64748B),
          ),
        ],
      ),
    );
  }
}

class _ActivityItemTile extends StatelessWidget {
  const _ActivityItemTile({
    required this.activity,
    required this.currentUid,
    this.onTap,
  });

  final CircleActivityModel activity;
  final String? currentUid;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final isMine = activity.actorId == currentUid;
    final displaySummary = isMine
        ? activity.summary.replaceFirst(activity.actorName, 'You')
        : activity.summary;

    IconData trailingIcon = Icons.emoji_events_rounded;
    Color trailingColor = const Color(0xFFF59E0B);
    if (activity.kind == 'join') {
      trailingIcon = Icons.groups_rounded;
      trailingColor = const Color(0xFF1D3E5E);
    } else if (activity.kind == 'points') {
      trailingIcon = Icons.star_rounded;
      trailingColor = const Color(0xFFF59E0B);
    }

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            CircleAvatar(
              radius: 17,
              backgroundColor: const Color(0xFF1D3E5E),
              child: Text(
                activity.actorName.isEmpty
                    ? 'S'
                    : activity.actorName[0].toUpperCase(),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                displaySummary,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF1E293B),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              _relativeTime(activity.createdAt),
              style: const TextStyle(
                fontSize: 11,
                color: Color(0xFF64748B),
              ),
            ),
            const SizedBox(width: 6),
            Icon(trailingIcon, size: 17, color: trailingColor),
          ],
        ),
      ),
    );
  }
}

class _MemberAvatarGroup extends StatelessWidget {
  const _MemberAvatarGroup({required this.names, this.extraCount = 0});

  final List<String> names;
  final int extraCount;

  @override
  Widget build(BuildContext context) {
    final visible = names.take(4).toList();
    final colors = [
      const Color(0xFF1D3E5E),
      const Color(0xFF7C3AED),
      const Color(0xFF059669),
      const Color(0xFFD97706),
    ];

    if (visible.isEmpty) return const SizedBox.shrink();

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 28,
          width: visible.length * 19.0 + 10,
          child: Stack(
            children: [
              for (var i = 0; i < visible.length; i++)
                Positioned(
                  left: i * 18.0,
                  child: Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: colors[i % colors.length],
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      visible[i][0].toUpperCase(),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (extraCount > 0)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
            decoration: BoxDecoration(
              color: const Color(0xFFEFF6FF),
              borderRadius: BorderRadius.circular(99),
            ),
            child: Text(
              '+$extraCount',
              style: const TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
                color: Color(0xFF1D3E5E),
              ),
            ),
          ),
      ],
    );
  }
}

