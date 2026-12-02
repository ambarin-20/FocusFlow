import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/snackbars.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/fade_slide_in.dart';
import '../../core/widgets/hover_highlight.dart';
import '../../core/widgets/hover_scale.dart';
import '../../core/widgets/stat_tile.dart';
import '../../models/subject_model.dart';
import '../../models/task_model.dart';
import '../../providers/subject_provider.dart';
import '../../providers/task_provider.dart';
import 'widgets/task_card.dart';
import 'widgets/task_form_dialog.dart';

class TasksScreen extends StatelessWidget {
  const TasksScreen({super.key});

  Future<void> _add(BuildContext context) async {
    final saved = await TaskFormDialog.show(context);
    if (saved == true && context.mounted) {
      showAppSnackBar(context, 'Task added');
    }
  }

  Future<void> _edit(BuildContext context, TaskModel task) async {
    final saved = await TaskFormDialog.show(context, task: task);
    if (saved == true && context.mounted) {
      showAppSnackBar(context, 'Task updated');
    }
  }

  Future<void> _toggle(BuildContext context, TaskModel task) async {
    final provider = context.read<TaskProvider>();
    final completing = !task.isCompleted;
    final previous = task.status;
    final success = await provider.setCompleted(task.id, completing);
    if (!context.mounted) return;

    if (!success) {
      showAppSnackBar(
        context,
        provider.actionError ?? 'Could not update the task.',
        isError: true,
      );
      return;
    }

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            completing ? 'Task completed' : 'Task moved back to pending',
          ),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () => provider.setStatus(
              task.id,
              completing ? previous : TaskStatus.completed,
            ),
          ),
        ),
      );
  }

  Future<void> _setStatus(
      BuildContext context,
      TaskModel task,
      TaskStatus status,
      ) async {
    final provider = context.read<TaskProvider>();
    final success = await provider.setStatus(task.id, status);
    if (!context.mounted) return;
    showAppSnackBar(
      context,
      success
          ? (status == TaskStatus.inProgress
          ? 'Task started'
          : 'Task moved back to pending')
          : (provider.actionError ?? 'Could not update the task.'),
      isError: !success,
    );
  }

  Future<void> _delete(BuildContext context, TaskModel task) async {
    final provider = context.read<TaskProvider>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete task?'),
        content: Text('"${task.title}" will be permanently deleted.'),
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

    final success = await provider.deleteTask(task.id);
    if (!context.mounted) return;
    showAppSnackBar(
      context,
      success
          ? 'Task deleted'
          : (provider.actionError ?? 'Could not delete the task.'),
      isError: !success,
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<TaskProvider>();
    final subjectProvider = context.watch<SubjectProvider>();
    final subjectById = <String, SubjectModel>{
      for (final s in subjectProvider.subjects) s.id: s,
    };
    final tasks = provider.visibleTasks;

    Widget body;
    if (provider.isLoading) {
      body = const Padding(
        padding: EdgeInsets.symmetric(vertical: 48),
        child: Center(child: CircularProgressIndicator()),
      );
    } else if (provider.error != null) {
      body = _ErrorCard(message: provider.error!, onRetry: provider.retry);
    } else if (provider.tasks.isEmpty) {
      body = FadeSlideIn(child: _EmptyState(onAdd: () => _add(context)));
    } else if (tasks.isEmpty) {
      body = FadeSlideIn(child: _FilterEmpty(filter: provider.filter));
    } else {
      body = LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final columns = width >= 900 ? 2 : 1;
          const spacing = 16.0;
          final itemWidth =
          ((width - spacing * (columns - 1)) / columns).floorToDouble();

          return HoverHighlightGroup(
            inflate: 8,
            radius: 24,
            glow: true,
            child: Wrap(
              spacing: spacing,
              runSpacing: spacing,
              children: [
                for (var i = 0; i < tasks.length; i++)
                  HoverHighlightItem(
                    key: ValueKey(tasks[i].id),
                    child: SizedBox(
                      width: itemWidth,
                      child: FadeSlideIn(
                        delay: Duration(milliseconds: math.min(i, 6) * 60),
                        child: TaskCard(
                          task: tasks[i],
                          subject: subjectById[tasks[i].subjectId],
                          onToggle: () => _toggle(context, tasks[i]),
                          onStatusChange: (status) =>
                              _setStatus(context, tasks[i], status),
                          onEdit: () => _edit(context, tasks[i]),
                          onDelete: () => _delete(context, tasks[i]),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      );
    }

    final showControls = !provider.isLoading && provider.error == null;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        FadeSlideIn(
          child: _Header(showAdd: showControls, onAdd: () => _add(context)),
        ),
        if (showControls && provider.tasks.isNotEmpty) ...[
          const SizedBox(height: 16),
          FadeSlideIn(
            delay: const Duration(milliseconds: 60),
            child: Row(
              children: [
                Expanded(
                  child: StatTile(
                    icon: Icons.pending_actions_rounded,
                    value: '${provider.pendingCount}',
                    label: 'Pending',
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: StatTile(
                    icon: Icons.play_circle_outline,
                    value: '${provider.inProgressCount}',
                    label: 'In progress',
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: StatTile(
                    icon: Icons.warning_amber_rounded,
                    value: '${provider.overdueCount}',
                    label: 'Overdue',
                    highlight: provider.overdueCount > 0,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: StatTile(
                    icon: Icons.task_alt_rounded,
                    value: '${provider.completedCount}',
                    label: 'Done',
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          FadeSlideIn(
            delay: const Duration(milliseconds: 120),
            child: _FilterBar(provider: provider),
          ),
        ],
        const SizedBox(height: 20),
        body,
      ],
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.showAdd, required this.onAdd});

  final bool showAdd;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Tasks & Assignments',
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w900,
                ),
              ),
              Text(
                'Deadlines, priorities and progress',
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
        ),
        if (showAdd)
          HoverScale(
            child: FilledButton.icon(
              onPressed: onAdd,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Add task'),
            ),
          ),
      ],
    );
  }
}

class _FilterBar extends StatelessWidget {
  const _FilterBar({required this.provider});

  final TaskProvider provider;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    int countFor(TaskFilter f) {
      switch (f) {
        case TaskFilter.all:
          return provider.tasks.length;
        case TaskFilter.pending:
          return provider.pendingCount;
        case TaskFilter.inProgress:
          return provider.inProgressCount;
        case TaskFilter.overdue:
          return provider.overdueCount;
        case TaskFilter.completed:
          return provider.completedCount;
      }
    }

    String labelFor(TaskFilter f) {
      switch (f) {
        case TaskFilter.all:
          return 'All';
        case TaskFilter.pending:
          return 'Pending';
        case TaskFilter.inProgress:
          return 'In progress';
        case TaskFilter.overdue:
          return 'Overdue';
        case TaskFilter.completed:
          return 'Completed';
      }
    }

    IconData iconFor(TaskFilter f) {
      switch (f) {
        case TaskFilter.all:
          return Icons.list_alt_rounded;
        case TaskFilter.pending:
          return Icons.pending_actions_rounded;
        case TaskFilter.inProgress:
          return Icons.play_circle_outline;
        case TaskFilter.overdue:
          return Icons.warning_amber_rounded;
        case TaskFilter.completed:
          return Icons.task_alt_rounded;
      }
    }

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final f in TaskFilter.values)
          HoverScale(
            scale: 1.05,
            child: ChoiceChip(
              avatar: Icon(iconFor(f), size: 18),
              label: Text('${labelFor(f)}  ${countFor(f)}'),
              selected: provider.filter == f,
              showCheckmark: false,
              selectedColor: theme.colorScheme.primary.withValues(alpha: 0.18),
              onSelected: (_) => provider.setFilter(f),
            ),
          ),
      ],
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AppCard(
      interactive: false,
      padding: const EdgeInsets.all(32),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(22),
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [AppColors.primary, AppColors.secondary],
              ),
            ),
            child: const Icon(
              Icons.task_alt_rounded,
              size: 44,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'No tasks yet',
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Add assignments, quizzes and projects with a deadline so you '
                'never miss one.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 20),
          HoverScale(
            child: FilledButton.icon(
              onPressed: onAdd,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Add task'),
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterEmpty extends StatelessWidget {
  const _FilterEmpty({required this.filter});

  final TaskFilter filter;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final String message;
    final IconData icon;
    switch (filter) {
      case TaskFilter.pending:
        message = 'No pending tasks. You are all caught up!';
        icon = Icons.celebration_outlined;
      case TaskFilter.inProgress:
        message = 'No task in progress. Start one from its menu.';
        icon = Icons.play_circle_outline;
      case TaskFilter.overdue:
        message = 'No overdue tasks. Nice work!';
        icon = Icons.thumb_up_alt_outlined;
      case TaskFilter.completed:
        message = 'No completed tasks yet.';
        icon = Icons.task_alt_outlined;
      case TaskFilter.all:
        message = 'No tasks.';
        icon = Icons.inbox_outlined;
    }

    return AppCard(
      interactive: false,
      padding: const EdgeInsets.all(28),
      child: Column(
        children: [
          Icon(icon, size: 40, color: theme.colorScheme.primary),
          const SizedBox(height: 12),
          Text(
            message,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyLarge,
          ),
        ],
      ),
    );
  }
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      color: theme.colorScheme.errorContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              message,
              style: TextStyle(color: theme.colorScheme.onErrorContainer),
            ),
            const SizedBox(height: 8),
            TextButton(onPressed: onRetry, child: const Text('Retry')),
          ],
        ),
      ),
    );
  }
}