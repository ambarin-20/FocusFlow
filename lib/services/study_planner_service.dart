import '../core/utils/time_utils.dart';
import '../models/exam_model.dart';
import '../models/study_schedule_model.dart';
import '../models/task_model.dart';

class PlannerConfig {
  const PlannerConfig({
    required this.startDate,
    this.days = 7,
    this.dailyStartMinutes = 9 * 60, // 09:00 AM
    this.dailyEndMinutes = 22 * 60, // 10:00 PM
    this.blockMinutes = 50,
    this.breakMinutes = 10,
  });

  final DateTime startDate;
  final int days;
  final int dailyStartMinutes;
  final int dailyEndMinutes;
  final int blockMinutes;
  final int breakMinutes;
}

class SuggestedBlock {
  const SuggestedBlock({
    required this.tempId,
    required this.schedule,
    required this.priorityReason,
    required this.score,
  });

  final String tempId;
  final StudyScheduleModel schedule;
  final String priorityReason;
  final int score;
}

class ScheduleConflict {
  const ScheduleConflict({
    required this.taskTitle,
    required this.unscheduledMinutes,
    required this.reason,
  });

  final String taskTitle;
  final int unscheduledMinutes;
  final String reason;
}

class GeneratedPlan {
  const GeneratedPlan({
    required this.suggestions,
    required this.conflicts,
  });

  final List<SuggestedBlock> suggestions;
  final List<ScheduleConflict> conflicts;

  int get totalSuggestedMinutes =>
      suggestions.fold<int>(0, (sum, s) => sum + s.schedule.durationMinutes);
}

class _WorkItem {
  _WorkItem({
    required this.title,
    required this.subjectId,
    required this.taskId,
    required this.examId,
    required this.deadline,
    required this.remainingMinutes,
    required this.score,
    required this.reason,
  });

  final String title;
  final String? subjectId;
  final String? taskId;
  final String? examId;
  final DateTime deadline;
  int remainingMinutes;
  final int score;
  final String reason;
}

class _TimeSlot {
  _TimeSlot(this.start, this.end);

  DateTime start;
  DateTime end;
}

/// Pure rule-based scheduling engine (FR-05).
class StudyPlannerService {
  const StudyPlannerService();

