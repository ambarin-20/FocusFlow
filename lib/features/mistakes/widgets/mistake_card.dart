import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../core/utils/attachment_downloader.dart';
import '../../../core/utils/snackbars.dart';
import '../../../core/widgets/glow_tilt_card.dart';
import '../../../models/mistake_model.dart';
import '../../../models/study_circle_model.dart';
import '../../../models/subject_model.dart';
import '../../../providers/mistake_provider.dart';

class MistakeCard extends StatefulWidget {
  const MistakeCard({
    super.key,
    required this.mistake,
    this.subject,
    required this.hideSolution,
    required this.onCycleStatus,
    required this.onAskInCircle,
    required this.onEdit,
    required this.onDelete,
  });

  final MistakeModel mistake;
  final SubjectModel? subject;
  final bool hideSolution;
  final VoidCallback onCycleStatus;
  final VoidCallback onAskInCircle;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  State<MistakeCard> createState() => _MistakeCardState();
}

class _MistakeCardState extends State<MistakeCard> {
  bool _revealedLocally = false;

  @override
  void didUpdateWidget(covariant MistakeCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.hideSolution && oldWidget.hideSolution) {
      _revealedLocally = false;
    }
  }

  void _showFullImage(BuildContext context, String b64) {
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.black,
        insetPadding: const EdgeInsets.all(12),
        child: Stack(
          children: [
            InteractiveViewer(
              child: Center(
                child: Image.memory(
                  base64Decode(b64),
                  fit: BoxFit.contain,
                  errorBuilder: (_, _, _) => const Icon(
                    Icons.broken_image_rounded,
                    color: Colors.white,
                    size: 48,
                  ),
                ),
              ),
            ),
            Positioned(
              top: 8,
              right: 8,
              child: IconButton.filled(
                style: IconButton.styleFrom(backgroundColor: Colors.black54),
                onPressed: () => Navigator.of(ctx).pop(),
                icon: const Icon(Icons.close_rounded, color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _downloadAttachment(
    BuildContext context,
    CircleAttachment att,
  ) async {
    try {
      final provider = context.read<MistakeProvider>();
      if (att.isChunked && context.mounted) {
        showAppSnackBar(
          context,
          'Downloading ${att.name} (${att.formattedSize})...',
        );
      }
      final bytes = await provider.loadAttachmentBytes(
        mistakeId: widget.mistake.id,
        attachment: att,
      );
      final saved = await saveOrDownloadAttachment(
        bytes: bytes,
        fileName: att.name,
        extension: att.extension,
      );
      if (context.mounted) {
        showAppSnackBar(
          context,
          saved != null ? 'Saved ${att.name}' : 'Downloaded ${att.name}',
        );
      }
    } catch (_) {
      if (context.mounted) {
        showAppSnackBar(
          context,
          'Could not download ${att.name}',
          isError: true,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.mistake;
    final sub = widget.subject;
    final subColor = sub?.colorValue ?? const Color(0xFF475569);
    final isSolutionHidden = widget.hideSolution && !_revealedLocally;
    final hasSolutionBlock =
        m.correctSolution.isNotEmpty || m.keyTakeaway.isNotEmpty;

    return GlowTiltCard(
      radius: 22,
      padding: const EdgeInsets.all(16),
      tiltIntensity: 0.12,
      borderColor: m.status == MistakeStatus.mastered
          ? const Color(0xFF86EFAC)
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top badges row
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: subColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: subColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      sub?.name ?? 'General',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: subColor,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: m.reason.bgColor,
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(m.reason.icon, size: 12, color: m.reason.color),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          m.reason.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            color: m.reason.color,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 6),
              InkWell(
                onTap: widget.onCycleStatus,
                borderRadius: BorderRadius.circular(99),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: m.status.bgColor,
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(m.status.icon, size: 12, color: m.status.color),
                      const SizedBox(width: 4),
                      Text(
                        m.status.label,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          color: m.status.color,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 10),

          // Question title
          Text(
            m.question,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w900,
              color: Color(0xFF0F172A),
              height: 1.35,
            ),
          ),

          if (m.chapter.isNotEmpty || m.updatedAt != null) ...[
            const SizedBox(height: 4),
            Row(
              children: [
                if (m.chapter.isNotEmpty) ...[
                  const Icon(
                    Icons.bookmark_border_rounded,
                    size: 13,
                    color: Color(0xFF64748B),
                  ),
                  const SizedBox(width: 3),
                  Text(
                    m.chapter,
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF64748B),
                    ),
                  ),
                  const SizedBox(width: 10),
                ],
                if (m.updatedAt != null)
                  Text(
                    DateFormat('MMM d, y').format(m.updatedAt!),
                    style: const TextStyle(
                      fontSize: 11,
                      color: Color(0xFF94A3B8),
                    ),
                  ),
              ],
            ),
          ],

          // Attached Images (1 or Multiple Grid)
          if (m.hasImage) ...[
            const SizedBox(height: 10),
            if (m.imageBase64List.length == 1)
              GestureDetector(
                onTap: () =>
                    _showFullImage(context, m.imageBase64List.first),
                child: Stack(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: Image.memory(
                        base64Decode(m.imageBase64List.first),
                        height: 160,
                        width: double.infinity,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => const SizedBox.shrink(),
                      ),
                    ),
                    Positioned(
                      bottom: 8,
                      right: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black54,
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.zoom_in_rounded,
                              size: 13,
                              color: Colors.white,
                            ),
                            SizedBox(width: 3),
                            Text(
                              'Tap to zoom',
                              style: TextStyle(
                                fontSize: 10.5,
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              )
            else
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: m.imageBase64List.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: 8,
                  mainAxisSpacing: 8,
                  childAspectRatio: 1.15,
                ),
                itemBuilder: (context, idx) {
                  final img = m.imageBase64List[idx];
                  return GestureDetector(
                    onTap: () => _showFullImage(context, img),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.memory(
                        base64Decode(img),
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => const SizedBox.shrink(),
                      ),
                    ),
                  );
                },
              ),
          ],

          // Attached Files
          if (m.hasAttachments) ...[
            const SizedBox(height: 10),
            for (final att in m.attachments)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: InkWell(
                  onTap: () => _downloadAttachment(context, att),
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFCBD5E1)),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.attach_file_rounded,
                          size: 18,
                          color: Color(0xFF1D3E5E),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                att.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF0F172A),
                                ),
                              ),
                              Text(
                                att.formattedSize,
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: Color(0xFF64748B),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Icon(
                          Icons.download_rounded,
                          size: 18,
                          color: Color(0xFF2563EB),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],

          // My Mistake box
          if (m.wrongAttempt.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF2F2),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFFECACA)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(
                        Icons.close_rounded,
                        size: 14,
                        color: Color(0xFFDC2626),
                      ),
                      SizedBox(width: 5),
                      Text(
                        'My Mistake',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFFB91C1C),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    m.wrongAttempt,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: Color(0xFF7F1D1D),
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          ],

          // Correct Solution & Takeaway (or Self-Test hidden card)
          if (hasSolutionBlock) ...[
            const SizedBox(height: 8),
            if (isSolutionHidden)
              InkWell(
                onTap: () => setState(() => _revealedLocally = true),
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 14,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEFF6FF),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFBFDBFE)),
                  ),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.visibility_rounded,
                        size: 17,
                        color: Color(0xFF2563EB),
                      ),
                      SizedBox(width: 8),
                      Text(
                        'Self-Test Mode: Tap to reveal solution',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF1D4ED8),
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else ...[
              if (m.correctSolution.isNotEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(
                    color: const Color(0xFFECFDF5),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFA7F3D0)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(
                            Icons.check_circle_rounded,
                            size: 14,
                            color: Color(0xFF16A34A),
                          ),
                          SizedBox(width: 5),
                          Text(
                            'Correct Solution',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF15803D),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        m.correctSolution,
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: Color(0xFF14532D),
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
              if (m.keyTakeaway.isNotEmpty) ...[
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFFBEB),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFFDE68A)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.tips_and_updates_rounded,
                        size: 15,
                        color: Color(0xFFD97706),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          m.keyTakeaway,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF92400E),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ],

          const SizedBox(height: 12),

          // Footer actions (Ask in Circle, Mark Status, Edit, Delete)
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              InkWell(
                onTap: widget.onAskInCircle,
                borderRadius: BorderRadius.circular(99),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE0ECFF),
                    borderRadius: BorderRadius.circular(99),
                    border: Border.all(color: const Color(0xFFBFDBFE)),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.groups_rounded,
                        size: 15,
                        color: Color(0xFF1D3E5E),
                      ),
                      SizedBox(width: 5),
                      Text(
                        'Ask in Circle',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF1D3E5E),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              InkWell(
                onTap: widget.onCycleStatus,
                borderRadius: BorderRadius.circular(99),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        m.status.nextStatus.icon,
                        size: 14,
                        color: m.status.nextStatus.color,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        'Mark ${m.status.nextStatus.label}',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF1E293B),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (m.reviewCount > 0)
                Text(
                  'Reviewed ${m.reviewCount}x',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF64748B),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton.icon(
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  foregroundColor: const Color(0xFF475569),
                ),
                onPressed: widget.onEdit,
                icon: const Icon(Icons.edit_outlined, size: 16),
                label: const Text(
                  'Edit',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(width: 4),
              TextButton.icon(
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  foregroundColor: const Color(0xFFDC2626),
                ),
                onPressed: widget.onDelete,
                icon: const Icon(Icons.delete_outline_rounded, size: 16),
                label: const Text(
                  'Delete',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}