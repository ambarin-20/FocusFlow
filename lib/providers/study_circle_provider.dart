import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/study_circle_model.dart';
import '../core/utils/reminder_seen.dart';
import '../repositories/notification_state_repository.dart';
import '../repositories/study_circle_repository.dart';

enum CircleFilterTab { all, my, joined, popular }

class StudyCircleProvider extends ChangeNotifier {
  StudyCircleProvider({StudyCircleRepository? repository})
      : _repository = repository ?? StudyCircleRepository();

  final StudyCircleRepository _repository;

  StreamSubscription<List<StudyCircleModel>>? _subscription;
  StreamSubscription<List<CircleActivityModel>>? _activitySubscription;
  StreamSubscription<List<CircleDirectoryUser>>? _directorySubscription;

  String? _uid;
  String _userName = 'Student';
  String _userEmail = '';
  String _photoBase64 = '';
  String _selectedAvatarId = 'scholar';

  List<StudyCircleModel> _circles = const [];
  List<CircleActivityModel> _activities = const [];
  final Set<String> _seenActivityIds = <String>{};
  final Set<String> _readActivityIds = <String>{};
  final NotificationStateRepository _stateRepository =
      NotificationStateRepository();
  StreamSubscription<NotificationState>? _stateSubscription;
  bool _stateLoaded = false;
  List<CircleDirectoryUser> _directoryUsers = const [];
  String _searchQuery = '';
  CircleFilterTab _filterTab = CircleFilterTab.all;
  bool _isLoading = false;
  bool _isBusy = false;
  String? _error;
  String? _actionError;

  List<StudyCircleModel> get circles => _circles;
  List<CircleActivityModel> get activities => _activities;
  List<CircleDirectoryUser> get directoryUsers => _directoryUsers;
  String get searchQuery => _searchQuery;
  CircleFilterTab get filterTab => _filterTab;
  bool get isLoading => _isLoading;
  bool get isBusy => _isBusy;
  String? get error => _error;
  String? get actionError => _actionError;
  String? get currentUid => _uid;
  String get currentUserName => _userName;
  String get currentUserEmail => _userEmail;
  String get currentPhotoBase64 => _photoBase64;
  String get selectedAvatarId => _selectedAvatarId;

  StudyCircleModel? get spotlightCircle => myCircles.isNotEmpty
      ? myCircles.first
      : (_circles.isNotEmpty ? _circles.first : null);

  List<StudyCircleModel> get myCircles =>
      _circles.where((c) => c.isMember(_uid)).toList(growable: false);

  List<CircleActivityModel> get myCircleNotifications {
    final uid = _uid;
    if (uid == null) return const [];
    final joinedIds = myCircles.map((c) => c.id).toSet();
    return _activities
        .where((a) => a.actorId != uid && joinedIds.contains(a.circleId))
        .toList(growable: false);
  }

  /// True once the saved notification state has been loaded.
  bool get notificationStateLoaded => _stateLoaded;

  /// Badge number: activities not seen yet. Opening the bell clears it and
  /// it stays cleared after a refresh because the state is saved.
  int get unreadNotificationCount {
    if (!_stateLoaded) return 0;
    return myCircleNotifications
        .where((a) => !_seenActivityIds.contains(a.id))
        .length;
  }

  /// Blue highlight: the user has not opened this activity yet.
  bool isActivityUnread(String activityId) =>
      !_readActivityIds.contains(activityId);

  void _persist(Future<void> Function(String uid) action) {
    final uid = _uid;
    if (uid == null) return;
    action(uid).catchError((Object e) {
      debugPrint('Saving notification state failed: $e');
    });
  }

  /// Bell opened: clear the badge (items stay blue until opened).
  void markAllNotificationsSeen() {
    final ids = <String>[
      for (final a in myCircleNotifications)
        if (_seenActivityIds.add(a.id)) a.id,
    ];
    if (ids.isEmpty) return;
    notifyListeners();
    _persist((uid) => _stateRepository.addSeen(uid, ids));
  }

