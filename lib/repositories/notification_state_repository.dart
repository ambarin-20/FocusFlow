import 'package:cloud_firestore/cloud_firestore.dart';

/// What the user has already seen / opened in the notification bell.
class NotificationState {
  const NotificationState({
    this.seenIds = const <String>{},
    this.readIds = const <String>{},
    this.reminderSeen = 0,
  });

  /// Activities counted before the bell was opened (badge cleared).
  final Set<String> seenIds;

  /// Activities the user opened (no more blue highlight).
  final Set<String> readIds;

  /// How many urgent reminders were already seen.
  final int reminderSeen;
}

class NotificationStateRepository {
  NotificationStateRepository({FirebaseFirestore? firestore})
      : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  DocumentReference<Map<String, dynamic>> _doc(String uid) => _db
      .collection('users')
      .doc(uid)
      .collection('meta')
      .doc('notificationState');

  Stream<NotificationState> watch(String uid) {
    return _doc(uid).snapshots().map((snap) {
      final data = snap.data();
      if (data == null) return const NotificationState();
      Set<String> ids(Object? raw) => raw is Iterable
          ? raw.map((e) => e.toString()).toSet()
          : <String>{};
      return NotificationState(
        seenIds: ids(data['seenIds']),
        readIds: ids(data['readIds']),
        reminderSeen: (data['reminderSeen'] as num?)?.toInt() ?? 0,
      );
    });
  }

  Future<void> addSeen(String uid, List<String> ids) {
    return _doc(uid).set({
      'seenIds': FieldValue.arrayUnion(ids),
    }, SetOptions(merge: true));
  }

  Future<void> addRead(String uid, List<String> ids) {
    return _doc(uid).set({
      'readIds': FieldValue.arrayUnion(ids),
      'seenIds': FieldValue.arrayUnion(ids),
    }, SetOptions(merge: true));
  }

  Future<void> setReminderSeen(String uid, int value) {
    return _doc(uid).set({
      'reminderSeen': value,
    }, SetOptions(merge: true));
  }
}
