import 'package:cloud_firestore/cloud_firestore.dart';

class UserModel {
  const UserModel({
    required this.id,
    required this.name,
    required this.email,
    this.photoUrl,
    this.photoBase64 = '',
    this.avatarId = '',
    this.bio = '',
    this.university = '',
    this.department = '',
    this.semester = '1st Semester',
    this.dailyStudyGoal = 120,
    this.preferredStudyStart = '18:00',
    this.preferredStudyEnd = '22:00',
    this.pomodoroFocusMinutes = 25,
    this.pomodoroBreakMinutes = 5,
    this.remindersEnabled = true,
    this.reminderTime = '20:00',
    this.themeMode = 'light',
    this.accentTheme = 'blue',
    this.profileVisibility = 'Public',
    this.showStudyActivity = true,
    this.showPointsAndBadges = true,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String name;
  final String email;
  final String? photoUrl;
  final String photoBase64;
  final String avatarId;
  final String bio;
  final String university;
  final String department;
  final String semester;

  /// Daily study goal in minutes.
  final int dailyStudyGoal;

  /// Preferred study window, stored as "HH:mm".
  final String preferredStudyStart;
  final String preferredStudyEnd;

  final int pomodoroFocusMinutes;
  final int pomodoroBreakMinutes;
  final bool remindersEnabled;
  final String reminderTime;

  /// 'light', 'dark' or 'system'.
  final String themeMode;

  /// 'blue', 'purple', 'green', 'orange', 'pink', 'custom'.
  final String accentTheme;

  /// 'Public', 'Circle Members', 'Private'.
  final String profileVisibility;
  final bool showStudyActivity;
  final bool showPointsAndBadges;

  final DateTime? createdAt;
  final DateTime? updatedAt;

  String get subtitleLabel {
    final parts = <String>[];
    if (department.trim().isNotEmpty) parts.add(department.trim());
    if (university.trim().isNotEmpty) parts.add(university.trim());
    if (parts.isNotEmpty) return parts.join(' • ');
    if (bio.trim().isNotEmpty) return bio.trim();
    return '';
  }

  factory UserModel.fromMap(String id, Map<String, dynamic> map) {
    return UserModel(
      id: id,
      name: (map['name'] as String?) ?? '',
      email: (map['email'] as String?) ?? '',
      photoUrl: map['photoUrl'] as String?,
      photoBase64: (map['photoBase64'] as String?) ?? '',
      avatarId: (map['avatarId'] as String?) ?? '',
      bio: (map['bio'] as String?) ?? '',
      university: (map['university'] as String?) ?? '',
      department: (map['department'] as String?) ?? '',
      semester: (map['semester'] as String?) ?? '1st Semester',
      dailyStudyGoal: (map['dailyStudyGoal'] as num?)?.toInt() ?? 120,
      preferredStudyStart: (map['preferredStudyStart'] as String?) ?? '18:00',
      preferredStudyEnd: (map['preferredStudyEnd'] as String?) ?? '22:00',
      pomodoroFocusMinutes:
          (map['pomodoroFocusMinutes'] as num?)?.toInt() ?? 25,
      pomodoroBreakMinutes:
          (map['pomodoroBreakMinutes'] as num?)?.toInt() ?? 5,
      remindersEnabled: (map['remindersEnabled'] as bool?) ?? true,
      reminderTime: (map['reminderTime'] as String?) ?? '20:00',
      themeMode: (map['themeMode'] as String?) ?? 'light',
      accentTheme: (map['accentTheme'] as String?) ?? 'blue',
      profileVisibility: (map['profileVisibility'] as String?) ?? 'Public',
      showStudyActivity: (map['showStudyActivity'] as bool?) ?? true,
      showPointsAndBadges: (map['showPointsAndBadges'] as bool?) ?? true,
      createdAt: (map['createdAt'] as Timestamp?)?.toDate(),
      updatedAt: (map['updatedAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'email': email,
      'photoUrl': photoUrl,
      'photoBase64': photoBase64,
      'avatarId': avatarId,
      'bio': bio,
      'university': university,
      'department': department,
      'semester': semester,
      'dailyStudyGoal': dailyStudyGoal,
      'preferredStudyStart': preferredStudyStart,
      'preferredStudyEnd': preferredStudyEnd,
      'pomodoroFocusMinutes': pomodoroFocusMinutes,
      'pomodoroBreakMinutes': pomodoroBreakMinutes,
      'remindersEnabled': remindersEnabled,
      'reminderTime': reminderTime,
      'themeMode': themeMode,
      'accentTheme': accentTheme,
      'profileVisibility': profileVisibility,
      'showStudyActivity': showStudyActivity,
      'showPointsAndBadges': showPointsAndBadges,
    };
  }
}
