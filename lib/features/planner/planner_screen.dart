import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/routes/app_routes.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/snackbars.dart';
import '../../core/utils/time_utils.dart';
import '../../core/widgets/fade_slide_in.dart';
import '../../core/widgets/glow_tilt_card.dart';
import '../../models/exam_model.dart';
import '../../models/study_schedule_model.dart';
import '../../models/subject_model.dart';
import '../../providers/exam_provider.dart';
import '../../providers/planner_provider.dart';
import '../../providers/pomodoro_provider.dart';
import '../../providers/subject_provider.dart';
import '../../providers/task_provider.dart';
import 'widgets/auto_distribution_banner.dart';
import 'widgets/manual_schedule_dialog.dart';
import 'widgets/schedule_timeline_card.dart';
import 'widgets/week_strip_card.dart';

enum _PlannerTab { daily, weekly, exams }

bool _isSameCalendarDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

class PlannerScreen extends StatefulWidget {
  const PlannerScreen({super.key});

  @override
  State<PlannerScreen> createState() => _PlannerScreenState();
}

class _PlannerScreenState extends State<PlannerScreen> {
  _PlannerTab _tab = _PlannerTab.daily;

  void _startFocusFor(StudyScheduleModel schedule) {
    context.read<PomodoroProvider>().selectSubject(schedule.subjectId);
    context.go(AppRoutes.focus);
  }

  Future<void> _markCompleted(StudyScheduleModel schedule) async {
    final planner = context.read<PlannerProvider>();
    final ok = await planner.setScheduleStatus(
      schedule.id,
      ScheduleStatus.completed,
    );
    if (!mounted) return;
    showAppSnackBar(
      context,
      ok
          ? 'Session marked completed'
          : (planner.actionError ?? 'Could not update session.'),
      isError: !ok,
    );
  }

  Future<void> _reschedule(StudyScheduleModel schedule) async {
    final planner = context.read<PlannerProvider>();
    final ok = await planner.rescheduleMissedSession(schedule);
    if (!mounted) return;
    showAppSnackBar(
      context,
      ok
          ? 'Missed session rescheduled to next available slot'
          : (planner.actionError ?? 'Could not reschedule session.'),
      isError: !ok,
    );
  }

  Future<void> _rescheduleAllMissed(List<StudyScheduleModel> missed) async {
    if (missed.isEmpty) return;
    final planner = context.read<PlannerProvider>();
    var moved = 0;
    for (final item in missed) {
      final ok = await planner.rescheduleMissedSession(item);
      if (ok) moved++;
    }
    if (!mounted) return;
    showAppSnackBar(
      context,
      moved > 0
          ? 'Rescheduled $moved missed ${moved == 1 ? 'session' : 'sessions'}'
          : (planner.actionError ?? 'Could not reschedule missed sessions.'),
      isError: moved == 0,
    );
  }

  Future<void> _delete(StudyScheduleModel schedule) async {
    final planner = context.read<PlannerProvider>();
    final ok = await planner.deleteSchedule(schedule.id);
    if (!mounted) return;
    showAppSnackBar(
      context,
      ok
          ? 'Session removed'
          : (planner.actionError ?? 'Could not delete session.'),
      isError: !ok,
    );
  }

  Future<void> _openAutoPlanner() async {
    await AutoDistributionBanner.openPlanGenerator(context);
  }

