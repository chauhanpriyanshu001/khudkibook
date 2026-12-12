import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

class DownloadNotificationService {
  static const String channelId = 'khudkibook_downloads';
  static const String channelName = 'Downloads';
  static const String actionCancel = 'khudkibook_download_cancel';
  static const String actionPause = 'khudkibook_download_pause';
  static const String actionResume = 'khudkibook_download_resume';
  static const String actionRetry = 'khudkibook_download_retry';
  static const String actionOpen = 'khudkibook_download_open';
  static const String _activeIdsKey = 'khudkibook_download_notification_ids';

  static const AndroidNotificationAction _cancelAction =
      AndroidNotificationAction(
    actionCancel,
    'Cancel',
    showsUserInterface: true,
    cancelNotification: false,
  );
  static const AndroidNotificationAction _pauseAction =
      AndroidNotificationAction(
    actionPause,
    'Pause',
    showsUserInterface: true,
    cancelNotification: false,
  );
  static const AndroidNotificationAction _resumeAction =
      AndroidNotificationAction(
    actionResume,
    'Resume',
    showsUserInterface: true,
    cancelNotification: false,
  );
  static const AndroidNotificationAction _retryAction =
      AndroidNotificationAction(
    actionRetry,
    'Retry',
    showsUserInterface: true,
    cancelNotification: false,
  );
  static const AndroidNotificationAction _openAction =
      AndroidNotificationAction(
    actionOpen,
    'Open',
    showsUserInterface: true,
    cancelNotification: false,
  );

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  late final Future<SharedPreferences> _prefs = SharedPreferences.getInstance();
  bool _initialized = false;