  GeneratedPlan generatePlan({
    required PlannerConfig config,
    required List<TaskModel> tasks,
    required List<ExamModel> exams,
    required List<StudyScheduleModel> existingSchedules,
    DateTime? now,
  }) {
    final current = now ?? DateTime.now();
    final activeSchedules = existingSchedules
        .where(
          (s) =>
      s.status != ScheduleStatus.cancelled &&
          s.status != ScheduleStatus.missed,
    )
        .toList();

    // Calculate already allocated minutes per task/exam so we don't duplicate.
    final alreadyScheduledForTask = <String, int>{};
    final alreadyScheduledForExam = <String, int>{};
    for (final s in activeSchedules) {
      if (s.taskId != null && s.taskId!.isNotEmpty) {
        alreadyScheduledForTask[s.taskId!] =
            (alreadyScheduledForTask[s.taskId!] ?? 0) + s.durationMinutes;
      }
      if (s.examId != null && s.examId!.isNotEmpty) {
        alreadyScheduledForExam[s.examId!] =
            (alreadyScheduledForExam[s.examId!] ?? 0) + s.durationMinutes;
      }
    }

    // Build prioritized work queue from pending tasks & upcoming exams.
    final workItems = <_WorkItem>[];
    final conflicts = <ScheduleConflict>[];

    final upcomingExamBySubject = <String, ExamModel>{};
    for (final exam in exams) {
      if (exam.isPast(current)) continue;
      final sid = exam.subjectId;
      if (sid != null && sid.isNotEmpty) {
        final prev = upcomingExamBySubject[sid];
        if (prev == null || exam.examDate.isBefore(prev.examDate)) {
          upcomingExamBySubject[sid] = exam;
        }
      }
    }

    for (final task in tasks) {
      if (!task.isPending) continue;
      final already = alreadyScheduledForTask[task.id] ?? 0;
      final needed = task.estimatedMinutes - already;
      if (needed <= 0) continue;

      if (!task.deadline.isAfter(current)) {
        conflicts.add(
          ScheduleConflict(
            taskTitle: task.title,
            unscheduledMinutes: needed,
            reason: 'Deadline has already passed. Update task deadline first.',
          ),
        );
        continue;
      }

      final relatedExam =
      task.subjectId != null ? upcomingExamBySubject[task.subjectId!] : null;
      final scored = _scoreTask(task, relatedExam, current);
      workItems.add(
        _WorkItem(
          title: task.title,
          subjectId: task.subjectId,
          taskId: task.id,
          examId: null,
          deadline: task.deadline,
          remainingMinutes: needed,
          score: scored.$1,
          reason: scored.$2,
        ),
      );
    }

    // Add revision blocks for upcoming exams with incomplete checklists.
    for (final exam in exams) {
      if (exam.isPast(current)) continue;
      final remainingSteps = exam.checklistTotal == 0
          ? 2
          : (exam.checklistTotal - exam.checklistDone).clamp(0, 6);
      if (remainingSteps == 0) continue;

      final targetMinutes = remainingSteps * config.blockMinutes;
      final already = alreadyScheduledForExam[exam.id] ?? 0;
      final needed = targetMinutes - already;
      if (needed <= 0) continue;

      final daysUntil = exam.examDate.difference(current).inDays;
      final urgencyBonus = daysUntil <= 3 ? 45 : (daysUntil <= 7 ? 25 : 10);
      workItems.add(
        _WorkItem(
          title: 'Exam Prep: ${exam.title}',
          subjectId: exam.subjectId,
          taskId: null,
          examId: exam.id,
          deadline: exam.examDate,
          remainingMinutes: needed,
          score: 50 + urgencyBonus,
          reason: daysUntil <= 3
              ? 'Exam in $daysUntil day(s)'
              : 'Upcoming exam revision',
        ),
      );
    }

    // Sort highest score first; tie-break by earliest deadline.
    workItems.sort((a, b) {
      final byScore = b.score.compareTo(a.score);
      if (byScore != 0) return byScore;
      return a.deadline.compareTo(b.deadline);
    });

    // Build free time windows across the planning horizon excluding existing blocks.
    final freeSlots = _buildFreeSlots(
      config: config,
      occupied: activeSchedules,
      now: current,
    );

    final suggestions = <SuggestedBlock>[];
    var seq = 0;

    for (final item in workItems) {
      for (final slot in freeSlots) {
        if (item.remainingMinutes <= 0) break;
        if (!slot.start.isBefore(item.deadline)) continue;

        final effectiveEnd =
        slot.end.isAfter(item.deadline) ? item.deadline : slot.end;
        final available = effectiveEnd.difference(slot.start).inMinutes;
        if (available < 20) continue;

        final alloc = item.remainingMinutes < config.blockMinutes
            ? item.remainingMinutes
            : config.blockMinutes;
        if (alloc > available) continue;

        final blockStart = slot.start;
        final blockEnd = blockStart.add(Duration(minutes: alloc));

        seq++;
        suggestions.add(
          SuggestedBlock(
            tempId: 'draft_${seq}_${blockStart.millisecondsSinceEpoch}',
            priorityReason: item.reason,
            score: item.score,
            schedule: StudyScheduleModel(
              id: '',
              title: item.title,
              subjectId: item.subjectId,
              taskId: item.taskId,
              examId: item.examId,
              startTime: blockStart,
              endTime: blockEnd,
              durationMinutes: alloc,
              status: ScheduleStatus.scheduled,
              source: ScheduleSource.smartPlanner,
            ),
          ),
        );

        item.remainingMinutes -= alloc;
        slot.start = blockEnd.add(Duration(minutes: config.breakMinutes));
      }

      if (item.remainingMinutes > 0) {
        conflicts.add(
          ScheduleConflict(
            taskTitle: item.title,
            unscheduledMinutes: item.remainingMinutes,
            reason:
            'Insufficient free study window before deadline (${formatMinutes(item.remainingMinutes)} short).',
          ),
        );
      }
    }

    suggestions.sort(
          (a, b) => a.schedule.startTime.compareTo(b.schedule.startTime),
    );

    return GeneratedPlan(suggestions: suggestions, conflicts: conflicts);
  }

