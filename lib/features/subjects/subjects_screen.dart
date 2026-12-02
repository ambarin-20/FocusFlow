import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/routes/app_routes.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/snackbars.dart';
import '../../core/utils/time_utils.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/fade_slide_in.dart';
import '../../core/widgets/hover_highlight.dart';
import '../../core/widgets/hover_scale.dart';
import '../../core/widgets/stat_tile.dart';
import '../../models/subject_model.dart';
import '../../providers/subject_provider.dart';
import 'widgets/subject_card.dart';
import 'widgets/subject_form_dialog.dart';

class SubjectsScreen extends StatelessWidget {
  const SubjectsScreen({super.key});

  Future<void> _add(BuildContext context) async {
    final saved = await SubjectFormDialog.show(context);
    if (saved == true && context.mounted) {
      showAppSnackBar(context, 'Subject added');
    }
  }

  Future<void> _edit(BuildContext context, SubjectModel subject) async {
    final saved = await SubjectFormDialog.show(context, subject: subject);
    if (saved == true && context.mounted) {
      showAppSnackBar(context, 'Subject updated');
    }
  }

  Future<void> _delete(BuildContext context, SubjectModel subject) async {
    final provider = context.read<SubjectProvider>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete subject?'),
        content: Text(
          '"${subject.name}" will be permanently deleted. '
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
    showAppSnackBar(
      context,
      success
          ? 'Subject deleted'
          : (provider.actionError ?? 'Could not delete the subject.'),
      isError: !success,
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<SubjectProvider>();
    final subjects = provider.subjects;

    Widget body;
    if (provider.isLoading) {
      body = const Padding(
        padding: EdgeInsets.symmetric(vertical: 48),
        child: Center(child: CircularProgressIndicator()),
      );
    } else if (provider.error != null) {
      body = _ErrorCard(message: provider.error!, onRetry: provider.retry);
    } else if (subjects.isEmpty) {
      body = FadeSlideIn(child: _EmptyState(onAdd: () => _add(context)));
    } else {
      body = LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final columns = width >= 1100 ? 3 : (width >= 700 ? 2 : 1);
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
                for (var i = 0; i < subjects.length; i++)
                  HoverHighlightItem(
                    key: ValueKey(subjects[i].id),
                    child: SizedBox(
                      width: itemWidth,
                      child: FadeSlideIn(
                        delay: Duration(milliseconds: math.min(i, 6) * 60),
                        child: SubjectCard(
                          subject: subjects[i],
                          studiedMinutes: provider.studiedMinutes(subjects[i].id),
                          weekMinutes: provider.weekMinutes(subjects[i].id),
                          studyAvailable: provider.studyTimeAvailable,
                          onEdit: () => _edit(context, subjects[i]),
                          onDelete: () => _delete(context, subjects[i]),
                          onOpen: () => context.go(
                            '${AppRoutes.subjects}/${subjects[i].id}',
                          ),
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

    var weekTotal = 0;
    for (final s in subjects) {
      weekTotal += provider.weekMinutes(s.id);
    }
    final credits = provider.totalCredits;
    final creditsText =
    credits == credits.roundToDouble() ? '${credits.toInt()}' : '$credits';

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        FadeSlideIn(
          child: _Header(showAdd: showControls, onAdd: () => _add(context)),
        ),
        if (showControls && subjects.isNotEmpty) ...[
          const SizedBox(height: 16),
          FadeSlideIn(
            delay: const Duration(milliseconds: 60),
            child: Row(
              children: [
                Expanded(
                  child: StatTile(
                    icon: Icons.menu_book_rounded,
                    value: '${subjects.length}',
                    label: 'Subjects',
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: StatTile(
                    icon: Icons.workspace_premium_outlined,
                    value: creditsText,
                    label: 'Credits',
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: StatTile(
                    icon: Icons.timer_outlined,
                    value: provider.studyTimeAvailable
                        ? formatMinutes(weekTotal)
                        : '--',
                    label: 'This week',
                  ),
                ),
              ],
            ),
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
                'My Subjects',
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w900,
                ),
              ),
              Text(
                'Courses, targets and study progress',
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
              label: const Text('Add subject'),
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
              Icons.menu_book_rounded,
              size: 44,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'No subjects yet',
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Add your courses first. Tasks, exams and study sessions '
                'are organised by subject.',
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
              label: const Text('Add subject'),
            ),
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