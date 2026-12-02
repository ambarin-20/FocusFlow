import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/snackbars.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/fade_slide_in.dart';
import '../../core/widgets/hover_highlight.dart';
import '../../core/widgets/hover_scale.dart';
import '../../core/widgets/minute_ticker.dart';
import '../../core/widgets/stat_tile.dart';
import '../../models/exam_model.dart';
import '../../models/subject_model.dart';
import '../../providers/exam_provider.dart';
import '../../providers/subject_provider.dart';
import 'exam_utils.dart';
import 'widgets/exam_card.dart';
import 'widgets/exam_form_dialog.dart';

class ExamsScreen extends StatefulWidget {
  const ExamsScreen({super.key});

  @override
  State<ExamsScreen> createState() => _ExamsScreenState();
}

class _ExamsScreenState extends State<ExamsScreen> {
  String? _expandedId;

  Future<void> _add() async {
    final saved = await ExamFormDialog.show(context);
    if (saved == true && mounted) showAppSnackBar(context, 'Exam added');
  }

  Future<void> _edit(ExamModel exam) async {
    final saved = await ExamFormDialog.show(context, exam: exam);
    if (saved == true && mounted) showAppSnackBar(context, 'Exam updated');
  }

  Future<void> _delete(ExamModel exam) async {
    final provider = context.read<ExamProvider>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete exam?'),
        content: Text('"${exam.title}" and its checklist will be deleted.'),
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

    final success = await provider.deleteExam(exam.id);
    if (!mounted) return;
    if (success && _expandedId == exam.id) setState(() => _expandedId = null);
    showAppSnackBar(
      context,
      success
          ? 'Exam deleted'
          : (provider.actionError ?? 'Could not delete the exam.'),
      isError: !success,
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ExamProvider>();
    final subjects = context.watch<SubjectProvider>().subjects;
    final subjectById = <String, SubjectModel>{
      for (final s in subjects) s.id: s,
    };
    final exams = provider.visibleExams;
    final nextExams = provider.upcomingExams(limit: 1);

    Widget body;
    if (provider.isLoading) {
      body = const Padding(
        padding: EdgeInsets.symmetric(vertical: 48),
        child: Center(child: CircularProgressIndicator()),
      );
    } else if (provider.error != null) {
      body = _ErrorCard(message: provider.error!, onRetry: provider.retry);
    } else if (provider.exams.isEmpty) {
      body = FadeSlideIn(child: _EmptyState(onAdd: _add));
    } else if (exams.isEmpty) {
      body = FadeSlideIn(child: _FilterEmpty(filter: provider.filter));
    } else {
      body = MinuteTicker(
        builder: (context, now) => LayoutBuilder(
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
                crossAxisAlignment: WrapCrossAlignment.start,
                children: [
                  for (var i = 0; i < exams.length; i++)
                    HoverHighlightItem(
                      key: ValueKey(exams[i].id),
                      child: SizedBox(
                        width: itemWidth,
                        child: FadeSlideIn(
                          delay: Duration(milliseconds: math.min(i, 6) * 60),
                          child: ExamCard(
                            exam: exams[i],
                            subject: subjectById[exams[i].subjectId],
                            now: now,
                            expanded: _expandedId == exams[i].id,
                            onToggle: () => setState(() {
                              _expandedId =
                              _expandedId == exams[i].id ? null : exams[i].id;
                            }),
                            onEdit: () => _edit(exams[i]),
                            onDelete: () => _delete(exams[i]),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      );
    }

    final showControls = !provider.isLoading && provider.error == null;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        FadeSlideIn(child: _Header(showAdd: showControls, onAdd: _add)),
        if (showControls && provider.exams.isNotEmpty) ...[
          const SizedBox(height: 16),
          FadeSlideIn(
            delay: const Duration(milliseconds: 60),
            child: MinuteTicker(
              builder: (context, now) => Row(
                children: [
                  Expanded(
                    child: StatTile(
                      icon: Icons.event_rounded,
                      value: '${provider.upcomingCount}',
                      label: 'Upcoming',
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: StatTile(
                      icon: Icons.event_available_outlined,
                      value: '${provider.pastCount}',
                      label: 'Past',
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: StatTile(
                      icon: Icons.hourglass_top_rounded,
                      value: nextExams.isEmpty
                          ? '--'
                          : countdownFor(nextExams.first.examDate, now).text,
                      label: 'Next exam',
                    ),
                  ),
                ],
              ),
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
                'Exams',
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w900,
                ),
              ),
              Text(
                'Countdowns, topics and preparation checklists',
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
              label: const Text('Add exam'),
            ),
          ),
      ],
    );
  }
}

class _FilterBar extends StatelessWidget {
  const _FilterBar({required this.provider});

  final ExamProvider provider;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    int countFor(ExamFilter f) {
      switch (f) {
        case ExamFilter.upcoming:
          return provider.upcomingCount;
        case ExamFilter.past:
          return provider.pastCount;
        case ExamFilter.all:
          return provider.exams.length;
      }
    }

    String labelFor(ExamFilter f) {
      switch (f) {
        case ExamFilter.upcoming:
          return 'Upcoming';
        case ExamFilter.past:
          return 'Past';
        case ExamFilter.all:
          return 'All';
      }
    }

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final f in ExamFilter.values)
          HoverScale(
            scale: 1.05,
            child: ChoiceChip(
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
              Icons.event_note_rounded,
              size: 44,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'No exams yet',
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Add your exams to see live countdowns and track how prepared '
                'you are.',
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
              label: const Text('Add exam'),
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterEmpty extends StatelessWidget {
  const _FilterEmpty({required this.filter});

  final ExamFilter filter;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final String message;
    final IconData icon;
    switch (filter) {
      case ExamFilter.upcoming:
        message = 'No upcoming exams. Enjoy the free time!';
        icon = Icons.celebration_outlined;
      case ExamFilter.past:
        message = 'No past exams yet.';
        icon = Icons.event_available_outlined;
      case ExamFilter.all:
        message = 'No exams.';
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