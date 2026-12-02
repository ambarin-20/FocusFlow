import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/subject_colors.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/hover_scale.dart';
import '../../../models/subject_model.dart';
import '../../../providers/subject_provider.dart';

/// Add / edit dialog. Pass [subject] to edit an existing one.
class SubjectFormDialog extends StatefulWidget {
  const SubjectFormDialog({super.key, this.subject});

  final SubjectModel? subject;

  /// Returns true when the subject was saved.
  static Future<bool?> show(BuildContext context, {SubjectModel? subject}) {
    return showDialog<bool>(
      context: context,
      builder: (_) => SubjectFormDialog(subject: subject),
    );
  }

  @override
  State<SubjectFormDialog> createState() => _SubjectFormDialogState();
}

class _SubjectFormDialogState extends State<SubjectFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _codeController;
  late final TextEditingController _teacherController;
  late final TextEditingController _creditController;
  late final TextEditingController _targetController;
  late final TextEditingController _weeklyController;
  late Color _color;
  bool _busy = false;
  String? _error;

  bool get _isEditing => widget.subject != null;

  @override
  void initState() {
    super.initState();
    final s = widget.subject;
    _nameController = TextEditingController(text: s?.name ?? '');
    _codeController = TextEditingController(text: s?.courseCode ?? '');
    _teacherController = TextEditingController(text: s?.teacher ?? '');
    _creditController = TextEditingController(text: s?.creditText ?? '3');
    _targetController = TextEditingController(text: s?.targetHoursText ?? '30');
    _weeklyController =
        TextEditingController(text: s?.weeklyTargetHoursText ?? '5');
    _color = s?.colorValue ?? subjectColors.first;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _codeController.dispose();
    _teacherController.dispose();
    _creditController.dispose();
    _targetController.dispose();
    _weeklyController.dispose();
    super.dispose();
  }

  String? _validateName(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return 'Subject name is required';
    if (v.length > 60) return 'Use 60 characters or less';
    final exists = context.read<SubjectProvider>().nameExists(
      v,
      exceptId: widget.subject?.id,
    );
    if (exists) return 'You already have a subject with this name';
    return null;
  }

  String? _validateCode(String? value) {
    if ((value?.trim().length ?? 0) > 20) return 'Use 20 characters or less';
    return null;
  }

  String? _validateTeacher(String? value) {
    if ((value?.trim().length ?? 0) > 60) return 'Use 60 characters or less';
    return null;
  }

  String? _validateNumber(
      String? value, {
        required String label,
        required double max,
      }) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return '$label is required';
    final number = double.tryParse(text);
    if (number == null) return 'Enter a valid number';
    if (number < 0) return '$label cannot be negative';
    if (number > max) return '$label must be $max or less';
    return null;
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });

    final provider = context.read<SubjectProvider>();
    final credit = double.parse(_creditController.text.trim());
    final target = double.parse(_targetController.text.trim());
    final weekly = double.parse(_weeklyController.text.trim());

    final success = _isEditing
        ? await provider.updateSubject(
      id: widget.subject!.id,
      name: _nameController.text,
      courseCode: _codeController.text,
      teacher: _teacherController.text,
      credit: credit,
      color: _color,
      targetHours: target,
      weeklyTargetHours: weekly,
    )
        : await provider.addSubject(
      name: _nameController.text,
      courseCode: _codeController.text,
      teacher: _teacherController.text,
      credit: credit,
      color: _color,
      targetHours: target,
      weeklyTargetHours: weekly,
    );

    if (!mounted) return;
    if (success) {
      Navigator.of(context).pop(true);
    } else {
      setState(() {
        _busy = false;
        _error = provider.actionError ?? 'Could not save the subject.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AlertDialog(
      title: Text(_isEditing ? 'Edit subject' : 'Add subject'),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 4),
                AppTextField(
                  controller: _nameController,
                  label: 'Subject name',
                  icon: Icons.menu_book_outlined,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  validator: _validateName,
                ),
                const SizedBox(height: 16),
                AppTextField(
                  controller: _codeController,
                  label: 'Course code (optional)',
                  icon: Icons.tag,
                  textCapitalization: TextCapitalization.characters,
                  textInputAction: TextInputAction.next,
                  validator: _validateCode,
                ),
                const SizedBox(height: 16),
                AppTextField(
                  controller: _teacherController,
                  label: 'Teacher (optional)',
                  icon: Icons.person_outline,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  validator: _validateTeacher,
                ),
                const SizedBox(height: 16),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: AppTextField(
                        controller: _creditController,
                        label: 'Credit',
                        icon: Icons.school_outlined,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        textInputAction: TextInputAction.next,
                        validator: (v) =>
                            _validateNumber(v, label: 'Credit', max: 20),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: AppTextField(
                        controller: _weeklyController,
                        label: 'Weekly target (h)',
                        icon: Icons.date_range_outlined,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        textInputAction: TextInputAction.next,
                        validator: (v) => _validateNumber(
                          v,
                          label: 'Weekly target',
                          max: 168,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                AppTextField(
                  controller: _targetController,
                  label: 'Total target hours',
                  icon: Icons.flag_outlined,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  textInputAction: TextInputAction.done,
                  validator: (v) => _validateNumber(
                    v,
                    label: 'Total target hours',
                    max: 1000,
                  ),
                  onSubmitted: (_) => _submit(),
                ),
                const SizedBox(height: 20),
                Text('Color', style: theme.textTheme.labelLarge),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    for (final c in subjectColors)
                      _ColorDot(
                        color: c,
                        selected: c.toARGB32() == _color.toARGB32(),
                        onTap: () => setState(() => _color = c),
                      ),
                  ],
                ),
                if (_error != null) ...[
                  const SizedBox(height: 16),
                  Text(
                    _error!,
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _busy ? null : _submit,
          child: _busy
              ? const SizedBox(
            height: 18,
            width: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
              : Text(_isEditing ? 'Save changes' : 'Add subject'),
        ),
      ],
    );
  }
}

class _ColorDot extends StatelessWidget {
  const _ColorDot({
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return HoverScale(
      scale: 1.12,
      child: GestureDetector(
        onTap: onTap,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              border: Border.all(
                color: selected
                    ? Theme.of(context).colorScheme.onSurface
                    : Colors.transparent,
                width: 3,
              ),
              boxShadow: selected
                  ? [
                BoxShadow(
                  color: color.withValues(alpha: 0.5),
                  blurRadius: 10,
                ),
              ]
                  : null,
            ),
            child: selected
                ? const Icon(Icons.check, color: Colors.white, size: 20)
                : null,
          ),
        ),
      ),
    );
  }
}