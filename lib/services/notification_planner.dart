import 'package:intl/intl.dart';

import '../core/utils/time_utils.dart';
import '../models/exam_model.dart';
import '../models/reminder_model.dart';
import '../models/task_model.dart';

class PlannedNotice {
  const PlannedNotice({
    required this.at,
    required this.title,
    required this.body,
  });

  final DateTime at;
  final String title;
  final String body;
}

/// Notifications are planned this many days ahead. They are planned again
/// every time the app opens or the data changes.
const int notificationHorizonDays = 14;

/// Android allows many alarms, but we keep the list short and close in time.
const int maxPlannedNotices = 60;

List<PlannedNotice> planNotices({
  required DateTime now,
  required List<ReminderModel> reminders,
  required List<TaskModel> tasks,
  required List<ExamModel> exams,
  required bool dailyEnabled,
  required String dailyTime,
  required int dailyGoalMinutes,
}) {
  final limit = now.add(const Duration(days: notificationHorizonDays));
  bool inWindow(DateTime t) => t.isAfter(now) && t.isBefore(limit);
  final notices = <PlannedNotice>[];

  // Reminders the student created.
  for (final r in reminders) {
    if (r.isDone) continue;
    final stepDays = switch (r.repeat) {
      ReminderRepeat.none => 0,
      ReminderRepeat.daily => 1,
      ReminderRepeat.weekly => 7,
    };
    DateTime plus(DateTime d) =>
        DateTime(d.year, d.month, d.day + stepDays, d.hour, d.minute);

    var at = r.remindAt;
    if (stepDays > 0) {
      while (!at.isAfter(now)) {
        at = plus(at);
      }
    }
    while (inWindow(at)) {
      final note = r.note.trim();
      notices.add(
        PlannedNotice(
          at: at,
          title: r.title,
          body: note.isEmpty ? 'Reminder' : note,
        ),
      );
      if (stepDays == 0) break;
      at = plus(at);
    }
  }

  // Pending tasks: 1 hour before the deadline.
  for (final task in tasks) {
    if (!task.isPending) continue;
    final at = task.deadline.subtract(const Duration(hours: 1));
    if (inWindow(at)) {
      notices.add(
        PlannedNotice(at: at, title: 'Task due in 1 hour', body: task.title),
      );
    }
  }

  // Exams: 1 day before and 1 hour before.
  for (final exam in exams) {
    if (exam.isPast(now)) continue;
    final time = DateFormat.jm().format(exam.examDate);
    final dayBefore = exam.examDate.subtract(const Duration(days: 1));
    if (inWindow(dayBefore)) {
      notices.add(
        PlannedNotice(
          at: dayBefore,
          title: 'Exam tomorrow',
          body: '${exam.title} at $time',
        ),
      );
    }
    final hourBefore = exam.examDate.subtract(const Duration(hours: 1));
    if (inWindow(hourBefore)) {
      notices.add(
        PlannedNotice(
          at: hourBefore,
          title: 'Exam in 1 hour',
          body: exam.title,
        ),
      );
    }
  }

  // Daily study reminder from the profile settings.
  if (dailyEnabled) {
    final parts = dailyTime.split(':');
    final hour = int.tryParse(parts.first) ?? 20;
    final minute = parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0;
    for (var i = 0; i <= notificationHorizonDays; i++) {
      final at = DateTime(now.year, now.month, now.day + i, hour, minute);
      if (inWindow(at)) {
        notices.add(
          PlannedNotice(
            at: at,
            title: 'Time to study',
            body: 'Your daily goal is ${formatMinutes(dailyGoalMinutes)}. '
                'Start a focus session.',
          ),
        );
      }
    }
  }

  notices.sort((a, b) => a.at.compareTo(b.at));
  return notices.take(maxPlannedNotices).toList();
}