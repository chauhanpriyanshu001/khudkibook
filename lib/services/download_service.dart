import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:dio/dio.dart';
import 'package:khudkibook/services/material_service.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';

class DownloadItem {
  final String id;
  final String name;
  final String url;
  final String localPath;
  final DateTime downloadedAt;
  final int fileSize;
  bool isDownloaded;

  DownloadItem({
    required this.id,
    required this.name,
    required this.url,
    required this.localPath,
    required this.downloadedAt,
    this.fileSize = 0,
    this.isDownloaded = true,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'url': url,
        'localPath': localPath,
        'downloadedAt': downloadedAt.toIso8601String(),
        'fileSize': fileSize,
      };

  factory DownloadItem.fromMap(Map<String, dynamic> map) => DownloadItem(
        id: map['id'] ?? '',
        name: map['name'] ?? '',
        url: map['url'] ?? '',
        localPath: map['localPath'] ?? '',
        downloadedAt: DateTime.parse(map['downloadedAt']),
        fileSize: map['fileSize'] ?? 0,
      );

  DownloadItem copyWith({String? name, String? localPath}) => DownloadItem(
        id: id,
        name: name ?? this.name,
        url: url,
        localPath: localPath ?? this.localPath,
        downloadedAt: downloadedAt,
        fileSize: fileSize,
        isDownloaded: isDownloaded,
      );
}

class DownloadCancelledException implements Exception {
  const DownloadCancelledException();
}

class DownloadFailure implements Exception {
  final String message;

  const DownloadFailure(this.message);

  @override
  String toString() => message;
}

class DownloadService {
  static const String _storageKey = 'khudkibook_downloads';
  static const String _browserUserAgent =
      'Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 '
      '(KHTML, like Gecko) Chrome/124.0.0.0 Mobile Safari/537.36';
  final Dio _dio = Dio();

  /// Human-readable reason the last download failed, or null on success.
  ///
  /// Previously every failure was swallowed by `debugPrint`, so the UI could
  /// only ever say "download failed" with no way for a student (or us) to know
  /// why. Now the screen can show the actual reason.
  String? lastError;

  Future<String> get downloadsDir => _downloadsDir;

  Future<String> get _downloadsDir async {
    final dir = await getApplicationDocumentsDirectory();
    final downloadDir = Directory('${dir.path}/khudkibook_downloads');
    if (!await downloadDir.exists()) {
      await downloadDir.create(recursive: true);
    }
    return downloadDir.path;
  }

  /// Old syllabus downloads were saved as one generic name, so two subjects
  /// looked identical in the library. Detect that legacy name so it can be
  /// upgraded to the subject-specific name.
  static bool isGenericSyllabusName(String name) {
    final String lower = name.toLowerCase().replaceAll('.pdf', '').trim();
    return lower == 'gtu syllabus' ||
        lower.startsWith('gtu syllabus_syllabus') ||
        lower.startsWith('gtu syllabus (');
  }

  static String? _subjectCodeFromUrl(String url) {
    final String file = Uri.decodeComponent(url).split('/').last;
    return RegExp(r'(\d{7})').firstMatch(file)?.group(1);
  }

  Future<List<DownloadItem>> getDownloadedFiles() async {
    final prefs = await SharedPreferences.getInstance();
    final jsonList = prefs.getStringList(_storageKey) ?? [];
    final List<DownloadItem> items = jsonList
        .map((json) => DownloadItem.fromMap(jsonDecode(json)))
        .toList();
    bool upgraded = false;
    for (int i = 0; i < items.length; i++) {
      final DownloadItem item = items[i];
      if (!isGenericSyllabusName(item.name)) continue;
      final String? code = _subjectCodeFromUrl(item.url);
      if (code == null) continue;
      final String upgradedName = 'GTU Syllabus ($code)';
      if (item.name == upgradedName) continue;
      items[i] = item.copyWith(name: upgradedName);
      upgraded = true;
    }
    if (upgraded) await _saveDownloadList(items);
    return items;
  }

  Future<void> _saveDownloadList(List<DownloadItem> items) async {
    final prefs = await SharedPreferences.getInstance();
    final jsonList = items.map((item) => jsonEncode(item.toMap())).toList();
    await prefs.setStringList(_storageKey, jsonList);
  }

