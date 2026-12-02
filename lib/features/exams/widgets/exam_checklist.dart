import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/utils/snackbars.dart';
import '../../../models/exam_model.dart';
import '../../../providers/exam_provider.dart';

/// Topics and the preparation checklist of one exam. Every tick is saved to
/// Firestore, and the exam's progress is calculated from the checklist.
class ExamChecklist extends StatefulWidget {
  const ExamChecklist({super.key, required this.exam});

  final ExamModel exam;

  @override
  State<ExamChecklist> createState() => _ExamChecklistState();
}

class _ExamChecklistState extends State<ExamChecklist> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    final text = _controller.text.trim();
    if (text.isEmpty) return;
    if (text.length > 100) {
      showAppSnackBar(context, 'Use 100 characters or less', isError: true);
      return;
    }
    final provider = context.read<ExamProvider>();
    final ok = await provider.addChecklistItem(widget.exam.id, text);
    if (!mounted) return;
    if (ok) {
      _controller.clear();
    } else {
      showAppSnackBar(
        context,
        provider.actionError ?? 'Could not add the step.',
        isError: true,
      );
    }
  }

  Future<void> _toggle(String itemId) async {
    final provider = context.read<ExamProvider>();
    final ok = await provider.toggleChecklistItem(widget.exam.id, itemId);
    if (!mounted || ok) return;
    showAppSnackBar(
      context,
      provider.actionError ?? 'Could not update the step.',
      isError: true,
    );
  }

  Future<void> _remove(String itemId) async {
    final provider = context.read<ExamProvider>();
    final ok = await provider.removeChecklistItem(widget.exam.id, itemId);
    if (!mounted || ok) return;
    showAppSnackBar(
      context,
      provider.actionError ?? 'Could not remove the step.',
      isError: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final exam = widget.exam;

    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Divider(height: 1),
          const SizedBox(height: 12),
          if (exam.topics.isNotEmpty) ...[
            Text(
              'Important topics',
              style: theme.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final topic in exam.topics)
                  Chip(
                    label: Text(topic),
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
            const SizedBox(height: 14),
          ],
          Text(
            'Preparation checklist',
            style: theme.textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          if (exam.checklist.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'No steps yet. Add steps to track your preparation.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          for (final item in exam.checklist)
            Row(
              children: [
                Checkbox(
                  value: item.done,
                  onChanged: (_) => _toggle(item.id),
                ),
                Expanded(
                  child: Text(
                    item.text,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      decoration: item.done ? TextDecoration.lineThrough : null,
                      color: item.done
                          ? theme.colorScheme.onSurfaceVariant
                          : null,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Remove step',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.close_rounded, size: 18),
                  onPressed: () => _remove(item.id),
                ),
              ],
            ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _controller,
                  textCapitalization: TextCapitalization.sentences,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _add(),
                  decoration: const InputDecoration(
                    hintText: 'Add a step, e.g. Solve past papers',
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                tooltip: 'Add step',
                onPressed: _add,
                icon: const Icon(Icons.add_rounded),
              ),
            ],
          ),
        ],
      ),
    );
  }
}