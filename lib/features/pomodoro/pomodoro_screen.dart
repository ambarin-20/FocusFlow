import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/services/ambient_audio_service.dart';
import '../../core/utils/snackbars.dart';
import '../../core/utils/time_utils.dart';
import '../../core/widgets/fade_slide_in.dart';
import '../../core/widgets/glow_tilt_card.dart';
import '../../models/subject_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/dashboard_provider.dart';
import '../../providers/pomodoro_provider.dart';
import '../../providers/subject_provider.dart';
import 'widgets/mode_selector.dart';
import 'widgets/pomodoro_dial.dart';
import 'widgets/timer_controls.dart';

class PomodoroScreen extends StatelessWidget {
  const PomodoroScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final pomodoro = context.watch<PomodoroProvider>();
    final subjects = context.watch<SubjectProvider>().subjects;

    final notice = pomodoro.takeNotice();
    if (notice != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!context.mounted) return;
        showAppSnackBar(context, notice.message, isError: notice.isError);
      });
    }

    final remaining = pomodoro.remainingSeconds;
    final percent = (pomodoro.progress * 100).round();
    final phase = TimerPhaseColors.fromProgress(
      pomodoro.progress,
      pomodoro.status,
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
      children: [
        // 1. Active Course / Subject Selector Card
        FadeSlideIn(
          child: _CourseBannerCard(
            subjects: subjects,
            selectedId: pomodoro.subjectId,
            block: pomodoro.block,
            onChanged: pomodoro.selectSubject,
          ),
        ),
        const SizedBox(height: 14),

        // 2. Pill Tab Mode Selector
        FadeSlideIn(
          delay: const Duration(milliseconds: 60),
          child: ModeSelector(
            mode: pomodoro.mode,
            enabled: !pomodoro.isRunning,
            onChanged: pomodoro.setMode,
          ),
        ),
        const SizedBox(height: 14),

        // 3. Dynamic Color-Shifting Timer Card (Green -> Orange -> Red)
        FadeSlideIn(
          delay: const Duration(milliseconds: 120),
          child: GlowTiltCard(
            radius: 32,
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 24),
            tiltIntensity: 0.25,
            hoverScale: 1.01,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                phase.cardBgStart,
                phase.cardBgEnd,
              ],
            ),
            borderColor: phase.secondary.withValues(alpha: 0.35),
            hoverBorderColor: phase.primary,
            cometHeadColor: phase.primary,
            cometTailColor: phase.secondary,
            child: Column(
              children: [
                PomodoroDial(
                  mode: pomodoro.mode,
                  status: pomodoro.status,
                  remainingSeconds: remaining,
                  progress: pomodoro.progress,
                  block: pomodoro.block,
                ),
                const SizedBox(height: 22),
                _ProgressBar(
                  mode: pomodoro.mode,
                  progress: pomodoro.progress,
                  percent: percent,
                  remainingSeconds: remaining,
                  phase: phase,
                ),
                const SizedBox(height: 22),
                TimerControls(
                  mode: pomodoro.mode,
                  status: pomodoro.status,
                  phase: phase,
                  onReset: pomodoro.reset,
                  onToggle: pomodoro.toggle,
                  onSkip: pomodoro.skip,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),

        // 4. 3-Column Stats Row
        const FadeSlideIn(
          delay: Duration(milliseconds: 180),
          child: _StatsRow(),
        ),
        const SizedBox(height: 14),

        // 5. Ambient Focus Soundscapes Card (Live Audio)
        FadeSlideIn(
          delay: const Duration(milliseconds: 240),
          child: _AmbientSoundscapesCard(
            selectedSound: pomodoro.selectedSound,
            isPlaying: pomodoro.isSoundPlaying,
            isMuted: pomodoro.soundMuted,
            volume: pomodoro.soundVolume,
            onSelect: pomodoro.selectSound,
            onToggleMute: pomodoro.toggleSoundMute,
            onVolumeChanged: pomodoro.setSoundVolume,
          ),
        ),
      ],
    );
  }
}

class _CourseBannerCard extends StatelessWidget {
  const _CourseBannerCard({
    required this.subjects,
    required this.selectedId,
    required this.block,
    required this.onChanged,
  });

  final List<SubjectModel> subjects;
  final String? selectedId;
  final int block;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final selected = subjects.where((s) => s.id == selectedId).firstOrNull;
    final badgeColor = selected?.colorValue ?? const Color(0xFF355C7D);
    final badgeText = (selected != null && selected.courseCode.isNotEmpty)
        ? selected.courseCode
        : 'FLOW';

