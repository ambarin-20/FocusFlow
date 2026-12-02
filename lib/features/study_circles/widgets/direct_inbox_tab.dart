import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/widgets/user_avatar_widget.dart';
import '../../../models/direct_chat_model.dart';
import '../../../providers/study_circle_provider.dart';
import '../../../repositories/direct_chat_repository.dart';
import 'direct_chat_sheet.dart';

String _ago(DateTime? dt) {
  if (dt == null) return '';
  final diff = DateTime.now().difference(dt);
  if (diff.inMinutes < 1) return 'Now';
  if (diff.inMinutes < 60) return '${diff.inMinutes}m';
  if (diff.inHours < 24) return '${diff.inHours}h';
  return '${diff.inDays}d';
}

/// List of all personal chats of the signed-in user.
class DirectInboxTab extends StatefulWidget {
  const DirectInboxTab({super.key, required this.uid});

  final String uid;

  @override
  State<DirectInboxTab> createState() => _DirectInboxTabState();
}

class _DirectInboxTabState extends State<DirectInboxTab> {
  late final Stream<List<DirectChatModel>> _stream =
      DirectChatRepository().watchChats(widget.uid);

  @override
  Widget build(BuildContext context) {
    final provider = context.read<StudyCircleProvider>();
    return StreamBuilder<List<DirectChatModel>>(
      stream: _stream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'Could not load personal messages. Check your connection and Firestore rules.',
                textAlign: TextAlign.center,
              ),
            ),
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final chats = snapshot.data!;
        if (chats.isEmpty) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.mark_chat_unread_outlined,
                      size: 42, color: Color(0xFF1D3E5E)),
                  SizedBox(height: 10),
                  Text(
                    'No personal messages yet',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'Open the Members tab and tap the message icon next to a member to start a private chat.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
                  ),
                ],
              ),
            ),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: chats.length,
          separatorBuilder: (_, _) => const SizedBox(height: 8),
          itemBuilder: (context, i) {
            final chat = chats[i];
            final other = chat.otherUid(widget.uid);
            final name = chat.otherName(widget.uid);
            final unread = chat.isUnread(widget.uid);
            final mine = chat.lastSenderId == widget.uid;
            return Material(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: other.isEmpty
                    ? null
                    : () => showDirectChatSheet(
                          context,
                          otherUid: other,
                          otherName: name,
                        ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  child: Row(
                    children: [
                      UserAvatarWidget(
                        name: name,
                        photoBase64: provider.photoForUser(other),
                        avatarId: 'scholar',
                        radius: 22,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontWeight:
                                    unread ? FontWeight.w900 : FontWeight.w700,
                              ),
                            ),
                            Text(
                              '${mine ? 'You: ' : ''}${chat.lastMessage}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12.5,
                                color: unread
                                    ? const Color(0xFF0F172A)
                                    : const Color(0xFF64748B),
                                fontWeight:
                                    unread ? FontWeight.w700 : FontWeight.w400,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            _ago(chat.updatedAt),
                            style: const TextStyle(
                              fontSize: 11,
                              color: Color(0xFF94A3B8),
                            ),
                          ),
                          const SizedBox(height: 4),
                          if (unread)
                            Container(
                              width: 10,
                              height: 10,
                              decoration: const BoxDecoration(
                                color: Color(0xFF2563EB),
                                shape: BoxShape.circle,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}
