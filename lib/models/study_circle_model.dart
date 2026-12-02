import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

DateTime _parseTimestamp(dynamic value) {
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
  if (value is String) return DateTime.tryParse(value) ?? DateTime.now();
  return DateTime.now();
}

Map<String, dynamic> _asMap(Object? raw) {
  if (raw is Map<String, dynamic>) return raw;
  if (raw is Map) {
    return raw.map((k, v) => MapEntry(k.toString(), v));
  }
  return const {};
}

class CircleAttachment {
  const CircleAttachment({
    required this.name,
    required this.extension,
    required this.sizeBytes,
    this.base64Data = '',
    this.attachmentId = '',
    this.chunkCount = 0,
  });

  final String name;
  final String extension;
  final int sizeBytes;
  final String base64Data;
  final String attachmentId;
  final int chunkCount;

  bool get isChunked => chunkCount > 0 && base64Data.isEmpty;

  String get formattedSize {
    if (sizeBytes < 1024) return '$sizeBytes B';
    final kb = sizeBytes / 1024;
    if (kb < 1024) return '${kb.toStringAsFixed(1)} KB';
    return '${(kb / 1024).toStringAsFixed(1)} MB';
  }

  Map<String, dynamic> toMap() => {
        'name': name,
        'extension': extension,
        'sizeBytes': sizeBytes,
        'base64Data': base64Data,
        'attachmentId': attachmentId,
        'chunkCount': chunkCount,
      };

  factory CircleAttachment.fromMap(Map<String, dynamic> map) {
    return CircleAttachment(
      name: (map['name'] ?? 'attachment').toString(),
      extension: (map['extension'] ?? '').toString(),
      sizeBytes: map['sizeBytes'] is int
          ? map['sizeBytes'] as int
          : int.tryParse('${map['sizeBytes'] ?? 0}') ?? 0,
      base64Data: (map['base64Data'] ?? '').toString(),
      attachmentId: (map['attachmentId'] ?? '').toString(),
      chunkCount: map['chunkCount'] is int
          ? map['chunkCount'] as int
          : int.tryParse('${map['chunkCount'] ?? 0}') ?? 0,
    );
  }
}

class CircleAvatarOption {
  const CircleAvatarOption({
    required this.id,
    required this.label,
    required this.icon,
    required this.bgColors,
  });

  final String id;
  final String label;
  final IconData icon;
  final List<Color> bgColors;
}

class CircleAvatarCatalog {
  CircleAvatarCatalog._();

  static const List<CircleAvatarOption> options = [
    CircleAvatarOption(
      id: 'scholar',
      label: 'Scholar',
      icon: Icons.school_rounded,
      bgColors: [Color(0xFF1D3E5E), Color(0xFF2563EB)],
    ),
    CircleAvatarOption(
      id: 'coder',
      label: 'Coder',
      icon: Icons.code_rounded,
      bgColors: [Color(0xFF0F766E), Color(0xFF14B8A6)],
    ),
    CircleAvatarOption(
      id: 'scientist',
      label: 'Scientist',
      icon: Icons.science_rounded,
      bgColors: [Color(0xFF4338CA), Color(0xFF6366F1)],
    ),
    CircleAvatarOption(
      id: 'rocket',
      label: 'Sprinter',
      icon: Icons.rocket_launch_rounded,
      bgColors: [Color(0xFFB45309), Color(0xFFF59E0B)],
    ),
    CircleAvatarOption(
      id: 'brain',
      label: 'Thinker',
      icon: Icons.psychology_rounded,
      bgColors: [Color(0xFF7E22CE), Color(0xFFA855F7)],
    ),
    CircleAvatarOption(
      id: 'book',
      label: 'Reader',
      icon: Icons.menu_book_rounded,
      bgColors: [Color(0xFFBE123C), Color(0xFFF43F5E)],
    ),
    CircleAvatarOption(
      id: 'math',
      label: 'Solver',
      icon: Icons.functions_rounded,
      bgColors: [Color(0xFF0369A1), Color(0xFF0EA5E9)],
    ),
    CircleAvatarOption(
      id: 'bolt',
      label: 'Focused',
      icon: Icons.bolt_rounded,
      bgColors: [Color(0xFF15803D), Color(0xFF22C55E)],
    ),
  ];

  static CircleAvatarOption byId(String id) {
    for (final option in options) {
      if (option.id == id) return option;
    }
    return options.first;
  }
}

