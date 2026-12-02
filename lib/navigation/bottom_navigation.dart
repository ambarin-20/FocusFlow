import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../core/widgets/hover_scale.dart';

class _NavTab {
  const _NavTab(
    this.label,
    this.icon,
    this.activeIcon, {
    this.isCenterHero = false,
  });

  final String label;
  final IconData icon;
  final IconData activeIcon;
  final bool isCenterHero;
}

const _tabs = <_NavTab>[
  _NavTab('Home', Icons.home_outlined, Icons.home_rounded),
  _NavTab(
    'Planner',
    Icons.calendar_month_outlined,
    Icons.calendar_month_rounded,
  ),
  _NavTab(
    'Focus',
    Icons.play_arrow_rounded,
    Icons.play_arrow_rounded,
    isCenterHero: true,
  ),
  _NavTab('Community', Icons.groups_outlined, Icons.groups_rounded),
  _NavTab('Profile', Icons.person_outline_rounded, Icons.person_rounded),
];

/// Floating 5-tab bar with clickable elevated Focus button in the center.
class AppBottomNavigation extends StatelessWidget {
  const AppBottomNavigation({
    super.key,
    required this.selectedIndex,
    required this.onSelected,
  });

  final int? selectedIndex;
  final ValueChanged<int> onSelected;

  static const double _barHeight = 66;
  static const double _totalHeight = 90;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: SizedBox(
              width: double.infinity,
              height: _totalHeight,
              child: Stack(
                children: [
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: _barHeight,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: scheme.surface,
                        borderRadius: BorderRadius.circular(30),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.primary.withValues(alpha: 0.22),
                            blurRadius: 24,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      for (var i = 0; i < _tabs.length; i++)
                        Expanded(
                          child: _NavItem(
                            tab: _tabs[i],
                            selected: i == selectedIndex,
                            onTap: () => onSelected(i),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.tab,
    required this.selected,
    required this.onTap,
  });

  final _NavTab tab;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final muted = scheme.onSurfaceVariant;
    const duration = Duration(milliseconds: 280);

    final isElevated = selected || tab.isCenterHero;

    final content = SizedBox(
      height: AppBottomNavigation._totalHeight,
      child: Stack(
        children: [
          AnimatedPositioned(
            duration: duration,
            curve: Curves.easeOutBack,
            left: 0,
            right: 0,
            bottom: isElevated ? 28 : 32,
            child: Center(
              child: AnimatedContainer(
                duration: duration,
                curve: Curves.easeOutCubic,
                width: isElevated ? 54 : 38,
                height: isElevated ? 54 : 38,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: isElevated
                      ? const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            Color(0xFF3B82F6),
                            Color(0xFF1D4ED8),
                          ],
                        )
                      : null,
                  border: isElevated
                      ? Border.all(color: scheme.surface, width: 3.5)
                      : null,
                  boxShadow: isElevated
                      ? [
                          BoxShadow(
                            color: const Color(0xFF2563EB)
                                .withValues(alpha: 0.38),
                            blurRadius: 16,
                            offset: const Offset(0, 7),
                          ),
                        ]
                      : null,
                ),
                child: Icon(
                  isElevated ? tab.activeIcon : tab.icon,
                  size: isElevated ? 26 : 24,
                  color: isElevated ? Colors.white : muted,
                ),
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 9,
            child: Text(
              tab.label,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                fontWeight: isElevated ? FontWeight.w800 : FontWeight.w600,
                color: isElevated ? const Color(0xFF1D4ED8) : muted,
              ),
            ),
          ),
        ],
      ),
    );

    return Semantics(
      button: true,
      selected: selected,
      label: tab.label,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: HoverScale(
            scale: 1.06,
            child: content,
          ),
        ),
      ),
    );
  }
}
