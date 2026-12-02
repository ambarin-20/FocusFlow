import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/reminder_model.dart';

class ReminderRepository {
  ReminderRepository({FirebaseFirestore? firestore})
      : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> _col(String uid) =>
      _db.collection('users').doc(uid).collection('reminders');

  Stream<List<ReminderModel>> watch(String uid) {
    return _col(uid).snapshots().map(
          (snapshot) => snapshot.docs
          .map((doc) => ReminderModel.fromMap(doc.id, doc.data()))
          .toList(),
    );
  }

  Future<void> add(String uid, ReminderModel reminder) {
    return _col(uid).add({
      ...reminder.toMap(),
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> update(String uid, ReminderModel reminder) {
    return _col(uid).doc(reminder.id).update({
      ...reminder.toEditMap(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> setDone(String uid, String id, bool done) {
    return _col(uid).doc(id).update({
      'isDone': done,
      'completedAt': done ? FieldValue.serverTimestamp() : null,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  /// Moves a repeating reminder to its next time.
  Future<void> reschedule(String uid, String id, DateTime next) {
    return _col(uid).doc(id).update({
      'remindAt': Timestamp.fromDate(next),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> delete(String uid, String id) {
    return _col(uid).doc(id).delete();
  }
}