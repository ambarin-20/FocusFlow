import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/utils/time_utils.dart';
import '../../models/exam_model.dart';
import '../../models/reminder_model.dart';
import '../../models/task_model.dart';

enum ReminderSource { custom, task, exam }

enum ReminderBucket { overdue, today, upcoming, done }

enum ReminderFilter {
  all('All', Icons.calendar_month_rounded),
  deadlines('Deadlines', Icons.school_rounded),
  study('Study', Icons.menu_book_rounded),
  personal('Personal', Icons.star_rounded);

  const ReminderFilter(this.label, this.icon);

  final String label;
  final IconData icon;
}

/// Pending tasks show up when their deadline is this close (or passed).
const int taskReminderDays = 7;

/// Upcoming exams show up when they are this close.
const int examReminderDays = 14;

class ReminderItem {
  const ReminderItem({
    required this.id,
    required this.source,
    required this.title,
    required this.when,
    this.subtitle = '',
    this.category = ReminderCategory.personal,
    this.reminder,
    this.isDone = false,
  });

  final String id;
  final ReminderSource source;
  final String title;
  final String subtitle;
  final DateTime when;

  /// Only meaningful for custom reminders.
  final ReminderCategory category;

  /// Only set for custom reminders (the ones the student created).
  final ReminderModel? reminder;
  final bool isDone;

  bool matches(ReminderFilter filter) {
    switch (filter) {
      case ReminderFilter.all:
        return true;
      case ReminderFilter.deadlines:
        return source != ReminderSource.custom;
      case ReminderFilter.study:
        return source == ReminderSource.custom &&
            category == ReminderCategory.study;
      case ReminderFilter.personal:
        return source == ReminderSource.custom &&
            category == ReminderCategory.personal;
    }
  }

  ReminderBucket bucketAt(DateTime now) {
    if (isDone) return ReminderBucket.done;
    if (when.isBefore(now)) return ReminderBucket.overdue;
    final tomorrow = addDays(startOfDay(now), 1);
    return when.isBefore(tomorrow)
        ? ReminderBucket.today
        : ReminderBucket.upcoming;
  }
}

/// Builds the reminder list from real data. Tasks and exams are not stored as
/// reminders: they are derived here from their deadlines and dates.
List<ReminderItem> buildReminderItems({
  required List<ReminderModel> reminders,
  required List<TaskModel> tasks,
  required List<ExamModel> exams,
  required DateTime now,
}) {
  final items = <ReminderItem>[];

  for (final r in reminders) {
    final parts = <String>[
      if (r.repeat != ReminderRepeat.none) r.repeat.label,
      if (r.note.trim().isNotEmpty) r.note.trim(),
    ];
    items.add(
      ReminderItem(
        id: 'r_${r.id}',
        source: ReminderSource.custom,
        title: r.title,
        subtitle: parts.join(' • '),
        category: r.category,
        when: r.remindAt,
        reminder: r,
        isDone: r.isDone,
      ),
    );
  }

  final taskLimit = addDays(startOfDay(now), taskReminderDays + 1);
  for (final t in tasks) {
    if (!t.isPending || !t.deadline.isBefore(taskLimit)) continue;
    items.add(
      ReminderItem(
        id: 't_${t.id}',
        source: ReminderSource.task,
        title: t.title,
        subtitle: t.description.trim(),
        when: t.deadline,
      ),
    );
  }

  final examLimit = addDays(startOfDay(now), examReminderDays + 1);
  for (final e in exams) {
    if (e.isPast(now) || !e.examDate.isBefore(examLimit)) continue;
    items.add(
      ReminderItem(
        id: 'e_${e.id}',
        source: ReminderSource.exam,
        title: e.title,
        subtitle: e.location.trim().isEmpty ? '' : e.location.trim(),
        when: e.examDate,
      ),
    );
  }

  return items;
}

/// Overdue plus due today. Shown as the badge on the bell icon.
int urgentReminderCount({
  required List<ReminderModel> reminders,
  required List<TaskModel> tasks,
  required List<ExamModel> exams,
  required DateTime now,
}) {
  return buildReminderItems(
    reminders: reminders,
    tasks: tasks,
    exams: exams,
    now: now,
  ).where((item) {
    final bucket = item.bucketAt(now);
    return bucket == ReminderBucket.overdue || bucket == ReminderBucket.today;
  }).length;
}

/// "Today, 6:30 PM", "Tomorrow, 9:00 AM", "Mon, 12 Nov, 9:00 AM".
String reminderWhenLabel(DateTime when, DateTime now) {
  final diff = DateTime.utc(when.year, when.month, when.day)
      .difference(DateTime.utc(now.year, now.month, now.day))
      .inDays;
  final time = DateFormat.jm().format(when);
  if (diff == 0) return 'Today, $time';
  if (diff == 1) return 'Tomorrow, $time';
  if (diff == -1) return 'Yesterday, $time';
  return '${DateFormat('EEE, d MMM').format(when)}, $time';
}