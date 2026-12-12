import 'dart:async';

import 'package:app_settings/app_settings.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:khudkibook/utils/navigation.dart';

@pragma('vm:entry-point')
Future<void> gtuBackgroundMessageHandler(RemoteMessage message) async {}

class GtuNotificationService {
  static const String channelId = 'gtu_updates';
  static const String channelName = 'GTU updates';

  static final GtuNotificationService instance = GtuNotificationService._();

  GtuNotificationService._();

  final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  final FlutterLocalNotificationsPlugin _local =
      FlutterLocalNotificationsPlugin();
  final ValueNotifier<String?> lastUrl = ValueNotifier<String?>(null);
  final ValueNotifier<bool> permissionGranted = ValueNotifier<bool>(false);

  bool _initialized = false;
  bool _tokenListenerAttached = false;
  String? _token;
  String? _uid;
  String? _pendingUrl;

  Future<void> initialize() async {
    if (_initialized) return;
    try {
      await _local.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          iOS: DarwinInitializationSettings(),
        ),
        onDidReceiveNotificationResponse: (NotificationResponse response) {
          openUrl(response.payload);
        },
      );
      await _local
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.createNotificationChannel(
            const AndroidNotificationChannel(
              channelId,
              channelName,
              description: 'GTU results, circulars and exam updates.',
              importance: Importance.high,
            ),
          );
      await _requestLocalPermission();
      await ensurePermission();
      await _messaging.setForegroundNotificationPresentationOptions(
        alert: false,
        badge: false,
        sound: false,
      );

      FirebaseMessaging.onBackgroundMessage(gtuBackgroundMessageHandler);
      FirebaseMessaging.onMessage.listen(_showForeground);
      FirebaseMessaging.onMessageOpenedApp.listen(_handleOpen);
      final RemoteMessage? initial = await _messaging.getInitialMessage();
      if (initial != null) _handleOpen(initial);
      _initialized = true;
    } catch (error) {
      debugPrint('GTU notifications unavailable: $error');
    }
  }

  Future<void> _requestLocalPermission() async {
    try {
      await _local
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.requestNotificationsPermission();
    } catch (error) {
      debugPrint('Could not request local notification permission: $error');
    }
  }

  static bool _authorized(AuthorizationStatus status) {
    return status == AuthorizationStatus.authorized ||
        status == AuthorizationStatus.provisional;
  }

  Future<bool> checkPermission() async {
    try {
      final NotificationSettings settings =
          await _messaging.getNotificationSettings();
      permissionGranted.value = _authorized(settings.authorizationStatus);
    } catch (error) {
      debugPrint('Could not read notification permission: $error');
      permissionGranted.value = false;
    }
    return permissionGranted.value;
  }

  Future<bool> ensurePermission() async {
    if (await checkPermission()) return true;
    try {
      final NotificationSettings settings = await _messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      permissionGranted.value = _authorized(settings.authorizationStatus);
    } catch (error) {
      debugPrint('Could not request notification permission: $error');
      permissionGranted.value = false;
    }
    return permissionGranted.value;
  }

  Future<void> openSettings() {
    return AppSettings.openAppSettings(type: AppSettingsType.notification);
  }

  Future<void> registerToken(String uid) async {
    await initialize();
    if (!permissionGranted.value) return;
    if (_uid == uid && _token != null) return;
    _uid = uid;
    String? token;
    try {
      token = await _messaging.getToken();
    } catch (error) {
      debugPrint('Could not read notification token: $error');
      return;
    }
    if (token == null || token.isEmpty) return;
    _token = token;
    await _saveToken(uid, token);
    if (_tokenListenerAttached) return;
    _tokenListenerAttached = true;
    _messaging.onTokenRefresh.listen((String refreshed) {
      final String? currentUid = _uid;
      if (currentUid == null || refreshed.isEmpty || refreshed == _token) return;
      _token = refreshed;
      unawaited(_saveToken(currentUid, refreshed));
    });
  }

  Future<void> _saveToken(String uid, String token) async {
    try {
      await FirebaseFirestore.instance.collection('users').doc(uid).update({
        'fcmTokens': FieldValue.arrayUnion(<String>[token]),
        'notificationEnabled': true,
      });
    } catch (error) {
      debugPrint('Could not save notification token: $error');
    }
  }

  Future<void> unregisterToken(String uid) async {
    String? token = _token;
    if (token == null || token.isEmpty) {
      try {
        token = await _messaging.getToken();
      } catch (_) {
        return;
      }
    }
    if (token == null || token.isEmpty) return;
    _token = null;
    _uid = null;
    try {
      await FirebaseFirestore.instance.collection('users').doc(uid).update({
        'fcmTokens': FieldValue.arrayRemove(<String>[token]),
        'notificationEnabled': false,
      });
    } catch (_) {
      return;
    }
  }

  Future<void> setEnabled(bool enabled) async {
    final String? uid = _uid;
    if (uid == null) return;
    try {
      await FirebaseFirestore.instance.collection('users').doc(uid).update({
        'notificationEnabled': enabled,
      });
    } catch (error) {
      debugPrint('Could not update notification preference: $error');
    }
  }

  void _showForeground(RemoteMessage message) {
    final String? url = message.data['url'];
    if (url != null && url.isNotEmpty) lastUrl.value = url;
    final RemoteNotification? notification = message.notification;
    if (notification == null) return;
    final int id = (message.messageId?.hashCode ?? DateTime.now().millisecondsSinceEpoch) &
        0x7fffffff;
    unawaited(_local.show(
      id: id,
      title: notification.title ?? 'GTU update',
      body: notification.body ?? '',
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          channelId,
          channelName,
          importance: Importance.high,
          priority: Priority.high,
        ),
        iOS: DarwinNotificationDetails(),
      ),
      payload: url,
    ));
  }

  void _handleOpen(RemoteMessage message) {
    final String? url = message.data['url'];
    if (url != null && url.isNotEmpty) {
      lastUrl.value = url;
      openUrl(url);
    }
  }

  Future<void> openUrl(String? url) async {
    if (url == null || url.isEmpty) return;
    final Uri? uri = Uri.tryParse(url);
    if (uri == null ||
        !uri.hasScheme ||
        (uri.scheme != 'http' && uri.scheme != 'https')) {
      return;
    }
    if (appNavigatorKey.currentState == null) {
      _pendingUrl = url;
      return;
    }
    try {
      final bool launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!launched) _pendingUrl = url;
    } catch (error) {
      debugPrint('Could not open notification link: $error');
      _pendingUrl = url;
    }
  }

  void flushPendingUrl() {
    final String? url = _pendingUrl;
    if (url == null) return;
    _pendingUrl = null;
    unawaited(openUrl(url));
  }
}
