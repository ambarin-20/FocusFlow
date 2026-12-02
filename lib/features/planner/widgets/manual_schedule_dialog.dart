import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/snackbars.dart';
import '../../../core/utils/time_utils.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../models/study_schedule_model.dart';
import '../../../models/subject_model.dart';
import '../../../providers/planner_provider.dart';
import '../../../providers/subject_provider.dart';

/// Modern dialog triggered by the '+' button to add a manual study session (FR-06).
class ManualScheduleDialog extends StatefulWidget {
  const ManualScheduleDialog({super.key, required this.initialDate});

  final DateTime initialDate;

  static Future<bool?> show(BuildContext context, DateTime initialDate) {
    return showDialog<bool>(
      context: context,
      builder: (_) => ManualScheduleDialog(initialDate: initialDate),
    );
  }

  @override
  State<ManualScheduleDialog> createState() => _ManualScheduleDialogState();
}

class _ManualScheduleDialogState extends State<ManualScheduleDialog> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _notesController = TextEditingController();

  late DateTime _date;
  TimeOfDay _startTime = const TimeOfDay(hour: 18, minute: 0);
  int _durationMinutes = 50;
  String? _subjectId;
  bool _busy = false;
  String? _error;

  static const List<int> _durationOptions = [25, 45, 50, 60, 90, 120];

  static const List<({String label, TimeOfDay time})> _timePresets = [
    (label: '9:00 AM', time: TimeOfDay(hour: 9, minute: 0)),
    (label: '2:30 PM', time: TimeOfDay(hour: 14, minute: 30)),
    (label: '6:00 PM', time: TimeOfDay(hour: 18, minute: 0)),
    (label: '9:00 PM', time: TimeOfDay(hour: 21, minute: 0)),
  ];

  @override
  void initState() {
    super.initState();
    _date = widget.initialDate;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  DateTime get _computedStart => DateTime(
    _date.year,
    _date.month,
    _date.day,
    _startTime.hour,
    _startTime.minute,
  );

  DateTime get _computedEnd =>
      _computedStart.add(Duration(minutes: _durationMinutes));

  StudyScheduleModel? _findOverlap(
      List<StudyScheduleModel> daySchedules,
      DateTime start,
      DateTime end,
      ) {
    for (final s in daySchedules) {
      if (s.status == ScheduleStatus.cancelled) continue;
      if (start.isBefore(s.endTime) && end.isAfter(s.startTime)) {
        return s;
      }
    }
    return null;
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime.now().subtract(const Duration(days: 7)),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (!mounted || picked == null) return;
    setState(() => _date = picked);
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _startTime,
    );
    if (!mounted || picked == null) return;
    setState(() => _startTime = picked);
  }

  void _shiftAfterConflict(StudyScheduleModel conflict) {
    final suggested = conflict.endTime.add(const Duration(minutes: 5));
    if (suggested.day == _date.day) {
      setState(() {
        _startTime = TimeOfDay(hour: suggested.hour, minute: suggested.minute);
      });
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();

    final start = _computedStart;
    final end = _computedEnd;

    setState(() {
      _busy = true;
      _error = null;
    });

    final planner = context.read<PlannerProvider>();
    final ok = await planner.addManualSchedule(
      StudyScheduleModel(
        id: '',
        title: _titleController.text.trim(),
        subjectId: _subjectId,
        startTime: start,
        endTime: end,
        durationMinutes: _durationMinutes,
        status: ScheduleStatus.scheduled,
        source: ScheduleSource.manual,
        notes: _notesController.text.trim(),
      ),
    );

    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop(true);
      showAppSnackBar(context, 'Study session scheduled');
    } else {
      setState(() {
        _busy = false;
        _error = planner.actionError ?? 'Could not save session.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final subjects = context.watch<SubjectProvider>().subjects;
    final daySchedules = context.watch<PlannerProvider>().schedulesForDay(_date);

    final start = _computedStart;
    final end = _computedEnd;
    final conflict = _findOverlap(daySchedules, start, end);
    final windowSummary =
        '${DateFormat('EEE, MMM d').format(_date)} • '
        '${DateFormat.jm().format(start)} – ${DateFormat.jm().format(end)}';

    return Dialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 430),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Header with live slot preview
                Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(13),
                        gradient: const LinearGradient(
                          begin: Alignment.bottomLeft,
                          end: Alignment.topRight,
                          colors: [AppColors.primary, AppColors.secondary],
                        ),
                      ),
                      child: const Icon(
                        Icons.event_available_rounded,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Schedule Study Session',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w900,
                              color: const Color(0xFF1E293B),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            windowSummary,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed:
                      _busy ? null : () => Navigator.of(context).pop(false),
                      icon: const Icon(Icons.close_rounded, size: 20),
                      visualDensity: VisualDensity.compact,
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Session Title
                AppTextField(
                  controller: _titleController,
                  label: 'Session title',
                  icon: Icons.event_note_outlined,
                  textCapitalization: TextCapitalization.sentences,
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'Enter a session title'
                      : null,
                ),
                const SizedBox(height: 12),

                // Color-coded Subject Selector
                DropdownButtonFormField<String?>(
                  initialValue: _subjectId,
                  decoration: const InputDecoration(
                    labelText: 'Subject (optional)',
                    prefixIcon: Icon(Icons.menu_book_outlined),
                  ),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: _SubjectOptionRow(
                        color: AppColors.primary,
                        label: 'General Study',
                      ),
                    ),
                    for (final SubjectModel s in subjects)
                      DropdownMenuItem<String?>(
                        value: s.id,
                        child: _SubjectOptionRow(
                          color: s.colorValue,
                          label: s.courseCode.isEmpty
                              ? s.name
                              : '${s.courseCode} • ${s.name}',
                        ),
                      ),
                  ],
                  onChanged: (v) => setState(() => _subjectId = v),
                ),
                const SizedBox(height: 14),

                // Date & Start Time Pickers
                Row(
                  children: [
                    Expanded(
                      child: _PickerTile(
                        label: 'Date',
                        value: DateFormat('EEE, MMM d').format(_date),
                        icon: Icons.calendar_today_rounded,
                        onTap: _pickDate,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _PickerTile(
                        label: 'Start Time',
                        value: _startTime.format(context),
                        icon: Icons.access_time_rounded,
                        onTap: _pickTime,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),

                // Quick Time Presets
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final preset in _timePresets) ...[
                        _MiniSelectChip(
                          label: preset.label,
                          selected: _startTime.hour == preset.time.hour &&
                              _startTime.minute == preset.time.minute,
                          onTap: () => setState(() => _startTime = preset.time),
                        ),
                        const SizedBox(width: 6),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // Duration Selector Pills
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Focus Duration',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF334155),
                      ),
                    ),
                    Text(
                      formatMinutes(_durationMinutes),
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final mins in _durationOptions)
                      _MiniSelectChip(
                        label: mins < 60
                            ? '${mins}m'
                            : (mins % 60 == 0
                            ? '${mins ~/ 60}h'
                            : '${mins ~/ 60}h ${mins % 60}m'),
                        selected: _durationMinutes == mins,
                        onTap: () => setState(() => _durationMinutes = mins),
                      ),
                  ],
                ),
                const SizedBox(height: 14),

                // Optional Notes
                AppTextField(
                  controller: _notesController,
                  label: 'Topic, chapter, or location (optional)',
                  icon: Icons.notes_rounded,
                ),

                // Live Overlap Warning
                if (conflict != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFFBEB),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFFFDE68A)),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.warning_amber_rounded,
                          size: 18,
                          color: Color(0xFFD97706),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Overlaps with "${conflict.title}" '
                                '(${DateFormat.jm().format(conflict.startTime)} – '
                                '${DateFormat.jm().format(conflict.endTime)})',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF92400E),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        TextButton(
                          style: TextButton.styleFrom(
                            backgroundColor: const Color(0xFFF59E0B),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 5,
                            ),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          onPressed: () => _shiftAfterConflict(conflict),
                          child: const Text(
                            'Next Free',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    _error!,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: theme.colorScheme.error,
                    ),
                  ),
                ],
                const SizedBox(height: 18),

                // Action Buttons
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 44),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: _busy
                            ? null
                            : () => Navigator.of(context).pop(false),
                        child: const Text('Cancel'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 44),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: _busy ? null : _submit,
                        icon: const Icon(Icons.check_rounded, size: 18),
                        label: Text(
                          _busy ? 'Saving...' : 'Schedule Session',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SubjectOptionRow extends StatelessWidget {
  const _SubjectOptionRow({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

class _PickerTile extends StatelessWidget {
  const _PickerTile({
    required this.label,
    required this.value,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final String value;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Row(
          children: [
            Icon(icon, size: 16, color: AppColors.primary),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF64748B),
                    ),
                  ),
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF1E293B),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniSelectChip extends StatelessWidget {
  const _MiniSelectChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected ? AppColors.primary : const Color(0xFFE2E8F0),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w800,
            color: selected ? Colors.white : const Color(0xFF475569),
          ),
        ),
      ),
    );
  }
}