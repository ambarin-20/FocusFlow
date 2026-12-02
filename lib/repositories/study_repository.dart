import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/study_session_model.dart';

class StudyRepository {
  StudyRepository({FirebaseFirestore? firestore})
      : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> _sessions(String uid) =>
      _db.collection('users').doc(uid).collection('studySessions');

  List<StudySessionModel> _toModels(QuerySnapshot<Map<String, dynamic>> s) =>
      s.docs.map((doc) => StudySessionModel.fromMap(doc.id, doc.data())).toList();

  /// Live list of study sessions that started on or after [since].
  /// Only one field is filtered, so no composite index is needed.
  Stream<List<StudySessionModel>> watchSessionsSince(
      String uid,
      DateTime since,
      ) {
    return _sessions(uid)
        .where('startTime', isGreaterThanOrEqualTo: Timestamp.fromDate(since))
        .snapshots()
        .map(_toModels);
  }

  /// Live list of every study session (used for per-subject totals).
  Stream<List<StudySessionModel>> watchAllSessions(String uid) {
    return _sessions(uid).snapshots().map(_toModels);
  }

  Future<void> addSession(String uid, StudySessionModel session) {
    return _sessions(uid).add({
      ...session.toMap(),
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

}