  @override
  Widget build(BuildContext context) {
    final planner = context.watch<PlannerProvider>();
    final subjects = context.watch<SubjectProvider>().subjects;
    final tasks = context.watch<TaskProvider>().tasks;
    final examProvider = context.watch<ExamProvider>();

    final subjectById = <String, SubjectModel>{
      for (final s in subjects) s.id: s,
    };

    final today = DateTime.now();
    final selectedDate = planner.selectedDate;
    final isTodaySelected = _isSameCalendarDay(selectedDate, today);

    final daySchedules = planner.schedulesForDay(selectedDate);
    final activeSchedules = daySchedules
        .where((s) => s.status != ScheduleStatus.cancelled)
        .toList();

    final allocatedMinutes = activeSchedules.fold<int>(
      0,
          (sum, s) => sum + s.durationMinutes,
    );
    final completedSchedules = activeSchedules
        .where((s) => s.status == ScheduleStatus.completed)
        .toList();
    final completedMinutes = completedSchedules.fold<int>(
      0,
          (sum, s) => sum + s.durationMinutes,
    );
    final missedSchedules = activeSchedules
        .where((s) => s.status == ScheduleStatus.scheduled && s.isMissedAt())
        .toList();

    final pendingTasksCount = tasks.where((t) => t.isPending).length;
    final upcomingExams = examProvider.upcomingExams();
    final draftConflicts = planner.draftPlan?.conflicts.length ?? 0;

    final highlightedId = daySchedules
        .where(
          (s) => s.status == ScheduleStatus.scheduled && !s.isMissedAt(),
    )
        .firstOrNull
        ?.id;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        FadeSlideIn(
          child: _PlannerHeaderCard(
            selectedDate: selectedDate,
            isToday: isTodaySelected,
            onJumpToday: () => planner.selectDate(startOfDay(today)),
            onAdd: () => ManualScheduleDialog.show(context, selectedDate),
          ),
        ),
        const SizedBox(height: 14),
        FadeSlideIn(
          delay: const Duration(milliseconds: 50),
          child: WeekStripCard(
            selectedDate: selectedDate,
            schedules: planner.schedules,
            exams: examProvider.exams,
            onSelectDate: planner.selectDate,
            onShiftWeek: (days) =>
                planner.selectDate(addDays(selectedDate, days)),
          ),
        ),
        const SizedBox(height: 14),
        FadeSlideIn(
          delay: const Duration(milliseconds: 100),
          child: AutoDistributionBanner(
            pendingTaskCount: pendingTasksCount,
            upcomingExamCount: upcomingExams.length,
            allocatedTodayMinutes: allocatedMinutes,
            todayBlockCount: activeSchedules.length,
            conflictCount: draftConflicts,
          ),
        ),
        const SizedBox(height: 14),
        FadeSlideIn(
          delay: const Duration(milliseconds: 140),
          child: _ModePills(
            selected: _tab,
            upcomingExamCount: upcomingExams.length,
            onChanged: (tab) => setState(() => _tab = tab),
          ),
        ),
        const SizedBox(height: 14),
        if (planner.isLoading)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 40),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (planner.error != null)
          _ErrorBox(message: planner.error!, onRetry: planner.retry)
        else if (_tab == _PlannerTab.daily)
            _DailyTimelineSection(
              selectedDate: selectedDate,
              schedules: daySchedules,
              totalActiveCount: activeSchedules.length,
              completedCount: completedSchedules.length,
              allocatedMinutes: allocatedMinutes,
              completedMinutes: completedMinutes,
              missedSchedules: missedSchedules,
              subjectById: subjectById,
              highlightedId: highlightedId,
              onStartFocus: _startFocusFor,
              onMarkCompleted: _markCompleted,
              onReschedule: _reschedule,
              onRescheduleAllMissed: () => _rescheduleAllMissed(missedSchedules),
              onDelete: _delete,
              onAddManual: () => ManualScheduleDialog.show(context, selectedDate),
            )
          else if (_tab == _PlannerTab.weekly)
              _WeeklyGridSection(
                selectedDate: selectedDate,
                schedules: planner.schedules,
                subjectById: subjectById,
                onSelectDay: (day) {
                  planner.selectDate(day);
                  setState(() => _tab = _PlannerTab.daily);
                },
                onAddForDay: (day) => ManualScheduleDialog.show(context, day),
              )
            else
              _ExamsAgendaSection(
                exams: upcomingExams,
                subjectById: subjectById,
                onPlanPrep: _openAutoPlanner,
              ),
        const SizedBox(height: 16),
        if (_tab != _PlannerTab.exams && upcomingExams.isNotEmpty)
          FadeSlideIn(
            delay: const Duration(milliseconds: 200),
            child: _ExamCountdownCard(
              exam: upcomingExams.first,
              subject: subjectById[upcomingExams.first.subjectId],
              onPlanPrep: _openAutoPlanner,
            ),
          ),
      ],
    );
  }
}

