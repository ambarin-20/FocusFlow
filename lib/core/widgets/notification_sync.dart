import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/exam_model.dart';
import '../../models/reminder_model.dart';
import '../../models/task_model.dart';
import '../../models/user_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/exam_provider.dart';
import '../../providers/reminder_provider.dart';
import '../../providers/task_provider.dart';
import '../../services/notification_planner.dart';
import '../../services/notification_service.dart';

/// Keeps the phone notifications in step with the student's data.
/// It shows nothing: it only wraps [child].
class NotificationSync extends StatefulWidget {
  const NotificationSync({super.key, required this.child});

  final Widget child;

  @override
  State<NotificationSync> createState() => _NotificationSyncState();
}

class _NotificationSyncState extends State<NotificationSync> {
  Timer? _debounce;
  Object? _lastKey;

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  Future<void> _sync({
    required bool authenticated,
    required UserModel? profile,
    required List<ReminderModel> reminders,
    required List<TaskModel> tasks,
    required List<ExamModel> exams,
  }) async {
    final service = NotificationService.instance;
    await service.init();

    if (!authenticated || profile == null) {
      await service.cancelAll();
      return;
    }

    final notices = planNotices(
      now: DateTime.now(),
      reminders: reminders,
      tasks: tasks,
      exams: exams,
      dailyEnabled: profile.remindersEnabled,
      dailyTime: profile.reminderTime,
      dailyGoalMinutes: profile.dailyStudyGoal,
    );
    await service.replaceAll(notices);
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final reminderProvider = context.watch<ReminderProvider>();
    final taskProvider = context.watch<TaskProvider>();
    final examProvider = context.watch<ExamProvider>();

    if (NotificationService.instance.isSupported) {
      final profile = auth.profile;
      final loading = reminderProvider.isLoading ||
          taskProvider.isLoading ||
          examProvider.isLoading;
      final reminders = reminderProvider.reminders;
      final tasks = taskProvider.tasks;
      final exams = examProvider.exams;

      final key = Object.hash(
        auth.isAuthenticated,
        loading,
        identityHashCode(reminders),
        identityHashCode(tasks),
        identityHashCode(exams),
        profile?.remindersEnabled,
        profile?.reminderTime,
        profile?.dailyStudyGoal,
      );

      if (key != _lastKey && !loading) {
        _lastKey = key;
        _debounce?.cancel();
        _debounce = Timer(const Duration(seconds: 2), () {
          _sync(
            authenticated: auth.isAuthenticated,
            profile: profile,
            reminders: reminders,
            tasks: tasks,
            exams: exams,
          );
        });
      }
    }

    return widget.child;
  }
}