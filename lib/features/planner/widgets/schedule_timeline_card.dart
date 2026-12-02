import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/time_utils.dart';
import '../../../core/widgets/glow_tilt_card.dart';
import '../../../models/study_schedule_model.dart';
import '../../../models/subject_model.dart';

/// Chronological timeline block with Comet Border & Hover Pop-up.
class ScheduleTimelineCard extends StatelessWidget {
  const ScheduleTimelineCard({
    super.key,
    required this.schedule,
    required this.subject,
    required this.isHighlighted,
    required this.isLast,
    required this.onStartFocus,
    required this.onMarkCompleted,
    required this.onReschedule,
    required this.onDelete,
  });

  final StudyScheduleModel schedule;
  final SubjectModel? subject;
  final bool isHighlighted;
  final bool isLast;
  final VoidCallback onStartFocus;
  final VoidCallback onMarkCompleted;
  final VoidCallback onReschedule;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final now = DateTime.now();

    final isCompleted = schedule.status == ScheduleStatus.completed;
    final isMissed = !isCompleted &&
        (schedule.status == ScheduleStatus.missed || schedule.isMissedAt());
    final isLiveNow = !isCompleted &&
        !isMissed &&
        !now.isBefore(schedule.startTime) &&
        now.isBefore(schedule.endTime);

    double liveProgress = 0.0;
    int remainingMinutes = schedule.durationMinutes;
    if (isLiveNow) {
      final totalSeconds =
          schedule.endTime.difference(schedule.startTime).inSeconds;
      final elapsedSeconds = now.difference(schedule.startTime).inSeconds;
      if (totalSeconds > 0) {
        liveProgress = (elapsedSeconds / totalSeconds).clamp(0.0, 1.0);
      }
      remainingMinutes =
          schedule.endTime.difference(now).inMinutes.clamp(1, 999);
    }

    final subjectColor = subject?.colorValue ?? AppColors.primary;
    final subjectLabel = subject == null
        ? 'General Study'
        : (subject!.courseCode.isEmpty
        ? subject!.name
        : '${subject!.courseCode} • ${subject!.name}');

    final startHourStr = DateFormat('hh:mm').format(schedule.startTime);
    final startAmPmStr = DateFormat('a').format(schedule.startTime);
    final endTimeStr = DateFormat('h:mm a').format(schedule.endTime);

