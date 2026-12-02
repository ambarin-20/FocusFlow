import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/routes/app_routes.dart';
import '../../core/utils/snackbars.dart';
import '../../core/widgets/fade_slide_in.dart';
import '../../models/subject_model.dart';
import '../../providers/subject_provider.dart';
import '../../providers/task_provider.dart';
import 'widgets/subject_detail_widgets.dart';
import 'widgets/subject_form_dialog.dart';

class SubjectDetailScreen extends StatelessWidget {
  const SubjectDetailScreen({super.key, required this.subjectId});

  final String subjectId;

  SubjectModel? _find(List<SubjectModel> subjects) {
    for (final s in subjects) {
      if (s.id == subjectId) return s;
    }
    return null;
  }

  Future<void> _edit(BuildContext context, SubjectModel subject) async {
    final saved = await SubjectFormDialog.show(context, subject: subject);
    if (saved == true && context.mounted) {
      showAppSnackBar(context, 'Subject updated');
    }
  }

  Future<void> _delete(BuildContext context, SubjectModel subject) async {
    final provider = context.read<SubjectProvider>();
    final router = GoRouter.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete subject?'),
        content: Text(
          '"${subject.name}" will be permanently deleted. '
              'Its tasks are kept but lose the link. '
              'Study time already recorded is kept.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(dialogContext).colorScheme.error,
              foregroundColor: Theme.of(dialogContext).colorScheme.onError,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    final success = await provider.deleteSubject(subject.id);
    if (!context.mounted) return;
    if (success) {
      router.go(AppRoutes.subjects);
      showAppSnackBar(context, 'Subject deleted');
    } else {
      showAppSnackBar(
        context,
        provider.actionError ?? 'Could not delete the subject.',
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final subjects = context.watch<SubjectProvider>();
    final tasks = context.watch<TaskProvider>();
    final theme = Theme.of(context);
    final subject = _find(subjects.subjects);

    final backButton = Align(
      alignment: Alignment.centerLeft,
      child: TextButton.icon(
        onPressed: () => context.go(AppRoutes.subjects),
        icon: const Icon(Icons.arrow_back_rounded),
        label: const Text('All subjects'),
      ),
    );

    if (subjects.isLoading) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          backButton,
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 48),
            child: Center(child: CircularProgressIndicator()),
          ),
        ],
      );
    }

    if (subject == null) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          backButton,
          const SizedBox(height: 24),
          Center(
            child: Text(
              subjects.error ??
                  'This subject was not found. It may have been deleted.',
              textAlign: TextAlign.center,
            ),
          ),
        ],
      );
    }

    final color = subject.colorValue;
    final targetMinutes = (subject.targetHours * 60).round();
    final weeklyMinutes = (subject.weeklyTargetHours * 60).round();
    final subjectTasks =
    tasks.tasks.where((t) => t.subjectId == subject.id).toList();
    final pending = subjectTasks.where((t) => t.isPending).toList()
      ..sort((a, b) => a.deadline.compareTo(b.deadline));
    final now = DateTime.now();
    final overdueCount = pending.where((t) => t.isOverdue(now)).length;
    final doneCount = subjectTasks.where((t) => t.isCompleted).length;

    Widget tasksBody;
    if (tasks.isLoading) {
      tasksBody = const Padding(
        padding: EdgeInsets.all(12),
        child: Center(child: CircularProgressIndicator()),
      );
    } else if (pending.isEmpty) {
      tasksBody = Text(
        subjectTasks.isEmpty
            ? 'No tasks for this subject yet. Add one from the Tasks page.'
            : 'No pending tasks. Nice work!',
        style: theme.textTheme.bodyMedium,
      );
    } else {
      tasksBody = Column(
        children: [
          for (final t in pending.take(8)) DetailTaskRow(task: t, now: now),
          if (pending.length > 8)
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                '+${pending.length - 8} more',
                style: theme.textTheme.bodySmall,
              ),
            ),
        ],
      );
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        backButton,
        FadeSlideIn(
          child: SubjectHeaderCard(
            subject: subject,
            onEdit: () => _edit(context, subject),
            onDelete: () => _delete(context, subject),
          ),
        ),
        const SizedBox(height: 16),
        FadeSlideIn(
          delay: const Duration(milliseconds: 80),
          child: DetailPanel(
            title: 'Study progress',
            child: !subjects.studyTimeAvailable
                ? Text(
              'Study time is unavailable right now.',
              style: TextStyle(color: theme.colorScheme.error),
            )
                : Column(
              children: [
                DetailProgressBar(
                  label: 'This week',
                  doneMinutes: subjects.weekMinutes(subject.id),
                  targetMinutes: weeklyMinutes,
                  color: color,
                ),
                const SizedBox(height: 14),
                DetailProgressBar(
                  label: 'Overall',
                  doneMinutes: subjects.studiedMinutes(subject.id),
                  targetMinutes: targetMinutes,
                  color: color,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        FadeSlideIn(
          delay: const Duration(milliseconds: 160),
          child: Row(
            children: [
              Expanded(
                child: DetailStatTile(
                  icon: Icons.pending_actions_outlined,
                  value: '${pending.length}',
                  label: 'Pending',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: DetailStatTile(
                  icon: Icons.warning_amber_rounded,
                  value: '$overdueCount',
                  label: 'Overdue',
                  highlight: overdueCount > 0,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: DetailStatTile(
                  icon: Icons.task_alt,
                  value: '$doneCount',
                  label: 'Done',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        FadeSlideIn(
          delay: const Duration(milliseconds: 240),
          child: DetailPanel(
            title: 'Upcoming tasks',
            trailing: TextButton(
              onPressed: () => context.go(AppRoutes.tasks),
              child: const Text('All tasks'),
            ),
            child: tasksBody,
          ),
        ),
      ],
    );
  }
}