  /// One notification was opened.
  void markNotificationRead(String activityId) {
    final addedRead = _readActivityIds.add(activityId);
    final addedSeen = _seenActivityIds.add(activityId);
    if (!addedRead && !addedSeen) return;
    notifyListeners();
    _persist((uid) => _stateRepository.addRead(uid, [activityId]));
  }

  void markAllNotificationsRead() {
    final ids = <String>[
      for (final a in myCircleNotifications)
        if (!_readActivityIds.contains(a.id)) a.id,
    ];
    if (ids.isEmpty) return;
    _readActivityIds.addAll(ids);
    _seenActivityIds.addAll(ids);
    notifyListeners();
    _persist((uid) => _stateRepository.addRead(uid, ids));
  }

  void markCircleNotificationsSeen(String circleId) {
    final ids = <String>[
      for (final a in myCircleNotifications)
        if (a.circleId == circleId && !_readActivityIds.contains(a.id)) a.id,
    ];
    if (ids.isEmpty) return;
    _readActivityIds.addAll(ids);
    _seenActivityIds.addAll(ids);
    notifyListeners();
    _persist((uid) => _stateRepository.addRead(uid, ids));
  }

  String photoForUser(String uid, {String fallback = ''}) {
    if (uid == _uid && _photoBase64.isNotEmpty) return _photoBase64;
    for (final u in _directoryUsers) {
      if (u.uid == uid && u.photoBase64.isNotEmpty) {
        return u.photoBase64;
      }
    }
    return fallback;
  }

  List<StudyCircleModel> get featuredCircles {
    final list = List<StudyCircleModel>.of(_circles);
    if (_filterTab == CircleFilterTab.my ||
        _filterTab == CircleFilterTab.joined) {
      list.retainWhere((c) => c.isMember(_uid));
    }
    if (_filterTab == CircleFilterTab.popular) {
      list.sort((a, b) {
        final pts = b.points.compareTo(a.points);
        return pts != 0 ? pts : b.memberCount.compareTo(a.memberCount);
      });
    }
    final q = _searchQuery.trim().toLowerCase();
    if (q.isNotEmpty) {
      list.retainWhere(
        (c) =>
            c.name.toLowerCase().contains(q) ||
            c.subjectTag.toLowerCase().contains(q) ||
            c.description.toLowerCase().contains(q),
      );
    }
    return list;
  }

  StudyCircleModel? findById(String id) {
    for (final c in _circles) {
      if (c.id == id) return c;
    }
    return null;
  }