class CircleDirectoryUser {
  const CircleDirectoryUser({
    required this.uid,
    required this.name,
    required this.email,
    this.avatarId = 'scholar',
    this.photoBase64 = '',
  });

  final String uid;
  final String name;
  final String email;
  final String avatarId;
  final String photoBase64;

  factory CircleDirectoryUser.fromDoc(DocumentSnapshot doc) {
    final data = _asMap(doc.data());
    final email = (data['email'] ?? '').toString().trim().toLowerCase();
    final rawName = (data['name'] ?? '').toString().trim();
    return CircleDirectoryUser(
      uid: (data['uid'] ?? doc.id).toString(),
      name: rawName.isEmpty
          ? (email.isNotEmpty ? email.split('@').first : 'Student')
          : rawName,
      email: email,
      avatarId: (data['avatarId'] ?? 'scholar').toString(),
      photoBase64: (data['photoBase64'] ?? '').toString(),
    );
  }
}

class CircleLeaderboardEntry {
  const CircleLeaderboardEntry({
    required this.uid,
    required this.name,
    this.email = '',
    this.avatarId = 'scholar',
    this.photoBase64 = '',
    this.points = 0,
    this.isOwner = false,
  });

  final String uid;
  final String name;
  final String email;
  final String avatarId;
  final String photoBase64;
  final int points;
  final bool isOwner;
}

