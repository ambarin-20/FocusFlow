import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/user_model.dart';

class UserRepository {
  UserRepository({FirebaseFirestore? firestore})
      : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  static const List<String> _subcollections = [
    'subjects',
    'tasks',
    'exams',
    'studySchedules',
    'studySessions',
    'notes',
    'reminders',
    'goals',
    'achievements',
    'aiHistory',
  ];

  DocumentReference<Map<String, dynamic>> _doc(String uid) =>
      _db.collection('users').doc(uid);

  Future<UserModel?> getUser(String uid) async {
    final snapshot = await _doc(uid).get();
    final data = snapshot.data();
    if (!snapshot.exists || data == null) return null;
    return UserModel.fromMap(snapshot.id, data);
  }

  Future<UserModel> createProfile({
    required String uid,
    required String name,
    required String email,
    String? photoUrl,
  }) async {
    final profile = UserModel(
      id: uid,
      name: name.trim(),
      email: email.trim(),
      photoUrl: photoUrl,
    );
    await _doc(uid).set({
      ...profile.toMap(),
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    return profile;
  }

  Future<void> updateProfile(String uid, Map<String, dynamic> fields) {
    return _doc(uid).set({
      ...fields,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  /// Clears the deactivated flag on sign-in. Returns true if it was set.
  Future<bool> reactivateIfNeeded(String uid) async {
    final snap = await _doc(uid).get();
    if (snap.data()?['isDeactivated'] != true) return false;
    await _doc(uid).set({
      'isDeactivated': false,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    return true;
  }

  Future<void> deleteAllUserData(String uid) async {
    final userRef = _doc(uid);
    for (final name in _subcollections) {
      await _deleteCollection(userRef.collection(name));
    }
    await userRef.delete();
  }

  Future<void> _deleteCollection(
    CollectionReference<Map<String, dynamic>> collection,
  ) async {
    while (true) {
      final snapshot = await collection.limit(400).get();
      if (snapshot.docs.isEmpty) return;
      final batch = _db.batch();
      for (final doc in snapshot.docs) {
        batch.delete(doc.reference);
      }
      await batch.commit();
    }
  }
}
