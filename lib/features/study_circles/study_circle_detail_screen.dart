import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/routes/app_routes.dart';
import '../../core/utils/attachment_downloader.dart';
import '../../core/utils/snackbars.dart';
import '../../core/widgets/glow_tilt_card.dart';
import '../../core/widgets/user_avatar_widget.dart';
import '../../models/note_model.dart';
import '../../models/study_circle_model.dart';
import '../../providers/note_provider.dart';
import '../../providers/study_circle_provider.dart';
import '../../repositories/note_repository.dart';
import 'widgets/direct_chat_sheet.dart';
import 'widgets/direct_inbox_tab.dart';
import 'widgets/member_propic_morph_pill.dart';

enum _CircleDetailTab { chat, about, members, leaderboard, direct }

String _timeAgo(DateTime? dt) {
  if (dt == null) return 'Just now';
  final diff = DateTime.now().difference(dt);
  if (diff.inSeconds < 60) return 'Just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
  if (diff.inHours < 24) return '${diff.inHours}h ago';
  return '${diff.inDays}d ago';
}

Future<Uint8List> _compressCircleImageBytes(Uint8List rawBytes) async {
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

class StudyCircleDetailScreen extends StatefulWidget {
  const StudyCircleDetailScreen({super.key, required this.circleId});

  final String circleId;

  @override
  State<StudyCircleDetailScreen> createState() =>
      _StudyCircleDetailScreenState();
}

class _StudyCircleDetailScreenState extends State<StudyCircleDetailScreen> {
  _CircleDetailTab _tab = _CircleDetailTab.chat;
  final _msgCtrl = TextEditingController();
  bool _isProblemMode = false;
  NoteModel? _attachedNote;
  final List<String> _attachedImages = [];
  final List<CircleAttachment> _attachedFiles = [];
  bool _sending = false;

  static const int _maxTotalRawBytes = 25 * 1024 * 1024;

  @override
  void dispose() {
    _msgCtrl.dispose();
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

  Future<void> _pickImageAttachment() async {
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
        final bytes = await _compressCircleImageBytes(raw);
        if (runningBytes + bytes.length > _maxTotalRawBytes) {
          if (mounted) {
            showAppSnackBar(
              context,
              'Total media/file limit (25 MB per message) reached.',
              isError: true,
            );
          }
          break;
        }
        runningBytes += bytes.length;
        _attachedImages.add(base64Encode(bytes));
        added++;
      }
      if (added > 0 && mounted) {
        setState(() {});
        showAppSnackBar(
          context,
          added == 1 ? '1 picture attached!' : '$added pictures attached!',
        );
      }
    } catch (_) {
      if (mounted) {
        showAppSnackBar(context, 'Could not pick pictures.', isError: true);
      }
    }
  }

  Future<void> _pickFileAttachment() async {
    try {
      final files = await FilePicker.pickFiles(type: FileType.any);
      if (files.isEmpty) return;

      int runningBytes = _currentRawBytes();
      var added = 0;
      for (final f in files) {
        final bytes = await f.readAsBytes();
        if (bytes.isEmpty) continue;
        if (runningBytes + bytes.length > _maxTotalRawBytes) {
          if (mounted) {
            showAppSnackBar(
              context,
              'File "${f.name}" exceeds 25 MB message limit.',
              isError: true,
            );
          }
          continue;
        }
        runningBytes += bytes.length;
        _attachedFiles.add(
          CircleAttachment(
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
        showAppSnackBar(
          context,
          added == 1 ? '1 file attached!' : '$added files attached!',
        );
      }
    } catch (e) {
      debugPrint('Circle file picker failed: $e');
      if (mounted) {
        final msg = e.toString().contains('MissingPluginException')
            ? 'Please stop & re-run the app once to enable file attachments.'
            : 'Could not pick file attachment.';
        showAppSnackBar(context, msg, isError: true);
      }
    }
  }

  Future<void> _pickStudyNoteAttachment() async {
    final uid = context.read<StudyCircleProvider>().currentUid;
    final noteProvider = context.read<NoteProvider>();
    if (uid != null && uid.isNotEmpty) {
      noteProvider.bindUser(uid);
    }

    List<NoteModel> notes = noteProvider.notes;
    if (notes.isEmpty && uid != null && uid.isNotEmpty) {
      try {
        notes = await NoteRepository()
            .watchNotes(uid)
            .first
            .timeout(const Duration(seconds: 6));
      } catch (_) {}
    }

    if (!mounted) return;
    if (notes.isEmpty) {
      showAppSnackBar(
        context,
        'No saved notes yet. Create a note in Notes tab first!',
        isError: true,
      );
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
              'Attach a Study Note',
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
      showAppSnackBar(context, 'Study Note "${selected.title}" attached!');
    }
  }

  Future<void> _sendGroupMessage(StudyCircleModel circle) async {
    if (_sending) return;
    final text = _msgCtrl.text.trim();
    if (text.isEmpty &&
        _attachedNote == null &&
        _attachedImages.isEmpty &&
        _attachedFiles.isEmpty) {
      return;
    }

    setState(() => _sending = true);
    final ok = await context.read<StudyCircleProvider>().sendMessage(
          circleId: circle.id,
          text: text,
          type: _isProblemMode ? 'problem' : 'chat',
          tag: circle.subjectTag,
          noteTitle: _attachedNote?.title ?? '',
          noteContent: _attachedNote?.content ?? '',
          imageBase64List: List<String>.of(_attachedImages),
          attachments: List<CircleAttachment>.of(_attachedFiles),
        );

    if (!mounted) return;
    setState(() => _sending = false);
    if (ok) {
      _msgCtrl.clear();
      setState(() {
        _isProblemMode = false;
        _attachedNote = null;
        _attachedImages.clear();
        _attachedFiles.clear();
      });
    }
  }

  Future<void> _confirmDeleteGroupMessage(
    StudyCircleModel circle,
    CircleMessageModel msg,
  ) async {
    final provider = context.read<StudyCircleProvider>();
    final uid = provider.currentUid;
    if (uid == null) return;

    final isMine = msg.senderId == uid;
    final canDeleteForEveryone = isMine && !msg.isDeletedForEveryone;
    final hasMediaOrFile =
        msg.hasAttachments || msg.hasImage || msg.hasNote;
    final titleLabel = (hasMediaOrFile && msg.text.isEmpty)
        ? 'Delete attachment?'
        : 'Delete message?';

    final choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFFCBD5E1),
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  titleLabel,
                  style: const TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Choose who you want to remove this from.',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: Color(0xFF64748B),
                  ),
                ),
                const SizedBox(height: 14),
                if (canDeleteForEveryone)
                  ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 6),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    leading: Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEE2E2),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.delete_forever_rounded,
                        color: Color(0xFFDC2626),
                        size: 20,
                      ),
                    ),
                    title: const Text(
                      'Delete for everyone',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFFDC2626),
                      ),
                    ),
                    subtitle: const Text(
                      'Remove message and attachments for all members',
                      style: TextStyle(fontSize: 12),
                    ),
                    onTap: () => Navigator.of(sheetCtx).pop('everyone'),
                  ),
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 6),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  leading: Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.delete_outline_rounded,
                      color: Color(0xFF1E293B),
                      size: 20,
                    ),
                  ),
                  title: const Text(
                    'Delete for me',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                  subtitle: const Text(
                    'Hide from your view only',
                    style: TextStyle(fontSize: 12),
                  ),
                  onTap: () => Navigator.of(sheetCtx).pop('me'),
                ),
                const SizedBox(height: 6),
                SizedBox(
                  width: double.infinity,
                  child: TextButton(
                    onPressed: () => Navigator.of(sheetCtx).pop(),
                    child: const Text(
                      'Cancel',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF64748B),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (choice == null || !mounted) return;

    if (choice == 'everyone') {
      final ok = await provider.deleteMessageForEveryone(
        circleId: circle.id,
        messageId: msg.id,
      );
      if (!mounted) return;
      showAppSnackBar(
        context,
        ok ? 'Deleted for everyone' : 'Could not delete message',
        isError: !ok,
      );
    } else if (choice == 'me') {
      final ok = await provider.deleteMessageForMe(
        circleId: circle.id,
        messageId: msg.id,
      );
      if (!mounted) return;
      showAppSnackBar(
        context,
        ok ? 'Deleted for you' : 'Could not delete message',
        isError: !ok,
      );
    }
  }

  Future<void> _togglePinGroupMessage(
    StudyCircleModel circle,
    CircleMessageModel msg,
  ) async {
    final ok = await context.read<StudyCircleProvider>().togglePinMessage(
          circleId: circle.id,
          message: msg,
        );
    if (!mounted) return;
    if (ok) {
      showAppSnackBar(
        context,
        msg.isPinned ? 'Message unpinned.' : 'Message pinned!',
      );
    } else {
      showAppSnackBar(context, 'Could not update pin.', isError: true);
    }
  }

  void _openPinnedMessagesSheet(
    StudyCircleModel circle,
    List<CircleMessageModel> pinnedMessages,
    String? uid,
  ) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => FractionallySizedBox(
        heightFactor: 0.78,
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
                      return _GroupChatBubbleCard(
                        circleId: circle.id,
                        message: m,
                        currentUid: uid,
                        onLike: () =>
                            context.read<StudyCircleProvider>().toggleLike(
                                  circleId: circle.id,
                                  message: m,
                                ),
                        onSolveOrReply: () {
                          Navigator.of(sheetContext).pop();
                          _openRepliesAndSolveSheet(circle, m);
                        },
                        onTogglePin: () {
                          Navigator.of(sheetContext).pop();
                          _togglePinGroupMessage(circle, m);
                        },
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
  Future<void> _openAddByEmailDialog(StudyCircleModel circle) async {
    final parentContext = context;
    final emailCtrl = TextEditingController();
    String? errorText;
    String? busyUid;
    bool addingByEmail = false;

    await showDialog<void>(
      context: parentContext,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setModalState) {
          final provider = context.watch<StudyCircleProvider>();
          final liveCircle = provider.findById(circle.id) ?? circle;
          final query = emailCtrl.text.trim().toLowerCase();

          final loggedInUsers = provider.directoryUsers.where((u) {
            if (query.isEmpty) return true;
            return u.name.toLowerCase().contains(query) ||
                u.email.toLowerCase().contains(query);
          }).toList();

          return AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
            ),
            title: Row(
              children: [
                const Icon(
                  Icons.group_add_rounded,
                  color: Color(0xFF1D3E5E),
                ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Add Members',
                    style: TextStyle(fontWeight: FontWeight.w900),
                  ),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            content: SizedBox(
              width: 380,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Type a member email to add directly, or pick from logged-in users below:',
                    style: TextStyle(fontSize: 12, color: Color(0xFF475569)),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: TextField(
                          controller: emailCtrl,
                          keyboardType: TextInputType.emailAddress,
                          onChanged: (_) => setModalState(() {
                            errorText = null;
                          }),
                          decoration: InputDecoration(
                            labelText: 'Email or Search User',
                            hintText: 'friend@gmail.com',
                            prefixIcon: const Icon(Icons.email_outlined),
                            errorText: errorText,
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        height: 48,
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF1D3E5E),
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          onPressed: addingByEmail
                              ? null
                              : () async {
                                  setModalState(() {
                                    addingByEmail = true;
                                    errorText = null;
                                  });
                                  final err = await provider.addMemberByEmail(
                                    circleId: liveCircle.id,
                                    email: emailCtrl.text,
                                  );
                                  if (!dialogContext.mounted) return;
                                  if (err == null) {
                                    emailCtrl.clear();
                                    setModalState(() {
                                      addingByEmail = false;
                                      errorText = null;
                                    });
                                    if (parentContext.mounted) {
                                      showAppSnackBar(
                                        parentContext,
                                        'Member added to ${liveCircle.name}! +25 pts',
                                      );
                                    }
                                  } else {
                                    setModalState(() {
                                      addingByEmail = false;
                                      errorText = err;
                                    });
                                  }
                                },
                          child: Text(
                            addingByEmail ? '...' : 'Add',
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      const Icon(
                        Icons.people_alt_rounded,
                        size: 16,
                        color: Color(0xFF1D3E5E),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'Logged-in Users (${loggedInUsers.length})',
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w900,
                          color: Color(0xFF1D3E5E),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 250),
                    child: loggedInUsers.isEmpty
                        ? const Padding(
                            padding: EdgeInsets.symmetric(vertical: 18),
                            child: Center(
                              child: Text(
                                'No matching logged-in users found.',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Color(0xFF64748B),
                                ),
                              ),
                            ),
                          )
                        : ListView.separated(
                            shrinkWrap: true,
                            itemCount: loggedInUsers.length,
                            separatorBuilder: (_, _) =>
                                const Divider(height: 8),
                            itemBuilder: (context, index) {
                              final peer = loggedInUsers[index];
                              final alreadyJoined =
                                  liveCircle.isMember(peer.uid);
                              final isThisBusy = busyUid == peer.uid;

                              return Row(
                                children: [
                                  _PropicCircle(
                                    avatarId: peer.avatarId,
                                    radius: 17,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          peer.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                        Text(
                                          peer.email,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 11,
                                            color: Color(0xFF64748B),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  if (alreadyJoined)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFDCFCE7),
                                        borderRadius: BorderRadius.circular(99),
                                      ),
                                      child: const Text(
                                        'Joined',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w800,
                                          color: Color(0xFF15803D),
                                        ),
                                      ),
                                    )
                                  else
                                    FilledButton(
                                      style: FilledButton.styleFrom(
                                        backgroundColor:
                                            const Color(0xFF1D3E5E),
                                        minimumSize: const Size(0, 32),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(99),
                                        ),
                                      ),
                                      onPressed: isThisBusy
                                          ? null
                                          : () async {
                                              setModalState(
                                                () => busyUid = peer.uid,
                                              );
                                              final err = await provider
                                                  .addMemberByEmail(
                                                circleId: liveCircle.id,
                                                email: peer.email,
                                              );
                                              if (!dialogContext.mounted) {
                                                return;
                                              }
                                              setModalState(
                                                () => busyUid = null,
                                              );
                                              if (err == null) {
                                                if (parentContext.mounted) {
                                                  showAppSnackBar(
                                                    parentContext,
                                                    '${peer.name} added! +25 pts',
                                                  );
                                                }
                                              } else {
                                                setModalState(
                                                  () => errorText = err,
                                                );
                                              }
                                            },
                                      child: Text(
                                        isThisBusy ? '...' : '+ Add',
                                        style: const TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                ],
                              );
                            },
                          ),
                  ),
                  const SizedBox(height: 6),
                  TextButton.icon(
                    onPressed: () async {
                      await Clipboard.setData(
                        ClipboardData(
                          text:
                              'Join my FocusFlow Study Circle "${liveCircle.name}"! Circle ID: ${liveCircle.id}',
                        ),
                      );
                      if (parentContext.mounted) {
                        showAppSnackBar(parentContext, 'Invite info copied!');
                      }
                    },
                    icon: const Icon(Icons.copy_rounded, size: 15),
                    label: const Text(
                      'Copy Invite Info',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: const Text('Done'),
              ),
            ],
          );
        },
      ),
    );

    emailCtrl.dispose();
  }
  Future<void> _openRepliesAndSolveSheet(
    StudyCircleModel circle,
    CircleMessageModel msg,
  ) async {
    final replyCtrl = TextEditingController();
    final uid = context.read<StudyCircleProvider>().currentUid;
    final canSolve = msg.isProblem && !msg.isSolved && msg.senderId != uid;
    bool submitAsSolution = canSolve;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) {
          final provider = context.read<StudyCircleProvider>();
          return Padding(
            padding: EdgeInsets.fromLTRB(
              16,
              16,
              16,
              MediaQuery.of(sheetContext).viewInsets.bottom + 16,
            ),
            child: SizedBox(
              height: 410,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          msg.isProblem
                              ? 'Solutions & Discussion'
                              : 'Replies to ${msg.senderName}',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                      if (msg.isProblem)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: msg.isSolved
                                ? const Color(0xFFDCFCE7)
                                : const Color(0xFFFEF3C7),
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: Text(
                            msg.isSolved ? '✅ Solved' : '🧩 Open (+50 pts)',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: msg.isSolved
                                  ? const Color(0xFF15803D)
                                  : const Color(0xFFB45309),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Expanded(
                    child: StreamBuilder<List<CircleReplyModel>>(
                      stream: provider.watchReplies(
                        circleId: circle.id,
                        messageId: msg.id,
                      ),
                      builder: (context, snap) {
                        final replies = snap.data ?? const [];
                        if (replies.isEmpty) {
                          return Center(
                            child: Text(
                              msg.isProblem
                                  ? 'No solutions yet! Submit the solution below to earn +50 pts on the Leaderboard.'
                                  : 'No replies yet. Start the discussion!',
                              textAlign: TextAlign.center,
                            ),
                          );
                        }
                        return ListView.separated(
                          itemCount: replies.length,
                          separatorBuilder: (_, _) => const Divider(height: 12),
                          itemBuilder: (context, i) {
                            final r = replies[i];
                            final replyPhoto = provider.photoForUser(r.senderId, fallback: r.senderPhotoBase64);
                            return Container(
                              padding: r.isSolution
                                  ? const EdgeInsets.all(10)
                                  : EdgeInsets.zero,
                              decoration: r.isSolution
                                  ? BoxDecoration(
                                      color: const Color(0xFFDCFCE7)
                                          .withValues(alpha: 0.55),
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                        color: const Color(0xFF86EFAC),
                                      ),
                                    )
                                  : null,
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  UserAvatarWidget(name: r.senderName, photoBase64: replyPhoto, avatarId: r.senderAvatar, radius: 16),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Text(
                                              r.senderName,
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w800,
                                                fontSize: 12.5,
                                              ),
                                            ),
                                            if (r.isSolution) ...[
                                              const SizedBox(width: 6),
                                              const Text(
                                                'ðŸ† Accepted Solution (+50 pts)',
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w800,
                                                  color: Color(0xFF15803D),
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                        const SizedBox(height: 2),
                                        Text(r.text),
                                      ],
                                    ),
                                  ),
                                  Text(
                                    _timeAgo(r.createdAt),
                                    style: const TextStyle(fontSize: 10.5),
                                  ),
                                ],
                              ),
                            );
                          },
                        );
                      },
                    ),
                  ),
                  if (canSolve)
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      value: submitAsSolution,
                      onChanged: (v) =>
                          setSheetState(() => submitAsSolution = v ?? true),
                      title: const Text(
                        'Submit as Problem Solution (+50 Leaderboard pts)',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF15803D),
                        ),
                      ),
                    ),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: replyCtrl,
                          decoration: InputDecoration(
                            hintText: submitAsSolution
                                ? 'Write the step-by-step solution...'
                                : 'Write a reply...',
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: submitAsSolution
                              ? const Color(0xFF16A34A)
                              : const Color(0xFF1D3E5E),
                        ),
                        onPressed: () async {
                          if (replyCtrl.text.trim().isEmpty) return;
                          final txt = replyCtrl.text;
                          replyCtrl.clear();
                          await provider.addReplyOrSolution(
                            circleId: circle.id,
                            messageId: msg.id,
                            text: txt,
                            markAsSolution: submitAsSolution,
                          );
                          if (submitAsSolution && mounted) {
                            showAppSnackBar(
                              this.context,
                              'Problem solved! You earned +50 Leaderboard points!',
                            );
                            if (sheetContext.mounted) {
                              Navigator.of(sheetContext).pop();
                            }
                          }
                        },
                        icon: Icon(
                          submitAsSolution
                              ? Icons.emoji_events_rounded
                              : Icons.send_rounded,
                          size: 17,
                        ),
                        label: Text(submitAsSolution ? 'Solve' : 'Send'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    replyCtrl.dispose();
  }

  Future<void> _confirmLeaveOrDelete(
    StudyCircleModel circle,
    bool isOwner,
  ) async {
    final provider = context.read<StudyCircleProvider>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(isOwner ? 'Delete Study Circle?' : 'Leave Study Circle?'),
        content: Text(
          isOwner
              ? 'This will permanently delete "${circle.name}" for all members.'
              : 'You can rejoin "${circle.name}" anytime from Study Circles.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(dialogContext).colorScheme.error,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(isOwner ? 'Delete' : 'Leave'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    final ok = isOwner
        ? await provider.deleteCircle(circle.id)
        : await provider.leaveCircle(circle.id);

    if (!mounted) return;
    if (ok) {
      showAppSnackBar(
        context,
        isOwner ? 'Study circle deleted' : 'Left ${circle.name}',
      );
      context.go(AppRoutes.studyCircles);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<StudyCircleProvider>();
    final circle = provider.findById(widget.circleId);
    final uid = provider.currentUid;

    if (circle == null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Loading study group...'),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () => context.go(AppRoutes.studyCircles),
              child: const Text('Back to Study Circles'),
            ),
          ],
        ),
      );
    }

    final isOwner = circle.isOwner(uid);
    final isMember = circle.isMember(uid);

    return Column(
      children: [
        _buildCompactHeader(circle, isOwner: isOwner, isMember: isMember),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(
            children: [
              _DetailTabButton(
                icon: Icons.chat_bubble_rounded,
                label: 'Chat',
                selected: _tab == _CircleDetailTab.chat,
                onTap: () => setState(() => _tab = _CircleDetailTab.chat),
              ),
              _DetailTabButton(
                icon: Icons.info_rounded,
                label: 'About',
                selected: _tab == _CircleDetailTab.about,
                onTap: () => setState(() => _tab = _CircleDetailTab.about),
              ),
              _DetailTabButton(
                icon: Icons.people_alt_rounded,
                label: 'Members',
                selected: _tab == _CircleDetailTab.members,
                onTap: () => setState(() => _tab = _CircleDetailTab.members),
              ),
              _DetailTabButton(
                icon: Icons.emoji_events_rounded,
                label: 'Board',
                selected: _tab == _CircleDetailTab.leaderboard,
                onTap: () =>
                    setState(() => _tab = _CircleDetailTab.leaderboard),
              ),
              _DetailTabButton(
                icon: Icons.mark_chat_unread_rounded,
                label: 'Direct',
                selected: _tab == _CircleDetailTab.direct,
                onTap: () => setState(() => _tab = _CircleDetailTab.direct),
              ),
            ],
          ),
        ),
        const Divider(height: 1, color: Color(0xFFCBD5E1)),
        Expanded(
          child: StreamBuilder<List<CircleMessageModel>>(
            stream: provider.watchMessages(circle.id),
            builder: (context, snapshot) {
              final messages = snapshot.data ?? const [];
              switch (_tab) {
                case _CircleDetailTab.chat:
                  return _buildGroupChatTab(
                    context,
                    circle: circle,
                    uid: uid,
                    isMember: isMember,
                    messages: messages,
                  );
                case _CircleDetailTab.about:
                  return _buildAboutTab(
                    context,
                    circle: circle,
                    isMember: isMember,
                    isOwner: isOwner,
                  );
                case _CircleDetailTab.members:
                  return _buildMembersTab(circle);
                case _CircleDetailTab.leaderboard:
                  return _buildLeaderboardTab(circle, uid);
                case _CircleDetailTab.direct:
                  return uid == null
                      ? const SizedBox.shrink()
                      : DirectInboxTab(uid: uid);
              }
            },
          ),
        ),
      ],
    );
  }

  Future<void> _openVideoCall(StudyCircleModel circle) async {
    final start = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Start a group call'),
        content: const Text(
          'A new call room is created and a Join card is posted in this chat, '
          'so members can join with one tap. You open the room first. '
          'Jitsi may ask you to sign in with Google, GitHub or Facebook once '
          'to start it.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.of(ctx).pop(true),
            icon: const Icon(Icons.videocam_rounded, size: 18),
            label: const Text('Start & share'),
          ),
        ],
      ),
    );
    if (start != true || !mounted) return;
    final url = _newCallUrl();
    final posted = await context.read<StudyCircleProvider>().sendMessage(
          circleId: circle.id,
          text: url,
          type: 'call',
        );
    if (!mounted) return;
    if (!posted) {
      showAppSnackBar(
        context,
        'Could not post the call link. Try again.',
        isError: true,
      );
      return;
    }
    await _launchCall(context, url);
  }

  Widget _buildCompactHeader(
    StudyCircleModel circle, {
    required bool isOwner,
    required bool isMember,
  }) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 6, 8, 4),
      child: Row(
        children: [
          IconButton(
            visualDensity: VisualDensity.compact,
            style: IconButton.styleFrom(
              backgroundColor: Colors.white.withValues(alpha: 0.85),
            ),
            onPressed: () => context.go(AppRoutes.studyCircles),
            icon: const Icon(Icons.arrow_back_rounded, size: 20),
          ),
          const SizedBox(width: 8),
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(
                colors: [Color(0xFF1D3E5E), Color(0xFF2A547E)],
              ),
              border: Border.all(color: const Color(0xFFBFDBFE), width: 2),
            ),
            alignment: Alignment.center,
            child: Icon(circle.badgeIcon, color: Colors.white, size: 18),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  circle.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                Text(
                  '${circle.subjectTag} • ${circle.memberCount} members • ${circle.points} pts',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF475569),
                  ),
                ),
              ],
            ),
          ),
          if (isMember) ...[
            IconButton(
              tooltip: 'Group video call',
              visualDensity: VisualDensity.compact,
              style: IconButton.styleFrom(
                backgroundColor: const Color(0xFF16A34A),
                foregroundColor: Colors.white,
              ),
              onPressed: () => _openVideoCall(circle),
              icon: const Icon(Icons.videocam_rounded, size: 18),
            ),
            const SizedBox(width: 4),
          ],
          IconButton(
            tooltip: 'Add member by email',
            visualDensity: VisualDensity.compact,
            style: IconButton.styleFrom(
              backgroundColor: const Color(0xFF1D3E5E),
              foregroundColor: Colors.white,
            ),
            onPressed: () => _openAddByEmailDialog(circle),
            icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
          ),
          PopupMenuButton<String>(
            icon: Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.85),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.more_vert_rounded, size: 18),
            ),
            onSelected: (value) {
              if (value == 'invite') {
                _openAddByEmailDialog(circle);
              } else if (value == 'leave') {
                _confirmLeaveOrDelete(circle, isOwner);
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'invite',
                child: Row(
                  children: [
                    Icon(Icons.email_outlined, size: 18),
                    SizedBox(width: 8),
                    Text('Add Member by Email'),
                  ],
                ),
              ),
              if (isMember)
                PopupMenuItem(
                  value: 'leave',
                  child: Row(
                    children: [
                      Icon(
                        isOwner
                            ? Icons.delete_outline_rounded
                            : Icons.logout_rounded,
                        size: 18,
                        color: Colors.red,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        isOwner ? 'Delete Group' : 'Leave Group',
                        style: const TextStyle(color: Colors.red),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildGroupChatTab(
    BuildContext context, {
    required StudyCircleModel circle,
    required String? uid,
    required bool isMember,
    required List<CircleMessageModel> messages,
  }) {
    final provider = context.read<StudyCircleProvider>();
    final pinnedMessages = messages.where((m) => m.isPinned).toList();

    return Column(
      children: [
        // Pinned Messages Bar
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          decoration: BoxDecoration(
            color: pinnedMessages.isNotEmpty
                ? const Color(0xFFFFFBEB)
                : Colors.white.withValues(alpha: 0.75),
            border: const Border(
              bottom: BorderSide(color: Color(0xFFE2E8F0)),
            ),
          ),
          child: Row(
            children: [
              Icon(
                Icons.push_pin_rounded,
                size: 16,
                color: pinnedMessages.isNotEmpty
                    ? const Color(0xFFD97706)
                    : const Color(0xFF64748B),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  pinnedMessages.isEmpty
                      ? 'No pinned messages yet'
                      : (pinnedMessages.first.text.isNotEmpty
                          ? pinnedMessages.first.text
                          : (pinnedMessages.first.hasNote
                              ? 'Note: ${pinnedMessages.first.noteTitle}'
                              : (pinnedMessages.first.hasAttachments
                                  ? 'Attachment: ${pinnedMessages.first.attachments.first.name}'
                                  : 'Pinned photo'))),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: pinnedMessages.isNotEmpty
                        ? const Color(0xFF92400E)
                        : const Color(0xFF64748B),
                  ),
                ),
              ),
              TextButton(
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  foregroundColor: const Color(0xFF1D3E5E),
                ),
                onPressed: () =>
                    _openPinnedMessagesSheet(circle, pinnedMessages, uid),
                child: Text(
                  'Pinned (${pinnedMessages.length})',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
        ),

        Expanded(
          child: messages.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.forum_outlined,
                          size: 42,
                          color: Color(0xFF1D3E5E),
                        ),
                        const SizedBox(height: 10),
                        const Text(
                          'Start your study group discussion!',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Chat with friends, attach study notes, pictures or files, pin important messages, or post a problem (+50 pts)!',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.separated(
                  reverse: true,
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  itemCount: messages.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final msg = messages[index];
                    return _GroupChatBubbleCard(
                      circleId: circle.id,
                      message: msg,
                      currentUid: uid,
                      onLike: () => provider.toggleLike(
                        circleId: circle.id,
                        message: msg,
                      ),
                      onSolveOrReply: () =>
                          _openRepliesAndSolveSheet(circle, msg),
                      onTogglePin: isMember
                          ? () => _togglePinGroupMessage(circle, msg)
                          : null,
                        onDelete: isMember ? () => _confirmDeleteGroupMessage(circle, msg) : null,
                    );
                  },
                ),
        ),

        // Bottom Group Chat Composer
        if (!isMember)
          Padding(
            padding: const EdgeInsets.all(14),
            child: SizedBox(
              width: double.infinity,
              height: 46,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF1D3E5E),
                ),
                onPressed: () => provider.joinCircle(circle.id),
                icon: const Icon(Icons.group_add_rounded),
                label: const Text('Join Group to Chat & Solve Problems'),
              ),
            ),
          )
        else
          Container(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.95),
              border: const Border(top: BorderSide(color: Color(0xFFE2E8F0))),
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
                        separatorBuilder: (_, _) => const SizedBox(width: 8),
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
                              size: 16,
                              color: Color(0xFF1D3E5E),
                            ),
                            label: Text(
                              'Note: ${_attachedNote!.title}',
                              style: const TextStyle(fontSize: 11.5),
                            ),
                            onDeleted: () =>
                                setState(() => _attachedNote = null),
                          ),
                        for (int i = 0; i < _attachedFiles.length; i++)
                          Chip(
                            avatar: const Icon(
                              Icons.attach_file_rounded,
                              size: 16,
                              color: Color(0xFF0369A1),
                            ),
                            label: Text(
                              _attachedFiles[i].name,
                              style: const TextStyle(fontSize: 11.5),
                            ),
                            onDeleted: () =>
                                setState(() => _attachedFiles.removeAt(i)),
                          ),
                      ],
                    ),
                  ),

                // Quick Attachment & Problem Mode Bar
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
                        onPressed: _pickImageAttachment,
                        visualDensity: VisualDensity.compact,
                      ),
                      const SizedBox(width: 6),
                      ActionChip(
                        avatar: const Icon(Icons.note_add_outlined, size: 16),
                        label: const Text(
                          'Study Note',
                          style: TextStyle(fontSize: 11.5),
                        ),
                        onPressed: _pickStudyNoteAttachment,
                        visualDensity: VisualDensity.compact,
                      ),
                      const SizedBox(width: 6),
                      ActionChip(
                        avatar: const Icon(Icons.attach_file_rounded, size: 16),
                        label: const Text(
                          'Attachment',
                          style: TextStyle(fontSize: 11.5),
                        ),
                        onPressed: _pickFileAttachment,
                        visualDensity: VisualDensity.compact,
                      ),
                      const SizedBox(width: 6),
                      FilterChip(
                        avatar: Icon(
                          Icons.psychology_alt_rounded,
                          size: 16,
                          color: _isProblemMode
                              ? Colors.white
                              : const Color(0xFFB45309),
                        ),
                        label: Text(
                          'Problem',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: _isProblemMode
                                ? Colors.white
                                : const Color(0xFFB45309),
                          ),
                        ),
                        selected: _isProblemMode,
                        selectedColor: const Color(0xFFD97706),
                        onSelected: (v) => setState(() => _isProblemMode = v),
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
                        controller: _msgCtrl,
                        onSubmitted: (_) => _sendGroupMessage(circle),
                        decoration: InputDecoration(
                          hintText: _isProblemMode
                              ? 'Post a problem for peers to solve (+50 pts)...'
                              : 'Write a message to the group...',
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filled(
                      style: IconButton.styleFrom(
                        backgroundColor: _isProblemMode
                            ? const Color(0xFFD97706)
                            : const Color(0xFF1D3E5E),
                      ),
                      onPressed:
                          _sending ? null : () => _sendGroupMessage(circle),
                      icon: const Icon(Icons.send_rounded),
                    ),
                  ],
                ),
              ],
            ),
          ),
      ],
    );
  }
  Widget _buildAboutTab(
    BuildContext context, {
    required StudyCircleModel circle,
    required bool isMember,
    required bool isOwner,
  }) {
    final provider = context.read<StudyCircleProvider>();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        GlowTiltCard(
          radius: 22,
          padding: const EdgeInsets.all(16),
          tiltIntensity: 0.18,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.info_rounded, size: 19, color: Color(0xFF1D3E5E)),
                  SizedBox(width: 6),
                  Text(
                    'About This Study Group',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                circle.description,
                style: const TextStyle(
                  fontSize: 13,
                  height: 1.4,
                  color: Color(0xFF334155),
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final tag in circle.effectiveTags)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFDBEAFE),
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(
                        tag,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF1D3E5E),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _MiniInfoStatCard(
                icon: Icons.workspace_premium_rounded,
                iconColor: const Color(0xFFF59E0B),
                label: 'Created By',
                value: circle.creatorName,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _MiniInfoStatCard(
                icon: Icons.groups_rounded,
                iconColor: const Color(0xFF1D3E5E),
                label: 'Members',
                value: '${circle.memberCount}',
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _MiniInfoStatCard(
                icon: Icons.emoji_events_rounded,
                iconColor: const Color(0xFFF59E0B),
                label: 'Total Points',
                value: '${circle.points}',
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        SizedBox(
          width: double.infinity,
          height: 46,
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF1D3E5E),
            ),
            onPressed: () => _openAddByEmailDialog(circle),
            icon: const Icon(Icons.person_add_alt_1_rounded),
            label: const Text(
              'Add Classmates by Email',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ),
        if (isMember) ...[
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () => _confirmLeaveOrDelete(circle, isOwner),
            icon: Icon(
              isOwner ? Icons.delete_outline_rounded : Icons.logout_rounded,
            ),
            label: Text(isOwner ? 'Delete Group' : 'Leave Group'),
          ),
        ] else ...[
          const SizedBox(height: 10),
          FilledButton(
            onPressed: () => provider.joinCircle(circle.id),
            child: const Text('Join Group'),
          ),
        ],
      ],
    );
  }

  Widget _buildMembersTab(StudyCircleModel circle) {
    final entries = circle.leaderboard;
    final provider = context.read<StudyCircleProvider>();
    final uid = provider.currentUid;
    final morphMembers = [
      for (final m in entries)
        MemberPropicItem(
          id: m.uid,
          name: m.uid == uid ? '${m.name} (You)' : m.name,
          avatarId: m.uid == uid ? provider.selectedAvatarId : m.avatarId,
          photoBase64: provider.photoForUser(m.uid, fallback: m.photoBase64),
          isActive: m.uid == uid,
        ),
    ];
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        MemberPropicMorphPill(
          title: 'Group Members & Propic',
          members: morphMembers,
          selectedAvatarId: provider.selectedAvatarId,
          onSelectAvatar: (avatarId) {
            provider.selectPropic(avatarId, circleId: circle.id);
            showAppSnackBar(context, 'Group Propic updated!');
          },
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          height: 44,
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF1D3E5E),
            ),
            onPressed: () => _openAddByEmailDialog(circle),
            icon: const Icon(Icons.email_outlined, size: 18),
            label: const Text(
              'Add Friend by Email',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ),
        const SizedBox(height: 12),
        for (final member in entries) ...[
          GlowTiltCard(
            radius: 18,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            tiltIntensity: 0.15,
            child: Row(
              children: [
                UserAvatarWidget(
                  name: member.name,
                  photoBase64: provider.photoForUser(
                    member.uid,
                    fallback: member.photoBase64,
                  ),
                  avatarId: member.avatarId,
                  radius: 20,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        member.uid == uid ? '${member.name} (You)' : member.name,
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      if (member.email.isNotEmpty)
                        Text(
                          member.email,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      Text(
                        '${member.points} pts earned',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF1D3E5E),
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: member.isOwner
                        ? const Color(0xFFFEF3C7)
                        : const Color(0xFFDBEAFE),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    member.isOwner ? '👑 Owner' : 'Member',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: member.isOwner
                          ? const Color(0xFFB45309)
                          : const Color(0xFF1D3E5E),
                    ),
                  ),
                ),
                if (uid != null && member.uid != uid)
                  IconButton(
                    tooltip: 'Message ${member.name}',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => showDirectChatSheet(
                      context,
                      otherUid: member.uid,
                      otherName: member.name,
                    ),
                    icon: const Icon(
                      Icons.chat_rounded,
                      size: 20,
                      color: Color(0xFF1D3E5E),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }

  Widget _buildLeaderboardTab(StudyCircleModel circle, String? uid) {
    final entries = circle.leaderboard;
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: entries.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final entry = entries[index];
        final rank = index + 1;
        final medalColor = rank == 1
            ? const Color(0xFFF59E0B)
            : (rank == 2
                ? const Color(0xFF64748B)
                : (rank == 3
                    ? const Color(0xFFB45309)
                    : const Color(0xFF1D3E5E)));
        return GlowTiltCard(
          radius: 18,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          tiltIntensity: 0.15,
          child: Row(
            children: [
              CircleAvatar(
                radius: 16,
                backgroundColor: medalColor.withValues(alpha: 0.16),
                child: Text(
                  '#$rank',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                    color: medalColor,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              UserAvatarWidget(name: entry.name, photoBase64: context.read<StudyCircleProvider>().photoForUser(entry.uid, fallback: entry.photoBase64), avatarId: entry.avatarId, radius: 18),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.uid == uid ? '${entry.name} (You)' : entry.name,
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    if (rank == 1)
                      const Text(
                        '\u{1F3C6} Top Problem Solver',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFFB45309),
                        ),
                      ),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF7ED),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  '\u{1F525} ${entry.points} pts',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFFC2410C),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

String _newCallUrl() {
  const alphabet = 'abcdefghijklmnopqrstuvwxyz0123456789';
  final rnd = math.Random.secure();
  final code = List.generate(
    10,
    (_) => alphabet[rnd.nextInt(alphabet.length)],
  ).join();
  return 'https://meet.jit.si/FocusFlow-$code';
}

Future<void> _launchCall(BuildContext context, String url) async {
  var opened = false;
  try {
    opened = await launchUrl(
      Uri.parse(url),
      mode: LaunchMode.externalApplication,
    );
  } catch (_) {
    opened = false;
  }
  if (!opened && context.mounted) {
    showAppSnackBar(
      context,
      'Could not open the call. Link: $url',
      isError: true,
    );
  }
}

class _GroupChatBubbleCard extends StatelessWidget {
  const _GroupChatBubbleCard({
    required this.circleId,
    required this.message,
    required this.currentUid,
    required this.onLike,
    required this.onSolveOrReply,
    this.onTogglePin,
    this.onDelete,
  });

  final String circleId;
  final CircleMessageModel message;
  final String? currentUid;
  final VoidCallback onLike;
  final VoidCallback onSolveOrReply;
  final VoidCallback? onTogglePin;
  final VoidCallback? onDelete;

  void _showFullNoteDialog(BuildContext context) {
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
                message.noteTitle.isEmpty ? 'Study Note' : message.noteTitle,
                style: const TextStyle(fontWeight: FontWeight.w900),
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: SelectableText(
            message.noteContent.isEmpty ? '(No content)' : message.noteContent,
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

  void _showFullImageDialog(BuildContext context, String b64) {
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
      final provider = context.read<StudyCircleProvider>();
      if (att.isChunked && context.mounted) {
        showAppSnackBar(
          context,
          'Downloading ${att.name} (${att.formattedSize})...',
        );
      }
      final bytes = await provider.loadAttachmentBytes(
        circleId: circleId,
        messageId: message.id,
        attachment: att,
      );
      final saved = await saveOrDownloadAttachment(
        bytes: bytes,
        fileName: att.name,
        extension: att.extension,
      );
      if (context.mounted) {
        showAppSnackBar(context, saved ?? 'Downloaded ${att.name}');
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
    final liked = message.isLikedBy(currentUid);

    return Align(
      alignment: Alignment.centerLeft,
      child: GestureDetector(
        onLongPress: onDelete,
        child: GlowTiltCard(
          radius: 20,
          padding: const EdgeInsets.all(14),
          tiltIntensity: 0.14,
          borderColor: message.isPinned ? const Color(0xFFF59E0B) : null,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (message.isPinned)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF3C7),
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.push_pin_rounded,
                          size: 12,
                          color: Color(0xFFD97706),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          message.pinnedByName.isNotEmpty
                              ? 'Pinned by ${message.pinnedByName}'
                              : 'Pinned',
                          style: const TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFFB45309),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  UserAvatarWidget(
                    name: message.senderName,
                    photoBase64: context.read<StudyCircleProvider>().photoForUser(
                          message.senderId,
                          fallback: message.senderPhotoBase64,
                        ),
                    avatarId: message.senderAvatar,
                    radius: 18,
                  ),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          message.senderName,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          _timeAgo(message.createdAt),
                          style: const TextStyle(
                            fontSize: 11,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ),
                  ),
              if (message.isProblem && !message.isDeletedForEveryone)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: message.isSolved
                        ? const Color(0xFFDCFCE7)
                        : const Color(0xFFFEF3C7),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    message.isSolved
                        ? 'Solved by ${message.solvedByName}'
                        : 'Problem (+50 pts)',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      color: message.isSolved
                          ? const Color(0xFF15803D)
                          : const Color(0xFFB45309),
                    ),
                  ),
                ),
              if (onDelete != null) ...[
                const SizedBox(width: 4),
                IconButton(
                  onPressed: onDelete,
                  tooltip: 'Delete message',
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
                  icon: const Icon(
                    Icons.delete_outline_rounded,
                    size: 18,
                    color: Color(0xFF94A3B8),
                  ),
                ),
              ],
            ],
          ),
          if (message.isDeletedForEveryone) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.block_rounded,
                    size: 15,
                    color: Color(0xFF64748B),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      message.senderId == currentUid
                          ? 'You deleted this message'
                          : 'This message was deleted',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontStyle: FontStyle.italic,
                        color: Color(0xFF64748B),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ] else ...[
            if (message.type == 'call') ...[
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFECFDF5),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFF86EFAC)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: const Color(0xFF16A34A),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            Icons.videocam_rounded,
                            color: Colors.white,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Video call started',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w900,
                                  color: Color(0xFF14532D),
                                ),
                              ),
                              Text(
                                'by ${message.senderName}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Color(0xFF166534),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFF16A34A),
                            ),
                            onPressed: () => _launchCall(context, message.text),
                            icon: const Icon(Icons.login_rounded, size: 18),
                            label: const Text(
                              'Join call',
                              style: TextStyle(fontWeight: FontWeight.w800),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        IconButton(
                          tooltip: 'Copy link',
                          onPressed: () async {
                            await Clipboard.setData(
                              ClipboardData(text: message.text),
                            );
                            if (context.mounted) {
                              showAppSnackBar(context, 'Call link copied');
                            }
                          },
                          icon: const Icon(Icons.link_rounded),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ] else if (message.text.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              message.text,
              style: const TextStyle(
                fontSize: 13.5,
                height: 1.4,
                color: Color(0xFF1E293B),
              ),
            ),
          ],

          // Attached Study Note Card
          if (message.hasNote) ...[
            const SizedBox(height: 10),
            InkWell(
              onTap: () => _showFullNoteDialog(context),
              borderRadius: BorderRadius.circular(14),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFEFF6FF),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFBFDBFE)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.note_alt_rounded,
                          size: 16,
                          color: Color(0xFF1D3E5E),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            message.noteTitle,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w900,
                              color: Color(0xFF1D3E5E),
                            ),
                          ),
                        ),
                        const Icon(
                          Icons.open_in_new_rounded,
                          size: 14,
                          color: Color(0xFF2563EB),
                        ),
                      ],
                    ),
                    if (message.noteContent.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        message.noteContent,
                        maxLines: 4,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF334155),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],

          // Attached Pictures (compact, natural aspect ratio)
          if (message.hasImage) ...[
            const SizedBox(height: 8),
            if (message.imageBase64List.length == 1)
              GestureDetector(
                onTap: () =>
                    _showFullImageDialog(context, message.imageBase64List.first),
                child: Align(
                  alignment: Alignment.centerLeft,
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
                          base64Decode(message.imageBase64List.first),
                          fit: BoxFit.contain,
                          gaplessPlayback: true,
                          errorBuilder: (_, _, _) => const SizedBox.shrink(),
                        ),
                      ),
                    ),
                  ),
                ),
              )
            else
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final img in message.imageBase64List)
                    GestureDetector(
                      onTap: () => _showFullImageDialog(context, img),
                      child: Container(
                        width: 110,
                        height: 110,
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
              ),
          ],

          // File Attachments
          if (message.hasAttachments) ...[
            const SizedBox(height: 10),
            for (final att in message.attachments)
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
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.attach_file_rounded,
                          size: 18,
                          color: Color(0xFF1D3E5E),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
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

          const SizedBox(height: 10),
          Row(
            children: [
              InkWell(
                onTap: onLike,
                borderRadius: BorderRadius.circular(99),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      liked
                          ? Icons.favorite_rounded
                          : Icons.favorite_border_rounded,
                      size: 18,
                      color: const Color(0xFFEC4899),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${message.likedBy.length}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              InkWell(
                onTap: onSolveOrReply,
                borderRadius: BorderRadius.circular(99),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.chat_bubble_outline_rounded,
                      size: 17,
                      color: Color(0xFF64748B),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${message.replyCount} replies',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              if (onTogglePin != null) ...[
                const SizedBox(width: 14),
                InkWell(
                  onTap: onTogglePin,
                  borderRadius: BorderRadius.circular(99),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        message.isPinned
                            ? Icons.push_pin_rounded
                            : Icons.push_pin_outlined,
                        size: 17,
                        color: message.isPinned
                            ? const Color(0xFFD97706)
                            : const Color(0xFF64748B),
                      ),
                      const SizedBox(width: 3),
                      Text(
                        message.isPinned ? 'Unpin' : 'Pin',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: message.isPinned
                              ? const Color(0xFFB45309)
                              : const Color(0xFF475569),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const Spacer(),
              if (message.isProblem)
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: message.isSolved
                        ? const Color(0xFFDCFCE7)
                        : const Color(0xFF16A34A),
                    foregroundColor: message.isSolved
                        ? const Color(0xFF15803D)
                        : Colors.white,
                    minimumSize: const Size(0, 32),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                  onPressed: onSolveOrReply,
                  icon: Icon(
                    message.isSolved
                        ? Icons.check_circle_rounded
                        : Icons.emoji_events_rounded,
                    size: 15,
                  ),
                  label: Text(
                    message.isSolved ? 'View Solution' : 'Solve (+50 pts)',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    ),
    ),
  );
  }
}

class _PropicCircle extends StatelessWidget {
  const _PropicCircle({required this.avatarId, required this.radius});

  final String avatarId;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final opt = CircleAvatarCatalog.byId(avatarId);
    return Container(
      width: radius * 2,
      height: radius * 2,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(colors: opt.bgColors),
      ),
      alignment: Alignment.center,
      child: Icon(opt.icon, size: radius, color: Colors.white),
    );
  }
}

class _DetailTabButton extends StatelessWidget {
  const _DetailTabButton({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? const Color(0xFF1D3E5E) : const Color(0xFF475569);
    return Expanded(
      child: InkWell(
        onTap: onTap,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, size: 15, color: color),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight:
                            selected ? FontWeight.w800 : FontWeight.w600,
                        color: color,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              height: 3,
              width: selected ? 44 : 0,
              decoration: BoxDecoration(
                color: const Color(0xFF1D3E5E),
                borderRadius: BorderRadius.circular(99),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniInfoStatCard extends StatelessWidget {
  const _MiniInfoStatCard({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final Color iconColor;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return GlowTiltCard(
      radius: 18,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      tiltIntensity: 0.15,
      child: Row(
        children: [
          Icon(icon, size: 22, color: iconColor),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    color: Color(0xFF64748B),
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}





