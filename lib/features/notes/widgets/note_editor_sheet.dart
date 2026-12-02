import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/snackbars.dart';
import '../../../models/note_model.dart';
import '../../../providers/note_provider.dart';
import '../../../providers/subject_provider.dart';

class NoteEditorSheet extends StatefulWidget {
  const NoteEditorSheet({super.key, this.note});

  final NoteModel? note;

  static Future<bool?> show(BuildContext context, {NoteModel? note}) {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => NoteEditorSheet(note: note),
    );
  }

  @override
  State<NoteEditorSheet> createState() => _NoteEditorSheetState();
}

class _NoteEditorSheetState extends State<NoteEditorSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _contentController;
  final _tagController = TextEditingController();

  late String? _subjectId;
  late bool _isPinned;
  late int _cardColor;
  late List<String> _tags;
  bool _busy = false;
  String? _error;

  bool get _isEditing => widget.note != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.note;
    _titleController = TextEditingController(text: existing?.title ?? '');
    _contentController = TextEditingController(text: existing?.content ?? '');
    _subjectId = existing?.subjectId;
    _isPinned = existing?.isPinned ?? false;
    _cardColor = existing?.cardColor ?? NotePalette.options.first.colorValue;
    _tags = List<String>.from(existing?.tags ?? const []);
  }

  @override
  void dispose() {
    _titleController.dispose();
    _contentController.dispose();
    _tagController.dispose();
    super.dispose();
  }

  void _addTag() {
    final cleaned =
        _tagController.text.trim().replaceAll('#', '').replaceAll(',', '');
    if (cleaned.isEmpty) return;
    if (!_tags.any((t) => t.toLowerCase() == cleaned.toLowerCase()) &&
        _tags.length < 8) {
      setState(() => _tags.add(cleaned));
    }
    _tagController.clear();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();

    setState(() {
      _busy = true;
      _error = null;
    });

    final provider = context.read<NoteProvider>();
    final draft = NoteModel(
      id: widget.note?.id ?? '',
      title: _titleController.text.trim(),
      content: _contentController.text.trim(),
      subjectId: _subjectId,
      tags: _tags,
      isPinned: _isPinned,
      cardColor: _cardColor,
    );

    final ok = _isEditing
        ? await provider.updateNote(draft)
        : await provider.addNote(draft);

    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop(true);
      showAppSnackBar(
        context,
        _isEditing ? 'Note updated' : 'Note saved to your vault',
      );
    } else {
      setState(() {
        _busy = false;
        _error = provider.actionError ?? 'Could not save note.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final subjects = context.watch<SubjectProvider>().subjects;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final sheetTint = Color.lerp(Colors.white, Color(_cardColor), 0.14)!;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: DraggableScrollableSheet(
        initialChildSize: 0.88,
        minChildSize: 0.55,
        maxChildSize: 0.96,
        builder: (context, scrollController) {
          return AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            decoration: BoxDecoration(
              color: sheetTint,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(28),
              ),
            ),
            child: Column(
              children: [
                const SizedBox(height: 10),
                Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFCBD5E1),
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 14, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          _isEditing ? 'Edit Study Note' : 'New Study Note',
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: _isPinned ? 'Pinned' : 'Pin note',
                        onPressed: () => setState(() => _isPinned = !_isPinned),
                        icon: Icon(
                          _isPinned
                              ? Icons.push_pin_rounded
                              : Icons.push_pin_outlined,
                          color: _isPinned
                              ? AppColors.primary
                              : const Color(0xFF64748B),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(false),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: Form(
                    key: _formKey,
                    child: ListView(
                      controller: scrollController,
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                      children: [
                        TextFormField(
                          controller: _titleController,
                          textCapitalization: TextCapitalization.sentences,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                          decoration: const InputDecoration(
                            labelText: 'Note title',
                            hintText: 'e.g., Operating Systems — Deadlock Notes',
                            prefixIcon: Icon(Icons.title_rounded),
                          ),
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? 'Enter a title for this note'
                              : null,
                        ),
                        const SizedBox(height: 14),
                        DropdownButtonFormField<String?>(
                          initialValue: subjects.any((s) => s.id == _subjectId)
                              ? _subjectId
                              : null,
                          decoration: const InputDecoration(
                            labelText: 'Link subject (optional)',
                            prefixIcon: Icon(Icons.menu_book_outlined),
                          ),
                          items: [
                            const DropdownMenuItem<String?>(
                              value: null,
                              child: Text('General / Unassigned'),
                            ),
                            for (final s in subjects)
                              DropdownMenuItem<String?>(
                                value: s.id,
                                child: Text(
                                  s.courseCode.isEmpty
                                      ? s.name
                                      : '${s.courseCode} • ${s.name}',
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                          ],
                          onChanged: (v) => setState(() => _subjectId = v),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            const Text(
                              'Card glow:',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF475569),
                              ),
                            ),
                            const SizedBox(width: 10),
                            for (final option in NotePalette.options) ...[
                              GestureDetector(
                                onTap: () => setState(
                                  () => _cardColor = option.colorValue,
                                ),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 160),
                                  width: 30,
                                  height: 30,
                                  margin: const EdgeInsets.only(right: 8),
                                  decoration: BoxDecoration(
                                    color: option.color,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: _cardColor == option.colorValue
                                          ? const Color(0xFF1E293B)
                                          : Colors.white,
                                      width: _cardColor == option.colorValue
                                          ? 2.5
                                          : 1.5,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: option.color
                                            .withValues(alpha: 0.35),
                                        blurRadius: 8,
                                      ),
                                    ],
                                  ),
                                  child: _cardColor == option.colorValue
                                      ? const Icon(
                                          Icons.check_rounded,
                                          size: 16,
                                          color: Colors.white,
                                        )
                                      : null,
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _tagController,
                                textInputAction: TextInputAction.done,
                                onSubmitted: (_) => _addTag(),
                                decoration: const InputDecoration(
                                  labelText: 'Add tag (e.g. Midterm, Formula)',
                                  prefixIcon: Icon(Icons.tag_rounded),
                                  isDense: true,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            FilledButton.tonal(
                              onPressed: _addTag,
                              child: const Text('Add'),
                            ),
                          ],
                        ),
                        if (_tags.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              for (final tag in _tags)
                                InputChip(
                                  label: Text('#$tag'),
                                  onDeleted: () =>
                                      setState(() => _tags.remove(tag)),
                                ),
                            ],
                          ),
                        ],
                        const SizedBox(height: 14),
                        TextFormField(
                          controller: _contentController,
                          minLines: 8,
                          maxLines: 16,
                          textCapitalization: TextCapitalization.sentences,
                          decoration: const InputDecoration(
                            labelText: 'Lecture notes, formulas, or key points',
                            alignLabelWithHint: true,
                          ),
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? 'Write some content for your note'
                              : null,
                        ),
                        if (_error != null) ...[
                          const SizedBox(height: 10),
                          Text(
                            _error!,
                            style: TextStyle(color: theme.colorScheme.error),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                SafeArea(
                  top: false,
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.85),
                      border: const Border(
                        top: BorderSide(color: Color(0xFFE2E8F0)),
                      ),
                    ),
                    child: Row(
                      children: [
                        ValueListenableBuilder<TextEditingValue>(
                          valueListenable: _contentController,
                          builder: (context, val, child) {
                            final words = val.text.trim().isEmpty
                                ? 0
                                : val.text.trim().split(RegExp(r'\s+')).length;
                            return Text(
                              '$words words',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF64748B),
                              ),
                            );
                          },
                        ),
                        const Spacer(),
                        TextButton(
                          onPressed: _busy
                              ? null
                              : () => Navigator.of(context).pop(false),
                          child: const Text('Cancel'),
                        ),
                        const SizedBox(width: 8),
                        FilledButton.icon(
                          onPressed: _busy ? null : _save,
                          icon: const Icon(Icons.check_rounded),
                          label: Text(_busy ? 'Saving...' : 'Save Note'),
                        ),
                      ],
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
}
