import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/exam_model.dart';

class ExamRepository {
  ExamRepository({FirebaseFirestore? firestore})
      : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> _col(String uid) =>
      _db.collection('users').doc(uid).collection('exams');

  /// Live list of all exams. Filtering and sorting happen in the provider.
  Stream<List<ExamModel>> watchExams(String uid) {
    return _col(uid).snapshots().map(
          (snapshot) => snapshot.docs
          .map((doc) => ExamModel.fromMap(doc.id, doc.data()))
          .toList(),
    );
  }

  Future<void> add(String uid, ExamModel exam) {
    return _col(uid).add({
      ...exam.toMap(),
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> update(String uid, ExamModel exam) {
    return _col(uid).doc(exam.id).update({
      ...exam.toEditMap(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  /// Saves the checklist and the preparation status calculated from it.
  Future<void> updateChecklist(
      String uid,
      String examId,
      List<ChecklistItem> items,
      ) {
    return _col(uid).doc(examId).update({
      'checklist': items.map((i) => i.toMap()).toList(),
      'preparationStatus': ExamModel.statusFor(items).key,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> delete(String uid, String examId) {
    return _col(uid).doc(examId).delete();
  }
}