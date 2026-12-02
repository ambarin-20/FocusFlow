import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/widgets/max_width_container.dart';
import '../../models/ai_message_model.dart';
import '../../providers/ai_provider.dart';
import '../../providers/exam_provider.dart';
import '../../providers/subject_provider.dart';
import '../../providers/task_provider.dart';
import '../../services/ai_service.dart';

const Map<AiMode, List<String>> _starters = {
  AiMode.suggest: [
    'What should I study first this week?',
    'How do I balance my tasks and exams?',
  ],
  AiMode.revise: [
    'Give me a revision plan for my next exam',
    'How can I remember things longer?',
  ],
  AiMode.explain: [],
  AiMode.practice: [],
};

class AiAssistantScreen extends StatefulWidget {
  const AiAssistantScreen({super.key});

  @override
  State<AiAssistantScreen> createState() => _AiAssistantScreenState();
}

class _AiAssistantScreenState extends State<AiAssistantScreen> {
  final _controller = TextEditingController();
  final _scroll = ScrollController();

  @override
  void dispose() {
    _controller.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _jumpToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    });
  }

  Future<void> _send([String? preset]) async {
    final ai = context.read<AiProvider>();
    final text = (preset ?? _controller.text).trim();
    if (text.isEmpty || ai.isSending) return;
    final studyContext = buildStudyContext(
      subjects: context.read<SubjectProvider>().subjects,
      exams: context.read<ExamProvider>().exams,
      tasks: context.read<TaskProvider>().tasks,
    );
    _controller.clear();
    final future = ai.send(text, studyContext);
    _jumpToEnd();
    await future;
    _jumpToEnd();
  }

  @override
  Widget build(BuildContext context) {
    final ai = context.watch<AiProvider>();
    final theme = Theme.of(context);
    final starters = _starters[ai.mode] ?? const <String>[];

    return MaxWidthContainer(
      maxWidth: 900,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
        child: Column(
          children: [
            Row(
              children: [
                Icon(Icons.auto_awesome_rounded, color: theme.colorScheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'AI Study Assistant',
                    style: theme.textTheme.titleLarge
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
                if (ai.messages.isNotEmpty)
                  TextButton.icon(
                    onPressed: ai.isSending ? null : ai.clear,
                    icon: const Icon(Icons.delete_sweep_outlined, size: 18),
                    label: const Text('Clear'),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 40,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  for (final m in AiMode.values)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        avatar: Icon(m.icon, size: 18),
                        label: Text(m.label),
                        selected: ai.mode == m,
                        onSelected: (_) => ai.setMode(m),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: ai.messages.isEmpty
                  ? _EmptyState(
                hint: ai.mode.hint,
                starters: starters,
                onStarter: _send,
              )
                  : ListView.separated(
                controller: _scroll,
                padding: const EdgeInsets.only(bottom: 8),
                itemCount: ai.messages.length + (ai.isSending ? 1 : 0),
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, i) {
                  if (i >= ai.messages.length) return const _Typing();
                  return _Bubble(message: ai.messages[i]);
                },
              ),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
              decoration: BoxDecoration(
                color: theme.colorScheme.surface,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      enabled: !ai.isSending && !ai.limitReached,
                      minLines: 1,
                      maxLines: 4,
                      maxLength: AiProvider.maxInput,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: InputDecoration(
                        hintText: ai.mode.hint,
                        border: InputBorder.none,
                        counterText: '',
                      ),
                    ),
                  ),
                  IconButton.filled(
                    onPressed: ai.isSending || ai.limitReached ? null : _send,
                    icon: const Icon(Icons.send_rounded),
                    tooltip: 'Send',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Uses your saved subjects, exams and tasks. '
                  '${ai.remaining} questions left this session. AI can make mistakes.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.hint,
    required this.starters,
    required this.onStarter,
  });

  final String hint;
  final List<String> starters;
  final ValueChanged<String> onStarter;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.auto_awesome_outlined,
                size: 48, color: theme.colorScheme.primary),
            const SizedBox(height: 12),
            Text(hint,
                textAlign: TextAlign.center, style: theme.textTheme.bodyLarge),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                for (final s in starters)
                  ActionChip(label: Text(s), onPressed: () => onStarter(s)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.message});
  final AiMessage message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isUser = message.role == AiRole.user;
    final scheme = theme.colorScheme;
    final bg = message.isError
        ? scheme.errorContainer
        : isUser
        ? scheme.primary
        : scheme.surface;
    final fg = message.isError
        ? scheme.onErrorContainer
        : isUser
        ? scheme.onPrimary
        : scheme.onSurface;
    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(18),
          ),
          child: SelectableText(
            message.text,
            style: theme.textTheme.bodyMedium?.copyWith(color: fg, height: 1.4),
          ),
        ),
      ),
    );
  }
}

class _Typing extends StatelessWidget {
  const _Typing();

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(18),
        ),
        child: const SizedBox(
          width: 18,
          height: 18,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      ),
    );
  }
}