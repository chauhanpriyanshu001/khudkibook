import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import 'package:khudkibook/screens/books/pdf_reader_screen.dart';
import 'package:khudkibook/services/download_notification_service.dart';
import 'package:khudkibook/services/download_service.dart';
import 'package:khudkibook/services/material_activity_service.dart';
import 'package:khudkibook/utils/navigation.dart';

enum ActiveDownloadStatus { downloading, paused, failed, completed, canceled }

class ActiveDownload {
  final String id;
  final String url;
  final String fileName;
  final String title;
  final DateTime createdAt;

  ActiveDownloadStatus status;
  int received;
  int total;
  String? error;
  CancelToken? cancelToken;
  Function(double)? onProgress;
  Completer<DownloadItem?>? completer;

  ActiveDownload({
    required this.id,
    required this.url,
    required this.fileName,
    required this.title,
    this.status = ActiveDownloadStatus.downloading,
    this.received = 0,
    this.total = 0,
    this.error,
    this.onProgress,
  }) : createdAt = DateTime.now();

  double get fraction =>
      total > 0 ? (received / total).clamp(0.0, 1.0).toDouble() : 0.0;

  String get statusLabel => switch (status) {
        ActiveDownloadStatus.downloading => 'Downloading',
        ActiveDownloadStatus.paused => 'Paused',
        ActiveDownloadStatus.failed => 'Failed',
        ActiveDownloadStatus.completed => 'Completed',
        ActiveDownloadStatus.canceled => 'Cancelled',
      };
}

class DownloadController extends ChangeNotifier {
  static final DownloadController instance = DownloadController._();

  DownloadController._();

  final DownloadService _downloadService = DownloadService();
  final DownloadNotificationService _notifications =
      DownloadNotificationService();
  final Map<String, ActiveDownload> _downloads = <String, ActiveDownload>{};
  final Map<String, DateTime> _lastNotificationAt = <String, DateTime>{};
  final Map<String, DateTime> _lastProgressAt = <String, DateTime>{};
  final Map<String, DateTime> _lastUiNotifyAt = <String, DateTime>{};

  bool _initialized = false;
  String? _lastError;

  bool get initialized => _initialized;
  String? get lastError => _lastError;

  List<ActiveDownload> get downloads =>
      List<ActiveDownload>.unmodifiable(_downloads.values);

  List<ActiveDownload> get activeDownloads {
    final List<ActiveDownload> items = _downloads.values
        .where(
          (ActiveDownload d) =>
              d.status != ActiveDownloadStatus.completed &&
              d.status != ActiveDownloadStatus.canceled,
        )
        .toList()
      ..sort((ActiveDownload a, ActiveDownload b) =>
          b.createdAt.compareTo(a.createdAt));
    return List<ActiveDownload>.unmodifiable(items);
  }

  Future<void> initialize() async {
    if (_initialized) return;
    await _notifications.initialize(onAction: handleNotificationAction);
    _initialized = true;
  }

  void detachProgress(String url, Function(double) onProgress) {
    final ActiveDownload? download = _downloads[url.hashCode.toString()];
    if (download == null || !identical(download.onProgress, onProgress)) return;
    download.onProgress = null;
  }

  Future<DownloadItem?> download({
    required String url,
    required String fileName,
    String? title,
    Function(double)? onProgress,
  }) async {
    final String id = url.hashCode.toString();
    final ActiveDownload? existing = _downloads[id];
    if (existing != null &&
        (existing.status == ActiveDownloadStatus.downloading ||
            existing.status == ActiveDownloadStatus.paused)) {
      if (onProgress != null) existing.onProgress ??= onProgress;
      final Completer<DownloadItem?>? completer = existing.completer;
      if (completer != null) return completer.future;
      return null;
    }

    final ActiveDownload download = ActiveDownload(
      id: id,
      url: url,
      fileName: fileName,
      title: title ?? fileName,
      onProgress: onProgress,
    );
    _downloads[id] = download;
    final Completer<DownloadItem?> completer = Completer<DownloadItem?>();
    download.completer = completer;
    notifyListeners();
    return _run(download, resumeFrom: 0);
  }

  void pause(String id) {
    final ActiveDownload? download = _downloads[id];
    if (download == null ||
        download.status != ActiveDownloadStatus.downloading) {
      return;
    }
    download.status = ActiveDownloadStatus.paused;
    download.cancelToken?.cancel('pause');
    notifyListeners();
  }

  Future<DownloadItem?> resume(String id) async {
    final ActiveDownload? download = _downloads[id];
    if (download == null ||
        download.status != ActiveDownloadStatus.paused ||
        download.cancelToken != null) {
      return null;
    }
    return _run(download, resumeFrom: download.received);
  }

  Future<DownloadItem?> retry(String id) async {
    final ActiveDownload? download = _downloads[id];
    if (download == null ||
        download.status == ActiveDownloadStatus.downloading) {
      return null;
    }
    download.received = 0;
    download.total = 0;
    download.error = null;
    return _run(download, resumeFrom: 0);
  }

  Future<void> cancel(String id) async {
    final ActiveDownload? download = _downloads[id];
    if (download == null) return;

    final bool isRunning =
        download.status == ActiveDownloadStatus.downloading &&
            download.cancelToken != null;
    download.status = ActiveDownloadStatus.canceled;
    if (isRunning) {
      download.cancelToken?.cancel('cancel');
      notifyListeners();
      return;
    }

    final Completer<DownloadItem?>? completer = download.completer;
    if (completer != null && !completer.isCompleted) {
      completer.complete(null);
    }
    download.completer = null;
    _downloads.remove(id);
    _lastNotificationAt.remove(id);
    await _downloadService.deletePartialFile(download.fileName);
    await _notifications.cancel(id);
    notifyListeners();
  }