class _PlannerHeaderCard extends StatelessWidget {
  const _PlannerHeaderCard({
    required this.selectedDate,
    required this.isToday,
    required this.onJumpToday,
    required this.onAdd,
  });

  final DateTime selectedDate;
  final bool isToday;
  final VoidCallback onJumpToday;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dateLabel = isToday
        ? 'Today • ${DateFormat('EEE, MMM d').format(selectedDate)}'
        : DateFormat('EEEE, MMM d').format(selectedDate);

    return GlowTiltCard(
      radius: 20,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      tiltIntensity: 0.35,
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
                        color: AppColors.primary.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: const Text(
                        'RULE-BASED ENGINE',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: AppColors.primary,
                          letterSpacing: 0.6,
                        ),
                      ),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.calendar_today_rounded,
                          size: 11,
                          color: Color(0xFF0891B2),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          dateLabel,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF0891B2),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  'Study Planner',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w900,
                    color: const Color(0xFF1E293B),
                  ),
                ),
              ],
            ),
          ),
          if (!isToday) ...[
            Material(
              color: AppColors.primary.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(11),
              child: InkWell(
                borderRadius: BorderRadius.circular(11),
                onTap: onJumpToday,
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  child: Text(
                    'Today',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: AppColors.primary,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
          ],
          Tooltip(
            message: 'Add study session',
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: onAdd,
                child: Ink(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    gradient: const LinearGradient(
                      begin: Alignment.bottomLeft,
                      end: Alignment.topRight,
                      colors: [AppColors.primary, AppColors.secondary],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.primary.withValues(alpha: 0.25),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: const Icon(Icons.add_rounded, color: Colors.white),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ModePills extends StatelessWidget {
  const _ModePills({
    required this.selected,
    required this.upcomingExamCount,
    required this.onChanged,
  });

  final _PlannerTab selected;
  final int upcomingExamCount;
  final ValueChanged<_PlannerTab> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFFE2E8F0).withValues(alpha: 0.8),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: _PillButton(
              label: 'Daily Schedule',
              active: selected == _PlannerTab.daily,
              onTap: () => onChanged(_PlannerTab.daily),
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: _PillButton(
              label: 'Weekly Grid',
              active: selected == _PlannerTab.weekly,
              onTap: () => onChanged(_PlannerTab.weekly),
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: _PillButton(
              label: 'Exams',
              active: selected == _PlannerTab.exams,
              badgeCount: upcomingExamCount,
              onTap: () => onChanged(_PlannerTab.exams),
            ),
          ),
        ],
      ),
    );
  }
}

class _PillButton extends StatelessWidget {
  const _PillButton({
    required this.label,
    required this.active,
    required this.onTap,
    this.badgeCount = 0,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;
  final int badgeCount;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
        decoration: BoxDecoration(
          color: active ? AppColors.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                  color: active ? Colors.white : const Color(0xFF606F86),
                ),
              ),
            ),
            if (badgeCount > 0) ...[
              const SizedBox(width: 5),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                decoration: BoxDecoration(
                  color: active
                      ? Colors.white.withValues(alpha: 0.24)
                      : const Color(0xFFEF4444).withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  '$badgeCount',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                    color: active ? Colors.white : const Color(0xFFDC2626),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _DailyTimelineSection extends StatelessWidget {
  const _DailyTimelineSection({
    required this.selectedDate,
    required this.schedules,
    required this.totalActiveCount,
    required this.completedCount,
    required this.allocatedMinutes,
    required this.completedMinutes,
    required this.missedSchedules,
    required this.subjectById,
    required this.highlightedId,
    required this.onStartFocus,
    required this.onMarkCompleted,
    required this.onReschedule,
    required this.onRescheduleAllMissed,
    required this.onDelete,
    required this.onAddManual,
  });

  final DateTime selectedDate;
  final List<StudyScheduleModel> schedules;
  final int totalActiveCount;
  final int completedCount;
  final int allocatedMinutes;
  final int completedMinutes;
  final List<StudyScheduleModel> missedSchedules;
  final Map<String, SubjectModel> subjectById;
  final String? highlightedId;
  final ValueChanged<StudyScheduleModel> onStartFocus;
  final ValueChanged<StudyScheduleModel> onMarkCompleted;
  final ValueChanged<StudyScheduleModel> onReschedule;
  final VoidCallback onRescheduleAllMissed;
  final ValueChanged<StudyScheduleModel> onDelete;
  final VoidCallback onAddManual;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ratio = totalActiveCount > 0
        ? (completedCount / totalActiveCount).clamp(0.0, 1.0)
        : 0.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Scheduled Study Timeline',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                DateFormat('EEEE, MMM d').format(selectedDate),
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        if (totalActiveCount > 0) ...[
          GlowTiltCard(
            radius: 18,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            tiltIntensity: 0.25,
            child: Column(
              children: [
                Row(
                  children: [
                    Icon(
                      ratio >= 1.0
                          ? Icons.verified_rounded
                          : Icons.timelapse_rounded,
                      size: 16,
                      color: ratio >= 1.0
                          ? const Color(0xFF16A34A)
                          : AppColors.primary,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        '$completedCount of $totalActiveCount sessions done '
                            '(${formatMinutes(completedMinutes)} / ${formatMinutes(allocatedMinutes)})',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF334155),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${(ratio * 100).round()}%',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                        color: ratio >= 1.0
                            ? const Color(0xFF16A34A)
                            : AppColors.primary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: Stack(
                    children: [
                      Container(
                        height: 7,
                        color: const Color(0xFFE2E8F0),
                      ),
                      AnimatedFractionallySizedBox(
                        duration: const Duration(milliseconds: 350),
                        curve: Curves.easeOut,
                        widthFactor: ratio,
                        child: Container(
                          height: 7,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: ratio >= 1.0
                                  ? const [
                                Color(0xFF22C55E),
                                Color(0xFF16A34A),
                              ]
                                  : const [
                                AppColors.secondary,
                                AppColors.primary,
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
          ),
          const SizedBox(height: 10),
        ],
        if (missedSchedules.isNotEmpty) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xFFFFFBEB),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFFDE68A)),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.history_toggle_off_rounded,
                  size: 18,
                  color: Color(0xFFD97706),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${missedSchedules.length} missed '
                        '${missedSchedules.length == 1 ? 'session' : 'sessions'} '
                        'can be moved to open slots.',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF92400E),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                TextButton(
                  style: TextButton.styleFrom(
                    backgroundColor: const Color(0xFFF59E0B),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onPressed: onRescheduleAllMissed,
                  child: const Text(
                    'Reschedule All',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
        ],
        if (schedules.isEmpty)
          GlowTiltCard(
            radius: 24,
            padding: const EdgeInsets.all(24),
            tiltIntensity: 0.35,
            child: Column(
              children: [
                const Icon(
                  Icons.event_available_rounded,
                  size: 38,
                  color: AppColors.secondary,
                ),
                const SizedBox(height: 10),
                Text(
                  'No study sessions scheduled for this day',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Tap "Generate / Re-Optimize" above to auto-distribute '
                      'pending tasks or add a session manually.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: Color(0xFF606F86)),
                ),
                const SizedBox(height: 14),
                FilledButton.icon(
                  onPressed: onAddManual,
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Add Study Session'),
                ),
              ],
            ),
          )
        else
          for (var i = 0; i < schedules.length; i++) ...[
            if (i > 0) const SizedBox(height: 10),
            ScheduleTimelineCard(
              schedule: schedules[i],
              subject: subjectById[schedules[i].subjectId],
              isHighlighted: schedules[i].id == highlightedId,
              isLast: i == schedules.length - 1,
              onStartFocus: () => onStartFocus(schedules[i]),
              onMarkCompleted: () => onMarkCompleted(schedules[i]),
              onReschedule: () => onReschedule(schedules[i]),
              onDelete: () => onDelete(schedules[i]),
            ),
          ],
      ],
    );
  }
}

class _WeeklyGridSection extends StatelessWidget {
  const _WeeklyGridSection({
    required this.selectedDate,
    required this.schedules,
    required this.subjectById,
    required this.onSelectDay,
    required this.onAddForDay,
  });

  final DateTime selectedDate;
  final List<StudyScheduleModel> schedules;
  final Map<String, SubjectModel> subjectById;
  final ValueChanged<DateTime> onSelectDay;
  final ValueChanged<DateTime> onAddForDay;

  @override
  Widget build(BuildContext context) {
    final normalized = startOfDay(selectedDate);
    final sunday = addDays(normalized, -(normalized.weekday % 7));
    final today = DateTime.now();

    final dayLists = <List<StudyScheduleModel>>[
      for (var i = 0; i < 7; i++)
        schedules.where((s) {
          final d = addDays(sunday, i);
          final next = addDays(d, 1);
          return !s.startTime.isBefore(d) &&
              s.startTime.isBefore(next) &&
              s.status != ScheduleStatus.cancelled;
        }).toList(),
    ];

    final maxMinutes = dayLists.fold<int>(
      180,
          (peak, items) => math.max(
        peak,
        items.fold<int>(0, (sum, s) => sum + s.durationMinutes),
      ),
    );

    return Column(
      children: [
        for (var i = 0; i < 7; i++) ...[
          if (i > 0) const SizedBox(height: 8),
          _WeeklyDayCard(
            day: addDays(sunday, i),
            isToday: _isSameCalendarDay(addDays(sunday, i), today),
            isSelected: _isSameCalendarDay(addDays(sunday, i), selectedDate),
            items: dayLists[i],
            maxWeekMinutes: maxMinutes,
            subjectById: subjectById,
            onTap: () => onSelectDay(addDays(sunday, i)),
            onAdd: () => onAddForDay(addDays(sunday, i)),
          ),
        ],
      ],
    );
  }
}

class _WeeklyDayCard extends StatelessWidget {
  const _WeeklyDayCard({
    required this.day,
    required this.isToday,
    required this.isSelected,
    required this.items,
    required this.maxWeekMinutes,
    required this.subjectById,
    required this.onTap,
    required this.onAdd,
  });

  final DateTime day;
  final bool isToday;
  final bool isSelected;
  final List<StudyScheduleModel> items;
  final int maxWeekMinutes;
  final Map<String, SubjectModel> subjectById;
  final VoidCallback onTap;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final totalMin = items.fold<int>(0, (sum, s) => sum + s.durationMinutes);
    final loadFactor =
    maxWeekMinutes > 0 ? (totalMin / maxWeekMinutes).clamp(0.0, 1.0) : 0.0;

    return GlowTiltCard(
      radius: 20,
      padding: const EdgeInsets.all(14),
      tiltIntensity: 0.3,
      borderColor: isSelected
          ? AppColors.primary.withValues(alpha: 0.45)
          : Colors.white.withValues(alpha: 0.8),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        DateFormat('EEEE, MMM d').format(day),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF1E293B),
                        ),
                      ),
                    ),
                    if (isToday) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: const Text(
                          'TODAY',
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w900,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Text(
                items.isEmpty ? 'Free' : formatMinutes(totalMin),
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: items.isEmpty
                      ? const Color(0xFF606F86)
                      : AppColors.primary,
                ),
              ),
              const SizedBox(width: 6),
              InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: onAdd,
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(
                    Icons.add_rounded,
                    size: 16,
                    color: AppColors.primary,
                  ),
                ),
              ),
            ],
          ),
          if (items.isNotEmpty) ...[
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: Stack(
                children: [
                  Container(height: 5, color: const Color(0xFFF1F5F9)),
                  FractionallySizedBox(
                    widthFactor: loadFactor,
                    child: Container(
                      height: 5,
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          colors: [AppColors.secondary, AppColors.primary],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final s in items)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: (subjectById[s.subjectId]?.colorValue ??
                          AppColors.primary)
                          .withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '${DateFormat.jm().format(s.startTime)} • ${s.title}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: subjectById[s.subjectId]?.colorValue ??
                            AppColors.primary,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _ExamsAgendaSection extends StatelessWidget {
  const _ExamsAgendaSection({
    required this.exams,
    required this.subjectById,
    required this.onPlanPrep,
  });

  final List<ExamModel> exams;
  final Map<String, SubjectModel> subjectById;
  final VoidCallback onPlanPrep;

  @override
  Widget build(BuildContext context) {
    if (exams.isEmpty) {
      return GlowTiltCard(
        radius: 24,
        padding: const EdgeInsets.all(24),
        tiltIntensity: 0.35,
        child: const Text(
          'No upcoming exams scheduled.',
          textAlign: TextAlign.center,
          style: TextStyle(color: Color(0xFF606F86)),
        ),
      );
    }

    return Column(
      children: [
        for (var i = 0; i < exams.length; i++) ...[
          if (i > 0) const SizedBox(height: 10),
          _ExamCountdownCard(
            exam: exams[i],
            subject: subjectById[exams[i].subjectId],
            onPlanPrep: onPlanPrep,
          ),
        ],
      ],
    );
  }
}

class _ExamCountdownCard extends StatelessWidget {
  const _ExamCountdownCard({
    required this.exam,
    required this.subject,
    required this.onPlanPrep,
  });

  final ExamModel exam;
  final SubjectModel? subject;
  final VoidCallback onPlanPrep;

  @override
  Widget build(BuildContext context) {
    final daysLeft = exam.examDate.difference(DateTime.now()).inDays;
    final badgeText = daysLeft <= 0
        ? 'Today'
        : (daysLeft == 1 ? 'In 1 Day' : 'In $daysLeft Days');
    final clampedProgress = exam.progress.clamp(0.0, 1.0);
    final readiness = (clampedProgress * 100).round();

    return GlowTiltCard(
      radius: 24,
      padding: const EdgeInsets.all(14),
      tiltIntensity: 0.4,
      child: Column(
        children: [
          Row(
            children: [
              const Icon(
                Icons.warning_amber_rounded,
                size: 18,
                color: Color(0xFFEF4444),
              ),
              const SizedBox(width: 6),
              const Expanded(
                child: Text(
                  'Upcoming Exam Countdown',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF1E293B),
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEE2E2),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  badgeText,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFFDC2626),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFFFEF2F2), Color(0xFFFFF7ED)],
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: const Color(0xFFEF4444).withValues(alpha: 0.25),
              ),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            subject == null || subject!.courseCode.isEmpty
                                ? exam.title
                                : '${subject!.courseCode} • ${exam.title}',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w900,
                              color: Color(0xFF1E293B),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${DateFormat('EEEE, MMM d • hh:mm a').format(exam.examDate)}'
                                '${exam.location.isEmpty ? '' : ' • ${exam.location}'}',
                            style: const TextStyle(
                              fontSize: 11,
                              color: Color(0xFF606F86),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          '$readiness%',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                            color: Color(0xFFEF4444),
                          ),
                        ),
                        const Text(
                          'Readiness',
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF606F86),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: Stack(
                    children: [
                      Container(
                        height: 6,
                        color: Colors.white.withValues(alpha: 0.85),
                      ),
                      FractionallySizedBox(
                        widthFactor: clampedProgress,
                        child: Container(
                          height: 6,
                          decoration: const BoxDecoration(
                            gradient: LinearGradient(
                              colors: [Color(0xFFF97316), Color(0xFFEF4444)],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerRight,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: onPlanPrep,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: const Color(0xFFEF4444).withValues(alpha: 0.30),
                        ),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.auto_awesome_rounded,
                            size: 13,
                            color: Color(0xFFDC2626),
                          ),
                          SizedBox(width: 4),
                          Text(
                            'Auto-Schedule Revision',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFFDC2626),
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

class _ErrorBox extends StatelessWidget {
  const _ErrorBox({required this.message, required this.onRetry});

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