  bool get _isAndroid => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<void> initialize({
    required Future<void> Function(String id, String? actionId) onAction,
  }) async {
    if (_initialized || !_isAndroid) return;
    try {
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        ),
        onDidReceiveNotificationResponse: (NotificationResponse response) async {
          final String? payload = response.payload;
          if (payload == null || payload.isEmpty) return;
          await onAction(payload, response.actionId);
        },
      );
      await _plugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.createNotificationChannel(
            const AndroidNotificationChannel(
              channelId,
              channelName,
              description: 'Progress and controls for offline downloads.',
              importance: Importance.low,
              playSound: false,
              enableVibration: false,
            ),
          );
      _initialized = true;
      await _clearStaleNotifications();
    } catch (e) {
      debugPrint('Download notifications unavailable: $e');
    }
  }

  Future<void> requestPermission() async {
    if (!_initialized || !_isAndroid) return;
    try {
      await _plugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.requestNotificationsPermission();
    } catch (e) {
      debugPrint('Could not request notification permission: $e');
    }
  }

  Future<void> progress({
    required String id,
    required String title,
    required int received,
    required int total,
    required double fraction,
  }) async {
    final int percent = total > 0 ? (fraction * 100).round().clamp(0, 100) : 0;
    final String body = total > 0
        ? '$percent% · ${_formatBytes(received)} of ${_formatBytes(total)}'
        : '${_formatBytes(received)} downloaded';
    await _show(
      id: id,
      title: title,
      body: body,
      details: _details(
        ongoing: true,
        showProgress: true,
        progress: percent,
        indeterminate: total <= 0,
        actions: <AndroidNotificationAction>[_pauseAction, _cancelAction],
      ),
    );
  }

  Future<void> paused({
    required String id,
    required String title,
    required int received,
    required int total,
  }) async {
    final String body = total > 0
        ? 'Paused at ${_formatBytes(received)} of ${_formatBytes(total)}'
        : 'Paused at ${_formatBytes(received)}';
    await _show(
      id: id,
      title: title,
      body: body,
      details: _details(
        ongoing: true,
        showProgress: true,
        progress: total > 0 ? ((received / total) * 100).round().clamp(0, 100) : 0,
        indeterminate: total <= 0,
        actions: <AndroidNotificationAction>[_resumeAction, _cancelAction],
      ),
    );
  }

  Future<void> failed({
    required String id,
    required String title,
    required String error,
  }) async {
    await _show(
      id: id,
      title: title,
      body: error,
      details: _details(
        ongoing: false,
        showProgress: false,
        actions: <AndroidNotificationAction>[_retryAction, _cancelAction],
      ),
    );
  }

  Future<void> completed({
    required String id,
    required String title,
    required int size,
  }) async {
    await _show(
      id: id,
      title: title,
      body: 'Saved to your library · ${_formatBytes(size)}',
      details: _details(
        ongoing: false,
        showProgress: false,
        actions: <AndroidNotificationAction>[_openAction],
      ),
    );
  }

  Future<void> cancel(String id) async {
    if (!_initialized || !_isAndroid) return;
    try {
      await _plugin.cancel(id: _notificationId(id));
      await _forgetId(id);
    } catch (e) {
      debugPrint('Could not clear download notification: $e');
    }
  }

  Future<void> cancelAll() async {
    if (!_initialized || !_isAndroid) return;
    final List<String> ids = await _readActiveIds();
    for (final String id in ids) {
      await cancel(id);
    }
  }

  Future<void> _clearStaleNotifications() async {
    if (!_isAndroid) return;
    final List<String> ids = await _readActiveIds();
    for (final String id in ids) {
      try {
        await _plugin.cancel(id: _notificationId(id));
      } catch (e) {
        debugPrint('Could not clear stale download notification: $e');
      }
    }
    await _writeActiveIds(const <String>[]);
  }

  Future<List<String>> _readActiveIds() async {
    try {
      final SharedPreferences prefs = await _prefs;
      return prefs.getStringList(_activeIdsKey) ?? const <String>[];
    } catch (e) {
      debugPrint('Could not read download notification ids: $e');
      return const <String>[];
    }
  }

  Future<void> _writeActiveIds(List<String> ids) async {
    try {
      final SharedPreferences prefs = await _prefs;
      if (ids.isEmpty) {
        await prefs.remove(_activeIdsKey);
      } else {
        await prefs.setStringList(_activeIdsKey, ids);
      }
    } catch (e) {
      debugPrint('Could not save download notification ids: $e');
    }
  }

  Future<void> _rememberId(String id) async {
    final Set<String> ids = (await _readActiveIds()).toSet();
    if (ids.add(id)) await _writeActiveIds(ids.toList());
  }

  Future<void> _forgetId(String id) async {
    final Set<String> ids = (await _readActiveIds()).toSet();
    if (ids.remove(id)) await _writeActiveIds(ids.toList());
  }

  AndroidNotificationDetails _details({
    required bool ongoing,
    required bool showProgress,
    required List<AndroidNotificationAction> actions,
    int progress = 0,
    bool indeterminate = false,
  }) {
    return AndroidNotificationDetails(
      channelId,
      channelName,
      channelDescription: 'Progress and controls for offline downloads.',
      importance: Importance.low,
      priority: Priority.low,
      playSound: false,
      enableVibration: false,
      onlyAlertOnce: true,
      silent: true,
      ongoing: ongoing,
      autoCancel: !ongoing,
      channelShowBadge: false,
      showProgress: showProgress,
      maxProgress: showProgress ? 100 : 0,
      progress: progress,
      indeterminate: indeterminate,
      actions: actions,
    );
  }

  Future<void> _show({
    required String id,
    required String title,
    required String body,
    required AndroidNotificationDetails details,
  }) async {
    if (!_initialized || !_isAndroid) return;
    try {
      await _plugin.show(
        id: _notificationId(id),
        title: title,
        body: body,
        notificationDetails: NotificationDetails(android: details),
        payload: id,
      );
      await _rememberId(id);
    } catch (e) {
      debugPrint('Could not show download notification: $e');
    }
  }

  static int _notificationId(String id) => id.hashCode & 0x7fffffff;

  static String _formatBytes(int bytes) {
    if (bytes <= 0) return '0 B';
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}