class StudyCircleModel {
  const StudyCircleModel({
    required this.id,
    required this.name,
    this.description = '',
    this.subjectTag = 'General',
    this.tags = const [],
    this.iconKey = 'code',
    this.points = 0,
    this.activeGoal = '',
    this.accentColor = 0xFF1D3E5E,
    this.createdBy = '',
    this.creatorName = 'Student',
    this.memberIds = const [],
    this.memberNames = const {},
    this.memberEmails = const {},
    this.memberAvatars = const {},
    this.memberPhotos = const {},
    this.memberPoints = const {},
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String name;
  final String description;
  final String subjectTag;
  final List<String> tags;
  final String iconKey;
  final int points;
  final String activeGoal;
  final int accentColor;
  final String createdBy;
  final String creatorName;
  final List<String> memberIds;
  final Map<String, String> memberNames;
  final Map<String, String> memberEmails;
  final Map<String, String> memberAvatars;
  final Map<String, String> memberPhotos;
  final Map<String, int> memberPoints;
  final DateTime createdAt;
  final DateTime updatedAt;

  bool isMember(String? uid) => uid != null && memberIds.contains(uid);

  bool isOwner(String? uid) => uid != null && createdBy == uid;

  int get memberCount => memberIds.length;

  List<String> get effectiveTags {
    if (tags.isNotEmpty) return tags;
    final clean = subjectTag.trim();
    return clean.isEmpty ? const ['Study Group'] : [clean, 'Study Group'];
  }

  List<String> get displayMembers {
    if (memberIds.isEmpty) return const ['S'];
    return memberIds.take(4).map((uid) {
      final raw = (memberNames[uid] ?? '').trim();
      return raw.isEmpty ? 'S' : raw[0].toUpperCase();
    }).toList(growable: false);
  }

  IconData get badgeIcon {
    switch (iconKey) {
      case 'science':
        return Icons.science_rounded;
      case 'math':
        return Icons.functions_rounded;
      case 'book':
        return Icons.menu_book_rounded;
      case 'brain':
        return Icons.psychology_rounded;
      case 'rocket':
        return Icons.rocket_launch_rounded;
      case 'code':
      default:
        return Icons.code_rounded;
    }
  }

  List<CircleLeaderboardEntry> get leaderboard {
    final entries = <CircleLeaderboardEntry>[
      for (final uid in memberIds)
        CircleLeaderboardEntry(
          uid: uid,
          name: (memberNames[uid] ?? '').trim().isEmpty
              ? 'Student'
              : memberNames[uid]!.trim(),
          email: memberEmails[uid] ?? '',
          avatarId: memberAvatars[uid] ?? 'scholar',
          photoBase64: memberPhotos[uid] ?? '',
          points: memberPoints[uid] ?? 0,
          isOwner: uid == createdBy,
        ),
    ];
    entries.sort((a, b) {
      final byPts = b.points.compareTo(a.points);
      return byPts != 0
          ? byPts
          : a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
    return entries;
  }

  factory StudyCircleModel.fromDoc(DocumentSnapshot doc) {
    final data = _asMap(doc.data());

    Map<String, String> stringMap(dynamic raw) {
      if (raw is Map) {
        return raw.map(
          (k, v) => MapEntry(k.toString(), (v ?? '').toString()),
        );
      }
      return const {};
    }

    Map<String, int> intMap(dynamic raw) {
      if (raw is Map) {
        return raw.map((k, v) {
          final parsed = v is int ? v : int.tryParse(v.toString()) ?? 0;
          return MapEntry(k.toString(), parsed);
        });
      }
      return const {};
    }

    final rawMembers = data['memberIds'];
    final members = rawMembers is Iterable
        ? rawMembers.map((e) => e.toString()).toList(growable: false)
        : const <String>[];

    final rawTags = data['tags'];
    final parsedTags = rawTags is Iterable
        ? rawTags.map((e) => e.toString()).toList(growable: false)
        : const <String>[];

    return StudyCircleModel(
      id: doc.id,
      name: (data['name'] ?? 'Study Circle').toString(),
      description: (data['description'] ?? '').toString(),
      subjectTag: (data['subjectTag'] ?? 'General').toString(),
      tags: parsedTags,
      iconKey: (data['iconKey'] ?? 'code').toString(),
      points: data['points'] is int
          ? data['points'] as int
          : int.tryParse('${data['points'] ?? 0}') ?? 0,
      activeGoal: (data['activeGoal'] ?? '').toString(),
      accentColor: data['accentColor'] is int
          ? data['accentColor'] as int
          : int.tryParse('${data['accentColor'] ?? 0xFF1D3E5E}') ?? 0xFF1D3E5E,
      createdBy: (data['createdBy'] ?? '').toString(),
      creatorName: (data['creatorName'] ?? 'Student').toString(),
      memberIds: members,
      memberNames: stringMap(data['memberNames']),
      memberEmails: stringMap(data['memberEmails']),
      memberAvatars: stringMap(data['memberAvatars']),
      memberPhotos: stringMap(data['memberPhotos']),
      memberPoints: intMap(data['memberPoints']),
      createdAt: _parseTimestamp(data['createdAt']),
      updatedAt: _parseTimestamp(data['updatedAt']),
    );
  }
}

class CircleActivityModel {
  const CircleActivityModel({
    required this.id,
    required this.circleId,
    required this.circleName,
    required this.actorId,
    required this.actorName,
    required this.summary,
    this.kind = 'points',
    required this.createdAt,
  });

  final String id;
  final String circleId;
  final String circleName;
  final String actorId;
  final String actorName;
  final String summary;
  final String kind;
  final DateTime createdAt;

  factory CircleActivityModel.fromDoc(DocumentSnapshot doc) {
    final data = _asMap(doc.data());
    return CircleActivityModel(
      id: doc.id,
      circleId: (data['circleId'] ?? '').toString(),
      circleName: (data['circleName'] ?? 'Study Circle').toString(),
      actorId: (data['actorId'] ?? '').toString(),
      actorName: (data['actorName'] ?? 'Student').toString(),
      summary: (data['summary'] ?? '').toString(),
      kind: (data['kind'] ?? 'points').toString(),
      createdAt: _parseTimestamp(data['createdAt']),
    );
  }
}

class CircleMessageModel {
  const CircleMessageModel({
    required this.id,
    required this.senderId,
    required this.senderName,
    this.senderAvatar = 'scholar',
    this.senderPhotoBase64 = '',
    this.text = '',
    this.type = 'chat',
    this.tag = '',
    this.noteTitle = '',
    this.noteContent = '',
    this.imageBase64List = const [],
    this.attachments = const [],
    this.isSolved = false,
    this.solvedByUid = '',
    this.solvedByName = '',
    this.likedBy = const [],
    this.replyCount = 0,
    this.isPinned = false,
    this.pinnedByUid = '',
    this.pinnedByName = '',
    this.pinnedAt,
    this.deletedFor = const [],
    this.isDeletedForEveryone = false,
    required this.createdAt,
  });

  final String id;
  final String senderId;
  final String senderName;
  final String senderAvatar;
  final String senderPhotoBase64;
  final String text;
  final String type;
  final String tag;
  final String noteTitle;
  final String noteContent;
  final List<String> imageBase64List;
  final List<CircleAttachment> attachments;
  final bool isSolved;
  final String solvedByUid;
  final String solvedByName;
  final List<String> likedBy;
  final int replyCount;
  final bool isPinned;
  final String pinnedByUid;
  final String pinnedByName;
  final DateTime? pinnedAt;
  final List<String> deletedFor;
  final bool isDeletedForEveryone;
  final DateTime createdAt;

  String get imageBase64 =>
      imageBase64List.isNotEmpty ? imageBase64List.first : '';

  bool isLikedBy(String? uid) => uid != null && likedBy.contains(uid);

  bool isDeletedFor(String? uid) => uid != null && deletedFor.contains(uid);

  bool get isProblem => type == 'problem';

  bool get hasNote => noteTitle.isNotEmpty || noteContent.isNotEmpty;

  bool get hasImage => imageBase64List.isNotEmpty;

  bool get hasAttachments => attachments.isNotEmpty;

  int get likeCount => likedBy.length;

  factory CircleMessageModel.fromDoc(DocumentSnapshot doc) {
    final data = _asMap(doc.data());
    final rawLikes = data['likedBy'];
    final likes = rawLikes is Iterable
        ? rawLikes.map((e) => e.toString()).toList(growable: false)
        : const <String>[];

    final rawDeletedFor = data['deletedFor'];
    final deletedForList = rawDeletedFor is Iterable
        ? rawDeletedFor.map((e) => e.toString()).toList(growable: false)
        : const <String>[];

    final rawImages = data['imageBase64List'];
    final parsedImages = <String>[
      if (rawImages is Iterable)
        ...rawImages
            .map((e) => e.toString())
            .where((e) => e.trim().isNotEmpty),
    ];
    final legacyImg = (data['imageBase64'] ?? '').toString().trim();
    if (parsedImages.isEmpty && legacyImg.isNotEmpty) {
      parsedImages.add(legacyImg);
    }

    final rawAtts = data['attachments'];
    final parsedAtts = <CircleAttachment>[
      if (rawAtts is Iterable)
        ...rawAtts.map((e) => CircleAttachment.fromMap(_asMap(e))),
    ];

    return CircleMessageModel(
      id: doc.id,
      senderId: (data['senderId'] ?? '').toString(),
      senderName: (data['senderName'] ?? 'Student').toString(),
      senderAvatar: (data['senderAvatar'] ?? 'scholar').toString(),
      senderPhotoBase64: (data['senderPhotoBase64'] ?? '').toString(),
      text: (data['text'] ?? '').toString(),
      type: (data['type'] ?? 'chat').toString(),
      tag: (data['tag'] ?? '').toString(),
      noteTitle: (data['noteTitle'] ?? '').toString(),
      noteContent: (data['noteContent'] ?? '').toString(),
      imageBase64List: parsedImages,
      attachments: parsedAtts,
      isSolved: data['isSolved'] == true,
      solvedByUid: (data['solvedByUid'] ?? '').toString(),
      solvedByName: (data['solvedByName'] ?? '').toString(),
      likedBy: likes,
      replyCount: data['replyCount'] is int
          ? data['replyCount'] as int
          : int.tryParse('${data['replyCount'] ?? 0}') ?? 0,
      isPinned: data['isPinned'] == true,
      pinnedByUid: (data['pinnedByUid'] ?? '').toString(),
      pinnedByName: (data['pinnedByName'] ?? '').toString(),
      pinnedAt:
          data['pinnedAt'] != null ? _parseTimestamp(data['pinnedAt']) : null,
      deletedFor: deletedForList,
      isDeletedForEveryone: data['isDeletedForEveryone'] == true,
      createdAt: _parseTimestamp(data['createdAt']),
    );
  }
}

class CircleReplyModel {
  const CircleReplyModel({
    required this.id,
    required this.senderId,
    required this.senderName,
    this.senderAvatar = 'scholar',
    this.senderPhotoBase64 = '',
    required this.text,
    this.isSolution = false,
    required this.createdAt,
  });

  final String id;
  final String senderId;
  final String senderName;
  final String senderAvatar;
  final String senderPhotoBase64;
  final String text;
  final bool isSolution;
  final DateTime createdAt;

  factory CircleReplyModel.fromDoc(DocumentSnapshot doc) {
    final data = _asMap(doc.data());
    return CircleReplyModel(
      id: doc.id,
      senderId: (data['senderId'] ?? '').toString(),
      senderName: (data['senderName'] ?? 'Student').toString(),
      senderAvatar: (data['senderAvatar'] ?? 'scholar').toString(),
      senderPhotoBase64: (data['senderPhotoBase64'] ?? '').toString(),
      text: (data['text'] ?? '').toString(),
      isSolution: data['isSolution'] == true,
      createdAt: _parseTimestamp(data['createdAt']),
    );
  }
}