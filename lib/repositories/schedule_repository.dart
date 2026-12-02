import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/study_schedule_model.dart';

class ScheduleRepository {
  ScheduleRepository({FirebaseFirestore? firestore})
      : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  Stream<List<StudyScheduleModel>> watchSchedules(String uid) {
    return _db
        .collection('users')
        .doc(uid)
        .collection('studySchedules')
        .orderBy('startTime')
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
          .map((doc) => StudyScheduleModel.fromMap(doc.id, doc.data()))
          .toList(),
    );
  }

  Future<void> add(String uid, StudyScheduleModel schedule) {
    return _db
        .collection('users')
        .doc(uid)
        .collection('studySchedules')
        .add({
      ...schedule.toMap(),
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> addBatch(String uid, List<StudyScheduleModel> schedules) async {
    if (schedules.isEmpty) return;
    final batch = _db.batch();
    final col = _db.collection('users').doc(uid).collection('studySchedules');
    for (final item in schedules) {
      final docRef = col.doc();
      batch.set(docRef, {
        ...item.toMap(),
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }
    await batch.commit();
  }

  Future<void> updateStatus(
      String uid,
      String scheduleId,
      ScheduleStatus status,
      ) {
    return _db
        .collection('users')
        .doc(uid)
        .collection('studySchedules')
        .doc(scheduleId)
        .update({
      'status': status.key,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> updateSlot(
      String uid,
      String scheduleId, {
        required DateTime startTime,
        required DateTime endTime,
        required int durationMinutes,
        ScheduleStatus status = ScheduleStatus.scheduled,
        ScheduleSource source = ScheduleSource.rescheduled,
      }) {
    return _db
        .collection('users')
        .doc(uid)
        .collection('studySchedules')
        .doc(scheduleId)
        .update({
      'startTime': Timestamp.fromDate(startTime),
      'endTime': Timestamp.fromDate(endTime),
      'durationMinutes': durationMinutes,
      'status': status.key,
      'source': source.key,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> delete(String uid, String scheduleId) {
    return _db
        .collection('users')
        .doc(uid)
        .collection('studySchedules')
        .doc(scheduleId)
        .delete();
  }
}