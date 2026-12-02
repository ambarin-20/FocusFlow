import 'package:focusflow/services/fcm_service.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/study_circle_model.dart';

class StudyCircleRepository {
  StudyCircleRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  static const int _inlineThresholdBytes = 450 * 1024;
  static const int _chunkSizeBytes = 550 * 1024;

  Future<void> syncUserDirectory({
    required String uid,
    required String name,
    required String email,
    String? avatarId,
    String? photoBase64,
  }) async {
    final cleanEmail = email.trim().toLowerCase();
    if (cleanEmail.isEmpty) return;
    final cleanName = name.trim().isEmpty ? 'Student' : name.trim();
    final payload = <String, dynamic>{
      'uid': uid,
      'name': cleanName,
      'email': cleanEmail,
      'updatedAt': FieldValue.serverTimestamp(),
    };
    if (avatarId != null && avatarId.isNotEmpty) {
      payload['avatarId'] = avatarId;
    }
    if (photoBase64 != null) {
      payload['photoBase64'] = photoBase64;
    }
    await _firestore
        .collection('circleUsers')
        .doc(uid)
        .set(payload, SetOptions(merge: true));
  }

  Stream<List<CircleDirectoryUser>> watchDirectoryUsers() {
    return _firestore
        .collection('circleUsers')
        .limit(200)
        .snapshots()
        .asyncMap((snap) async {
      final byUid = <String, CircleDirectoryUser>{};
      final seenEmails = <String>{};

      for (final doc in snap.docs) {
        final user = CircleDirectoryUser.fromDoc(doc);
        byUid[user.uid] = user;
        if (user.email.isNotEmpty) {
          seenEmails.add(user.email.trim().toLowerCase());
        }
      }

      try {
        final usersSnap =
            await _firestore.collection('users').limit(200).get();
        for (final doc in usersSnap.docs) {
          final raw = doc.data();
          final userPhoto = (raw['photoBase64'] ?? '').toString();
          if (byUid.containsKey(doc.id)) {
            final existing = byUid[doc.id]!;
            if (existing.photoBase64.isEmpty && userPhoto.isNotEmpty) {
              byUid[doc.id] = CircleDirectoryUser(
                uid: existing.uid,
                name: existing.name,
                email: existing.email,
                avatarId: existing.avatarId,
                photoBase64: userPhoto,
              );
            }
            continue;
          }
          final email = (raw['email'] ?? '').toString().trim().toLowerCase();
          if (email.isEmpty || seenEmails.contains(email)) continue;
          final rawName =
              (raw['name'] ?? raw['displayName'] ?? raw['fullName'] ?? '')
                  .toString()
                  .trim();
          final name = rawName.isEmpty ? email.split('@').first : rawName;
          byUid[doc.id] = CircleDirectoryUser(
            uid: doc.id,
            name: name,
            email: email,
            avatarId: (raw['avatarId'] ?? 'scholar').toString(),
            photoBase64: userPhoto,
          );
          seenEmails.add(email);
        }
      } catch (_) {}

      final list = byUid.values.toList()
        ..sort(
          (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
        );
      return list;
    });
  }

  Future<CircleDirectoryUser?> findUserByEmail(String email) async {
    final clean = email.trim().toLowerCase();
    if (clean.isEmpty) return null;
    final snap = await _firestore
        .collection('circleUsers')
        .where('email', isEqualTo: clean)
        .limit(1)
        .get();
    if (snap.docs.isNotEmpty) {
      return CircleDirectoryUser.fromDoc(snap.docs.first);
    }

    try {
      final usersSnap = await _firestore
          .collection('users')
          .where('email', isEqualTo: clean)
          .limit(1)
          .get();
      if (usersSnap.docs.isNotEmpty) {
        final doc = usersSnap.docs.first;
        final raw = doc.data();
        final rawName =
            (raw['name'] ?? raw['displayName'] ?? raw['fullName'] ?? '')
                .toString()
                .trim();
        return CircleDirectoryUser(
          uid: doc.id,
          name: rawName.isEmpty ? clean.split('@').first : rawName,
          email: clean,
          avatarId: (raw['avatarId'] ?? 'scholar').toString(),
          photoBase64: (raw['photoBase64'] ?? '').toString(),
        );
      }
    } catch (_) {}
    return null;
  }

  Stream<List<StudyCircleModel>> watchCircles() {
    return _firestore
        .collection('studyCircles')
        .orderBy('updatedAt', descending: true)
        .limit(40)
        .snapshots()
        .map((snap) => snap.docs.map(StudyCircleModel.fromDoc).toList());
  }

  Stream<List<CircleActivityModel>> watchRecentActivities() {
    return _firestore
        .collection('circleActivities')
        .orderBy('createdAt', descending: true)
        .limit(30)
        .snapshots()
        .map((snap) => snap.docs.map(CircleActivityModel.fromDoc).toList());
  }

  Future<void> _logActivity({
    required String circleId,
    required String circleName,
    required String actorId,
    required String actorName,
    required String summary,
    required String kind,
  }) async {
    await _firestore.collection('circleActivities').add({
      'circleId': circleId,
      'circleName': circleName,
      'actorId': actorId,
      'actorName': actorName,
      'summary': summary,
      'kind': kind,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<String> createCircle({
    required String uid,
    required String creatorName,
    required String creatorEmail,
    required String creatorAvatar,
    String creatorPhotoBase64 = '',
    required String name,
    required String department,
  }) async {
    final cleanCreator =
        creatorName.trim().isEmpty ? 'Student' : creatorName.trim();
    final cleanEmail = creatorEmail.trim().toLowerCase();
    final cleanName = name.trim();
    final cleanDept =
        department.trim().isEmpty ? 'Computer Science' : department.trim();

    final doc = _firestore.collection('studyCircles').doc();
    await doc.set({
      'name': cleanName,
      'description': 'Discuss, solve problems and share notes in $cleanDept!',
      'subjectTag': cleanDept,
      'tags': [cleanDept, 'Study Group', 'Problem Solving'],
      'iconKey': 'code',
      'points': 100,
      'activeGoal': '',
      'accentColor': 0xFF1D3E5E,
      'createdBy': uid,
      'creatorName': cleanCreator,
      'memberIds': [uid],
      'memberNames': {uid: cleanCreator},
      'memberEmails': {if (cleanEmail.isNotEmpty) uid: cleanEmail},
      'memberAvatars': {uid: creatorAvatar},
      'memberPhotos': {if (creatorPhotoBase64.isNotEmpty) uid: creatorPhotoBase64},
      'memberPoints': {uid: 100},
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });

    await _logActivity(
      circleId: doc.id,
      circleName: cleanName,
      actorId: uid,
      actorName: cleanCreator,
      summary: '$cleanCreator created "$cleanName" ($cleanDept)',
      kind: 'points',
    );
    return doc.id;
  }

  Future<void> joinCircle({
    required String circleId,
    required String uid,
    required String userName,
    required String userEmail,
    required String avatarId,
    String photoBase64 = '',
    String circleName = 'Study Circle',
  }) async {
    final cleanName = userName.trim().isEmpty ? 'Student' : userName.trim();
    final cleanEmail = userEmail.trim().toLowerCase();
    await _firestore.collection('studyCircles').doc(circleId).update({
      'memberIds': FieldValue.arrayUnion([uid]),
      'memberNames.$uid': cleanName,
      if (cleanEmail.isNotEmpty) 'memberEmails.$uid': cleanEmail,
      'memberAvatars.$uid': avatarId,
      if (photoBase64.isNotEmpty) 'memberPhotos.$uid': photoBase64,
      'memberPoints.$uid': FieldValue.increment(25),
      'points': FieldValue.increment(25),
      'updatedAt': FieldValue.serverTimestamp(),
    });

    await _logActivity(
      circleId: circleId,
      circleName: circleName,
      actorId: uid,
      actorName: cleanName,
      summary: '$cleanName joined $circleName',
      kind: 'join',
    );
  }

  Future<void> updateMemberAvatarInCircle({
    required String circleId,
    required String uid,
    required String avatarId,
  }) async {
    await _firestore.collection('studyCircles').doc(circleId).update({
      'memberAvatars.$uid': avatarId,
    });
  }

  Future<void> updateMemberPhotoInCircle({
    required String circleId,
    required String uid,
    required String userName,
    required String photoBase64,
  }) async {
    await _firestore.collection('studyCircles').doc(circleId).update({
      'memberNames.$uid': userName,
      'memberPhotos.$uid': photoBase64,
    });
  }

  Future<void> leaveCircle({
    required String circleId,
    required String uid,
  }) async {
    await _firestore.collection('studyCircles').doc(circleId).update({
      'memberIds': FieldValue.arrayRemove([uid]),
      'memberNames.$uid': FieldValue.delete(),
      'memberEmails.$uid': FieldValue.delete(),
      'memberAvatars.$uid': FieldValue.delete(),
      'memberPhotos.$uid': FieldValue.delete(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> deleteCircle(String circleId) async {
    await _firestore.collection('studyCircles').doc(circleId).delete();
  }

  Stream<List<CircleMessageModel>> watchMessages(String circleId) {
    return _firestore
        .collection('studyCircles')
        .doc(circleId)
        .collection('messages')
        .orderBy('createdAt', descending: true)
        .limit(80)
        .snapshots()
        .map((snap) => snap.docs.map(CircleMessageModel.fromDoc).toList());
  }

  Future<void> postMessage({
    required String circleId,
    required String uid,
    required String senderName,
    required String senderAvatar,
    String senderPhotoBase64 = '',
    required String text,
    String type = 'chat',
    String tag = '',
    String noteTitle = '',
    String noteContent = '',
    String imageBase64 = '',
    List<String> imageBase64List = const [],
    List<CircleAttachment> attachments = const [],
    String circleName = 'Study Circle',
  }) async {
    final cleanSender =
        senderName.trim().isEmpty ? 'Student' : senderName.trim();
    final images = <String>[
      ...imageBase64List.where((e) => e.isNotEmpty),
      if (imageBase64List.isEmpty && imageBase64.isNotEmpty) imageBase64,
    ];
    final isProblem = type == 'problem';
    final hasAttachment =
        noteTitle.isNotEmpty || images.isNotEmpty || attachments.isNotEmpty;
    final earnedPts = isProblem ? 20 : (hasAttachment ? 20 : 10);

    final ref = _firestore.collection('studyCircles').doc(circleId);
    final msgRef = ref.collection('messages').doc();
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
          CircleAttachment(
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

    await msgRef.set({
      'senderId': uid,
      'senderName': cleanSender,
      'senderAvatar': senderAvatar,
      'senderPhotoBase64': senderPhotoBase64,
      'text': text.trim(),
      'type': type,
      'tag': tag.trim(),
      'noteTitle': noteTitle.trim(),
      'noteContent': noteContent.trim(),
      'imageBase64': images.isNotEmpty ? images.first : '',
      'imageBase64List': images,
      'attachments': preparedAttachments,
      'isSolved': false,
      'solvedByUid': '',
      'solvedByName': '',
      'likedBy': <String>[],
      'replyCount': 0,
      'isPinned': false,
      'pinnedByUid': '',
      'pinnedByName': '',
      'createdAt': FieldValue.serverTimestamp(),
    });

    for (int i = 0; i < chunkWrites.length; i += 8) {
      final batch = _firestore.batch();
      final end = (i + 8 < chunkWrites.length) ? i + 8 : chunkWrites.length;
      for (int j = i; j < end; j++) {
        final item = chunkWrites[j];
        final chunkRef =
            msgRef.collection('chunks').doc(item['docId'] as String);
        batch.set(chunkRef, item['data'] as Map<String, dynamic>);
      }
      await batch.commit();
    }

    await ref.update({
      'points': FieldValue.increment(earnedPts),
      'memberPoints.$uid': FieldValue.increment(earnedPts),
      'updatedAt': FieldValue.serverTimestamp(),
    });

    final label = isProblem
        ? 'posted a problem'
        : (noteTitle.isNotEmpty
            ? 'shared study note "$noteTitle"'
            : (attachments.isNotEmpty
                ? 'shared ${attachments.length} file(s)'
                : (images.isNotEmpty
                    ? (images.length > 1
                        ? 'shared ${images.length} photos'
                        : 'shared a photo')
                    : 'sent a message')));
    await _logActivity(
      circleId: circleId,
      circleName: circleName,
      actorId: uid,
      actorName: cleanSender,
      summary: '$cleanSender $label in $circleName (+$earnedPts pts)',
      kind: isProblem ? 'solution' : 'points',
    );
    final pushBody = text.trim().isNotEmpty ? text.trim() : '$cleanSender $label';
    unawaited(
      FcmService.sendPushNotification(
        type: 'circle',
        targetId: circleId,
        title: '$circleName • $cleanSender',
        body: pushBody,
      ),
    );
  }

  Future<Uint8List> loadAttachmentBytes({
    required String circleId,
    required String messageId,
    required CircleAttachment attachment,
  }) async {
    if (attachment.base64Data.isNotEmpty) {
      return base64Decode(attachment.base64Data);
    }
    if (!attachment.isChunked) {
      return Uint8List(0);
    }
    final snap = await _firestore
        .collection('studyCircles')
        .doc(circleId)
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
    required String circleId,
    required String messageId,
    required bool isPinned,
    required String uid,
    required String userName,
  }) async {
    final msgRef = _firestore
        .collection('studyCircles')
        .doc(circleId)
        .collection('messages')
        .doc(messageId);
    await msgRef.update({
      'isPinned': isPinned,
      'pinnedByUid': isPinned ? uid : '',
      'pinnedByName': isPinned ? userName : '',
      'pinnedAt': isPinned ? FieldValue.serverTimestamp() : null,
    });
  }

  Future<void> deleteMessageForMe({
    required String circleId,
    required String messageId,
    required String uid,
  }) async {
    final msgRef = _firestore
        .collection('studyCircles')
        .doc(circleId)
        .collection('messages')
        .doc(messageId);
    await msgRef.update({
      'deletedFor': FieldValue.arrayUnion([uid]),
    });
  }

  Future<void> deleteMessageForEveryone({
    required String circleId,
    required String messageId,
  }) async {
    final msgRef = _firestore
        .collection('studyCircles')
        .doc(circleId)
        .collection('messages')
        .doc(messageId);

    try {
      final chunksSnap = await msgRef.collection('chunks').get();
      if (chunksSnap.docs.isNotEmpty) {
        final batch = _firestore.batch();
        for (final doc in chunksSnap.docs) {
          batch.delete(doc.reference);
        }
        await batch.commit();
      }
    } catch (_) {}

    await msgRef.update({
      'isDeletedForEveryone': true,
      'text': '',
      'noteTitle': '',
      'noteContent': '',
      'imageBase64': '',
      'imageBase64List': const [],
      'attachments': const [],
      'isPinned': false,
      'pinnedByUid': '',
      'pinnedByName': '',
      'pinnedAt': null,
    });
  }

  Future<void> toggleLikeMessage({
    required String circleId,
    required String messageId,
    required String uid,
    required bool currentlyLiked,
  }) async {
    final msgRef = _firestore
        .collection('studyCircles')
        .doc(circleId)
        .collection('messages')
        .doc(messageId);

    await msgRef.update({
      'likedBy': currentlyLiked
          ? FieldValue.arrayRemove([uid])
          : FieldValue.arrayUnion([uid]),
    });
  }

  Stream<List<CircleReplyModel>> watchReplies({
    required String circleId,
    required String messageId,
  }) {
    return _firestore
        .collection('studyCircles')
        .doc(circleId)
        .collection('messages')
        .doc(messageId)
        .collection('replies')
        .orderBy('createdAt', descending: false)
        .limit(50)
        .snapshots()
        .map((snap) => snap.docs.map(CircleReplyModel.fromDoc).toList());
  }

  Future<void> addReplyOrSolution({
    required String circleId,
    required String messageId,
    required String uid,
    required String senderName,
    required String senderAvatar,
    String senderPhotoBase64 = '',
    required String text,
    required bool markAsSolution,
    String circleName = 'Study Circle',
  }) async {
    final cleanSender =
        senderName.trim().isEmpty ? 'Student' : senderName.trim();
    final circleRef = _firestore.collection('studyCircles').doc(circleId);
    final msgRef = circleRef.collection('messages').doc(messageId);

    await msgRef.collection('replies').add({
      'senderId': uid,
      'senderName': cleanSender,
      'senderAvatar': senderAvatar,
      'senderPhotoBase64': senderPhotoBase64,
      'text': text.trim(),
      'isSolution': markAsSolution,
      'createdAt': FieldValue.serverTimestamp(),
    });

    final msgUpdate = <String, dynamic>{
      'replyCount': FieldValue.increment(1),
    };
    if (markAsSolution) {
      msgUpdate['isSolved'] = true;
      msgUpdate['solvedByUid'] = uid;
      msgUpdate['solvedByName'] = cleanSender;
    }
    await msgRef.update(msgUpdate);

    final pts = markAsSolution ? 50 : 10;
    await circleRef.update({
      'points': FieldValue.increment(pts),
      'memberPoints.$uid': FieldValue.increment(pts),
      'updatedAt': FieldValue.serverTimestamp(),
    });

    await _logActivity(
      circleId: circleId,
      circleName: circleName,
      actorId: uid,
      actorName: cleanSender,
      summary: markAsSolution
          ? '$cleanSender solved a problem in $circleName (+50 pts)'
          : '$cleanSender replied to a discussion in $circleName (+10 pts)',
      kind: markAsSolution ? 'solution' : 'points',
    );
  }
}