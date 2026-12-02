import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/time_utils.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../models/exam_model.dart';
import '../../../providers/exam_provider.dart';
import '../../../providers/subject_provider.dart';
import '../../tasks/widgets/task_form_parts.dart';

/// Add / edit exam as a bottom sheet. Pass [exam] to edit an existing one.
class ExamFormDialog extends StatefulWidget {
  const ExamFormDialog({super.key, this.exam});

  final ExamModel? exam;

  /// Returns true when the exam was saved.
  static Future<bool?> show(BuildContext context, {ExamModel? exam}) {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      constraints: const BoxConstraints(maxWidth: 600),
      builder: (_) => ExamFormDialog(exam: exam),
    );
  }

  @override
  State<ExamFormDialog> createState() => _ExamFormDialogState();
}

class _ExamFormDialogState extends State<ExamFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _locationController;
  late final TextEditingController _topicsController;
  String? _subjectId;
  late DateTime _examDate;
  bool _busy = false;
  String? _error;

  bool get _isEditing => widget.exam != null;

  @override
  void initState() {
    super.initState();
    final e = widget.exam;
    final now = DateTime.now();
    _titleController = TextEditingController(text: e?.title ?? '');
    _locationController = TextEditingController(text: e?.location ?? '');
    _topicsController = TextEditingController(text: e?.topics.join(', ') ?? '');
    _subjectId = e?.subjectId;
    _examDate = e?.examDate ?? DateTime(now.year, now.month, now.day + 1, 9, 0);
  }

  @override
  void dispose() {
    _titleController.dispose();
    _locationController.dispose();
    _topicsController.dispose();
    super.dispose();
  }

  List<String> _parseTopics() => _topicsController.text
      .split(',')
      .map((t) => t.trim())
      .where((t) => t.isNotEmpty)
      .toList();

  String? _validateTitle(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return 'Title is required';
    if (v.length > 100) return 'Use 100 characters or less';
    return null;
  }

  String? _validateLocation(String? value) {
    if ((value?.trim().length ?? 0) > 100) return 'Use 100 characters or less';
    return null;
  }

  String? _validateTopics(String? value) {
    final topics = _parseTopics();
    if (topics.length > 30) return 'Use up to 30 topics';
    if (topics.any((t) => t.length > 60)) {
      return 'Each topic can have up to 60 characters';
    }
    return null;
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final earliest = DateTime(now.year - 1);
    final picked = await showDatePicker(
      context: context,
      initialDate: _examDate,
      firstDate: _examDate.isBefore(earliest) ? startOfDay(_examDate) : earliest,
      lastDate: DateTime(now.year + 5, 12, 31),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _examDate = DateTime(
        picked.year,
        picked.month,
        picked.day,
        _examDate.hour,
        _examDate.minute,
      );
    });
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_examDate),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _examDate = DateTime(
        _examDate.year,
        _examDate.month,
        _examDate.day,
        picked.hour,
        picked.minute,
      );
    });
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });

    final provider = context.read<ExamProvider>();
    final draft = ExamModel(
      id: widget.exam?.id ?? '',
      title: _titleController.text.trim(),
      subjectId: _subjectId,
      examDate: _examDate,
      location: _locationController.text.trim(),
      topics: _parseTopics(),
      checklist: widget.exam?.checklist ?? const [],
    );

    final success = _isEditing
        ? await provider.updateExam(draft)
        : await provider.addExam(draft);

    if (!mounted) return;
    if (success) {
      Navigator.of(context).pop(true);
    } else {
      setState(() {
        _busy = false;
        _error = provider.actionError ?? 'Could not save the exam.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final subjects = context.watch<SubjectProvider>().subjects;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Material(
        color: scheme.surface,
        elevation: 12,
        shadowColor: AppColors.primary.withValues(alpha: 0.4),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              height: 2,
              margin: const EdgeInsets.symmetric(horizontal: 48),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Colors.transparent,
                    AppColors.secondary,
                    Colors.transparent,
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 10, bottom: 4),
              child: Container(
                width: 52,
                height: 5,
                decoration: BoxDecoration(
                  color: scheme.outlineVariant,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 12, 12),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [AppColors.primary, AppColors.secondary],
                      ),
                    ),
                    child: const Icon(
                      Icons.event_note_rounded,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _isEditing ? 'Edit exam' : 'Add exam',
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        Text(
                          'Date, subject and important topics',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  IconButton.filledTonal(
                    tooltip: 'Close',
                    onPressed:
                    _busy ? null : () => Navigator.of(context).pop(false),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      AppTextField(
                        controller: _titleController,
                        label: 'Exam title (e.g. Midterm)',
                        icon: Icons.title,
                        textCapitalization: TextCapitalization.sentences,
                        textInputAction: TextInputAction.next,
                        validator: _validateTitle,
                      ),
                      const SizedBox(height: 20),
                      FormLabel(
                        'Select subject',
                        note: '${subjects.length} '
                            '${subjects.length == 1 ? 'course' : 'courses'}',
                      ),
                      const SizedBox(height: 8),
                      SubjectPicker(
                        subjects: subjects,
                        selectedId: _subjectId,
                        onChanged: (id) => setState(() => _subjectId = id),
                      ),
                      const SizedBox(height: 20),
                      const FormLabel('Exam date & time'),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            flex: 3,
                            child: PickerField(
                              icon: Icons.calendar_today_outlined,
                              value:
                              DateFormat('EEE, d MMM y').format(_examDate),
                              onTap: _pickDate,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            flex: 2,
                            child: PickerField(
                              icon: Icons.schedule,
                              value: DateFormat.jm().format(_examDate),
                              onTap: _pickTime,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      AppTextField(
                        controller: _locationController,
                        label: 'Room / location (optional)',
                        icon: Icons.place_outlined,
                        textCapitalization: TextCapitalization.words,
                        textInputAction: TextInputAction.next,
                        validator: _validateLocation,
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _topicsController,
                        minLines: 2,
                        maxLines: 4,
                        textCapitalization: TextCapitalization.sentences,
                        validator: _validateTopics,
                        decoration: const InputDecoration(
                          labelText: 'Important topics (comma separated)',
                          alignLabelWithHint: true,
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                  ),
                ),
              ),
            ),
            const Divider(height: 1),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_error != null) ...[
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          _error!,
                          style: TextStyle(color: scheme.error),
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: _busy
                                ? null
                                : () => Navigator.of(context).pop(false),
                            child: const Text('Cancel'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          flex: 2,
                          child: FilledButton.icon(
                            onPressed: _busy ? null : _submit,
                            icon: _busy
                                ? const SizedBox(
                              height: 18,
                              width: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                              ),
                            )
                                : const Icon(Icons.check_circle_outline),
                            label: Text(
                              _isEditing ? 'Save changes' : 'Save exam',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}