  /// Extracts the file id from every Google Drive share form used by the
  /// catalog. `/uc` links return an HTML interstitial for larger files, so
  /// downloads go straight to Drive's byte-serving endpoint instead.
  static String? driveFileId(String raw) {
    final Uri? uri = Uri.tryParse(raw.trim());
    if (uri == null) return null;
    final String host = uri.host.toLowerCase();
    if (!host.endsWith('drive.google.com') &&
        !host.endsWith('drive.usercontent.google.com')) {
      return null;
    }
    final Match? fileMatch =
        RegExp(r'/file/d/([A-Za-z0-9_-]+)').firstMatch(uri.path);
    if (fileMatch != null) return fileMatch.group(1);
    final String? id = uri.queryParameters['id'];
    if (id != null && RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(id)) return id;
    return null;
  }

  static String driveDirectUrl(String id, {String? confirm}) {
    return Uri.https('drive.usercontent.google.com', '/download',
        <String, String>{
      'id': id,
      'export': 'download',
      if (confirm != null && confirm.isNotEmpty) 'confirm': confirm,
    }).toString();
  }

  /// Turns share-style links into ones that actually stream bytes.
  ///
  /// A Google Drive "/view" link returns an HTML page, not a PDF, so the
  /// download either failed or silently saved an unreadable file.
  static String normalizeUrl(String raw) {
    final String url = raw.trim();
    if (url.isEmpty) return url;

    final String? id = driveFileId(url);
    if (id != null) return driveDirectUrl(id, confirm: 't');

    if (url.contains('dropbox.com') && url.contains('dl=0')) {
      return url.replaceFirst('dl=0', 'dl=1');
    }

    return url;
  }

