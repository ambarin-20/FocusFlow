import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/time_utils.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../models/reminder_model.dart';
import '../../../providers/reminder_provider.dart';
import '../../tasks/widgets/task_form_parts.dart';

/// Add / edit reminder as a bottom sheet. Pass [reminder] to edit one.
/// [initialCategory] and [initialRepeat] pre-fill a new reminder (used by the
/// quick actions).
class ReminderFormSheet extends StatefulWidget {
  const ReminderFormSheet({
    super.key,
    this.reminder,
    this.initialCategory = ReminderCategory.personal,
    this.initialRepeat = ReminderRepeat.none,
  });

  final ReminderModel? reminder;
  final ReminderCategory initialCategory;
  final ReminderRepeat initialRepeat;

  /// Returns true when the reminder was saved.
  static Future<bool?> show(
      BuildContext context, {
        ReminderModel? reminder,
        ReminderCategory initialCategory = ReminderCategory.personal,
        ReminderRepeat initialRepeat = ReminderRepeat.none,
      }) {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      constraints: const BoxConstraints(maxWidth: 600),
      builder: (_) => ReminderFormSheet(
        reminder: reminder,
        initialCategory: initialCategory,
        initialRepeat: initialRepeat,
      ),
    );
  }

  @override
  State<ReminderFormSheet> createState() => _ReminderFormSheetState();
}

class _ReminderFormSheetState extends State<ReminderFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _noteController;
  late DateTime _remindAt;
  late ReminderRepeat _repeat;
  late ReminderCategory _category;
  bool _busy = false;
  String? _error;

  bool get _isEditing => widget.reminder != null;

  @override
  void initState() {
    super.initState();
    final r = widget.reminder;
    final now = DateTime.now();
    _titleController = TextEditingController(text: r?.title ?? '');
    _noteController = TextEditingController(text: r?.note ?? '');
    _remindAt =
        r?.remindAt ?? DateTime(now.year, now.month, now.day, now.hour + 1);
    _repeat = r?.repeat ?? widget.initialRepeat;
    _category = r?.category ?? widget.initialCategory;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  String? _validateTitle(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return 'Title is required';
    if (v.length > 100) return 'Use 100 characters or less';
    return null;
  }

  String? _validateNote(String? value) {
    if ((value?.trim().length ?? 0) > 500) return 'Use 500 characters or less';
    return null;
  }

  Future<void> _pickDate() async {
    final today = startOfDay(DateTime.now());
    final picked = await showDatePicker(
      context: context,
      initialDate: _remindAt,
      firstDate: _remindAt.isBefore(today) ? startOfDay(_remindAt) : today,
      lastDate: DateTime(today.year + 5, 12, 31),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _remindAt = DateTime(
        picked.year,
        picked.month,
        picked.day,
        _remindAt.hour,
        _remindAt.minute,
      );
    });
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_remindAt),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _remindAt = DateTime(
        _remindAt.year,
        _remindAt.month,
        _remindAt.day,
        picked.hour,
        picked.minute,
      );
    });
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    final timeChanged = widget.reminder?.remindAt != _remindAt;
    if (timeChanged && !_remindAt.isAfter(DateTime.now())) {
      setState(() => _error = 'Pick a time in the future.');
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });

    final provider = context.read<ReminderProvider>();
    final draft = ReminderModel(
      id: widget.reminder?.id ?? '',
      title: _titleController.text.trim(),
      note: _noteController.text.trim(),
      category: _category,
      remindAt: _remindAt,
      repeat: _repeat,
      isDone: widget.reminder?.isDone ?? false,
    );

    final success = _isEditing
        ? await provider.update(draft)
        : await provider.add(draft);

    if (!mounted) return;
    if (success) {
      Navigator.of(context).pop(true);
    } else {
      setState(() {
        _busy = false;
        _error = provider.actionError ?? 'Could not save the reminder.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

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
                      Icons.notifications_active_rounded,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _isEditing ? 'Edit reminder' : 'New reminder',
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        Text(
                          'What to remember, and when',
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
                        label: 'Reminder title',
                        icon: Icons.title,
                        textCapitalization: TextCapitalization.sentences,
                        textInputAction: TextInputAction.next,
                        validator: _validateTitle,
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _noteController,
                        minLines: 2,
                        maxLines: 4,
                        textCapitalization: TextCapitalization.sentences,
                        validator: _validateNote,
                        decoration: const InputDecoration(
                          labelText: 'Note (optional)',
                          alignLabelWithHint: true,
                        ),
                      ),
                      const SizedBox(height: 20),
                      const FormLabel('Type'),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final c in ReminderCategory.values)
                            ChoiceChip(
                              avatar: Icon(
                                c == ReminderCategory.study
                                    ? Icons.menu_book_rounded
                                    : Icons.star_rounded,
                                size: 18,
                              ),
                              label: Text(c.label),
                              selected: _category == c,
                              showCheckmark: false,
                              onSelected: (_) => setState(() => _category = c),
                            ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      const FormLabel('Date & time'),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            flex: 3,
                            child: PickerField(
                              icon: Icons.calendar_today_outlined,
                              value:
                              DateFormat('EEE, d MMM y').format(_remindAt),
                              onTap: _pickDate,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            flex: 2,
                            child: PickerField(
                              icon: Icons.schedule,
                              value: DateFormat.jm().format(_remindAt),
                              onTap: _pickTime,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      const FormLabel('Repeat'),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final r in ReminderRepeat.values)
                            ChoiceChip(
                              label: Text(r.label),
                              selected: _repeat == r,
                              showCheckmark: false,
                              onSelected: (_) => setState(() => _repeat = r),
                            ),
                        ],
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
                              _isEditing ? 'Save changes' : 'Save reminder',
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