import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../../core/utils/attachment_downloader.dart';
import '../../../core/widgets/user_avatar_widget.dart';
import '../../../models/direct_chat_model.dart';
import '../../../models/note_model.dart';
import '../../../providers/note_provider.dart';
import '../../../providers/study_circle_provider.dart';
import '../../../repositories/direct_chat_repository.dart';
import '../../../repositories/note_repository.dart';

/// Opens a personal (one-to-one) chat in a tall bottom sheet.
Future<void> showDirectChatSheet(
  BuildContext context, {
  required String otherUid,
  required String otherName,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) => Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(sheetContext).viewInsets.bottom,
      ),
      child: FractionallySizedBox(
        heightFactor: 0.92,
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: _DirectChatSheet(otherUid: otherUid, otherName: otherName),
        ),
      ),
    ),
  );
}

String _hhmm(DateTime? dt) {
  if (dt == null) return '';
  final h = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
  final m = dt.minute.toString().padLeft(2, '0');
  return '$h:$m ${dt.hour >= 12 ? 'PM' : 'AM'}';
}

Future<Uint8List> _compressImageBytes(Uint8List rawBytes) async {
  for (final width in [420, 280]) {
    try {
      final codec = await ui.instantiateImageCodec(
        rawBytes,
        targetWidth: width,
      );
      final frame = await codec.getNextFrame();
      final byteData = await frame.image.toByteData(
        format: ui.ImageByteFormat.png,
      );
      frame.image.dispose();
      codec.dispose();
      if (byteData != null) {
        final out = byteData.buffer.asUint8List();
        if (out.length <= 150 * 1024 || width == 280) {
          return out.length < rawBytes.length ? out : rawBytes;
        }
      }
    } catch (_) {
      break;
    }
  }
  return rawBytes;
}

class _DirectChatSheet extends StatefulWidget {
  const _DirectChatSheet({required this.otherUid, required this.otherName});

  final String otherUid;
  final String otherName;

  @override
  State<_DirectChatSheet> createState() => _DirectChatSheetState();
}

class _DirectChatSheetState extends State<_DirectChatSheet> {
  final _repo = DirectChatRepository();
  final _ctrl = TextEditingController();

  String _me = '';
  String _myName = 'Student';
  String _chatId = '';
  bool _ready = false;
  bool _sending = false;
  String? _error;
  Stream<List<DirectMessageModel>>? _stream;

  NoteModel? _attachedNote;
  final List<String> _attachedImages = [];
  final List<DirectAttachment> _attachedFiles = [];

  static const int _maxTotalRawBytes = 25 * 1024 * 1024;

  @override
  void initState() {
    super.initState();
    final provider = context.read<StudyCircleProvider>();
    _me = provider.currentUid ?? '';
    _myName = provider.currentUserName;
    _open();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  int _currentRawBytes() {
    int total = 0;
    for (final img in _attachedImages) {
      total += ((img.length * 3) / 4).round();
    }
    for (final file in _attachedFiles) {
      total += file.sizeBytes;
    }
    return total;
  }

  void _toast(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _open() async {
    if (_me.isEmpty) {
      setState(() => _error = 'Please sign in again.');
      return;
    }
    try {
      final id = await _repo.ensureChat(
        me: _me,
        myName: _myName,
        other: widget.otherUid,
        otherName: widget.otherName,
      );
      try {
        await _repo.markRead(id);
      } catch (_) {}
      if (!mounted) return;
      setState(() {
        _chatId = id;
        _stream = _repo.watchMessages(id);
        _ready = true;
      });
    } catch (_) {
      if (!mounted) return;
      setState(
        () => _error = 'Could not open this chat. Check your connection.',
      );
    }
  }

  Future<void> _pickImages() async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickMultiImage(
        maxWidth: 720,
        maxHeight: 720,
        imageQuality: 70,
      );
      if (picked.isEmpty) return;

      int runningBytes = _currentRawBytes();
      var added = 0;
      for (final file in picked) {
        final raw = await file.readAsBytes();
        final bytes = await _compressImageBytes(raw);
        if (runningBytes + bytes.length > _maxTotalRawBytes) {
          _toast('Total media/file limit (25 MB per message) reached.');
          break;
        }
        runningBytes += bytes.length;
        _attachedImages.add(base64Encode(bytes));
        added++;
      }
      if (added > 0 && mounted) {
        setState(() {});
        _toast(added == 1 ? '1 picture attached!' : '$added pictures attached!');
      }
    } catch (_) {
      _toast('Could not pick pictures.');
    }
  }

