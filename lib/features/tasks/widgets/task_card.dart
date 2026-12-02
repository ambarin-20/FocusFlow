import 'package:flutter/material.dart';

import '../../../core/utils/time_utils.dart';
import '../../../core/widgets/app_card.dart';
import '../../../models/subject_model.dart';
import '../../../models/task_model.dart';
import '../task_utils.dart';

class TaskCard extends StatelessWidget {
  const TaskCard({
    super.key,
    required this.task,
    required this.subject,
    required this.onToggle,
    required this.onStatusChange,
    required this.onEdit,
    required this.onDelete,
  });

  final TaskModel task;
  final SubjectModel? subject;
  final VoidCallback onToggle;
  final ValueChanged<TaskStatus> onStatusChange;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final now = DateTime.now();
    final done = task.isCompleted;
    final overdue = task.isOverdue(now);
    final muted = theme.colorScheme.onSurfaceVariant;

    final dueColor = overdue ? theme.colorScheme.error : muted;
    final dueIcon = overdue
        ? Icons.warning_amber_rounded
        : (done ? Icons.check_circle_outline : Icons.schedule);

    return AppCard(
      onTap: onEdit,
      padding: const EdgeInsets.fromLTRB(12, 14, 4, 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _CheckButton(done: done, onTap: onToggle),
          const SizedBox(width: 10),
          Expanded(
            child: Opacity(
              opacity: done ? 0.65 : 1,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    task.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      decoration: done ? TextDecoration.lineThrough : null,
                    ),
                  ),
                  if (task.description.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      task.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(color: muted),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (task.isInProgress)
                        const _MiniChip(
                          label: 'In progress',
                          icon: Icons.play_circle_outline,
                          color: Color(0xFF1E88E5),
                        ),
                      if (subject != null)
                        _MiniChip(
                          label: subject!.name,
                          dotColor: subject!.colorValue,
                        ),
                      _MiniChip(
                        label: task.priority.label,
                        icon: Icons.flag_rounded,
                        color: priorityColor(task.priority),
                      ),
                      _MiniChip(
                        label: task.categoryLabel,
                        icon: categoryIcon(task.category),
                      ),
                      _MiniChip(
                        label: formatMinutes(task.estimatedMinutes),
                        icon: Icons.timer_outlined,
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Icon(dueIcon, size: 16, color: dueColor),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          dueLabel(task, now),
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: dueColor,
                            fontWeight:
                            overdue ? FontWeight.w700 : FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          PopupMenuButton<String>(
            tooltip: 'Options',
            onSelected: (value) {
              if (value == 'start') onStatusChange(TaskStatus.inProgress);
              if (value == 'pause') onStatusChange(TaskStatus.pending);
              if (value == 'edit') onEdit();
              if (value == 'delete') onDelete();
            },
            itemBuilder: (context) => [
              if (task.status == TaskStatus.pending)
                const PopupMenuItem(
                  value: 'start',
                  child: Row(
                    children: [
                      Icon(Icons.play_arrow_rounded, size: 20),
                      SizedBox(width: 12),
                      Text('Start task'),
                    ],
                  ),
                ),
              if (task.isInProgress)
                const PopupMenuItem(
                  value: 'pause',
                  child: Row(
                    children: [
                      Icon(Icons.pause_circle_outline, size: 20),
                      SizedBox(width: 12),
                      Text('Back to pending'),
                    ],
                  ),
                ),
              const PopupMenuItem(
                value: 'edit',
                child: Row(
                  children: [
                    Icon(Icons.edit_outlined, size: 20),
                    SizedBox(width: 12),
                    Text('Edit'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'delete',
                child: Row(
                  children: [
                    Icon(
                      Icons.delete_outline,
                      size: 20,
                      color: theme.colorScheme.error,
                    ),
                    const SizedBox(width: 12),
                    Text(
                      'Delete',
                      style: TextStyle(color: theme.colorScheme.error),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CheckButton extends StatelessWidget {
  const _CheckButton({required this.done, required this.onTap});

  final bool done;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Tooltip(
      message: done ? 'Mark as pending' : 'Mark as completed',
      child: InkResponse(
        onTap: onTap,
        radius: 24,
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOut,
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: done ? scheme.primary : Colors.transparent,
              border: Border.all(
                color: done ? scheme.primary : scheme.outline,
                width: 2,
              ),
            ),
            child: AnimatedScale(
              scale: done ? 1 : 0,
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeOutBack,
              child: Icon(Icons.check, size: 16, color: scheme.onPrimary),
            ),
          ),
        ),
      ),
    );
  }
}

class _MiniChip extends StatelessWidget {
  const _MiniChip({
    required this.label,
    this.icon,
    this.dotColor,
    this.color,
  });

  final String label;
  final IconData? icon;
  final Color? dotColor;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tint = color ?? theme.colorScheme.primary;

    return Container(
      constraints: const BoxConstraints(maxWidth: 180),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: tint.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (dotColor != null) ...[
            Container(
              width: 9,
              height: 9,
              decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
          ] else if (icon != null) ...[
            Icon(icon, size: 14, color: tint),
            const SizedBox(width: 5),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelMedium,
            ),
          ),
        ],
      ),
    );
  }
}