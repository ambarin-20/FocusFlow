import 'package:flutter/material.dart';

import '../../../core/widgets/user_avatar_widget.dart';
import '../../../models/study_circle_model.dart';

class MemberPropicItem {
  const MemberPropicItem({
    required this.id,
    required this.name,
    required this.avatarId,
    this.photoBase64 = '',
    this.isActive = false,
  });

  final String id;
  final String name;
  final String avatarId;
  final String photoBase64;
  final bool isActive;
}

class MemberPropicMorphPill extends StatefulWidget {
  const MemberPropicMorphPill({
    super.key,
    required this.members,
    required this.selectedAvatarId,
    required this.onSelectAvatar,
    this.title = 'Circle Propic & Squad',
  });

  final List<MemberPropicItem> members;
  final String selectedAvatarId;
  final ValueChanged<String> onSelectAvatar;
  final String title;

  @override
  State<MemberPropicMorphPill> createState() => _MemberPropicMorphPillState();
}

class _MemberPropicMorphPillState extends State<MemberPropicMorphPill>
    with SingleTickerProviderStateMixin {
  bool _isExpanded = false;
  late String _draftAvatarId;

  late final AnimationController _pulseCtrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat(reverse: true);

  @override
  void initState() {
    super.initState();
    _draftAvatarId = widget.selectedAvatarId;
  }

  @override
  void didUpdateWidget(covariant MemberPropicMorphPill oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedAvatarId != widget.selectedAvatarId) {
      _draftAvatarId = widget.selectedAvatarId;
    }
  }

  @override
  void dispose() {
    _pulseCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const collapsedWidth = 276.0;
    const expandedWidth = 360.0;
    const collapsedHeight = 60.0;
    const expandedHeight = 368.0;
    const avatarCollapsed = 44.0;
    const avatarExpanded = 54.0;
    const overlap = -12.0;

    final displayList = widget.members.isNotEmpty
        ? widget.members.take(8).toList()
        : [
            for (final opt in CircleAvatarCatalog.options.take(4))
              MemberPropicItem(
                id: opt.id,
                name: opt.label,
                avatarId: opt.id,
                isActive: opt.id == _draftAvatarId,
              ),
          ];

    final extraCount = widget.members.length > 4 ? widget.members.length - 4 : 0;

    return Center(
      child: GestureDetector(
        onTap: () {
          if (!_isExpanded) setState(() => _isExpanded = true);
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 500),
          curve: Curves.easeOutCubic,
          width: _isExpanded ? expandedWidth : collapsedWidth,
          height: _isExpanded ? expandedHeight : collapsedHeight,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.96),
            borderRadius: BorderRadius.circular(_isExpanded ? 24 : 999),
            border: Border.all(
              color: const Color(0xFFBFDBFE),
              width: 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF1D3E5E).withValues(alpha: 0.14),
                blurRadius: _isExpanded ? 26 : 16,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(_isExpanded ? 24 : 999),
            child: Stack(
              children: [
                AnimatedPositioned(
                  duration: const Duration(milliseconds: 500),
                  curve: Curves.easeOutCubic,
                  left: 12,
                  top: 10,
                  child: AnimatedOpacity(
                    duration: const Duration(milliseconds: 300),
                    opacity: _isExpanded ? 0.0 : 1.0,
                    child: AnimatedScale(
                      duration: const Duration(milliseconds: 400),
                      scale: _isExpanded ? 0.75 : 1.0,
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: const BoxDecoration(
                          color: Color(0xFF1D3E5E),
                          shape: BoxShape.circle,
                        ),
                        child: AnimatedBuilder(
                          animation: _pulseCtrl,
                          builder: (context, _) {
                            final t = _pulseCtrl.value;
                            return Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                _WaveBar(height: 6 + 8 * t),
                                const SizedBox(width: 2.5),
                                _WaveBar(height: 14 - 8 * t),
                                const SizedBox(width: 2.5),
                                _WaveBar(height: 7 + 7 * t),
                              ],
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                ),

                Positioned(
                  right: 14,
                  top: 0,
                  bottom: 0,
                  child: IgnorePointer(
                    ignoring: _isExpanded,
                    child: AnimatedOpacity(
                      duration: const Duration(milliseconds: 300),
                      opacity: _isExpanded ? 0.0 : 1.0,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            extraCount > 0 ? '+$extraCount' : 'Propic',
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF334155),
                            ),
                          ),
                          const SizedBox(width: 2),
                          const Icon(
                            Icons.keyboard_arrow_down_rounded,
                            size: 18,
                            color: Color(0xFF475569),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                Positioned(
                  left: 16,
                  right: 12,
                  top: 10,
                  child: IgnorePointer(
                    ignoring: !_isExpanded,
                    child: AnimatedOpacity(
                      duration: const Duration(milliseconds: 350),
                      opacity: _isExpanded ? 1.0 : 0.0,
                      child: Row(
                        children: [
                          const Icon(
                            Icons.face_retouching_natural_rounded,
                            size: 18,
                            color: Color(0xFF1D3E5E),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              widget.title,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w900,
                                color: Color(0xFF0F172A),
                              ),
                            ),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            onPressed: () => setState(() => _isExpanded = false),
                            icon: const Icon(
                              Icons.close_rounded,
                              size: 20,
                              color: Color(0xFF64748B),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                Positioned(
                  left: 16,
                  right: 16,
                  top: 50,
                  child: AnimatedOpacity(
                    duration: const Duration(milliseconds: 350),
                    opacity: _isExpanded ? 1.0 : 0.0,
                    child: const Divider(height: 1, color: Color(0xFFE2E8F0)),
                  ),
                ),

                for (var i = 0; i < displayList.length; i++)
                  _buildMorphAvatar(
                    index: i,
                    item: displayList[i],
                    isExpanded: _isExpanded,
                    collapsedSize: avatarCollapsed,
                    expandedSize: avatarExpanded,
                    overlap: overlap,
                  ),

                Positioned(
                  left: 14,
                  right: 14,
                  bottom: 12,
                  child: IgnorePointer(
                    ignoring: !_isExpanded,
                    child: AnimatedOpacity(
                      duration: const Duration(milliseconds: 380),
                      opacity: _isExpanded ? 1.0 : 0.0,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text(
                            'Choose Fallback Icon (or upload photo in Edit Profile)',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF475569),
                            ),
                          ),
                          const SizedBox(height: 6),
                          SizedBox(
                            height: 44,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              itemCount: CircleAvatarCatalog.options.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(width: 8),
                              itemBuilder: (context, idx) {
                                final opt = CircleAvatarCatalog.options[idx];
                                final selected = _draftAvatarId == opt.id;
                                return GestureDetector(
                                  onTap: () {
                                    setState(() => _draftAvatarId = opt.id);
                                  },
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 200),
                                    width: 42,
                                    height: 42,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      gradient: LinearGradient(
                                        colors: opt.bgColors,
                                      ),
                                      border: Border.all(
                                        color: selected
                                            ? const Color(0xFF0F172A)
                                            : Colors.white,
                                        width: selected ? 2.5 : 1.5,
                                      ),
                                    ),
                                    child: Icon(
                                      opt.icon,
                                      size: 20,
                                      color: Colors.white,
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                          const SizedBox(height: 10),
                          SizedBox(
                            width: double.infinity,
                            height: 40,
                            child: FilledButton(
                              style: FilledButton.styleFrom(
                                backgroundColor: const Color(0xFF1D3E5E),
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              onPressed: () {
                                widget.onSelectAvatar(_draftAvatarId);
                                setState(() => _isExpanded = false);
                              },
                              child: const Text(
                                'Save Icon',
                                style: TextStyle(fontWeight: FontWeight.w800),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMorphAvatar({
    required int index,
    required MemberPropicItem item,
    required bool isExpanded,
    required double collapsedSize,
    required double expandedSize,
    required double overlap,
  }) {
    final double left;
    final double top;
    final double size;
    final double opacity;

    if (!isExpanded) {
      left = 60.0 + index * (collapsedSize + overlap);
      top = 8.0;
      size = collapsedSize;
      opacity = index < 4 ? 1.0 : 0.0;
    } else {
      final col = index % 4;
      final row = index ~/ 4;
      left = 24.0 + col * 82.0;
      top = 60.0 + row * 84.0;
      size = expandedSize;
      opacity = 1.0;
    }

    return AnimatedPositioned(
      duration: const Duration(milliseconds: 500),
      curve: Curves.easeOutCubic,
      left: left,
      top: top,
      width: size + 16,
      height: isExpanded ? size + 24 : size,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 350),
        opacity: opacity,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                UserAvatarWidget(
                  name: item.name,
                  photoBase64: item.photoBase64,
                  avatarId: item.isActive ? _draftAvatarId : item.avatarId,
                  radius: size / 2,
                  borderWidth: 2.5,
                  borderColor: Colors.white,
                ),
                if (isExpanded && item.isActive)
                  Positioned(
                    top: -2,
                    right: -2,
                    child: Container(
                      padding: const EdgeInsets.all(3),
                      decoration: const BoxDecoration(
                        color: Color(0xFF16A34A),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.check_rounded,
                        size: 11,
                        color: Colors.white,
                      ),
                    ),
                  ),
              ],
            ),
            if (isExpanded) ...[
              const SizedBox(height: 4),
              Text(
                item.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF334155),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _WaveBar extends StatelessWidget {
  const _WaveBar({required this.height});
  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 3,
      height: height,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(99),
      ),
    );
  }
}
