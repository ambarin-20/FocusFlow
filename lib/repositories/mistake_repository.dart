import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/mistake_model.dart';
import '../models/study_circle_model.dart';

class _ChunkWrite {
  const _ChunkWrite({required this.docId, required this.data});

  final String docId;
  final Map<String, dynamic> data;
}

class _PreparedAttachments {
  const _PreparedAttachments({
    required this.prepared,
    required this.chunkWrites,
  });

  final List<Object?> prepared;
  final List<_ChunkWrite> chunkWrites;
}

class MistakeRepository {
  MistakeRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  static const int _inlineThresholdBytes = 450 * 1024;
  static const int _chunkSizeBytes = 550 * 1024;

  Stream<List<MistakeModel>> watchMistakes(String uid) {
    return _firestore
        .collection('users')
        .doc(uid)
        .collection('mistakes')
        .orderBy('updatedAt', descending: true)
        .snapshots()
        .map(
          (snap) => snap.docs
              .map((doc) => MistakeModel.fromMap(doc.id, doc.data()))
              .toList(growable: false),
        );
  }

  _PreparedAttachments _prepareAttachments(List<CircleAttachment> attachments) {
    final prepared = <Object?>[];
    final chunkWrites = <_ChunkWrite>[];

    for (int i = 0; i < attachments.length; i++) {
      final att = attachments[i];
      if (att.base64Data.isEmpty) {
        prepared.add(att.toMap());
        continue;
      }
      final rawBytes = base64Decode(att.base64Data);
      if (rawBytes.length <= _inlineThresholdBytes) {
        prepared.add(att.toMap());
      } else {
        final attId = 'matt_${DateTime.now().microsecondsSinceEpoch}_$i';
        int chunkIdx = 0;
        for (int offset = 0;
            offset < rawBytes.length;
            offset += _chunkSizeBytes) {
          final end = (offset + _chunkSizeBytes < rawBytes.length)
              ? offset + _chunkSizeBytes
              : rawBytes.length;
          final slice = Uint8List.sublistView(rawBytes, offset, end);
          chunkWrites.add(
            _ChunkWrite(
              docId: '${attId}_$chunkIdx',
              data: <String, dynamic>{
                'attachmentId': attId,
                'index': chunkIdx,
                'data': base64Encode(slice),
              },
            ),
          );
          chunkIdx++;
        }
        prepared.add(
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
    return _PreparedAttachments(
      prepared: prepared,
      chunkWrites: chunkWrites,
    );
  }

  Future<void> _writeChunks(
    String uid,
    String mistakeId,
    List<_ChunkWrite> chunkWrites,
  ) async {
    final docRef = _firestore
        .collection('users')
        .doc(uid)
        .collection('mistakes')
        .doc(mistakeId);

    for (int i = 0; i < chunkWrites.length; i += 8) {
      final batch = _firestore.batch();
      final end = (i + 8 < chunkWrites.length) ? i + 8 : chunkWrites.length;
      for (int j = i; j < end; j++) {
        final item = chunkWrites[j];
        final chunkRef = docRef.collection('chunks').doc(item.docId);
        batch.set(chunkRef, item.data);
      }
      await batch.commit();
    }
  }

  Future<void> add(String uid, MistakeModel mistake) async {
    final docRef = _firestore
        .collection('users')
        .doc(uid)
        .collection('mistakes')
        .doc();

    final pack = _prepareAttachments(mistake.attachments);
    final payload = mistake.toMap();
    payload['attachments'] = pack.prepared;

    await docRef.set({
      ...payload,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });

    if (pack.chunkWrites.isNotEmpty) {
      await _writeChunks(uid, docRef.id, pack.chunkWrites);
    }
  }

  Future<void> update(String uid, MistakeModel mistake) async {
    final docRef = _firestore
        .collection('users')
        .doc(uid)
        .collection('mistakes')
        .doc(mistake.id);

    final pack = _prepareAttachments(mistake.attachments);
    final payload = mistake.toMap();
    payload['attachments'] = pack.prepared;

    await docRef.update({
      ...payload,
      'updatedAt': FieldValue.serverTimestamp(),
    });

    if (pack.chunkWrites.isNotEmpty) {
      await _writeChunks(uid, mistake.id, pack.chunkWrites);
    }
  }

  Future<Uint8List> loadAttachmentBytes({
    required String uid,
    required String mistakeId,
    required CircleAttachment attachment,
  }) async {
    if (attachment.base64Data.isNotEmpty) {
      return base64Decode(attachment.base64Data);
    }
    if (!attachment.isChunked) {
      return Uint8List(0);
    }
    final snap = await _firestore
        .collection('users')
        .doc(uid)
        .collection('mistakes')
        .doc(mistakeId)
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

  Future<void> updateStatus({
    required String uid,
    required String mistakeId,
    required MistakeStatus status,
    required int reviewCount,
  }) async {
    await _firestore
        .collection('users')
        .doc(uid)
        .collection('mistakes')
        .doc(mistakeId)
        .update({
      'status': status.key,
      'reviewCount': reviewCount,
      'lastReviewedAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> delete(String uid, String mistakeId) async {
    final docRef = _firestore
        .collection('users')
        .doc(uid)
        .collection('mistakes')
        .doc(mistakeId);
    try {
      final chunksSnap = await docRef.collection('chunks').get();
      if (chunksSnap.docs.isNotEmpty) {
        final batch = _firestore.batch();
        for (final doc in chunksSnap.docs) {
          batch.delete(doc.reference);
        }
        await batch.commit();
      }
    } catch (_) {}
    await docRef.delete();
  }
}