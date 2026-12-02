import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/time_utils.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../models/task_model.dart';
import '../../../providers/subject_provider.dart';
import '../../../providers/task_provider.dart';
import '../task_utils.dart';
import 'task_form_parts.dart';

const List<int> _quickMinutes = [15, 30, 45, 60, 90, 120, 180];

/// Add / edit task as a bottom sheet. Pass [task] to edit an existing one.
class TaskFormDialog extends StatefulWidget {
  const TaskFormDialog({super.key, this.task});

  final TaskModel? task;

  /// Returns true when the task was saved.
  static Future<bool?> show(BuildContext context, {TaskModel? task}) {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      constraints: const BoxConstraints(maxWidth: 600),
      builder: (_) => TaskFormDialog(task: task),
    );
  }

  @override
  State<TaskFormDialog> createState() => _TaskFormDialogState();
}

class _TaskFormDialogState extends State<TaskFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _customCategoryController;
  late final TextEditingController _estimateController;
  String? _subjectId;
  late TaskCategory _category;
  late TaskPriority _priority;
  late DateTime _deadline;
  bool _busy = false;
  String? _error;

  bool get _isEditing => widget.task != null;

  @override
  void initState() {
    super.initState();
    final t = widget.task;
    final now = DateTime.now();
    _titleController = TextEditingController(text: t?.title ?? '');
    _descriptionController = TextEditingController(text: t?.description ?? '');
    _customCategoryController = TextEditingController(
      text: t?.customCategory ?? '',
    );
    _estimateController = TextEditingController(
      text: (t?.estimatedMinutes ?? 60).toString(),
    );
    _subjectId = t?.subjectId;
    _category = t?.category ?? TaskCategory.assignment;
    _priority = t?.priority ?? TaskPriority.medium;
    _deadline = t?.deadline ?? DateTime(now.year, now.month, now.day, 23, 59);
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _customCategoryController.dispose();
    _estimateController.dispose();
    super.dispose();
  }

  String? _validateTitle(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return 'Title is required';
    if (v.length > 100) return 'Use 100 characters or less';
    return null;
  }

  String? _validateDescription(String? value) {
    if ((value?.trim().length ?? 0) > 1000) {
      return 'Use 1000 characters or less';
    }
    return null;
  }

  String? _validateCustomCategory(String? value) {
    if ((value?.trim().length ?? 0) > 30) return 'Use 30 characters or less';
    return null;
  }

  String? _validateEstimate(String? value) {
    final minutes = int.tryParse(value?.trim() ?? '');
    if (minutes == null) return 'Enter minutes as a whole number';
    if (minutes < 1 || minutes > 1440) return 'Enter 1 to 1440 minutes';
    return null;
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final earliest = DateTime(now.year - 1);
    final picked = await showDatePicker(
      context: context,
      initialDate: _deadline,
      firstDate: _deadline.isBefore(earliest) ? startOfDay(_deadline) : earliest,
      lastDate: DateTime(now.year + 5, 12, 31),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _deadline = DateTime(
        picked.year,
        picked.month,
        picked.day,
        _deadline.hour,
        _deadline.minute,
      );
    });
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_deadline),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _deadline = DateTime(
        _deadline.year,
        _deadline.month,
        _deadline.day,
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

    final provider = context.read<TaskProvider>();
    final draft = TaskModel(
      id: widget.task?.id ?? '',
      title: _titleController.text.trim(),
      description: _descriptionController.text.trim(),
      subjectId: _subjectId,
      category: _category,
      customCategory: _customCategoryController.text.trim(),
      priority: _priority,
      deadline: _deadline,
      estimatedMinutes: int.parse(_estimateController.text.trim()),
      status: widget.task?.status ?? TaskStatus.pending,
      completedAt: widget.task?.completedAt,
    );

    final success = _isEditing
        ? await provider.updateTask(draft)
        : await provider.addTask(draft);

    if (!mounted) return;
    if (success) {
      Navigator.of(context).pop(true);
    } else {
      setState(() {
        _busy = false;
        _error = provider.actionError ?? 'Could not save the task.';
      });
    }
  }

  Widget _header(ThemeData theme) {
    return Padding(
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
              boxShadow: [
                BoxShadow(
                  color: AppColors.primary.withValues(alpha: 0.30),
                  blurRadius: 12,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: Icon(
              _isEditing ? Icons.edit_note_rounded : Icons.add_task_rounded,
              color: Colors.white,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _isEditing ? 'Edit task' : 'Create task',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w900,
                  ),
                ),
                Text(
                  'Subject, priority, deadline and time',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
          IconButton.filledTonal(
            tooltip: 'Close',
            onPressed: _busy ? null : () => Navigator.of(context).pop(false),
            icon: const Icon(Icons.close_rounded),
          ),
        ],
      ),
    );
  }

  Widget _footer(ThemeData theme) {
    return SafeArea(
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
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              ),
              const SizedBox(height: 10),
            ],
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed:
                    _busy ? null : () => Navigator.of(context).pop(false),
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
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                        : const Icon(Icons.check_circle_outline),
                    label: Text(_isEditing ? 'Save changes' : 'Save task'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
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
            // Glowing accent line and drag handle (Stitch design).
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
            _header(theme),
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
                        label: 'Task title',
                        icon: Icons.title,
                        textCapitalization: TextCapitalization.sentences,
                        textInputAction: TextInputAction.next,
                        validator: _validateTitle,
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _descriptionController,
                        minLines: 2,
                        maxLines: 4,
                        textCapitalization: TextCapitalization.sentences,
                        validator: _validateDescription,
                        decoration: const InputDecoration(
                          labelText: 'Description (optional)',
                          alignLabelWithHint: true,
                        ),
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
                      if (subjects.isEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          'You have no subjects yet. Add some from My '
                              'Subjects to link tasks to them.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                      const SizedBox(height: 20),
                      const FormLabel('Priority level'),
                      const SizedBox(height: 8),
                      PriorityPicker(
                        value: _priority,
                        onChanged: (p) => setState(() => _priority = p),
                      ),
                      const SizedBox(height: 20),
                      const FormLabel('Category'),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final c in TaskCategory.values)
                            ChoiceChip(
                              avatar: Icon(categoryIcon(c), size: 16),
                              label: Text(c.label),
                              selected: _category == c,
                              showCheckmark: false,
                              onSelected: (_) =>
                                  setState(() => _category = c),
                            ),
                        ],
                      ),
                      // "Other" opens a field for the student's own name.
                      AnimatedSize(
                        duration: const Duration(milliseconds: 250),
                        curve: Curves.easeOut,
                        alignment: Alignment.topCenter,
                        child: _category == TaskCategory.other
                            ? Padding(
                          padding: const EdgeInsets.only(top: 14),
                          child: AppTextField(
                            controller: _customCategoryController,
                            label: 'Your category (e.g. Presentation)',
                            icon: Icons.edit_outlined,
                            textCapitalization: TextCapitalization.words,
                            textInputAction: TextInputAction.next,
                            validator: _validateCustomCategory,
                          ),
                        )
                            : const SizedBox(width: double.infinity),
                      ),
                      const SizedBox(height: 20),
                      const FormLabel('Due date & time'),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            flex: 3,
                            child: PickerField(
                              icon: Icons.calendar_today_outlined,
                              value:
                              DateFormat('EEE, d MMM y').format(_deadline),
                              onTap: _pickDate,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            flex: 2,
                            child: PickerField(
                              icon: Icons.schedule,
                              value: DateFormat.jm().format(_deadline),
                              onTap: _pickTime,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      const FormLabel('Estimated study time'),
                      const SizedBox(height: 8),
                      AppTextField(
                        controller: _estimateController,
                        label: 'Estimated time (minutes)',
                        icon: Icons.timer_outlined,
                        keyboardType: TextInputType.number,
                        textInputAction: TextInputAction.done,
                        validator: _validateEstimate,
                        onSubmitted: (_) => _submit(),
                      ),
                      const SizedBox(height: 10),
                      ValueListenableBuilder<TextEditingValue>(
                        valueListenable: _estimateController,
                        builder: (context, value, _) {
                          final minutes = int.tryParse(value.text.trim());
                          final sessions = (minutes != null && minutes > 0)
                              ? (minutes / 25).ceil()
                              : null;
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  for (final m in _quickMinutes)
                                    ChoiceChip(
                                      label: Text(formatMinutes(m)),
                                      selected: minutes == m,
                                      showCheckmark: false,
                                      onSelected: (_) =>
                                      _estimateController.text =
                                          m.toString(),
                                    ),
                                ],
                              ),
                              if (sessions != null) ...[
                                const SizedBox(height: 10),
                                Row(
                                  children: [
                                    Icon(
                                      Icons.timer_outlined,
                                      size: 16,
                                      color: scheme.primary,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      '≈ $sessions focus '
                                          '${sessions == 1 ? 'session' : 'sessions'}'
                                          ' of 25 min',
                                      style:
                                      theme.textTheme.labelMedium?.copyWith(
                                        color: scheme.primary,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 12),
                    ],
                  ),
                ),
              ),
            ),
            const Divider(height: 1),
            _footer(theme),
          ],
        ),
      ),
    );
  }
}