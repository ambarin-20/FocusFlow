import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../firebase_options.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  debugPrint('FCM Background message: ${message.messageId}');
}

class FcmService {
  FcmService._();
  static final FcmService instance = FcmService._();

  final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  final FlutterLocalNotificationsPlugin _localPlugin =
      FlutterLocalNotificationsPlugin();

  static const AndroidNotificationChannel _channel = AndroidNotificationChannel(
    'focusflow_realtime_channel',
    'Study Circle & Direct Messages',
    description: 'Real-time notifications for Study Circles and Direct Chats',
    importance: Importance.max,
  );

  bool _initialized = false;
  String? _boundUid;
  StreamSubscription<String>? _tokenSub;

  Future<void> init() async {
    if (_initialized || kIsWeb) return;
    _initialized = true;

    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

    await _messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );

    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    await _localPlugin.initialize(
      settings: const InitializationSettings(android: androidInit),
    );

    final androidImpl = _localPlugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    await androidImpl?.createNotificationChannel(_channel);

    // Foreground push handler
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      final notification = message.notification;
      if (notification == null) return;

      _localPlugin.show(
        id: notification.hashCode,
        title: notification.title ?? 'FocusFlow',
        body: notification.body ?? '',
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            _channel.id,
            _channel.name,
            channelDescription: _channel.description,
            importance: Importance.max,
            priority: Priority.high,
            icon: '@mipmap/ic_launcher',
          ),
        ),
      );
    });
  }

  Future<void> bindUser(String? uid) async {
    if (kIsWeb) return;
    if (uid == null || uid.isEmpty) {
      _boundUid = null;
      await _tokenSub?.cancel();
      _tokenSub = null;
      return;
    }
    if (_boundUid == uid) return;
    _boundUid = uid;

    try {
      final token = await _messaging.getToken();
      if (token != null && token.isNotEmpty) {
        await _saveToken(uid, token);
      }
      await _tokenSub?.cancel();
      _tokenSub = _messaging.onTokenRefresh.listen((newToken) {
        if (newToken.isNotEmpty && _boundUid != null) {
          _saveToken(_boundUid!, newToken);
        }
      });
    } catch (e) {
      debugPrint('FCM bindUser failed: $e');
    }
  }

  Future<void> _saveToken(String uid, String token) async {
    await FirebaseFirestore.instance.collection('users').doc(uid).set({
      'fcmTokens': FieldValue.arrayUnion([token]),
      'lastFcmToken': token,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  static Future<void> sendPushNotification({
    required String type,
    required String targetId,
    required String title,
    required String body,
  }) async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return;
      final idToken = await user.getIdToken();
      if (idToken == null) return;

      final client = HttpClient();
      final request = await client.postUrl(
        Uri.parse('https://push-server-green.vercel.app/api/notify'),
      );
      request.headers.set(HttpHeaders.contentTypeHeader, 'application/json');
      request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $idToken');
      request.add(utf8.encode(jsonEncode({
        'type': type,
        'targetId': targetId,
        'title': title,
        'body': body,
      })));

      final response = await request.close();
      await response.drain();
      client.close();
    } catch (_) {}
  }
}