import 'package:focusflow/services/fcm_service.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/direct_chat_model.dart';

class DirectChatRepository {
  DirectChatRepository({FirebaseFirestore? firestore})
      : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  static const int _inlineThresholdBytes = 450 * 1024;
  static const int _chunkSizeBytes = 550 * 1024;

  /// All personal chats of [uid] that have at least one message.
  Stream<List<DirectChatModel>> watchChats(String uid) {
    return _db
        .collection('directChats')
        .where('members', arrayContains: uid)
        .snapshots()
        .map((snap) {
      final list = snap.docs
          .map((d) => DirectChatModel.fromMap(d.id, d.data()))
          .where((c) => c.lastMessage.isNotEmpty)
          .toList();
      list.sort((a, b) {
        final ad = a.updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        final bd = b.updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        return bd.compareTo(ad);
      });
      return list;
    });
  }

  /// Creates the chat document if needed (members are always sorted).
  Future<String> ensureChat({
    required String me,
    required String myName,
    required String other,
    required String otherName,
  }) async {
    final id = directChatId(me, other);
    final members = [me, other]..sort();
    await _db.collection('directChats').doc(id).set({
      'members': members,
      'names': {me: myName, other: otherName},
    }, SetOptions(merge: true));
    return id;
  }

  Stream<List<DirectMessageModel>> watchMessages(String chatId) {
    return _db
        .collection('directChats')
        .doc(chatId)
        .collection('messages')
        .orderBy('createdAt', descending: true)
        .limit(100)
        .snapshots()
        .map(
          (snap) => snap.docs
              .map((d) => DirectMessageModel.fromMap(d.id, d.data()))
              .toList(),
        );
  }

  Future<void> send({
    required String chatId,
    required String me,
    required String myName,
    required String other,
    required String text,
    String noteTitle = '',
    String noteContent = '',
    List<String> imageBase64List = const [],
    List<DirectAttachment> attachments = const [],
  }) async {
    final cleanText = text.trim();
    final cleanNoteTitle = noteTitle.trim();
    final cleanNoteContent = noteContent.trim();
    final preview = cleanText.isNotEmpty
        ? cleanText
        : (cleanNoteTitle.isNotEmpty
            ? 'Note: $cleanNoteTitle'
            : (attachments.isNotEmpty
                ? 'Attachment: ${attachments.first.name}'
                : (imageBase64List.length > 1
                    ? 'Sent ${imageBase64List.length} photos'
                    : 'Sent a photo')));

    final chatRef = _db.collection('directChats').doc(chatId);
    final msgRef = chatRef.collection('messages').doc();
    final preparedAttachments = [{'a': null as dynamic}]..clear();
    final chunkWrites = [{'a': null as dynamic}]..clear();

    for (int i = 0; i < attachments.length; i++) {
      final att = attachments[i];
      if (att.base64Data.isEmpty) {
        preparedAttachments.add(att.toMap());
        continue;
      }
      final rawBytes = base64Decode(att.base64Data);
      if (rawBytes.length <= _inlineThresholdBytes) {
        preparedAttachments.add(att.toMap());
      } else {
        final attId = 'att_${DateTime.now().microsecondsSinceEpoch}_$i';
        int chunkIdx = 0;
        for (int offset = 0;
            offset < rawBytes.length;
            offset += _chunkSizeBytes) {
          final end = (offset + _chunkSizeBytes < rawBytes.length)
              ? offset + _chunkSizeBytes
              : rawBytes.length;
          final slice = Uint8List.sublistView(rawBytes, offset, end);
          chunkWrites.add({
            'docId': '${attId}_$chunkIdx',
            'data': <String, dynamic>{
              'attachmentId': attId,
              'index': chunkIdx,
              'data': base64Encode(slice),
            },
          });
          chunkIdx++;
        }
        preparedAttachments.add(
          DirectAttachment(
            name: att.name,
            extension: att.extension,
            sizeBytes: rawBytes.length,
            base64Data: '',
            attachmentId: attId,
            chunkCount: chunkIdx,
          ).toMap(),
        );
      }
    }

    final batch = _db.batch();
    batch.set(msgRef, {
      'senderId': me,
      'senderName': myName,
      'text': cleanText,
      'noteTitle': cleanNoteTitle,
      'noteContent': cleanNoteContent,
      'imageBase64List': imageBase64List,
      'attachments': preparedAttachments,
      'isPinned': false,
      'pinnedByUid': '',
      'pinnedByName': '',
      'createdAt': FieldValue.serverTimestamp(),
    });
    batch.update(chatRef, {
      'lastMessage': preview,
      'lastSenderId': me,
      'unreadFor': other,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    await batch.commit();

    for (int i = 0; i < chunkWrites.length; i += 8) {
      final chunkBatch = _db.batch();
      final end = (i + 8 < chunkWrites.length) ? i + 8 : chunkWrites.length;
      for (int j = i; j < end; j++) {
        final item = chunkWrites[j];
        final chunkRef =
            msgRef.collection('chunks').doc(item['docId'] as String);
        chunkBatch.set(chunkRef, item['data'] as Map<String, dynamic>);
      }
      await chunkBatch.commit();
    }

    final senderLabel = myName.trim().isEmpty ? 'Student' : myName.trim();
    unawaited(
      FcmService.sendPushNotification(
        type: 'direct',
        targetId: chatId,
        title: senderLabel,
        body: preview,
      ),
    );
  }

  Future<Uint8List> loadAttachmentBytes({
    required String chatId,
    required String messageId,
    required DirectAttachment attachment,
  }) async {
    if (attachment.base64Data.isNotEmpty) {
      return base64Decode(attachment.base64Data);
    }
    if (!attachment.isChunked) {
      return Uint8List(0);
    }
    final snap = await _db
        .collection('directChats')
        .doc(chatId)
        .collection('messages')
        .doc(messageId)
        .collection('chunks')
        .where('attachmentId', isEqualTo: attachment.attachmentId)
        .get();

    final docs = snap.docs.toList()
      ..sort((a, b) {
        final ai = a.data()['index'] is int
            ? a.data()['index'] as int
            : int.tryParse('${a.data()['index'] ?? 0}') ?? 0;
        final bi = b.data()['index'] is int
            ? b.data()['index'] as int
            : int.tryParse('${b.data()['index'] ?? 0}') ?? 0;
        return ai.compareTo(bi);
      });

    final builder = BytesBuilder(copy: false);
    for (final doc in docs) {
      final b64 = (doc.data()['data'] ?? '').toString();
      if (b64.isNotEmpty) {
        builder.add(base64Decode(b64));
      }
    }
    return builder.takeBytes();
  }

  Future<void> togglePinMessage({
    required String chatId,
    required String messageId,
    required bool isPinned,
    required String uid,
    required String userName,
  }) {
    return _db
        .collection('directChats')
        .doc(chatId)
        .collection('messages')
        .doc(messageId)
        .update({
      'isPinned': isPinned,
      'pinnedByUid': isPinned ? uid : '',
      'pinnedByName': isPinned ? userName : '',
      'pinnedAt': isPinned ? FieldValue.serverTimestamp() : null,
    });
  }

  Future<void> markRead(String chatId) {
    return _db.collection('directChats').doc(chatId).update({'unreadFor': ''});
  }
}