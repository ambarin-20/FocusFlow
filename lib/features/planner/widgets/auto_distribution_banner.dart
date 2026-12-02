import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/snackbars.dart';
import '../../../core/utils/time_utils.dart';
import '../../../core/widgets/glow_tilt_card.dart';
import '../../../models/subject_model.dart';
import '../../../providers/planner_provider.dart';
import '../../../providers/subject_provider.dart';

/// Smart Auto-Distribution banner with Comet Border + Review/Confirm Plan sheet.
class AutoDistributionBanner extends StatelessWidget {
  const AutoDistributionBanner({
    super.key,
    required this.pendingTaskCount,
    required this.upcomingExamCount,
    required this.allocatedTodayMinutes,
    required this.todayBlockCount,
    required this.conflictCount,
  });

  final int pendingTaskCount;
  final int upcomingExamCount;
  final int allocatedTodayMinutes;
  final int todayBlockCount;
  final int conflictCount;

  static Future<void> openPlanGenerator(BuildContext context) async {
    final planner = context.read<PlannerProvider>();
    planner.generateDraftPlan();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const _PlanReviewSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasConflicts = conflictCount > 0;

    return GlowTiltCard(
      radius: 24,
      padding: const EdgeInsets.all(16),
      tiltIntensity: 0.4,
      alwaysComet: true,
      cometHeadColor: const Color(0xFF38BDF8),
      cometTailColor: const Color(0xFF6C9BCF),
      gradient: const LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: [AppColors.primary, Color(0xFF365D82), Color(0xFF25435F)],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.rule_rounded,
                  size: 16,
                  color: Color(0xFF67E8F9),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'SMART AUTO-DISTRIBUTION',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: const Color(0xFF67E8F9),
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: (hasConflicts
                      ? const Color(0xFFF59E0B)
                      : const Color(0xFF34D399))
                      .withValues(alpha: 0.20),
                  borderRadius: BorderRadius.circular(99),
                  border: Border.all(
                    color: (hasConflicts
                        ? const Color(0xFFF59E0B)
                        : const Color(0xFF34D399))
                        .withValues(alpha: 0.35),
                  ),
                ),
                child: Text(
                  hasConflicts ? '$conflictCount Unscheduled' : '0 Conflicts',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: hasConflicts
                        ? const Color(0xFFFDE68A)
                        : const Color(0xFF6EE7B7),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _BannerMetricPill(
                  icon: Icons.checklist_rounded,
                  value: '$pendingTaskCount',
                  label: pendingTaskCount == 1 ? 'Task' : 'Tasks',
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _BannerMetricPill(
                  icon: Icons.school_rounded,
                  value: '$upcomingExamCount',
                  label: upcomingExamCount == 1 ? 'Exam' : 'Exams',
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _BannerMetricPill(
                  icon: Icons.view_agenda_rounded,
                  value: '$todayBlockCount',
                  label: todayBlockCount == 1 ? 'Block' : 'Blocks',
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.only(top: 10),
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(color: Colors.white.withValues(alpha: 0.15)),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Allocated: ${formatMinutes(allocatedTodayMinutes)} Focus',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFFA5F3FC),
                    ),
                  ),
                ),
                Material(
                  color: Colors.white.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(10),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () => openPlanGenerator(context),
                    child: const Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.auto_awesome_rounded,
                            size: 13,
                            color: Color(0xFF67E8F9),
                          ),
                          SizedBox(width: 5),
                          Text(
                            'Generate / Re-Optimize',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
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

class _BannerMetricPill extends StatelessWidget {
  const _BannerMetricPill({
    required this.icon,
    required this.value,
    required this.label,
  });

  final IconData icon;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 14, color: const Color(0xFFA5F3FC)),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              '$value $label',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Interactive review modal so the user inspects & approves before saving (FR-05).
class _PlanReviewSheet extends StatefulWidget {
  const _PlanReviewSheet();

  @override
  State<_PlanReviewSheet> createState() => _PlanReviewSheetState();
}

class _PlanReviewSheetState extends State<_PlanReviewSheet> {
  late int _days;
  late int _blockMinutes;

  @override
  void initState() {
    super.initState();
    final cfg = context.read<PlannerProvider>().defaultConfig();
    _days = cfg.days;
    _blockMinutes = cfg.blockMinutes;
  }

  void _regenerate() {
    final planner = context.read<PlannerProvider>();
    final base = planner.defaultConfig();
    planner.generateDraftPlan(
      PlannerConfig(
        startDate: base.startDate,
        days: _days,
        dailyStartMinutes: base.dailyStartMinutes,
        dailyEndMinutes: base.dailyEndMinutes,
        blockMinutes: _blockMinutes,
        breakMinutes: 10,
      ),
    );
  }

  Future<void> _confirm() async {
    final planner = context.read<PlannerProvider>();
    final ok = await planner.confirmDraftPlan();
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop();
      showAppSnackBar(context, 'Study plan saved to your schedule');
    } else {
      showAppSnackBar(
        context,
        planner.actionError ?? 'Could not save study plan.',
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final planner = context.watch<PlannerProvider>();
    final subjects = context.watch<SubjectProvider>().subjects;
    final subjectById = <String, SubjectModel>{
      for (final s in subjects) s.id: s,
    };
    final plan = planner.draftPlan;

    return DraggableScrollableSheet(
      initialChildSize: 0.82,
      minChildSize: 0.5,
      maxChildSize: 0.94,
      builder: (context, scrollController) {
        return Container(
          decoration: const BoxDecoration(
            color: Color(0xFFF5F8FC),
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: Column(
            children: [
              const SizedBox(height: 10),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFCBD5E1),
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 16, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Review Smart Study Plan',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          Text(
                            'Rule-based suggestions • Existing sessions are kept',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: const Color(0xFF606F86),
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () {
                        planner.discardDraftPlan();
                        Navigator.of(context).pop();
                      },
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<int>(
                          initialValue: _days,
                          decoration: const InputDecoration(
                            labelText: 'Horizon',
                            isDense: true,
                            contentPadding: EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 8,
                            ),
                          ),
                          items: const [
                            DropdownMenuItem(value: 3, child: Text('3 Days')),
                            DropdownMenuItem(value: 7, child: Text('7 Days')),
                            DropdownMenuItem(value: 14, child: Text('14 Days')),
                          ],
                          onChanged: (v) {
                            if (v == null) return;
                            setState(() => _days = v);
                            _regenerate();
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: DropdownButtonFormField<int>(
                          initialValue: _blockMinutes,
                          decoration: const InputDecoration(
                            labelText: 'Block Size',
                            isDense: true,
                            contentPadding: EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 8,
                            ),
                          ),
                          items: const [
                            DropdownMenuItem(value: 25, child: Text('25 mins')),
                            DropdownMenuItem(value: 50, child: Text('50 mins')),
                            DropdownMenuItem(value: 75, child: Text('75 mins')),
                          ],
                          onChanged: (v) {
                            if (v == null) return;
                            setState(() => _blockMinutes = v);
                            _regenerate();
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: plan == null
                    ? const Center(child: CircularProgressIndicator())
                    : ListView(
                  controller: scrollController,
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                  children: [
                    if (plan.conflicts.isNotEmpty) ...[
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFFBEB),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: const Color(0xFFFDE68A),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Row(
                              children: [
                                Icon(
                                  Icons.warning_amber_rounded,
                                  size: 18,
                                  color: Color(0xFFD97706),
                                ),
                                SizedBox(width: 6),
                                Text(
                                  'Scheduling Conflicts / Unscheduled',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xFF92400E),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            for (final c in plan.conflicts)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 6),
                                child: Text(
                                  '• ${c.taskTitle} (${formatMinutes(c.unscheduledMinutes)}): ${c.reason}',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: Color(0xFF78350F),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    if (plan.suggestions.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Text(
                          'No new study blocks needed. Either all open '
                              'tasks are already scheduled or no free window '
                              'fits before their deadlines.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Color(0xFF606F86)),
                        ),
                      )
                    else ...[
                      Text(
                        'Proposed Sessions (${plan.suggestions.length} blocks • ${formatMinutes(plan.totalSuggestedMinutes)})',
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 8),
                      for (final item in plan.suggestions) ...[
                        _SuggestionTile(
                          suggestion: item,
                          subject: subjectById[item.schedule.subjectId],
                          onRemove: () =>
                              planner.removeDraftSuggestion(item.tempId),
                        ),
                        const SizedBox(height: 8),
                      ],
                    ],
                  ],
                ),
              ),
              if (plan != null && plan.suggestions.isNotEmpty)
                SafeArea(
                  top: false,
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      border: Border(
                        top: BorderSide(color: Color(0xFFE2E8F0)),
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: planner.isSaving
                                ? null
                                : () {
                              planner.discardDraftPlan();
                              Navigator.of(context).pop();
                            },
                            child: const Text('Cancel'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          flex: 2,
                          child: FilledButton.icon(
                            onPressed: planner.isSaving ? null : _confirm,
                            icon: const Icon(Icons.check_rounded),
                            label: Text(
                              planner.isSaving
                                  ? 'Saving...'
                                  : 'Confirm & Save (${plan.suggestions.length})',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _SuggestionTile extends StatelessWidget {
  const _SuggestionTile({
    required this.suggestion,
    required this.subject,
    required this.onRemove,
  });

  final SuggestedBlock suggestion;
  final SubjectModel? subject;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final s = suggestion.schedule;
    final dateText = DateFormat('EEE, MMM d').format(s.startTime);
    final timeText =
        '${DateFormat.jm().format(s.startTime)} – ${DateFormat.jm().format(s.endTime)}';
    final badgeColor = subject?.colorValue ?? AppColors.primary;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: badgeColor.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        subject == null
                            ? 'General Study'
                            : (subject!.courseCode.isEmpty
                            ? subject!.name
                            : '${subject!.courseCode} • ${subject!.name}'),
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: badgeColor,
                        ),
                      ),
                    ),
                    Text(
                      '$dateText • $timeText',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                Text(
                  s.title,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF1E293B),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${formatMinutes(s.durationMinutes)} • ${suggestion.priorityReason}',
                  style: const TextStyle(
                    fontSize: 11,
                    color: Color(0xFF606F86),
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Remove from plan',
            onPressed: onRemove,
            icon: const Icon(
              Icons.remove_circle_outline_rounded,
              color: Color(0xFFEF4444),
            ),
          ),
        ],
      ),
    );
  }
}