  /// Finds the next non-overlapping slot for a missed session.
  (DateTime, DateTime)? findNextAvailableSlot({
    required int durationMinutes,
    required List<StudyScheduleModel> existingSchedules,
    DateTime? now,
  }) {
    final current = now ?? DateTime.now();
    final active = existingSchedules
        .where((s) => s.status != ScheduleStatus.cancelled)
        .toList();

    final slots = _buildFreeSlots(
      config: PlannerConfig(
        startDate: startOfDay(current),
        days: 14,
        blockMinutes: durationMinutes,
      ),
      occupied: active,
      now: current,
    );

    for (final slot in slots) {
      if (slot.end.difference(slot.start).inMinutes >= durationMinutes) {
        final end = slot.start.add(Duration(minutes: durationMinutes));
        return (slot.start, end);
      }
    }
    return null;
  }

  (int, String) _scoreTask(
      TaskModel task,
      ExamModel? relatedExam,
      DateTime now,
      ) {
    var score = 0;
    final reasons = <String>[];

    switch (task.priority) {
      case TaskPriority.high:
        score += 40;
        reasons.add('High priority');
      case TaskPriority.medium:
        score += 25;
        reasons.add('Medium priority');
      case TaskPriority.low:
        score += 10;
        reasons.add('Low priority');
    }

    final hoursLeft = task.deadline.difference(now).inHours;
    if (hoursLeft <= 24) {
      score += 45;
      reasons.add('Due within 24h');
    } else if (hoursLeft <= 72) {
      score += 30;
      reasons.add('Due within 3 days');
    } else if (hoursLeft <= 168) {
      score += 15;
      reasons.add('Due this week');
    }

    if (relatedExam != null) {
      final examDays = relatedExam.examDate.difference(now).inDays;
      if (examDays <= 7) {
        score += 20;
        reasons.add('Exam subject');
      }
    }

    return (score, reasons.join(' • '));
  }

  List<_TimeSlot> _buildFreeSlots({
    required PlannerConfig config,
    required List<StudyScheduleModel> occupied,
    required DateTime now,
  }) {
    final result = <_TimeSlot>[];
    final baseDay = startOfDay(config.startDate);

    for (var d = 0; d < config.days; d++) {
      final day = addDays(baseDay, d);
      var winStart = day.add(Duration(minutes: config.dailyStartMinutes));
      final winEnd = day.add(Duration(minutes: config.dailyEndMinutes));

      if (winEnd.isBefore(now)) continue;
      if (winStart.isBefore(now)) {
        // Round up to next 15-minute mark.
        final mins = now.minute;
        final addMins = 15 - (mins % 15);
        winStart = DateTime(now.year, now.month, now.day, now.hour, mins)
            .add(Duration(minutes: addMins));
      }
      if (!winStart.isBefore(winEnd)) continue;

      final dayOccupied = occupied
          .where((s) => s.startTime.isBefore(winEnd) && s.endTime.isAfter(winStart))
          .toList()
        ..sort((a, b) => a.startTime.compareTo(b.startTime));

      var cursor = winStart;
      for (final block in dayOccupied) {
        if (block.startTime.isAfter(cursor)) {
          final freeEnd =
          block.startTime.isBefore(winEnd) ? block.startTime : winEnd;
          if (freeEnd.difference(cursor).inMinutes >= 20) {
            result.add(_TimeSlot(cursor, freeEnd));
          }
        }
        final nextCursor =
        block.endTime.add(Duration(minutes: config.breakMinutes));
        if (nextCursor.isAfter(cursor)) {
          cursor = nextCursor;
        }
      }

      if (cursor.isBefore(winEnd) &&
          winEnd.difference(cursor).inMinutes >= 20) {
        result.add(_TimeSlot(cursor, winEnd));
      }
    }

    return result;
  }
}