import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/routes/app_routes.dart';
import '../../../core/utils/snackbars.dart';
import '../../../models/mistake_model.dart';
import '../../../models/study_circle_model.dart';
import '../../../models/subject_model.dart';
import '../../../providers/mistake_provider.dart';
import '../../../providers/study_circle_provider.dart';

class AskInCircleSheet extends StatefulWidget {
  const AskInCircleSheet({
    super.key,
    required this.mistake,
    this.subject,
  });

  final MistakeModel mistake;
  final SubjectModel? subject;

  static Future<void> show(
    BuildContext context, {
    required MistakeModel mistake,
    SubjectModel? subject,
  }) {
    final circles = context.read<StudyCircleProvider>().myCircles;
    if (circles.isEmpty) {
      return showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('No Study Circle Joined'),
          content: const Text(
            'Join or create a Study Circle first so you can post this mistake as a problem and get help from peers.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF1D3E5E),
              ),
              onPressed: () {
                Navigator.of(ctx).pop();
                context.go(AppRoutes.studyCircles);
              },
              icon: const Icon(Icons.groups_rounded, size: 18),
              label: const Text('Open Study Circles'),
            ),
          ],
        ),
      );
    }

    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AskInCircleSheet(mistake: mistake, subject: subject),
    );
  }

  @override
  State<AskInCircleSheet> createState() => _AskInCircleSheetState();
}

class _AskInCircleSheetState extends State<AskInCircleSheet> {
  late final TextEditingController _messageCtrl;
  String? _selectedCircleId;
  bool _posting = false;

  @override
  void initState() {
    super.initState();
    final circles = context.read<StudyCircleProvider>().myCircles;
    if (circles.isNotEmpty) {
      _selectedCircleId = circles.first.id;
    }

    final m = widget.mistake;
    final buffer = StringBuffer(m.question.trim());
    if (m.wrongAttempt.trim().isNotEmpty) {
      buffer.write('\n\nMy attempt / confusion:\n${m.wrongAttempt.trim()}');
    }
    _messageCtrl = TextEditingController(text: buffer.toString());
  }

  @override
  void dispose() {
    _messageCtrl.dispose();
    super.dispose();
  }

  Future<void> _postProblem() async {
    final circleId = _selectedCircleId;
    if (circleId == null || _posting) return;
    final text = _messageCtrl.text.trim();
    if (text.isEmpty) {
      showAppSnackBar(
        context,
        'Please enter your question first.',
        isError: true,
      );
      return;
    }

    setState(() => _posting = true);
    try {
      final mistakeProvider = context.read<MistakeProvider>();
      final circleProvider = context.read<StudyCircleProvider>();
      final m = widget.mistake;
      final subName = widget.subject?.name ?? '';

      final materializedFiles =
          await mistakeProvider.materializeAttachmentsForShare(m);

      final tag = subName.isNotEmpty
          ? subName
          : (m.chapter.isNotEmpty ? m.chapter : m.reason.label);

      final noteTitle = m.chapter.isNotEmpty
          ? (subName.isNotEmpty ? '$subName • ${m.chapter}' : m.chapter)
          : '';

      final ok = await circleProvider.sendMessage(
        circleId: circleId,
        text: text,
        type: 'problem',
        tag: tag,
        noteTitle: noteTitle,
        noteContent: m.keyTakeaway.trim(),
        imageBase64List: m.imageBase64List,
        attachments: materializedFiles,
      );

      if (!mounted) return;
      if (ok) {
        final router = GoRouter.of(context);
        Navigator.of(context).pop();
        showAppSnackBar(context, 'Posted as a Problem in Study Circle!');
        router.go('${AppRoutes.studyCircles}/$circleId');
      } else {
        showAppSnackBar(
          context,
          circleProvider.actionError ?? 'Could not post to Study Circle.',
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _posting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final circles = context.watch<StudyCircleProvider>().myCircles;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final m = widget.mistake;
    final attachmentParts = <String>[
      if (m.hasImage)
        '${m.imageBase64List.length} ${m.imageBase64List.length == 1 ? 'photo' : 'photos'}',
      if (m.hasAttachments)
        '${m.attachments.length} ${m.attachments.length == 1 ? 'file' : 'files'}',
    ];

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: EdgeInsets.fromLTRB(20, 14, 20, 20 + bottomInset),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFCBD5E1),
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: const Color(0xFFDCFCE7),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.groups_rounded,
                      color: Color(0xFF15803D),
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Ask in Study Circle',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w900,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                        Text(
                          'Post directly to group chat as a Problem (+50 pts bounty)',
                          style: TextStyle(
                            fontSize: 12,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const Text(
                'Choose Study Circle',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF334155),
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final StudyCircleModel c in circles)
                    ChoiceChip(
                      selected: _selectedCircleId == c.id,
                      showCheckmark: false,
                      avatar: Icon(
                        c.badgeIcon,
                        size: 15,
                        color: _selectedCircleId == c.id
                            ? Colors.white
                            : const Color(0xFF1D3E5E),
                      ),
                      label: Text(
                        c.name,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: _selectedCircleId == c.id
                              ? Colors.white
                              : const Color(0xFF1E293B),
                        ),
                      ),
                      selectedColor: const Color(0xFF1D3E5E),
                      backgroundColor: const Color(0xFFF1F5F9),
                      onSelected: (_) =>
                          setState(() => _selectedCircleId = c.id),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _messageCtrl,
                maxLines: 5,
                decoration: InputDecoration(
                  labelText: 'Problem Description',
                  hintText: 'Explain what you need help with...',
                  filled: true,
                  fillColor: const Color(0xFFF8FAFC),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
              if (attachmentParts.isNotEmpty) ...[
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEFF6FF),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFBFDBFE)),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.attachment_rounded,
                        size: 18,
                        color: Color(0xFF2563EB),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${attachmentParts.join(' & ')} from this mistake will be included automatically.',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF1D4ED8),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF16A34A),
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  onPressed: _posting ? null : _postProblem,
                  icon: _posting
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.send_rounded, size: 18),
                  label: const Text(
                    'Post Problem to Circle',
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}