  void bindUser({
    required String? uid,
    required String userName,
    String email = '',
    String photoBase64 = '',
    String? photoUrl,
  }) {
    final cleanName = userName.trim().isEmpty ? 'Student' : userName.trim();
    final photoChanged = _photoBase64 != photoBase64;
    final nameChanged = _userName != cleanName;

    _userName = cleanName;
    _photoBase64 = photoBase64;
    if (email.trim().isNotEmpty) {
      _userEmail = email.trim().toLowerCase();
    }

    if (uid == _uid) {
      if (uid != null && _userEmail.isNotEmpty) {
        _repository.syncUserDirectory(
          uid: uid,
          name: _userName,
          email: _userEmail,
          photoBase64: _photoBase64,
        );
      }
      if (uid != null && (photoChanged || nameChanged)) {
        for (final c in myCircles) {
          _repository.updateMemberPhotoInCircle(
            circleId: c.id,
            uid: uid,
            userName: _userName,
            photoBase64: _photoBase64,
          );
        }
        notifyListeners();
      }
      return;
    }

    _subscription?.cancel();
    _subscription = null;
    _activitySubscription?.cancel();
    _activitySubscription = null;
    _directorySubscription?.cancel();
    _directorySubscription = null;

    _uid = uid;
    _circles = const [];
    _activities = const [];
    _seenActivityIds.clear();
    _readActivityIds.clear();
    _stateSubscription?.cancel();
    _stateSubscription = null;
    _stateLoaded = false;
    ReminderSeen.persist = null;
    ReminderSeen.reset();
    _directoryUsers = const [];
    _error = null;

    if (uid == null) {
      _isLoading = false;
      return;
    }

    if (_userEmail.isNotEmpty) {
      _repository.syncUserDirectory(
        uid: uid,
        name: _userName,
        email: _userEmail,
        photoBase64: _photoBase64,
      );
    }

    _isLoading = true;
    _stateSubscription = _stateRepository.watch(uid).listen(
      (state) {
        _seenActivityIds
          ..clear()
          ..addAll(state.seenIds);
        _readActivityIds
          ..clear()
          ..addAll(state.readIds);
        ReminderSeen.restore(state.reminderSeen);
        _stateLoaded = true;
        notifyListeners();
      },
      onError: (Object e) {
        debugPrint('Notification state failed: $e');
        _stateLoaded = true;
        ReminderSeen.restore(0);
        notifyListeners();
      },
    );
    ReminderSeen.persist = (value) {
      _stateRepository.setReminderSeen(uid, value).catchError((Object e) {
        debugPrint('Saving reminder state failed: $e');
      });
    };

    _subscription = _repository.watchCircles().listen(
      (items) {
        _circles = items;
        _isLoading = false;
        _error = null;
        if (_photoBase64.isNotEmpty) {
          for (final c in myCircles) {
            if ((c.memberPhotos[uid] ?? '') != _photoBase64) {
              _repository.updateMemberPhotoInCircle(
                circleId: c.id,
                uid: uid,
                userName: _userName,
                photoBase64: _photoBase64,
              );
            }
          }
        }
        notifyListeners();
      },
      onError: (Object e) {
        debugPrint('StudyCircles stream failed: $e');
        _isLoading = false;
        _error = 'Could not load study circles right now.';
        notifyListeners();
      },
    );

    _activitySubscription = _repository.watchRecentActivities().listen(
      (items) {
        _activities = items;
        notifyListeners();
      },
      onError: (Object e) => debugPrint('Circle activities stream failed: $e'),
    );

    _directorySubscription = _repository.watchDirectoryUsers().listen(
      (users) {
        _directoryUsers = users;
        for (final u in users) {
          if (u.uid == uid) {
            _selectedAvatarId = u.avatarId;
            break;
          }
        }
        notifyListeners();
      },
      onError: (Object e) => debugPrint('Directory stream failed: $e'),
    );
  }

  void retry() {
    final uid = _uid;
    _uid = null;
    bindUser(
      uid: uid,
      userName: _userName,
      email: _userEmail,
      photoBase64: _photoBase64,
    );
    notifyListeners();
  }

  void setSearchQuery(String value) {
    _searchQuery = value;
    notifyListeners();
  }

  void setFilterTab(CircleFilterTab tab) {
    _filterTab = tab;
    notifyListeners();
  }

  Future<void> selectPropic(String avatarId, {String? circleId}) async {
    final uid = _uid;
    if (uid == null) return;
    _selectedAvatarId = avatarId;
    notifyListeners();
    try {
      await _repository.syncUserDirectory(
        uid: uid,
        name: _userName,
        email: _userEmail,
        avatarId: avatarId,
        photoBase64: _photoBase64,
      );
      if (circleId != null) {
        await _repository.updateMemberAvatarInCircle(
          circleId: circleId,
          uid: uid,
          avatarId: avatarId,
        );
      }
      for (final c in myCircles) {
        if (c.id != circleId) {
          await _repository.updateMemberAvatarInCircle(
            circleId: c.id,
            uid: uid,
            avatarId: avatarId,
          );
        }
      }
    } catch (e) {
      debugPrint('Select propic failed: $e');
    }
  }