  /// Strips characters that are illegal in a file name without mangling the
  /// rest, so names stay recognisable in the library.
  static String safeFileName(String raw) {
    final String cleaned = raw
        .replaceAll(RegExp(r'[\\/:*?"<>|]'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    final String base = cleaned.isEmpty ? 'khudkibook_material' : cleaned;
    return base.toLowerCase().endsWith('.pdf') ? base : '$base.pdf';
  }

  Future<DownloadItem> downloadResumable({
    required String url,
    String? sourceUrl,
    required String fileName,
    required CancelToken cancelToken,
    required void Function(int received, int total) onBytes,
    int resumeFrom = 0,
    bool allowDriveConfirmRetry = true,
  }) async {
    final String source = sourceUrl ?? url;
    final String resolved = normalizeUrl(url);
    if (resolved.isEmpty || resolved == '0') {
      throw const DownloadFailure('This material has no file attached yet.');
    }

    final String safeName = safeFileName(fileName);
    final String dir = await _downloadsDir;
    final String finalPath = '$dir/$safeName';
    final String partialPath = '$finalPath.part';
    final File finalFile = File(finalPath);
    final File partialFile = File(partialPath);

    if (await finalFile.exists() && await finalFile.length() > 0) {
      final DownloadItem item = DownloadItem(
        id: source.hashCode.toString(),
        name: safeName,
        url: source,
        localPath: finalPath,
        downloadedAt: DateTime.now(),
        fileSize: await finalFile.length(),
      );
      await _register(item);
      onBytes(item.fileSize, item.fileSize);
      return item;
    }

    int start = resumeFrom < 0 ? 0 : resumeFrom;
    if (start > 0) {
      if (!await partialFile.exists()) {
        start = 0;
      } else {
        final int length = await partialFile.length();
        if (length <= 0 || length != start) start = 0;
      }
    }
    if (start == 0 && await partialFile.exists()) {
      await partialFile.delete();
    }

    final String host = Uri.tryParse(resolved)?.host.toLowerCase() ?? '';
    final bool isGtuHost = host.endsWith('gtu.ac.in');

    try {
      final Response<ResponseBody> response = await _dio.get<ResponseBody>(
        resolved,
        options: Options(
          responseType: ResponseType.stream,
          headers: <String, dynamic>{
            HttpHeaders.acceptEncodingHeader: '*',
            HttpHeaders.userAgentHeader: _browserUserAgent,
            'Accept':
                'application/pdf,application/octet-stream;q=0.9,*/*;q=0.8',
            if (isGtuHost) 'Referer': 'https://$host/',
            if (start > 0) 'Range': 'bytes=$start-',
          },
          followRedirects: true,
          maxRedirects: 5,
          receiveTimeout: const Duration(minutes: 5).inMilliseconds,
          validateStatus: (int? status) => status != null && status < 400,
        ),
        cancelToken: cancelToken,
      );

      final Object? data = response.data;
      if (data is! ResponseBody) {
        throw const DownloadFailure('The server returned an unreadable file.');
      }

      final int status = response.statusCode ?? 0;
      final bool isRangeResponse = status == 206;
      final int? rangeStart = _rangeStartFromHeaders(response.headers);
      if (start > 0 && (!isRangeResponse || rangeStart != start)) {
        await partialFile.delete();
        start = 0;
      }
      final int total =
          _totalFromHeaders(response.headers, start, isRangeResponse);

      int received = start;
      onBytes(received, total);

      final RandomAccessFile writer = await partialFile.open(
        mode: start > 0 ? FileMode.append : FileMode.write,
      );
      try {
        await for (final List<int> chunk in data.stream) {
          received += chunk.length;
          await writer.writeFrom(chunk);
          onBytes(received, total);
        }
      } finally {
        await writer.flush();
        await writer.close();
      }

      if (received <= 0) {
        await _cleanup(partialPath);
        throw const DownloadFailure('The server returned an empty file.');
      }

      if (await finalFile.exists()) {
        await finalFile.delete();
      }
      await partialFile.rename(finalPath);

      if (await _looksLikeHtml(finalFile)) {
        final String html = await _readText(finalFile);
        final String? confirmUrl =
            allowDriveConfirmRetry ? driveConfirmUrl(resolved, html) : null;
        await _cleanup(finalPath);
        if (confirmUrl != null) {
          return await downloadResumable(
            url: confirmUrl,
            sourceUrl: source,
            fileName: fileName,
            cancelToken: cancelToken,
            onBytes: onBytes,
            allowDriveConfirmRetry: false,
          );
        }
        throw DownloadFailure(_htmlFailureMessage(html));
      }

      final DownloadItem item = DownloadItem(
        id: source.hashCode.toString(),
        name: safeName,
        url: source,
        localPath: finalPath,
        downloadedAt: DateTime.now(),
        fileSize: await finalFile.length(),
      );
      await _register(item);
      return item;
    } on DioError catch (e) {
      if (e.type == DioErrorType.cancel) {
        throw const DownloadCancelledException();
      }
      throw DownloadFailure(describeError(e));
    }
  }

  static int? _rangeStartFromHeaders(Headers headers) {
    final String? contentRange = headers.value('content-range');
    if (contentRange == null || !contentRange.startsWith('bytes ')) {
      return null;
    }
    final int dash = contentRange.indexOf('-');
    if (dash <= 6) return null;
    return int.tryParse(contentRange.substring(6, dash));
  }

  static int _totalFromHeaders(Headers headers, int start, bool isPartial) {
    final String? contentRange = headers.value('content-range');
    if (contentRange != null) {
      final int slash = contentRange.lastIndexOf('/');
      if (slash >= 0) {
        final int? total = int.tryParse(contentRange.substring(slash + 1));
        if (total != null && total > 0) return total;
      }
    }
    final int? contentLength =
        int.tryParse(headers.value(HttpHeaders.contentLengthHeader) ?? '');
    if (contentLength == null || contentLength <= 0) return 0;
    return isPartial ? contentLength + start : contentLength;
  }

  Future<DownloadItem?> downloadFile({
    required String url,
    required String fileName,
    Function(double)? onProgress,
  }) async {
    lastError = null;
    try {
      return await downloadResumable(
        url: url,
        fileName: fileName,
        cancelToken: CancelToken(),
        onBytes: (int received, int total) {
          if (onProgress == null || total <= 0) return;
          onProgress((received / total).clamp(0.0, 1.0).toDouble());
        },
      );
    } on DownloadCancelledException catch (_) {
      lastError = 'Download cancelled.';
      debugPrint('Download cancelled');
    } on DownloadFailure catch (e) {
      lastError = e.message;
      debugPrint('Download error: ${e.message}');
    } catch (e) {
      lastError = 'Could not save the file to this device. ($e)';
      debugPrint('Download error: $e');
    }
    return null;
  }

  Future<void> _register(DownloadItem item) async {
    final downloads = await getDownloadedFiles();
    final String canonical = MaterialService.solutionDownloadUrl(item.url);
    downloads.removeWhere(
      (d) => d.id == item.id || MaterialService.solutionDownloadUrl(d.url) == canonical,
    );
    downloads.insert(0, item);
    await _saveDownloadList(downloads);
  }

  /// Upgrades an already-downloaded item to a subject-specific name without
  /// forcing the student to download the PDF again.
  Future<DownloadItem> renameDownload(
    DownloadItem item,
    String newFileName,
  ) async {
    final String safeName = safeFileName(newFileName);
    if (safeName == item.name) return item;

    String localPath = item.localPath;
    final String dir = await _downloadsDir;
    final String target = '$dir/$safeName';
    final File oldFile = File(localPath);
    final File targetFile = File(target);
    if (target != localPath && !await targetFile.exists() && await oldFile.exists()) {
      try {
        await oldFile.rename(target);
        localPath = target;
      } catch (_) {
        // Keep the existing path; the library name still becomes specific.
      }
    }

    final DownloadItem renamed = item.copyWith(
      name: safeName,
      localPath: localPath,
    );
    await _register(renamed);
    return renamed;
  }

  Future<void> _cleanup(String path) async {
    if (path.isEmpty) return;
    try {
      final file = File(path);
      if (await file.exists()) await file.delete();
    } catch (_) {
      // Nothing useful to do if the partial file cannot be removed.
    }
  }

  static String _htmlFailureMessage(String html) {
    final String lower = html.toLowerCase();
    if (lower.contains("can't download file") ||
        lower.contains('cant download file') ||
        lower.contains('quota')) {
      return 'Google Drive is not allowing this file to be downloaded right '
          'now. The owner may have reached its sharing limit.';
    }
    return 'That link opens a web page instead of a PDF file. The source '
        'needs to provide a direct download link.';
  }

  Future<bool> _looksLikeHtml(File file) async {
    try {
      final RandomAccessFile handle = await file.open();
      final List<int> head = await handle.read(1024);
      await handle.close();
      final String start = String.fromCharCodes(head).trimLeft().toLowerCase();
      if (start.startsWith('%pdf')) return false;
      return start.startsWith('<!doctype html') ||
          start.startsWith('<html') ||
          start.contains('<html');
    } catch (_) {
      return false;
    }
  }

  Future<String> _readText(File file) async {
    try {
      return await file.readAsString();
    } catch (_) {
      return '';
    }
  }

  static String? driveConfirmUrl(String url, String html) {
    final String? id = driveFileId(url);
    if (id == null) return null;
    final Match? match = RegExp(r'''confirm=([^&"'\s<>]+)''').firstMatch(html);
    final String? token = match?.group(1);
    if (token == null || token.isEmpty) return null;
    return driveDirectUrl(id, confirm: token);
  }

  static String describeError(DioError e) {
    switch (e.type) {
      case DioErrorType.connectTimeout:
      case DioErrorType.sendTimeout:
      case DioErrorType.receiveTimeout:
        return 'The download timed out. Check your connection and try again.';
      case DioErrorType.response:
        final int? code = e.response?.statusCode;
        if (code == 404) return 'That file is no longer on the server (404).';
        if (code == 403) return 'The server denied access to that file (403).';
        return 'The server returned an error${code == null ? '' : ' ($code)'}.';
      case DioErrorType.cancel:
        return 'Download cancelled.';
      default:
        if (e.error is SocketException) return 'No internet connection.';
        return 'Download failed. ${e.message}'.trim();
    }
  }

  /// Returns the on-device path for a downloaded item, or null if the file
  /// no longer exists. Callers should open it with the in-app reader only.
  Future<String?> getLocalPath(DownloadItem item) async {
    final file = File(item.localPath);
    final fileExists = await file.exists();
    if (fileExists) return item.localPath;
    // The path may have changed between sessions (app sandbox path rotates on
    // iOS). Fall back to a fresh download directory and re-hash the URL.
    final dir = await _downloadsDir;
    final fileName = item.localPath.split('/').last;
    final candidate = File('$dir/$fileName');
    if (await candidate.exists()) return candidate.path;
    return null;
  }

  Future<void> deleteFile(DownloadItem item) async {
    final file = File(item.localPath);
    if (await file.exists()) {
      await file.delete();
    }
    final partial = File('${item.localPath}.part');
    if (await partial.exists()) {
      await partial.delete();
    }
    final downloads = await getDownloadedFiles();
    downloads.removeWhere((d) => d.id == item.id);
    await _saveDownloadList(downloads);
  }

  Future<void> deletePartialFile(String fileName) async {
    final dir = await _downloadsDir;
    final partial = File('$dir/${safeFileName(fileName)}.part');
    if (await partial.exists()) {
      await partial.delete();
    }
  }

  Future<bool> isDownloaded(String url) async {
    final downloads = await getDownloadedFiles();
    final String canonical = MaterialService.solutionDownloadUrl(url);
    return downloads.any(
      (d) => MaterialService.solutionDownloadUrl(d.url) == canonical,
    );
  }

  Future<DownloadItem?> getDownloadedItem(String url) async {
    final downloads = await getDownloadedFiles();
    final String canonical = MaterialService.solutionDownloadUrl(url);
    for (final DownloadItem item in downloads) {
      if (MaterialService.solutionDownloadUrl(item.url) == canonical) return item;
    }
    return null;
  }

  String formatFileSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}
