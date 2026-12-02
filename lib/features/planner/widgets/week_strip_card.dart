import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/time_utils.dart';
import '../../../models/exam_model.dart';
import '../../../models/study_schedule_model.dart';

/// Stitch-matched 7-day interactive horizon date strip.
class WeekStripCard extends StatelessWidget {
  const WeekStripCard({
    super.key,
    required this.selectedDate,
    required this.schedules,
    required this.exams,
    required this.onSelectDate,
    required this.onShiftWeek,
  });

  final DateTime selectedDate;
  final List<StudyScheduleModel> schedules;
  final List<ExamModel> exams;
  final ValueChanged<DateTime> onSelectDate;
  final ValueChanged<int> onShiftWeek;

  static const _dayLetters = ['S', 'M', 'T', 'W', 'T', 'F', 'S'];

  DateTime _sundayOfWeek(DateTime date) {
    final normalized = startOfDay(date);
    final offset = normalized.weekday % 7; // Sunday -> 0, Monday -> 1 ...
    return addDays(normalized, -offset);
  }

  int _weekOfSemester(DateTime date) {
    final firstDayOfYear = DateTime(date.year, 1, 1);
    final days = date.difference(firstDayOfYear).inDays;
    return (days ~/ 7) + 1;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final weekStart = _sundayOfWeek(selectedDate);
    final today = startOfDay(DateTime.now());

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white.withValues(alpha: 0.95)),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.12),
            blurRadius: 28,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Row(
              children: [
                Expanded(
                  child: Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    children: [
                      Text(
                        DateFormat('MMMM yyyy').format(selectedDate),
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFF1E293B),
                        ),
                      ),
                      Text(
                        'Week ${_weekOfSemester(selectedDate)}',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: AppColors.secondary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                _NavArrowButton(
                  icon: Icons.chevron_left_rounded,
                  tooltip: 'Previous week',
                  onTap: () => onShiftWeek(-7),
                ),
                const SizedBox(width: 6),
                _NavArrowButton(
                  icon: Icons.chevron_right_rounded,
                  tooltip: 'Next week',
                  onTap: () => onShiftWeek(7),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              for (var i = 0; i < 7; i++) ...[
                if (i > 0) const SizedBox(width: 6),
                Expanded(
                  child: _DayCell(
                    letter: _dayLetters[i],
                    date: addDays(weekStart, i),
                    isSelected: addDays(weekStart, i) == selectedDate,
                    isToday: addDays(weekStart, i) == today,
                    hasExam: _hasExamOn(addDays(weekStart, i)),
                    hasCompleted: _hasCompletedOn(addDays(weekStart, i)),
                    hasScheduled: _hasScheduledOn(addDays(weekStart, i)),
                    onTap: () => onSelectDate(addDays(weekStart, i)),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  bool _hasExamOn(DateTime day) {
    final next = addDays(day, 1);
    return exams.any(
          (e) => !e.examDate.isBefore(day) && e.examDate.isBefore(next),
    );
  }

  bool _hasCompletedOn(DateTime day) {
    final next = addDays(day, 1);
    return schedules.any(
          (s) =>
      s.status == ScheduleStatus.completed &&
          !s.startTime.isBefore(day) &&
          s.startTime.isBefore(next),
    );
  }

  bool _hasScheduledOn(DateTime day) {
    final next = addDays(day, 1);
    return schedules.any(
          (s) =>
      s.status == ScheduleStatus.scheduled &&
          !s.startTime.isBefore(day) &&
          s.startTime.isBefore(next),
    );
  }
}

class _NavArrowButton extends StatelessWidget {
  const _NavArrowButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: const Color(0xFFEDF2F7),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, size: 18, color: const Color(0xFF606F86)),
        ),
      ),
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.letter,
    required this.date,
    required this.isSelected,
    required this.isToday,
    required this.hasExam,
    required this.hasCompleted,
    required this.hasScheduled,
    required this.onTap,
  });

  final String letter;
  final DateTime date;
  final bool isSelected;
  final bool isToday;
  final bool hasExam;
  final bool hasCompleted;
  final bool hasScheduled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    Color dotColor = Colors.transparent;
    if (isSelected) {
      dotColor = const Color(0xFFFBBF24);
    } else if (hasExam) {
      dotColor = const Color(0xFFEF4444);
    } else if (hasCompleted) {
      dotColor = const Color(0xFF22C55E);
    } else if (hasScheduled) {
      dotColor = AppColors.secondary;
    }

    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: isSelected
              ? const LinearGradient(
            begin: Alignment.bottomLeft,
            end: Alignment.topRight,
            colors: [AppColors.primary, AppColors.secondary],
          )
              : null,
          color: isSelected
              ? null
              : (hasExam ? const Color(0xFFFEF2F2) : Colors.white),
          border: isSelected
              ? null
              : Border.all(
            color: hasExam
                ? const Color(0xFFFECACA)
                : (isToday
                ? AppColors.primary.withValues(alpha: 0.45)
                : Colors.transparent),
          ),
          boxShadow: isSelected
              ? [
            BoxShadow(
              color: AppColors.primary.withValues(alpha: 0.30),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ]
              : null,
        ),
        child: Column(
          children: [
            Text(
              letter,
              style: TextStyle(
                fontSize: 10,
                fontWeight: isSelected ? FontWeight.w900 : FontWeight.w700,
                color: isSelected
                    ? const Color(0xFFA5F3FC)
                    : (hasExam
                    ? const Color(0xFFEF4444)
                    : const Color(0xFF606F86)),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '${date.day}',
              style: theme.textTheme.labelMedium?.copyWith(
                fontWeight: isSelected || hasExam
                    ? FontWeight.w900
                    : FontWeight.w700,
                color: isSelected
                    ? Colors.white
                    : (hasExam
                    ? const Color(0xFFEF4444)
                    : const Color(0xFF1E293B)),
              ),
            ),
            const SizedBox(height: 4),
            Container(
              width: isSelected || hasExam ? 6 : 4,
              height: isSelected || hasExam ? 6 : 4,
              decoration: BoxDecoration(
                color: dotColor,
                shape: BoxShape.circle,
              ),
            ),
          ],
        ),
      ),
    );
  }
}