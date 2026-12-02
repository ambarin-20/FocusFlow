import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/achievement_model.dart';

typedef GamificationJsonMap = Map<String, dynamic>;
typedef GamificationDocRef = DocumentReference<GamificationJsonMap>;
typedef GamificationColRef = CollectionReference<GamificationJsonMap>;
typedef UnlockedAchievementMap = Map<String, UnlockedAchievementRecord>;
typedef NullableGoalInt = int?;

class GamificationRepository {
  GamificationRepository({FirebaseFirestore? firestore})
      : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  GamificationDocRef _userDoc(String uid) =>
      _db.collection('users').doc(uid);

  GamificationColRef _achievementsCol(String uid) =>
      _userDoc(uid).collection('achievements');

  Stream<UnlockedAchievementMap> watchUnlocked(String uid) {
    return _achievementsCol(uid).snapshots().map((snapshot) {
      final result = <String, UnlockedAchievementRecord>{};
      for (final doc in snapshot.docs) {
        result[doc.id] =
            UnlockedAchievementRecord.fromMap(doc.id, doc.data());
      }
      return result;
    });
  }

  Stream<NullableGoalInt> watchWeeklyGoal(String uid) {
    return _userDoc(uid).snapshots().map((snap) {
      final data = snap.data();
      if (data == null) return null;
      return (data['weeklyStudyGoal'] as num?)?.toInt();
    });
  }

  Future<void> unlockAchievements(
      String uid,
      List<AchievementDefinition> items,
      ) async {
    if (items.isEmpty) return;
    final batch = _db.batch();
    for (final item in items) {
      final docRef = _achievementsCol(uid).doc(item.id);
      batch.set(
        docRef,
        {
          'title': item.title,
          'xpAwarded': item.xpReward,
          'unlockedAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );
    }
    await batch.commit();
  }

  Future<void> updateGoals(
      String uid, {
        required int dailyMinutes,
        required int weeklyMinutes,
      }) {
    return _userDoc(uid).set(
      {
        'dailyStudyGoal': dailyMinutes,
        'weeklyStudyGoal': weeklyMinutes,
        'updatedAt': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );
  }
}