  Future<String?> createCircle({
    required String name,
    required String department,
  }) async {
    final uid = _uid;
    if (uid == null) return null;
    _isBusy = true;
    _actionError = null;
    notifyListeners();
    try {
      final id = await _repository
          .createCircle(
            uid: uid,
            creatorName: _userName,
            creatorEmail: _userEmail,
            creatorAvatar: _selectedAvatarId,
            creatorPhotoBase64: _photoBase64,
            name: name,
            department: department,
          )
          .timeout(const Duration(seconds: 15));
      return id;
    } catch (e) {
      debugPrint('Create circle failed: $e');
      _actionError = 'Could not create study circle.';
      return null;
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  Future<bool> joinCircle(String circleId) async {
    final uid = _uid;
    if (uid == null) return false;
    final circle = findById(circleId);
    _isBusy = true;
    _actionError = null;
    notifyListeners();
    try {
      await _repository
          .joinCircle(
            circleId: circleId,
            uid: uid,
            userName: _userName,
            userEmail: _userEmail,
            avatarId: _selectedAvatarId,
            photoBase64: _photoBase64,
            circleName: circle?.name ?? 'Study Circle',
          )
          .timeout(const Duration(seconds: 15));
      return true;
    } catch (e) {
      debugPrint('Join circle failed: $e');
      _actionError = 'Could not join circle.';
      return false;
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  Future<String?> addMemberByEmail({
    required String circleId,
    required String email,
  }) async {
    final cleanEmail = email.trim().toLowerCase();
    if (cleanEmail.isEmpty) return 'Please enter an email address.';
    final circle = findById(circleId);
    if (circle == null) return 'Circle not found.';

    _isBusy = true;
    notifyListeners();
    try {
      final foundUser = await _repository.findUserByEmail(cleanEmail);
      if (foundUser == null) {
        return 'No FocusFlow account found for "$cleanEmail" yet. Ask them to sign in once, then add their email!';
      }
      if (circle.isMember(foundUser.uid)) {
        return '${foundUser.name} is already in this circle.';
      }
      await _repository.joinCircle(
        circleId: circleId,
        uid: foundUser.uid,
        userName: foundUser.name,
        userEmail: foundUser.email,
        avatarId: foundUser.avatarId,
        photoBase64: foundUser.photoBase64,
        circleName: circle.name,
      );
      return null;
    } catch (e) {
      debugPrint('Add member by email failed: $e');
      return 'Could not add member right now.';
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  Future<bool> leaveCircle(String circleId) async {
    final uid = _uid;
    if (uid == null) return false;
    _isBusy = true;
    _actionError = null;
    notifyListeners();
    try {
      await _repository
          .leaveCircle(circleId: circleId, uid: uid)
          .timeout(const Duration(seconds: 15));
      return true;
    } catch (e) {
      debugPrint('Leave circle failed: $e');
      _actionError = 'Could not leave circle.';
      return false;
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  Future<bool> deleteCircle(String circleId) async {
    _isBusy = true;
    _actionError = null;
    notifyListeners();
    try {
      await _repository
          .deleteCircle(circleId)
          .timeout(const Duration(seconds: 15));
      return true;
    } catch (e) {
      debugPrint('Delete circle failed: $e');
      _actionError = 'Could not delete circle.';
      return false;
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  Stream<List<CircleMessageModel>> watchMessages(String circleId) =>
      _repository.watchMessages(circleId).map(
            (items) => items
                .where((m) => !m.isDeletedFor(_uid))
                .toList(growable: false),
          );

  Future<bool> sendMessage({
    required String circleId,
    required String text,
    String type = 'chat',
    String tag = '',
    String noteTitle = '',
    String noteContent = '',
    String imageBase64 = '',
    List<String> imageBase64List = const [],
    List<CircleAttachment> attachments = const [],
  }) async {
    final uid = _uid;
    if (uid == null) return false;
    final hasAnyImage = imageBase64List.isNotEmpty || imageBase64.isNotEmpty;
    if (text.trim().isEmpty &&
        noteTitle.trim().isEmpty &&
        !hasAnyImage &&
        attachments.isEmpty) {
      return false;
    }
    final circle = findById(circleId);
    try {
      await _repository.postMessage(
        circleId: circleId,
        uid: uid,
        senderName: _userName,
        senderAvatar: _selectedAvatarId,
        senderPhotoBase64: _photoBase64,
        text: text,
        type: type,
        tag: tag,
        noteTitle: noteTitle,
        noteContent: noteContent,
        imageBase64: imageBase64,
        imageBase64List: imageBase64List,
        attachments: attachments,
        circleName: circle?.name ?? 'Study Circle',
      );
      return true;
    } catch (e) {
      debugPrint('Send circle message failed: $e');
      _actionError = 'Could not send message.';
      notifyListeners();
      return false;
    }
  }

  Future<Uint8List> loadAttachmentBytes({
    required String circleId,
    required String messageId,
    required CircleAttachment attachment,
  }) =>
      _repository.loadAttachmentBytes(
        circleId: circleId,
        messageId: messageId,
        attachment: attachment,
      );

  Future<bool> togglePinMessage({
    required String circleId,
    required CircleMessageModel message,
  }) async {
    final uid = _uid;
    if (uid == null) return false;
    try {
      await _repository.togglePinMessage(
        circleId: circleId,
        messageId: message.id,
        isPinned: !message.isPinned,
        uid: uid,
        userName: _userName,
      );
      return true;
    } catch (e) {
      debugPrint('Toggle pin message failed: $e');
      return false;
    }
  }

  Future<bool> deleteMessageForMe({
    required String circleId,
    required String messageId,
  }) async {
    final uid = _uid;
    if (uid == null) return false;
    try {
      await _repository.deleteMessageForMe(
        circleId: circleId,
        messageId: messageId,
        uid: uid,
      );
      return true;
    } catch (e) {
      debugPrint('Delete message for me failed: $e');
      return false;
    }
  }

  Future<bool> deleteMessageForEveryone({
    required String circleId,
    required String messageId,
  }) async {
    final uid = _uid;
    if (uid == null) return false;
    try {
      await _repository.deleteMessageForEveryone(
        circleId: circleId,
        messageId: messageId,
      );
      return true;
    } catch (e) {
      debugPrint('Delete message for everyone failed: $e');
      return false;
    }
  }

  Future<void> toggleLike({
    required String circleId,
    required CircleMessageModel message,
  }) async {
    final uid = _uid;
    if (uid == null) return;
    try {
      await _repository.toggleLikeMessage(
        circleId: circleId,
        messageId: message.id,
        uid: uid,
        currentlyLiked: message.isLikedBy(uid),
      );
    } catch (e) {
      debugPrint('Toggle like failed: $e');
    }
  }

  Stream<List<CircleReplyModel>> watchReplies({
    required String circleId,
    required String messageId,
  }) =>
      _repository.watchReplies(circleId: circleId, messageId: messageId);

  Future<bool> addReplyOrSolution({
    required String circleId,
    required String messageId,
    required String text,
    required bool markAsSolution,
  }) async {
    final uid = _uid;
    if (uid == null || text.trim().isEmpty) return false;
    final circle = findById(circleId);
    try {
      await _repository.addReplyOrSolution(
        circleId: circleId,
        messageId: messageId,
        uid: uid,
        senderName: _userName,
        senderAvatar: _selectedAvatarId,
        senderPhotoBase64: _photoBase64,
        text: text,
        markAsSolution: markAsSolution,
        circleName: circle?.name ?? 'Study Circle',
      );
      return true;
    } catch (e) {
      debugPrint('Add reply/solution failed: $e');
      return false;
    }
  }

  @override
  void dispose() {
    _subscription?.cancel();
    _activitySubscription?.cancel();
    _directorySubscription?.cancel();
    _stateSubscription?.cancel();
    super.dispose();
  }
}
