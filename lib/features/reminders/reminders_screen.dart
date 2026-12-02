import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/routes/app_routes.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/snackbars.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/fade_slide_in.dart';
import '../../core/widgets/hover_scale.dart';
import '../../core/widgets/minute_ticker.dart';
import '../../models/exam_model.dart';
import '../../models/reminder_model.dart';
import '../../models/task_model.dart';
import '../../providers/exam_provider.dart';
import '../../providers/reminder_provider.dart';
import '../../providers/task_provider.dart';
import 'reminder_items.dart';
import 'widgets/notification_status_card.dart';
import 'widgets/reminder_form_sheet.dart';

const Color _deadlineColor = Color(0xFFE5484D);
const Color _studyColor = Color(0xFF2F6FE0);
const Color _personalColor = Color(0xFF2E9E5B);

class RemindersScreen extends StatefulWidget {
  const RemindersScreen({super.key});

  @override
  State<RemindersScreen> createState() => _RemindersScreenState();
}

class _RemindersScreenState extends State<RemindersScreen> {
  ReminderFilter _filter = ReminderFilter.all;
  bool _showDone = false;

  Future<void> _add({
    ReminderCategory category = ReminderCategory.personal,
    ReminderRepeat repeat = ReminderRepeat.none,
  }) async {
    final saved = await ReminderFormSheet.show(
      context,
      initialCategory: category,
      initialRepeat: repeat,
    );
    if (saved == true && mounted) showAppSnackBar(context, 'Reminder added');
  }

  Future<void> _edit(ReminderModel reminder) async {
    final saved = await ReminderFormSheet.show(context, reminder: reminder);
    if (saved == true && mounted) showAppSnackBar(context, 'Reminder updated');
  }

  Future<void> _delete(ReminderModel reminder) async {
    final provider = context.read<ReminderProvider>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete reminder?'),
        content: Text('"${reminder.title}" will be deleted.'),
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

    final success = await provider.delete(reminder.id);
    if (!mounted) return;
    showAppSnackBar(
      context,
      success
          ? 'Reminder deleted'
          : (provider.actionError ?? 'Could not delete the reminder.'),
      isError: !success,
    );
  }

  Future<void> _toggle(ReminderModel reminder) async {
    final provider = context.read<ReminderProvider>();
    final reopening = reminder.isDone;
    final success = reopening
        ? await provider.reopen(reminder)
        : await provider.complete(reminder);
    if (!mounted) return;

    final String message;
    if (!success) {
      message = provider.actionError ?? 'Could not update the reminder.';
    } else if (reopening) {
      message = 'Reminder reopened';
    } else if (reminder.repeat != ReminderRepeat.none) {
      message =
      'Done. Next: ${reminderWhenLabel(reminder.nextOccurrence(), DateTime.now())}';
    } else {
      message = 'Reminder completed';
    }
    showAppSnackBar(context, message, isError: !success);
  }

  Future<void> _snooze(ReminderModel reminder) async {
    final provider = context.read<ReminderProvider>();
    final success = await provider.snooze(reminder);
    if (!mounted) return;
    showAppSnackBar(
      context,
      success
          ? 'Snoozed for 1 hour'
          : (provider.actionError ?? 'Could not snooze the reminder.'),
      isError: !success,
    );
  }