    return Opacity(
      opacity: isCompleted ? 0.85 : 1.0,
      child: GlowTiltCard(
        radius: 24,
        padding: EdgeInsets.zero,
        tiltIntensity: 0.3,
        backgroundColor: isCompleted
            ? const Color(0xFFF8FAFC)
            : Colors.white.withValues(alpha: 0.96),
        borderColor: isHighlighted
            ? AppColors.primary.withValues(alpha: 0.45)
            : (isMissed
            ? const Color(0xFFFECACA)
            : (isCompleted
            ? const Color(0xFFBBF7D0)
            : Colors.white.withValues(alpha: 0.85))),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(23),
          child: Stack(
            children: [
              if (isHighlighted || isLiveNow)
                Positioned(
                  left: 0,
                  top: 0,
                  bottom: 0,
                  width: 6,
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: isLiveNow
                            ? const [Color(0xFF10B981), Color(0xFF0891B2)]
                            : const [Color(0xFF22D3EE), AppColors.primary],
                      ),
                    ),
                  ),
                ),
              Padding(
                padding: EdgeInsets.fromLTRB(
                  (isHighlighted || isLiveNow) ? 16 : 14,
                  14,
                  10,
                  14,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 52,
                      child: Column(
                        children: [
                          Text(
                            startHourStr,
                            style: theme.textTheme.labelMedium?.copyWith(
                              fontWeight: isHighlighted
                                  ? FontWeight.w900
                                  : FontWeight.w800,
                              color: isHighlighted
                                  ? AppColors.primary
                                  : const Color(0xFF1E293B),
                            ),
                          ),
                          Text(
                            startAmPmStr,
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: isHighlighted
                                  ? FontWeight.w800
                                  : FontWeight.w700,
                              color: isHighlighted
                                  ? AppColors.primary
                                  : const Color(0xFF606F86),
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            endTimeStr,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF94A3B8),
                            ),
                          ),
                          if (!isLast)
                            Container(
                              width: 2,
                              height: isHighlighted ? 42 : 30,
                              margin: const EdgeInsets.only(top: 8),
                              decoration: BoxDecoration(
                                color: isCompleted
                                    ? const Color(0xFF22C55E)
                                    : (isHighlighted
                                    ? AppColors.primary
                                    .withValues(alpha: 0.40)
                                    : const Color(0xFFE2E8F0)),
                                borderRadius: BorderRadius.circular(99),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: subjectColor.withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    subjectLabel,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w900,
                                      color: subjectColor,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              _StatusBadge(
                                isCompleted: isCompleted,
                                isLiveNow: isLiveNow,
                                isHighlighted: isHighlighted,
                                isMissed: isMissed,
                                durationMinutes: schedule.durationMinutes,
                              ),
                              const Spacer(),
                              if (!isCompleted)
                                Tooltip(
                                  message: 'Mark completed',
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(99),
                                    onTap: onMarkCompleted,
                                    child: Container(
                                      width: 26,
                                      height: 26,
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFF0FDF4),
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: const Color(0xFF86EFAC),
                                        ),
                                      ),
                                      child: const Icon(
                                        Icons.check_rounded,
                                        size: 15,
                                        color: Color(0xFF16A34A),
                                      ),
                                    ),
                                  ),
                                ),
                              PopupMenuButton<String>(
                                padding: EdgeInsets.zero,
                                iconSize: 18,
                                iconColor: const Color(0xFF64748B),
                                onSelected: (value) {
                                  if (value == 'focus') onStartFocus();
                                  if (value == 'complete') onMarkCompleted();
                                  if (value == 'reschedule') onReschedule();
                                  if (value == 'delete') onDelete();
                                },
                                itemBuilder: (_) => [
                                  if (!isCompleted)
                                    const PopupMenuItem(
                                      value: 'focus',
                                      child: Text('Start Focus Session'),
                                    ),
                                  if (!isCompleted)
                                    const PopupMenuItem(
                                      value: 'complete',
                                      child: Text('Mark as Completed'),
                                    ),
                                  if (isMissed)
                                    const PopupMenuItem(
                                      value: 'reschedule',
                                      child: Text('Reschedule Missed Slot'),
                                    ),
                                  const PopupMenuItem(
                                    value: 'delete',
                                    child: Text('Delete Session'),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            schedule.title,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: isCompleted
                                  ? const Color(0xFF64748B)
                                  : const Color(0xFF1E293B),
                              decoration: isCompleted
                                  ? TextDecoration.lineThrough
                                  : null,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Icon(
                                Icons.timer_outlined,
                                size: 13,
                                color: isHighlighted
                                    ? AppColors.primary
                                    : const Color(0xFF606F86),
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  isLiveNow
                                      ? '${formatMinutes(remainingMinutes)} left • ${schedule.source.label}'
                                      : '${formatMinutes(schedule.durationMinutes)} • ${schedule.source.label}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: isHighlighted
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    color: isLiveNow
                                        ? const Color(0xFF0F766E)
                                        : (isHighlighted
                                        ? AppColors.primary
                                        : const Color(0xFF606F86)),
                                  ),
                                ),
                              ),
                              if (!isCompleted && !isHighlighted && !isMissed)
                                InkWell(
                                  borderRadius: BorderRadius.circular(8),
                                  onTap: onStartFocus,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.primary
                                          .withValues(alpha: 0.10),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: const Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.play_arrow_rounded,
                                          size: 14,
                                          color: AppColors.primary,
                                        ),
                                        SizedBox(width: 2),
                                        Text(
                                          'Focus',
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w800,
                                            color: AppColors.primary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          if (isLiveNow) ...[
                            const SizedBox(height: 8),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(99),
                              child: Stack(
                                children: [
                                  Container(
                                    height: 5,
                                    color: const Color(0xFFE2E8F0),
                                  ),
                                  FractionallySizedBox(
                                    widthFactor: liveProgress,
                                    child: Container(
                                      height: 5,
                                      decoration: const BoxDecoration(
                                        gradient: LinearGradient(
                                          colors: [
                                            Color(0xFF10B981),
                                            Color(0xFF0891B2),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          if (schedule.notes.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              schedule.notes,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11,
                                color: Color(0xFF606F86),
                              ),
                            ),
                          ],
                          if (isHighlighted && !isCompleted) ...[
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      gradient: const LinearGradient(
                                        colors: [
                                          AppColors.primary,
                                          AppColors.secondary,
                                        ],
                                      ),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: ElevatedButton.icon(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: Colors.transparent,
                                        shadowColor: Colors.transparent,
                                        minimumSize: const Size(0, 38),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 14,
                                          vertical: 8,
                                        ),
                                      ),
                                      onPressed: onStartFocus,
                                      icon: const Icon(
                                        Icons.play_arrow_rounded,
                                        size: 18,
                                      ),
                                      label: Text(
                                        'Start Focus (${formatMinutes(schedule.durationMinutes)})',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                OutlinedButton(
                                  style: OutlinedButton.styleFrom(
                                    minimumSize: const Size(0, 38),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                    ),
                                    foregroundColor: const Color(0xFF16A34A),
                                    side: const BorderSide(
                                      color: Color(0xFF86EFAC),
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                  onPressed: onMarkCompleted,
                                  child: const Text(
                                    'Done',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ] else if (isMissed) ...[
                            const SizedBox(height: 8),
                            OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(0, 34),
                                foregroundColor: const Color(0xFFB45309),
                                side: const BorderSide(
                                  color: Color(0xFFFDE68A),
                                ),
                              ),
                              onPressed: onReschedule,
                              icon: const Icon(Icons.update_rounded, size: 16),
                              label: const Text(
                                'Reschedule Missed Session',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({
    required this.isCompleted,
    required this.isLiveNow,
    required this.isHighlighted,
    required this.isMissed,
    required this.durationMinutes,
  });

  final bool isCompleted;
  final bool isLiveNow;
  final bool isHighlighted;
  final bool isMissed;
  final int durationMinutes;

  @override
  Widget build(BuildContext context) {
    if (isCompleted) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.check_circle_rounded,
            size: 13,
            color: Color(0xFF16A34A),
          ),
          const SizedBox(width: 3),
          Text(
            'Done (${formatMinutes(durationMinutes)})',
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              color: Color(0xFF16A34A),
            ),
          ),
        ],
      );
    }

    if (isLiveNow) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(
          color: const Color(0xFFD1FAE5),
          borderRadius: BorderRadius.circular(99),
        ),
        child: const Text(
          'In Progress',
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w800,
            color: Color(0xFF065F46),
          ),
        ),
      );
    }

    if (isHighlighted) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(
          color: const Color(0xFFCFFAFE),
          borderRadius: BorderRadius.circular(99),
        ),
        child: const Text(
          'Up Next',
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w800,
            color: Color(0xFF155E75),
          ),
        ),
      );
    }

    if (isMissed) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(
          color: const Color(0xFFFEF2F2),
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: const Color(0xFFFECACA)),
        ),
        child: const Text(
          'Missed',
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w800,
            color: Color(0xFFDC2626),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBEB),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: const Color(0xFFFDE68A)),
      ),
      child: const Text(
        'Scheduled',
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w800,
          color: Color(0xFFB45309),
        ),
      ),
    );
  }
}