import 'package:cloud_firestore/cloud_firestore.dart';

/// Same id for both users, no matter who opens the chat.
String directChatId(String a, String b) {
  final ids = [a, b]..sort();
  return ids.join('_');
}

DateTime? _date(dynamic value) => value is Timestamp ? value.toDate() : null;

Map<String, dynamic> _asMap(Object? raw) {
  if (raw is Map<String, dynamic>) return raw;
  if (raw is Map) {
    return raw.map((k, v) => MapEntry(k.toString(), v));
  }
  return const {};
}

class DirectAttachment {
  const DirectAttachment({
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

  factory DirectAttachment.fromMap(Map<String, dynamic> map) {
    return DirectAttachment(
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

class DirectChatModel {
  const DirectChatModel({
    required this.id,
    required this.members,
    required this.names,
    required this.lastMessage,
    required this.lastSenderId,
    required this.unreadFor,
    this.updatedAt,
  });

  final String id;
  final List<String> members;
  final Map<String, String> names;
  final String lastMessage;
  final String lastSenderId;
  final String unreadFor;
  final DateTime? updatedAt;

  String otherUid(String me) =>
      members.firstWhere((m) => m != me, orElse: () => '');

  String otherName(String me) {
    final name = names[otherUid(me)]?.trim() ?? '';
    return name.isEmpty ? 'Student' : name;
  }

  bool isUnread(String me) => unreadFor == me;

  factory DirectChatModel.fromMap(String id, Map<String, dynamic> map) {
    final rawNames = map['names'];
    return DirectChatModel(
      id: id,
      members: List<String>.from((map['members'] as List?) ?? const []),
      names: rawNames is Map
          ? rawNames.map((k, v) => MapEntry(k.toString(), v.toString()))
          : const {},
      lastMessage: (map['lastMessage'] as String?) ?? '',
      lastSenderId: (map['lastSenderId'] as String?) ?? '',
      unreadFor: (map['unreadFor'] as String?) ?? '',
      updatedAt: _date(map['updatedAt']),
    );
  }
}

class DirectMessageModel {
  const DirectMessageModel({
    required this.id,
    required this.senderId,
    required this.senderName,
    required this.text,
    this.noteTitle = '',
    this.noteContent = '',
    this.imageBase64List = const [],
    this.attachments = const [],
    this.isPinned = false,
    this.pinnedByUid = '',
    this.pinnedByName = '',
    this.pinnedAt,
    this.createdAt,
  });

  final String id;
  final String senderId;
  final String senderName;
  final String text;
  final String noteTitle;
  final String noteContent;
  final List<String> imageBase64List;
  final List<DirectAttachment> attachments;
  final bool isPinned;
  final String pinnedByUid;
  final String pinnedByName;
  final DateTime? pinnedAt;
  final DateTime? createdAt;

  bool get hasNote => noteTitle.isNotEmpty || noteContent.isNotEmpty;

  bool get hasImage => imageBase64List.isNotEmpty;

  bool get hasAttachments => attachments.isNotEmpty;

  factory DirectMessageModel.fromMap(String id, Map<String, dynamic> map) {
    final rawImages = map['imageBase64List'];
    final parsedImages = <String>[
      if (rawImages is Iterable)
        ...rawImages
            .map((e) => e.toString())
            .where((e) => e.trim().isNotEmpty),
    ];
    final legacyImg = (map['imageBase64'] ?? '').toString().trim();
    if (parsedImages.isEmpty && legacyImg.isNotEmpty) {
      parsedImages.add(legacyImg);
    }

    final rawAtts = map['attachments'];
    final parsedAtts = <DirectAttachment>[
      if (rawAtts is Iterable)
        ...rawAtts.map((e) => DirectAttachment.fromMap(_asMap(e))),
    ];

    return DirectMessageModel(
      id: id,
      senderId: (map['senderId'] as String?) ?? '',
      senderName: (map['senderName'] as String?) ?? '',
      text: (map['text'] as String?) ?? '',
      noteTitle: (map['noteTitle'] as String?) ?? '',
      noteContent: (map['noteContent'] as String?) ?? '',
      imageBase64List: parsedImages,
      attachments: parsedAtts,
      isPinned: map['isPinned'] == true,
      pinnedByUid: (map['pinnedByUid'] as String?) ?? '',
      pinnedByName: (map['pinnedByName'] as String?) ?? '',
      pinnedAt: _date(map['pinnedAt']),
      createdAt: _date(map['createdAt']),
    );
  }
}