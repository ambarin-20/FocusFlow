import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../models/task_model.dart';

Color priorityColor(TaskPriority priority) {
  switch (priority) {
    case TaskPriority.high:
      return const Color(0xFFE53935);
    case TaskPriority.medium:
      return const Color(0xFFFFA000);
    case TaskPriority.low:
      return const Color(0xFF43A047);
  }
}

IconData categoryIcon(TaskCategory category) {
  switch (category) {
    case TaskCategory.assignment:
      return Icons.assignment_outlined;
    case TaskCategory.quiz:
      return Icons.quiz_outlined;
    case TaskCategory.project:
      return Icons.build_circle_outlined;
    case TaskCategory.lab:
      return Icons.science_outlined;
    case TaskCategory.reading:
      return Icons.auto_stories_outlined;
    case TaskCategory.revision:
      return Icons.replay_outlined;
    case TaskCategory.other:
      return Icons.more_horiz;
  }
}

int _dayDifference(DateTime from, DateTime to) {
  final a = DateTime.utc(from.year, from.month, from.day);
  final b = DateTime.utc(to.year, to.month, to.day);
  return b.difference(a).inDays;
}

String _overdueBy(Duration late) {
  if (late.inDays >= 1) {
    return '${late.inDays} ${late.inDays == 1 ? 'day' : 'days'}';
  }
  if (late.inHours >= 1) {
    return '${late.inHours} ${late.inHours == 1 ? 'hour' : 'hours'}';
  }
  final minutes = late.inMinutes < 1 ? 1 : late.inMinutes;
  return '$minutes min';
}

/// Short human text for the deadline row of a task.
String dueLabel(TaskModel task, DateTime now) {
  if (task.status == TaskStatus.cancelled) return 'Cancelled';

  if (task.isCompleted) {
    final done = task.completedAt;
    return done == null
        ? 'Completed'
        : 'Completed ${DateFormat('d MMM, h:mm a').format(done)}';
  }

  if (task.isOverdue(now)) {
    return 'Overdue by ${_overdueBy(now.difference(task.deadline))}';
  }

  final time = DateFormat.jm().format(task.deadline);
  final days = _dayDifference(now, task.deadline);
  if (days == 0) return 'Due today, $time';
  if (days == 1) return 'Due tomorrow, $time';
  return 'Due ${DateFormat('EEE, d MMM').format(task.deadline)}, $time';
}