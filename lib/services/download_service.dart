import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:dio/dio.dart';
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
}

class DownloadService {
  static const String _storageKey = 'khudkibook_downloads';
  final Dio _dio = Dio();

  Future<String> get _downloadsDir async {
    final dir = await getApplicationDocumentsDirectory();
    final downloadDir = Directory('${dir.path}/khudkibook_downloads');
    if (!await downloadDir.exists()) {
      await downloadDir.create(recursive: true);
    }
    return downloadDir.path;
  }

  Future<List<DownloadItem>> getDownloadedFiles() async {
    final prefs = await SharedPreferences.getInstance();
    final jsonList = prefs.getStringList(_storageKey) ?? [];
    return jsonList.map((json) => DownloadItem.fromMap(jsonDecode(json))).toList();
  }

  Future<void> _saveDownloadList(List<DownloadItem> items) async {
    final prefs = await SharedPreferences.getInstance();
    final jsonList = items.map((item) => jsonEncode(item.toMap())).toList();
    await prefs.setStringList(_storageKey, jsonList);
  }

  Future<DownloadItem?> downloadFile({
    required String url,
    required String fileName,
    Function(double)? onProgress,
  }) async {
    try {
      if (url.isEmpty || url == '0') return null;

      final dir = await _downloadsDir;
      final filePath = '$dir/$fileName';

      final existingFile = File(filePath);
      if (await existingFile.exists()) {
        return DownloadItem(
          id: url.hashCode.toString(),
          name: fileName,
          url: url,
          localPath: filePath,
          downloadedAt: DateTime.now(),
        );
      }

      final response = await _dio.download(
        url,
        filePath,
        onReceiveProgress: (received, total) {
          if (total > 0 && onProgress != null) {
            onProgress(received / total);
          }
        },
        options: Options(
          headers: {HttpHeaders.acceptEncodingHeader: '*'},
          followRedirects: true,
        ),
      );

      if (response.statusCode == 200) {
        final file = File(filePath);
        final size = await file.length();

        final item = DownloadItem(
          id: url.hashCode.toString(),
          name: fileName,
          url: url,
          localPath: filePath,
          downloadedAt: DateTime.now(),
          fileSize: size,
        );

        final downloads = await getDownloadedFiles();
        downloads.removeWhere((d) => d.id == item.id);
        downloads.insert(0, item);
        await _saveDownloadList(downloads);

        return item;
      }
    } catch (e) {
      debugPrint('Download error: $e');
    }
    return null;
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
    final downloads = await getDownloadedFiles();
    downloads.removeWhere((d) => d.id == item.id);
    await _saveDownloadList(downloads);
  }

  Future<bool> isDownloaded(String url) async {
    final downloads = await getDownloadedFiles();
    return downloads.any((d) => d.url == url);
  }

  Future<DownloadItem?> getDownloadedItem(String url) async {
    final downloads = await getDownloadedFiles();
    try {
      return downloads.firstWhere((d) => d.url == url);
    } catch (_) {
      return null;
    }
  }

  String formatFileSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}