  Future<void> open(String id) async {
    final ActiveDownload? download = _downloads[id];
    if (download == null) return;

    DownloadItem? item = await _downloadService.getDownloadedItem(download.url);
    item ??= await _downloadService.getDownloadedItem(
      DownloadService.normalizeUrl(download.url),
    );
    final String? path =
        item == null ? null : await _downloadService.getLocalPath(item);
    if (path == null) {
      await _notifications.cancel(id);
      _downloads.remove(id);
      notifyListeners();
      return;
    }

    final NavigatorState? navigator = appNavigatorKey.currentState;
    if (navigator == null) return;
    await _notifications.cancel(id);
    await navigator.push(
      MaterialPageRoute<void>(
        builder: (_) => PdfReaderScreen(title: download.title, filePath: path),
      ),
    );
    unawaited(
      MaterialActivityService.instance.recordMaterial(download.url),
    );
  }

  Future<void> handleNotificationAction(String id, String? actionId) async {
    switch (actionId) {
      case DownloadNotificationService.actionCancel:
        await cancel(id);
      case DownloadNotificationService.actionPause:
        pause(id);
      case DownloadNotificationService.actionResume:
        await resume(id);
      case DownloadNotificationService.actionRetry:
        await retry(id);
      case DownloadNotificationService.actionOpen:
        await open(id);
      default:
        break;
    }
  }

  Future<DownloadItem?> _run(
    ActiveDownload download, {
    required int resumeFrom,
  }) async {
    final CancelToken cancelToken = CancelToken();
    download.cancelToken = cancelToken;
    download.status = ActiveDownloadStatus.downloading;
    download.error = null;
    if (resumeFrom == 0) {
      download.received = 0;
      download.total = 0;
    }
    _lastError = null;
    await _notifications.requestPermission();
    _notify(download, force: true);
    notifyListeners();

    DownloadItem? result;
    bool terminal = true;
    try {
      result = await _downloadService.downloadResumable(
        url: download.url,
        fileName: download.fileName,
        cancelToken: cancelToken,
        resumeFrom: resumeFrom,
        onBytes: (int received, int total) {
          download.received = received;
          download.total = total;
          final DateTime now = DateTime.now();
          final DateTime? last = _lastProgressAt[download.id];
          if (last == null || now.difference(last).inMilliseconds >= 16) {
            _lastProgressAt[download.id] = now;
            download.onProgress?.call(download.fraction);
          }
          _notify(download);
          _notifyUi(download.id);
        },
      );
      download.status = ActiveDownloadStatus.completed;
      download.received = result.fileSize;
      download.total = result.fileSize;
      download.onProgress?.call(1);
      await _notifications.completed(
        id: download.id,
        title: download.title,
        size: result.fileSize,
      );
    } on DownloadCancelledException catch (_) {
      result = null;
      download.cancelToken = null;
      if (!_downloads.containsKey(download.id)) {
        result = null;
      } else if (download.status == ActiveDownloadStatus.paused) {
        terminal = false;
        await _notifications.paused(
          id: download.id,
          title: download.title,
          received: download.received,
          total: download.total,
        );
      } else {
        _downloads.remove(download.id);
        _lastNotificationAt.remove(download.id);
        await _downloadService.deletePartialFile(download.fileName);
        await _notifications.cancel(download.id);
      }
    } on DownloadFailure catch (e) {
      result = null;
      download.status = ActiveDownloadStatus.failed;
      download.error = e.message;
      download.cancelToken = null;
      _lastError = e.message;
      await _notifications.failed(
        id: download.id,
        title: download.title,
        error: e.message,
      );
    } on DioError catch (e) {
      result = null;
      final String message = DownloadService.describeError(e);
      download.status = ActiveDownloadStatus.failed;
      download.error = message;
      download.cancelToken = null;
      _lastError = message;
      await _notifications.failed(
        id: download.id,
        title: download.title,
        error: message,
      );
    } catch (e) {
      result = null;
      final String message = 'Could not save the file to this device. ($e)';
      download.status = ActiveDownloadStatus.failed;
      download.error = message;
      download.cancelToken = null;
      _lastError = message;
      await _notifications.failed(
        id: download.id,
        title: download.title,
        error: message,
      );
    }

    if (terminal) {
      final Completer<DownloadItem?>? completer = download.completer;
      if (completer != null && !completer.isCompleted) {
        completer.complete(result);
      }
      download.completer = null;
    }
    _notifyUi(download.id, force: true);
    return result;
  }

  void _notifyUi(String id, {bool force = false}) {
    final DateTime now = DateTime.now();
    final DateTime? last = _lastUiNotifyAt[id];
    if (!force && last != null && now.difference(last).inMilliseconds < 16) {
      return;
    }
    _lastUiNotifyAt[id] = now;
    notifyListeners();
  }

  void _notify(ActiveDownload download, {bool force = false}) {
    if (!_initialized) return;
    final DateTime now = DateTime.now();
    final DateTime? last = _lastNotificationAt[download.id];
    if (!force && last != null && now.difference(last).inMilliseconds < 250) {
      return;
    }
    _lastNotificationAt[download.id] = now;
    unawaited(
      _notifications.progress(
        id: download.id,
        title: download.title,
        received: download.received,
        total: download.total,
        fraction: download.fraction,
      ),
    );
  }
}
