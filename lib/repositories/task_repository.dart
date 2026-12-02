import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/task_model.dart';

class TaskRepository {
  TaskRepository({FirebaseFirestore? firestore})
      : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> _col(String uid) =>
      _db.collection('users').doc(uid).collection('tasks');

  /// Live list of all tasks. Filtering and sorting happen in the provider.
  Stream<List<TaskModel>> watchTasks(String uid) {
    return _col(uid).snapshots().map(
          (snapshot) => snapshot.docs
          .map((doc) => TaskModel.fromMap(doc.id, doc.data()))
          .toList(),
    );
  }

  Future<void> add(String uid, TaskModel task) {
    return _col(uid).add({
      ...task.toMap(),
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> update(String uid, TaskModel task) {
    return _col(uid).doc(task.id).update({
      ...task.toEditMap(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> setStatus(String uid, String taskId, TaskStatus status) {
    return _col(uid).doc(taskId).update({
      'status': status.key,
      'completedAt': status == TaskStatus.completed
          ? FieldValue.serverTimestamp()
          : null,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> delete(String uid, String taskId) {
    return _col(uid).doc(taskId).delete();
  }
}