  void _open(ReminderItem item) {
    context.go(
      item.source == ReminderSource.task ? AppRoutes.tasks : AppRoutes.exams,
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ReminderProvider>();
    final tasks = context.watch<TaskProvider>().tasks;
    final exams = context.watch<ExamProvider>().exams;
    final showControls = !provider.isLoading && provider.error == null;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        FadeSlideIn(child: _Header(showAdd: showControls, onAdd: _add)),
        const SizedBox(height: 16),
        if (provider.isLoading)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 48),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (provider.error != null)
          _ErrorCard(message: provider.error!, onRetry: provider.retry)
        else
          MinuteTicker(
            builder: (context, now) =>
                _content(context, provider, tasks, exams, now),
          ),
      ],
    );
  }

  Widget _content(
      BuildContext context,
      ReminderProvider provider,
      List<TaskModel> tasks,
      List<ExamModel> exams,
      DateTime now,
      ) {
    final all = buildReminderItems(
      reminders: provider.reminders,
      tasks: tasks,
      exams: exams,
      now: now,
    );
    final overdueTotal =
        all.where((i) => i.bucketAt(now) == ReminderBucket.overdue).length;
    final activeTotal =
        all.where((i) => i.bucketAt(now) != ReminderBucket.done).length;

    final shown = all.where((i) => i.matches(_filter)).toList();
    List<ReminderItem> pick(ReminderBucket bucket) => shown
        .where((i) => i.bucketAt(now) == bucket)
        .toList()
      ..sort((a, b) => a.when.compareTo(b.when));

    final overdueItems = pick(ReminderBucket.overdue);
    final todayItems = pick(ReminderBucket.today);
    final upcomingItems = pick(ReminderBucket.upcoming);
    final doneItems = pick(ReminderBucket.done)
      ..sort((a, b) => b.when.compareTo(a.when));
    final hasActive = overdueItems.isNotEmpty ||
        todayItems.isNotEmpty ||
        upcomingItems.isNotEmpty;

    List<Widget> section(
        String title,
        Color color,
        List<ReminderItem> items,
        ) {
      if (items.isEmpty) return const [];
      return [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 4, 0, 10),
          child: Text(
            '$title  ${items.length}',
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: color,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.4,
            ),
          ),
        ),
        for (final item in items)
          Padding(
            key: ValueKey(item.id),
            padding: const EdgeInsets.only(bottom: 12),
            child: FadeSlideIn(
              child: _ReminderCard(
                item: item,
                now: now,
                onToggle: () => _toggle(item.reminder!),
                onEdit: () => _edit(item.reminder!),
                onDelete: () => _delete(item.reminder!),
                onSnooze: () => _snooze(item.reminder!),
                onOpen: () => _open(item),
              ),
            ),
          ),
      ];
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FadeSlideIn(
          child: _SummaryBanner(overdue: overdueTotal, active: activeTotal),
        ),
        const SizedBox(height: 12),
        const NotificationStatusCard(),
        const SizedBox(height: 16),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final f in ReminderFilter.values) ...[
                _FilterPill(
                  filter: f,
                  selected: _filter == f,
                  onTap: () => setState(() => _filter = f),
                ),
                const SizedBox(width: 10),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),
        ...section('Overdue', _deadlineColor, overdueItems),
        ...section('Today', _studyColor, todayItems),
        ...section('Upcoming', _personalColor, upcomingItems),
        if (!hasActive && doneItems.isEmpty)
          _FilterEmpty(filter: _filter, hasAny: all.isNotEmpty),
        if (doneItems.isNotEmpty) ...[
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => setState(() => _showDone = !_showDone),
              icon: Icon(
                _showDone
                    ? Icons.expand_less_rounded
                    : Icons.expand_more_rounded,
              ),
              label: Text('Completed (${doneItems.length})'),
            ),
          ),
          if (_showDone) ...section('Done', Colors.grey, doneItems),
        ],
        const SizedBox(height: 8),
        _QuickActions(
          onAdd: () => _add(),
          onStudyAlert: () => _add(
            category: ReminderCategory.study,
            repeat: ReminderRepeat.daily,
          ),
          onPersonal: () => _add(category: ReminderCategory.personal),
          onRecurring: () => _add(repeat: ReminderRepeat.daily),
        ),
        const SizedBox(height: 16),
        const _QuoteCard(),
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
                'Reminders',
                style: theme.textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w900,
                  color: _studyColor,
                ),
              ),
              Text(
                'Stay on track, never miss anything!',
                style: theme.textTheme.bodyMedium,
              ),
            ],
          ),
        ),
        if (showAdd)
          HoverScale(
            child: FilledButton.icon(
              onPressed: onAdd,
              icon: const Icon(Icons.add_rounded),
              label: const Text('New'),
            ),
          ),
      ],
    );
  }
}

class _SummaryBanner extends StatelessWidget {
  const _SummaryBanner({required this.overdue, required this.active});