    return GlowTiltCard(
      radius: 22,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      tiltIntensity: 0.35,
      alwaysComet: true,
      borderColor: badgeColor.withValues(alpha: 0.25),
      hoverBorderColor: badgeColor,
      cometHeadColor: badgeColor,
      cometTailColor: badgeColor.withValues(alpha: 0.55),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.bottomLeft,
                end: Alignment.topRight,
                colors: [
                  badgeColor,
                  badgeColor.withValues(alpha: 0.72),
                ],
              ),
              borderRadius: BorderRadius.circular(14),
            ),
            alignment: Alignment.center,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Text(
                  badgeText,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                    fontSize: 12,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String?>(
                value: selected?.id,
                isExpanded: true,
                borderRadius: BorderRadius.circular(14),
                hint: Text(
                  'Select a course to focus',
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                items: [
                  const DropdownMenuItem<String?>(
                    value: null,
                    child: Text(
                      'General Study Session',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  for (final s in subjects)
                    DropdownMenuItem<String?>(
                      value: s.id,
                      child: Row(
                        children: [
                          Container(
                            width: 9,
                            height: 9,
                            decoration: BoxDecoration(
                              color: s.colorValue,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              s.courseCode.isEmpty
                                  ? s.name
                                  : '${s.courseCode} \u2022 ${s.name}',
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
                onChanged: onChanged,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: badgeColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              'Block $block/${PomodoroProvider.blocksPerCycle}',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: badgeColor,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProgressBar extends StatelessWidget {
  const _ProgressBar({
    required this.mode,
    required this.progress,
    required this.percent,
    required this.remainingSeconds,
    required this.phase,
  });

  final PomodoroMode mode;
  final double progress;
  final int percent;
  final int remainingSeconds;
  final TimerPhaseColors phase;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = theme.textTheme.labelSmall?.copyWith(
      fontWeight: FontWeight.w700,
      color: const Color(0xFF606F86),
    );

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 320),
      child: Column(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: Stack(
              children: [
                Container(
                  height: 10,
                  color: Colors.white.withValues(alpha: 0.85),
                ),
                FractionallySizedBox(
                  widthFactor: progress,
                  child: Container(
                    height: 10,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [phase.secondary, phase.primary],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('0m', style: style),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  '$percent% Elapsed (${formatClock(remainingSeconds)} left)',
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: style?.copyWith(
                    color: phase.primary,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Text('${mode.minutes}m', style: style),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatsRow extends StatelessWidget {
  const _StatsRow();

  @override
  Widget build(BuildContext context) {
    final dashboard = context.watch<DashboardProvider>();
    final goal = context.watch<AuthProvider>().profile?.dailyStudyGoal ?? 0;
    final blocked = dashboard.isLoading || dashboard.error != null;

    final sessions = dashboard.todaySessions;
    final minutes = dashboard.todayMinutes;
    final reached = goal > 0 ? (minutes * 100 / goal).round() : 0;

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: _StatCard(
              title: 'Completed',
              value: blocked
                  ? '\u2013'
                  : '$sessions ${sessions == 1 ? 'Session' : 'Sessions'}',
              note: blocked ? '' : '${formatMinutes(minutes)} done',
              color: const Color(0xFF355C7D),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _StatCard(
              title: 'Daily Target',
              value: blocked || goal <= 0 ? '\u2013' : '$reached%',
              note: goal <= 0 ? 'No goal set' : 'of ${formatMinutes(goal)}',
              color: const Color(0xFF6C9BCF),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _StatCard(
              title: 'Streak',
              value: blocked
                  ? '\u2013'
                  : '\u{1F525} ${dashboard.streak} ${dashboard.streak == 1 ? 'Day' : 'Days'}',
              note: dashboard.studiedToday
                  ? 'Studied today'
                  : 'Study to keep it',
              color: const Color(0xFFF59E0B),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.title,
    required this.value,
    required this.note,
    required this.color,
  });

  final String title;
  final String value;
  final String note;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GlowTiltCard(
      radius: 18,
      padding: const EdgeInsets.fromLTRB(10, 12, 10, 12),
      tiltIntensity: 0.45,
      borderColor: color.withValues(alpha: 0.25),
      hoverBorderColor: color,
      cometHeadColor: color,
      cometTailColor: color.withValues(alpha: 0.5),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            height: 3,
            width: 28,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(99),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            title.toUpperCase(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(
              fontWeight: FontWeight.w800,
              letterSpacing: 0.6,
              fontSize: 10,
              color: const Color(0xFF606F86),
            ),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w900,
                color: color,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            note,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(
              color: const Color(0xFF606F86),
            ),
          ),
        ],
      ),
    );
  }
}

class _AmbientSoundscapesCard extends StatelessWidget {
  const _AmbientSoundscapesCard({
    required this.selectedSound,
    required this.isPlaying,
    required this.isMuted,
    required this.volume,
    required this.onSelect,
    required this.onToggleMute,
    required this.onVolumeChanged,
  });

  final AmbientSound? selectedSound;
  final bool isPlaying;
  final bool isMuted;
  final double volume;
  final ValueChanged<AmbientSound> onSelect;
  final VoidCallback onToggleMute;
  final ValueChanged<double> onVolumeChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final statusLabel = isPlaying
        ? 'Live Audio'
        : (isMuted ? 'Muted' : 'Timer Sync');

    final cardAccent = isPlaying
        ? const Color(0xFF16A34A)
        : (selectedSound?.color ?? const Color(0xFF355C7D));

    return GlowTiltCard(
      radius: 24,
      padding: const EdgeInsets.all(14),
      tiltIntensity: 0.3,
      borderColor: cardAccent.withValues(alpha: 0.25),
      hoverBorderColor: cardAccent,
      cometHeadColor: cardAccent,
      cometTailColor: cardAccent.withValues(alpha: 0.5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Icon(
                      isPlaying
                          ? Icons.graphic_eq_rounded
                          : Icons.headphones_rounded,
                      size: 18,
                      color: isPlaying
                          ? const Color(0xFF16A34A)
                          : cardAccent,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        'Ambient Focus Soundscapes',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              InkWell(
                borderRadius: BorderRadius.circular(99),
                onTap: onToggleMute,
                child: Container(
                  padding:
                  const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: isPlaying
                        ? const Color(0xFF22C55E).withValues(alpha: 0.16)
                        : const Color(0xFF6C9BCF).withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        isMuted
                            ? Icons.volume_off_rounded
                            : Icons.volume_up_rounded,
                        size: 13,
                        color: isPlaying
                            ? const Color(0xFF15803D)
                            : const Color(0xFF355C7D),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        statusLabel,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: isPlaying
                              ? const Color(0xFF15803D)
                              : const Color(0xFF355C7D),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              for (var i = 0; i < AmbientSound.values.length; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(
                  child: _SoundChip(
                    sound: AmbientSound.values[i],
                    selected: selectedSound == AmbientSound.values[i],
                    playing:
                    isPlaying && selectedSound == AmbientSound.values[i],
                    onTap: () => onSelect(AmbientSound.values[i]),
                  ),
                ),
              ],
            ],
          ),
          if (selectedSound != null) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(
                  Icons.volume_down_rounded,
                  size: 18,
                  color: Color(0xFF606F86),
                ),
                Expanded(
                  child: SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      trackHeight: 4,
                      thumbShape: const RoundSliderThumbShape(
                        enabledThumbRadius: 7,
                      ),
                      overlayShape: const RoundSliderOverlayShape(
                        overlayRadius: 14,
                      ),
                      activeTrackColor: cardAccent,
                      inactiveTrackColor: const Color(0xFFE2E8F0),
                      thumbColor: cardAccent,
                    ),
                    child: Slider(
                      value: volume,
                      onChanged: onVolumeChanged,
                    ),
                  ),
                ),
                const Icon(
                  Icons.volume_up_rounded,
                  size: 18,
                  color: Color(0xFF606F86),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _SoundChip extends StatelessWidget {
  const _SoundChip({
    required this.sound,
    required this.selected,
    required this.playing,
    required this.onTap,
  });

  final AmbientSound sound;
  final bool selected;
  final bool playing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: selected
              ? const LinearGradient(
            begin: Alignment.bottomLeft,
            end: Alignment.topRight,
            colors: [Color(0xFF355C7D), Color(0xFF49759F)],
          )
              : null,
          color: selected ? null : Colors.white,
          border: Border.all(
            color: selected ? Colors.transparent : const Color(0xFFE2E8F0),
          ),
          boxShadow: selected
              ? [
            BoxShadow(
              color: const Color(0xFF355C7D).withValues(alpha: 0.25),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ]
              : null,
        ),
        child: Column(
          children: [
            Icon(
              sound.icon,
              size: 20,
              color: selected ? const Color(0xFFA5F3FC) : sound.color,
            ),
            const SizedBox(height: 4),
            Text(
              sound.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                color: selected ? Colors.white : const Color(0xFF606F86),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