  Future<void> _pickStudyNote() async {
    final noteProvider = context.read<NoteProvider>();
    if (_me.isNotEmpty) {
      noteProvider.bindUser(_me);
    }

    List<NoteModel> notes = noteProvider.notes;
    if (notes.isEmpty && _me.isNotEmpty) {
      try {
        notes = await NoteRepository()
            .watchNotes(_me)
            .first
            .timeout(const Duration(seconds: 6));
      } catch (_) {}
    }

    if (!mounted) return;
    if (notes.isEmpty) {
      _toast('No saved notes yet. Create a note in the Notes tab first!');
      return;
    }

    final selected = await showModalBottomSheet<NoteModel>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Share a Study Note',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 10),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: notes.length,
                separatorBuilder: (_, _) => const Divider(height: 10),
                itemBuilder: (context, i) {
                  final n = notes[i];
                  return ListTile(
                    leading: const CircleAvatar(
                      backgroundColor: Color(0xFF1D3E5E),
                      child: Icon(Icons.note_alt_rounded, color: Colors.white),
                    ),
                    title: Text(
                      n.title,
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    subtitle: Text(
                      n.content,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    onTap: () => Navigator.of(sheetContext).pop(n),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );

    if (selected != null && mounted) {
      setState(() => _attachedNote = selected);
      _toast('Study Note "${selected.title}" attached!');
    }
  }

  Future<void> _pickFiles() async {
    try {
      final files = await FilePicker.pickFiles(type: FileType.any);
      if (files.isEmpty) return;

      int runningBytes = _currentRawBytes();
      var added = 0;
      for (final f in files) {
        final bytes = await f.readAsBytes();
        if (bytes.isEmpty) continue;
        if (runningBytes + bytes.length > _maxTotalRawBytes) {
          _toast('File "${f.name}" exceeds 25 MB message limit.');
          continue;
        }
        runningBytes += bytes.length;
        _attachedFiles.add(
          DirectAttachment(
            name: f.name,
            extension: (f.extension ?? '').toLowerCase(),
            sizeBytes: bytes.length,
            base64Data: base64Encode(bytes),
          ),
        );
        added++;
      }
      if (added > 0 && mounted) {
        setState(() {});
        _toast(added == 1 ? '1 file attached!' : '$added files attached!');
      }
    } catch (e) {
      debugPrint('Direct chat file picker failed: $e');
      final msg = e.toString().contains('MissingPluginException')
          ? 'Please stop & re-run the app once to enable file attachments.'
          : 'Could not pick file attachment.';
      _toast(msg);
    }
  }

  Future<void> _send() async {
    final text = _ctrl.text.trim();
    if (_sending || !_ready) return;
    if (text.isEmpty &&
        _attachedNote == null &&
        _attachedImages.isEmpty &&
        _attachedFiles.isEmpty) {
      return;
    }

    setState(() => _sending = true);
    try {
      await _repo.send(
        chatId: _chatId,
        me: _me,
        myName: _myName,
        other: widget.otherUid,
        text: text.length > 1000 ? text.substring(0, 1000) : text,
        noteTitle: _attachedNote?.title ?? '',
        noteContent: _attachedNote?.content ?? '',
        imageBase64List: List<String>.of(_attachedImages),
        attachments: List<DirectAttachment>.of(_attachedFiles),
      );
      _ctrl.clear();
      if (mounted) {
        setState(() {
          _attachedNote = null;
          _attachedImages.clear();
          _attachedFiles.clear();
        });
      }
    } catch (_) {
      _toast('Message not sent. Please try again.');
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _togglePin(DirectMessageModel msg) async {
    if (_chatId.isEmpty) return;
    try {
      await _repo.togglePinMessage(
        chatId: _chatId,
        messageId: msg.id,
        isPinned: !msg.isPinned,
        uid: _me,
        userName: _myName,
      );
      _toast(msg.isPinned ? 'Message unpinned.' : 'Message pinned!');
    } catch (_) {
      _toast('Could not update pin.');
    }
  }

  void _openPinnedSheet(List<DirectMessageModel> pinnedMessages) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => FractionallySizedBox(
        heightFactor: 0.72,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.push_pin_rounded,
                    color: Color(0xFFD97706),
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Pinned Messages (${pinnedMessages.length})',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(sheetContext).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const Divider(height: 12),
              if (pinnedMessages.isEmpty)
                const Expanded(
                  child: Center(
                    child: Text(
                      'No pinned messages yet.\nTap the pin icon on any message to save it here.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Color(0xFF64748B)),
                    ),
                  ),
                )
              else
                Expanded(
                  child: ListView.separated(
                    itemCount: pinnedMessages.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, idx) {
                      final m = pinnedMessages[idx];
                      return Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFFBEB),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: const Color(0xFFFDE68A)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    '${m.senderName} • ${_hhmm(m.createdAt)}',
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w800,
                                      color: Color(0xFF92400E),
                                    ),
                                  ),
                                ),
                                TextButton.icon(
                                  style: TextButton.styleFrom(
                                    visualDensity: VisualDensity.compact,
                                    foregroundColor: const Color(0xFFB45309),
                                  ),
                                  onPressed: () {
                                    Navigator.of(sheetContext).pop();
                                    _togglePin(m);
                                  },
                                  icon: const Icon(
                                    Icons.push_pin_outlined,
                                    size: 15,
                                  ),
                                  label: const Text(
                                    'Unpin',
                                    style: TextStyle(fontSize: 11.5),
                                  ),
                                ),
                              ],
                            ),
                            if (m.text.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                m.text,
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  color: Color(0xFF0F172A),
                                ),
                              ),
                            ],
                            if (m.hasNote) ...[
                              const SizedBox(height: 6),
                              _buildNotePreviewCard(
                                title: m.noteTitle,
                                content: m.noteContent,
                                dark: false,
                              ),
                            ],
                            if (m.hasImage) ...[
                              const SizedBox(height: 6),
                              _buildImagesGrid(m.imageBase64List),
                            ],
                            if (m.hasAttachments) ...[
                              const SizedBox(height: 6),
                              for (final att in m.attachments)
                                _buildAttachmentTile(m.id, att, dark: false),
                            ],
                          ],
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  void _showFullNoteDialog(String title, String content) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            const Icon(Icons.note_alt_rounded, color: Color(0xFF1D3E5E)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                title.isEmpty ? 'Shared Note' : title,
                style: const TextStyle(fontWeight: FontWeight.w900),
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: SelectableText(
            content.isEmpty ? '(No content)' : content,
            style: const TextStyle(fontSize: 13.5, height: 1.45),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void _showFullImageDialog(String b64) {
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
    String messageId,
    DirectAttachment att,
  ) async {
    try {
      if (att.isChunked) {
        _toast('Downloading ${att.name} (${att.formattedSize})...');
      }
      final bytes = await _repo.loadAttachmentBytes(
        chatId: _chatId,
        messageId: messageId,
        attachment: att,
      );
      final saved = await saveOrDownloadAttachment(
        bytes: bytes,
        fileName: att.name,
        extension: att.extension,
      );
      _toast(saved ?? 'Downloaded ${att.name}');
    } catch (_) {
      _toast('Could not download ${att.name}');
    }
  }

  Widget _buildNotePreviewCard({
    required String title,
    required String content,
    required bool dark,
  }) {
    return InkWell(
      onTap: () => _showFullNoteDialog(title, content),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: dark
              ? Colors.white.withValues(alpha: 0.14)
              : const Color(0xFFEFF6FF),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: dark
                ? Colors.white.withValues(alpha: 0.25)
                : const Color(0xFFBFDBFE),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.note_alt_rounded,
                  size: 15,
                  color: dark ? Colors.white : const Color(0xFF1D3E5E),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    title.isEmpty ? 'Study Note' : title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w900,
                      color: dark ? Colors.white : const Color(0xFF1D3E5E),
                    ),
                  ),
                ),
                Icon(
                  Icons.open_in_new_rounded,
                  size: 13,
                  color: dark
                      ? const Color(0xFFBFDBFE)
                      : const Color(0xFF2563EB),
                ),
              ],
            ),
            if (content.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                content,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  color: dark
                      ? const Color(0xFFE2E8F0)
                      : const Color(0xFF334155),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildImagesGrid(List<String> images) {
    if (images.length == 1) {
      return GestureDetector(
        onTap: () => _showFullImageDialog(images.first),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: Colors.black.withValues(alpha: 0.08),
            ),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: 185,
                maxHeight: 170,
              ),
              child: Image.memory(
                base64Decode(images.first),
                fit: BoxFit.contain,
                gaplessPlayback: true,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
          ),
        ),
      );
    }

    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final img in images)
          GestureDetector(
            onTap: () => _showFullImageDialog(img),
            child: Container(
              width: 105,
              height: 105,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: Colors.black.withValues(alpha: 0.08),
                ),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.memory(
                  base64Decode(img),
                  fit: BoxFit.cover,
                  gaplessPlayback: true,
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildAttachmentTile(String messageId, DirectAttachment att, {required bool dark}) {
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: InkWell(
        onTap: () => _downloadAttachment(messageId, att),
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: dark
                ? Colors.white.withValues(alpha: 0.14)
                : const Color(0xFFF1F5F9),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: dark
                  ? Colors.white.withValues(alpha: 0.22)
                  : const Color(0xFFCBD5E1),
            ),
          ),
          child: Row(
            children: [
              Icon(
                Icons.attach_file_rounded,
                size: 16,
                color: dark ? Colors.white : const Color(0xFF1D3E5E),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      att.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: dark ? Colors.white : const Color(0xFF0F172A),
                      ),
                    ),
                    Text(
                      att.formattedSize,
                      style: TextStyle(
                        fontSize: 10.5,
                        color: dark
                            ? const Color(0xFFBFDBFE)
                            : const Color(0xFF64748B),
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.download_rounded,
                size: 17,
                color: dark ? Colors.white : const Color(0xFF2563EB),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.read<StudyCircleProvider>();
    return StreamBuilder<List<DirectMessageModel>>(
      stream: _stream,
      builder: (context, snapshot) {
        final messages = snapshot.data ?? const <DirectMessageModel>[];
        final pinned = messages.where((m) => m.isPinned).toList();

        return Container(
          decoration: const BoxDecoration(
            color: Color(0xFFF8FAFC),
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 8, 10),
                child: Row(
                  children: [
                    UserAvatarWidget(
                      name: widget.otherName,
                      photoBase64: provider.photoForUser(widget.otherUid),
                      avatarId: 'scholar',
                      radius: 20,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.otherName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const Text(
                            'Personal message',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: Color(0xFF64748B),
                            ),
                          ),
                        ],
                      ),
                    ),
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        backgroundColor: pinned.isNotEmpty
                            ? const Color(0xFFFEF3C7)
                            : const Color(0xFFE2E8F0).withValues(alpha: 0.6),
                        foregroundColor: pinned.isNotEmpty
                            ? const Color(0xFFB45309)
                            : const Color(0xFF475569),
                      ),
                      onPressed: () => _openPinnedSheet(pinned),
                      icon: const Icon(Icons.push_pin_rounded, size: 15),
                      label: Text(
                        pinned.isEmpty ? 'Pinned' : 'Pinned (${pinned.length})',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
              ),
              if (pinned.isNotEmpty)
                InkWell(
                  onTap: () => _openPinnedSheet(pinned),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: const BoxDecoration(
                      color: Color(0xFFFFFBEB),
                      border: Border(
                        top: BorderSide(color: Color(0xFFFDE68A)),
                        bottom: BorderSide(color: Color(0xFFFDE68A)),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.push_pin_rounded,
                          size: 15,
                          color: Color(0xFFD97706),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            pinned.first.text.isNotEmpty
                                ? pinned.first.text
                                : (pinned.first.hasNote
                                    ? 'Note: ${pinned.first.noteTitle}'
                                    : (pinned.first.hasAttachments
                                        ? 'Attachment: ${pinned.first.attachments.first.name}'
                                        : 'Pinned photo')),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF92400E),
                            ),
                          ),
                        ),
                        Text(
                          'View all (${pinned.length})',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFFB45309),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              const Divider(height: 1),
              Expanded(child: _body(snapshot)),
              Container(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  border: Border(top: BorderSide(color: Color(0xFFE2E8F0))),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (_attachedImages.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: SizedBox(
                          height: 58,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: _attachedImages.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(width: 8),
                            itemBuilder: (context, idx) => Stack(
                              clipBehavior: Clip.none,
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(10),
                                  child: Image.memory(
                                    base64Decode(_attachedImages[idx]),
                                    width: 56,
                                    height: 56,
                                    fit: BoxFit.cover,
                                  ),
                                ),
                                Positioned(
                                  top: -4,
                                  right: -4,
                                  child: GestureDetector(
                                    onTap: () => setState(
                                      () => _attachedImages.removeAt(idx),
                                    ),
                                    child: Container(
                                      padding: const EdgeInsets.all(2),
                                      decoration: const BoxDecoration(
                                        color: Color(0xFF0F172A),
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Icon(
                                        Icons.close_rounded,
                                        size: 13,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    if (_attachedNote != null || _attachedFiles.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            if (_attachedNote != null)
                              Chip(
                                avatar: const Icon(
                                  Icons.note_alt_rounded,
                                  size: 15,
                                  color: Color(0xFF1D3E5E),
                                ),
                                label: Text(
                                  'Note: ${_attachedNote!.title}',
                                  style: const TextStyle(fontSize: 11),
                                ),
                                onDeleted: () =>
                                    setState(() => _attachedNote = null),
                              ),
                            for (int i = 0; i < _attachedFiles.length; i++)
                              Chip(
                                avatar: const Icon(
                                  Icons.attach_file_rounded,
                                  size: 15,
                                  color: Color(0xFF0369A1),
                                ),
                                label: Text(
                                  _attachedFiles[i].name,
                                  style: const TextStyle(fontSize: 11),
                                ),
                                onDeleted: () => setState(
                                  () => _attachedFiles.removeAt(i),
                                ),
                              ),
                          ],
                        ),
                      ),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          ActionChip(
                            avatar: const Icon(Icons.image_outlined, size: 16),
                            label: const Text(
                              'Pictures',
                              style: TextStyle(fontSize: 11.5),
                            ),
                            onPressed: _ready ? _pickImages : null,
                            visualDensity: VisualDensity.compact,
                          ),
                          const SizedBox(width: 6),
                          ActionChip(
                            avatar: const Icon(
                              Icons.note_add_outlined,
                              size: 16,
                            ),
                            label: const Text(
                              'Study Note',
                              style: TextStyle(fontSize: 11.5),
                            ),
                            onPressed: _ready ? _pickStudyNote : null,
                            visualDensity: VisualDensity.compact,
                          ),
                          const SizedBox(width: 6),
                          ActionChip(
                            avatar: const Icon(
                              Icons.attach_file_rounded,
                              size: 16,
                            ),
                            label: const Text(
                              'Attachment',
                              style: TextStyle(fontSize: 11.5),
                            ),
                            onPressed: _ready ? _pickFiles : null,
                            visualDensity: VisualDensity.compact,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _ctrl,
                            enabled: _ready,
                            maxLength: 1000,
                            minLines: 1,
                            maxLines: 4,
                            textCapitalization: TextCapitalization.sentences,
                            onSubmitted: (_) => _send(),
                            decoration: InputDecoration(
                              hintText: 'Message ${widget.otherName}...',
                              isDense: true,
                              counterText: '',
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton.filled(
                          style: IconButton.styleFrom(
                            backgroundColor: const Color(0xFF1D3E5E),
                          ),
                          onPressed: _sending || !_ready ? null : _send,
                          icon: const Icon(Icons.send_rounded),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _body(AsyncSnapshot<List<DirectMessageModel>> snapshot) {
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_error!, textAlign: TextAlign.center),
              const SizedBox(height: 10),
              FilledButton(
                onPressed: () {
                  setState(() => _error = null);
                  _open();
                },
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }
    if (!_ready || _stream == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (snapshot.hasError) {
      return const Center(child: Text('Could not load messages.'));
    }
    if (!snapshot.hasData) {
      return const Center(child: CircularProgressIndicator());
    }
    final messages = snapshot.data!;
    if (messages.isEmpty) {
      return Center(
        child: Text(
          'Say hi to ${widget.otherName}!',
          style: const TextStyle(color: Color(0xFF64748B)),
        ),
      );
    }
    return ListView.separated(
      reverse: true,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      itemCount: messages.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, i) {
        final m = messages[i];
        final mine = m.senderId == _me;
        return Align(
          alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: MediaQuery.of(context).size.width * 0.78,
            ),
            child: GestureDetector(
              onLongPress: () => _togglePin(m),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: mine ? const Color(0xFF1D3E5E) : Colors.white,
                  border: m.isPinned
                      ? Border.all(color: const Color(0xFFF59E0B), width: 1.5)
                      : (mine
                          ? null
                          : Border.all(color: const Color(0xFFE2E8F0))),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (m.isPinned)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.push_pin_rounded,
                              size: 12,
                              color: mine
                                  ? const Color(0xFFFDE68A)
                                  : const Color(0xFFD97706),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              'Pinned',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                color: mine
                                    ? const Color(0xFFFDE68A)
                                    : const Color(0xFFB45309),
                              ),
                            ),
                          ],
                        ),
                      ),
                    if (m.text.isNotEmpty)
                      SelectableText(
                        m.text,
                        style: TextStyle(
                          color: mine ? Colors.white : const Color(0xFF0F172A),
                          fontSize: 14,
                        ),
                      ),
                    if (m.hasNote) ...[
                      if (m.text.isNotEmpty) const SizedBox(height: 6),
                      _buildNotePreviewCard(
                        title: m.noteTitle,
                        content: m.noteContent,
                        dark: mine,
                      ),
                    ],
                    if (m.hasImage) ...[
                      if (m.text.isNotEmpty || m.hasNote)
                        const SizedBox(height: 6),
                      _buildImagesGrid(m.imageBase64List),
                    ],
                    if (m.hasAttachments) ...[
                      if (m.text.isNotEmpty || m.hasNote || m.hasImage)
                        const SizedBox(height: 6),
                      for (final att in m.attachments)
                        _buildAttachmentTile(m.id, att, dark: mine),
                    ],
                    const SizedBox(height: 4),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _hhmm(m.createdAt),
                          style: TextStyle(
                            fontSize: 10,
                            color: mine
                                ? const Color(0xFFBFDBFE)
                                : const Color(0xFF94A3B8),
                          ),
                        ),
                        const SizedBox(width: 8),
                        InkWell(
                          onTap: () => _togglePin(m),
                          borderRadius: BorderRadius.circular(99),
                          child: Icon(
                            m.isPinned
                                ? Icons.push_pin_rounded
                                : Icons.push_pin_outlined,
                            size: 14,
                            color: m.isPinned
                                ? (mine
                                    ? const Color(0xFFFDE68A)
                                    : const Color(0xFFD97706))
                                : (mine
                                    ? const Color(0xFFBFDBFE)
                                    : const Color(0xFF94A3B8)),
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
      },
    );
  }
}