  final int overdue;
  final int active;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final String headline;
    final String sub;
    final bool showLead;
    if (overdue > 0) {
      headline = overdue == 1 ? '1 overdue reminder' : '$overdue overdue reminders';
      sub = "Let's catch up on them.";
      showLead = true;
    } else if (active > 0) {
      headline =
      active == 1 ? '1 upcoming reminder' : '$active upcoming reminders';
      sub = "Keep going! You're doing great!";
      showLead = true;
    } else {
      headline = 'All caught up';
      sub = 'No reminders are waiting for you.';
      showLead = false;
    }

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFD9E8FF), Color(0xFFF1F6FF)],
        ),
        border: Border.all(color: Colors.white),
        boxShadow: [
          BoxShadow(
            color: _studyColor.withValues(alpha: 0.12),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Row(
        children: [
          SizedBox(
            width: 88,
            height: 88,
            child: Stack(
              children: [
                Container(
                  width: 74,
                  height: 74,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(26),
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [AppColors.primary, AppColors.secondary],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: _studyColor.withValues(alpha: 0.35),
                        blurRadius: 18,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.notifications_active_rounded,
                    size: 40,
                    color: Colors.white,
                  ),
                ),
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.1),
                          blurRadius: 8,
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.calendar_month_rounded,
                      size: 20,
                      color: _studyColor,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (showLead)
                  Text('You have', style: theme.textTheme.bodyMedium),
                Text(
                  headline,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  sub,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: _studyColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({
    required this.filter,
    required this.selected,
    required this.onTap,
  });

  final ReminderFilter filter;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fg = selected ? Colors.white : theme.colorScheme.onSurface;

    return HoverScale(
      scale: 1.05,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            gradient: selected
                ? const LinearGradient(
              colors: [_studyColor, Color(0xFF4F8DF0)],
            )
                : null,
            color: selected ? null : Colors.white.withValues(alpha: 0.92),
            border: Border.all(
              color: selected ? Colors.transparent : Colors.white,
            ),
            boxShadow: [
              BoxShadow(
                color: _studyColor.withValues(alpha: selected ? 0.3 : 0.08),
                blurRadius: selected ? 16 : 10,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                filter.icon,
                size: 20,
                color: selected ? Colors.white : _studyColor,
              ),
              const SizedBox(width: 8),
              Text(
                filter.label,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: fg,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReminderCard extends StatelessWidget {
  const _ReminderCard({
    required this.item,
    required this.now,
    required this.onToggle,
    required this.onEdit,
    required this.onDelete,
    required this.onSnooze,
    required this.onOpen,
  });

  final ReminderItem item;
  final DateTime now;
  final VoidCallback onToggle;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onSnooze;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bucket = item.bucketAt(now);
    final overdue = bucket == ReminderBucket.overdue;
    final isCustom = item.source == ReminderSource.custom;
    final done = item.isDone;

    final Color accent;
    final String tag;
    final IconData icon;
    switch (item.source) {
      case ReminderSource.task:
        accent = _deadlineColor;
        tag = 'Deadline';
        icon = Icons.task_alt_rounded;
      case ReminderSource.exam:
        accent = _deadlineColor;
        tag = 'Exam';
        icon = Icons.event_rounded;
      case ReminderSource.custom:
        if (item.category == ReminderCategory.study) {
          accent = _studyColor;
          tag = 'Study';
          icon = Icons.menu_book_rounded;
        } else {
          accent = _personalColor;
          tag = 'Personal';
          icon = Icons.star_rounded;
        }
    }

    final canSnooze = isCustom &&
        !done &&
        item.reminder != null &&
        item.reminder!.repeat == ReminderRepeat.none;

    final tile = Container(
      width: 56,
      height: 56,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            accent.withValues(alpha: 0.10),
            accent.withValues(alpha: 0.22),
          ],
        ),
      ),
      child: Icon(icon, size: 28, color: accent),
    );

    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
          decoration: BoxDecoration(
            color: accent.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            tag,
            style: theme.textTheme.labelMedium?.copyWith(
              color: accent,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          item.title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w800,
            decoration: done ? TextDecoration.lineThrough : null,
          ),
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            Icon(
              Icons.schedule_rounded,
              size: 16,
              color: overdue
                  ? _deadlineColor
                  : theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                reminderWhenLabel(item.when, now),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: overdue ? _deadlineColor : null,
                  fontWeight: overdue ? FontWeight.w700 : null,
                ),
              ),
            ),
          ],
        ),
        if (item.subtitle.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Text(
              item.subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall,
            ),
          ),
      ],
    );

    final action = _ActionPill(
      icon: isCustom
          ? (done ? Icons.undo_rounded : Icons.check_rounded)
          : Icons.arrow_forward_rounded,
      label: isCustom ? (done ? 'Undo' : 'Mark Done') : 'Open',
      color: accent,
      onTap: isCustom ? onToggle : onOpen,
    );

    final Widget? menu = isCustom
        ? PopupMenuButton<String>(
      tooltip: 'More',
      padding: EdgeInsets.zero,
      onSelected: (value) {
        switch (value) {
          case 'edit':
            onEdit();
          case 'snooze':
            onSnooze();
          default:
            onDelete();
        }
      },
      itemBuilder: (context) => [
        const PopupMenuItem(value: 'edit', child: Text('Edit')),
        if (canSnooze)
          const PopupMenuItem(
            value: 'snooze',
            child: Text('Snooze 1 hour'),
          ),
        const PopupMenuItem(value: 'delete', child: Text('Delete')),
      ],
    )
        : null;

    return HoverScale(
      scale: 1.01,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          boxShadow: [
            BoxShadow(
              color: accent.withValues(alpha: 0.12),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: Material(
            color: Colors.white.withValues(alpha: done ? 0.7 : 0.95),
            child: InkWell(
              onTap: isCustom ? null : onOpen,
              child: Stack(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(19, 14, 8, 14),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final wide = constraints.maxWidth >= 420;
                        if (wide) {
                          return Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              tile,
                              const SizedBox(width: 12),
                              Expanded(child: text),
                              const SizedBox(width: 8),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (menu != null)
                                    menu
                                  else
                                    const SizedBox(height: 40),
                                  const SizedBox(height: 8),
                                  action,
                                ],
                              ),
                            ],
                          );
                        }
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                tile,
                                const SizedBox(width: 12),
                                Expanded(child: text),
                                ?menu,
                              ],
                            ),
                            const SizedBox(height: 10),
                            Align(
                              alignment: Alignment.centerRight,
                              child: Padding(
                                padding: const EdgeInsets.only(right: 6),
                                child: action,
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                  Positioned(
                    left: 0,
                    top: 0,
                    bottom: 0,
                    width: 5,
                    child: ColoredBox(color: accent),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ActionPill extends StatelessWidget {
  const _ActionPill({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Material(
      color: color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 18, color: color),
              const SizedBox(width: 6),
              Text(
                label,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: color,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickActions extends StatelessWidget {
  const _QuickActions({
    required this.onAdd,
    required this.onStudyAlert,
    required this.onPersonal,
    required this.onRecurring,
  });

  final VoidCallback onAdd;
  final VoidCallback onStudyAlert;
  final VoidCallback onPersonal;
  final VoidCallback onRecurring;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: Colors.white),
        boxShadow: [
          BoxShadow(
            color: _studyColor.withValues(alpha: 0.10),
            blurRadius: 22,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.bolt_rounded, color: _studyColor),
              const SizedBox(width: 8),
              Text(
                'Quick Actions',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _QuickTile(
                  icon: Icons.edit_calendar_rounded,
                  label: 'Add\nReminder',
                  color: _studyColor,
                  onTap: onAdd,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _QuickTile(
                  icon: Icons.timer_outlined,
                  label: 'Set Study\nAlert',
                  color: const Color(0xFF7C5CE0),
                  onTap: onStudyAlert,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _QuickTile(
                  icon: Icons.notifications_rounded,
                  label: 'Add Personal\nEvent',
                  color: _personalColor,
                  onTap: onPersonal,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _QuickTile(
                  icon: Icons.repeat_rounded,
                  label: 'Recurring\nReminder',
                  color: const Color(0xFFFF8A3D),
                  onTap: onRecurring,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _QuickTile extends StatelessWidget {
  const _QuickTile({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return HoverScale(
      scale: 1.05,
      child: Material(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 4),
            child: Column(
              children: [
                Icon(icon, size: 28, color: color),
                const SizedBox(height: 8),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _QuoteCard extends StatelessWidget {
  const _QuoteCard();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFD9E8FF), Color(0xFFEFF5FF)],
        ),
      ),
      child: Row(
        children: [
          const Icon(Icons.format_quote_rounded, size: 36, color: _studyColor),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'A little reminder today can make a big difference tomorrow.',
              style: theme.textTheme.titleSmall?.copyWith(
                fontStyle: FontStyle.italic,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: 8),
          const Icon(Icons.favorite_rounded, color: _studyColor),
        ],
      ),
    );
  }
}

class _FilterEmpty extends StatelessWidget {
  const _FilterEmpty({required this.filter, required this.hasAny});

  final ReminderFilter filter;
  final bool hasAny;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final String message;
    if (!hasAny) {
      message = 'No reminders yet. Use Quick Actions below to add one. '
          'Tasks and exams that are coming up will also show here.';
    } else {
      switch (filter) {
        case ReminderFilter.all:
          message = 'Nothing waiting for you.';
        case ReminderFilter.deadlines:
          message = 'No upcoming task deadlines or exams.';
        case ReminderFilter.study:
          message = 'No study reminders. Add one with "Set Study Alert".';
        case ReminderFilter.personal:
          message = 'No personal reminders yet.';
      }
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AppCard(
        interactive: false,
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Icon(
              Icons.notifications_none_rounded,
              size: 40,
              color: theme.colorScheme.primary,
            ),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyLarge,
            ),
          ],
        ),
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