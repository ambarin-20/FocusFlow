import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/subject_model.dart';

class SubjectRepository {
  SubjectRepository({FirebaseFirestore? firestore})
      : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> _col(String uid) =>
      _db.collection('users').doc(uid).collection('subjects');

  /// Live list, sorted by name (case-insensitive).
  Stream<List<SubjectModel>> watchSubjects(String uid) {
    return _col(uid).snapshots().map((snapshot) {
      final list = snapshot.docs
          .map((doc) => SubjectModel.fromMap(doc.id, doc.data()))
          .toList();
      list.sort(
            (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
      );
      return list;
    });
  }

  Future<void> add(String uid, SubjectModel subject) {
    return _col(uid).add({
      ...subject.toMap(),
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> update(String uid, SubjectModel subject) {
    return _col(uid).doc(subject.id).update({
      ...subject.toMap(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  /// Deletes the subject. Tasks that used it are kept but lose the link.
  /// (Phase 7 adds the same step for exams.)
  Future<void> delete(String uid, String subjectId) async {
    final tasks = _db.collection('users').doc(uid).collection('tasks');

    while (true) {
      final snapshot = await tasks
          .where('subjectId', isEqualTo: subjectId)
          .limit(400)
          .get();
      if (snapshot.docs.isEmpty) break;

      final batch = _db.batch();
      for (final doc in snapshot.docs) {
        batch.update(doc.reference, {
          'subjectId': null,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
      await batch.commit();
    }

    await _col(uid).doc(subjectId).delete();
  }
}