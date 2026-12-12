import 'dart:async';

import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'catalog_service.dart';
import 'material_service.dart';

class CatalogUpdateService {
  CatalogUpdateService({
    Dio? dio,
    MaterialService? materialService,
    SharedPreferences? prefs,
  })  : _dio = dio ??
            Dio(BaseOptions(
              connectTimeout: 8000,
              receiveTimeout: 8000,
              sendTimeout: 8000,
              followRedirects: false,
              headers: const <String, String>{'Accept': 'application/json'},
            )),
        _materialService = materialService ?? MaterialService() {
    if (prefs != null) _prefsFuture = Future<SharedPreferences>.value(prefs);
  }

  static final CatalogUpdateService instance = CatalogUpdateService();

  static const String catalogUrl = MaterialService.defaultMainJsonUrl;
  static const String _signatureKey = 'khudkibook_catalog_signature';
  static const String _checkedAtKey = 'khudkibook_catalog_checked_at';
  static const Duration minCheckInterval = Duration(seconds: 30);
  static const Duration periodicCheckInterval = Duration(minutes: 5);

  final Dio _dio;
  final MaterialService _materialService;
  Future<SharedPreferences>? _prefsFuture;
  Future<bool>? _inFlight;
  bool _inFlightForce = false;

  Future<SharedPreferences> get _prefs =>
      _prefsFuture ??= SharedPreferences.getInstance();

  Future<bool> checkAndUpdate({bool force = false}) async {
    final Future<bool>? active = _inFlight;
    if (active != null) {
      if (!force || _inFlightForce) return active;
      await active;
      return checkAndUpdate(force: true);
    }
    final Future<bool> task = _checkAndUpdate(force: force);
    _inFlight = task;
    _inFlightForce = force;
    MaterialService.trackCatalogSync(task);
    try {
      return await task;
    } finally {
      _inFlight = null;
      _inFlightForce = false;
    }
  }

  Future<bool> _checkAndUpdate({required bool force}) async {
    if (!MaterialService.isTrustedCatalogUrl(catalogUrl)) return false;

    final SharedPreferences prefs = await _prefs;
    final int now = DateTime.now().millisecondsSinceEpoch;
    final int lastChecked = prefs.getInt(_checkedAtKey) ?? 0;
    if (!force && now - lastChecked < minCheckInterval.inMilliseconds) {
      return false;
    }
    final Response<dynamic> response;
    try {
      response = await _dio.head<dynamic>(
        catalogUrl,
        options: Options(
          followRedirects: false,
          validateStatus: (int? status) => status == 200 || status == 304,
        ),
      );
    } catch (_) {
      return false;
    }
    if (response.statusCode == 304) {
      await prefs.setInt(_checkedAtKey, now);
      return false;
    }
    final String signature = _signatureFrom(response);
    if (signature.isEmpty) {
      await prefs.setInt(_checkedAtKey, now);
      return false;
    }
    if (prefs.getString(_signatureKey) == signature) {
      await prefs.setInt(_checkedAtKey, now);
      return false;
    }

    try {
      await _materialService.syncFromWeb();
      await CatalogService.invalidate();
    } catch (_) {
      return false;
    }

    await prefs.setString(_signatureKey, signature);
    await prefs.setInt(_checkedAtKey, now);
    return true;
  }

  String _signatureFrom(Response<dynamic> response) {
    final String etag = _cleanHeader(response.headers.value('etag'));
    if (etag.isNotEmpty) return 'etag:$etag';
    final String lastModified =
        _cleanHeader(response.headers.value('last-modified'));
    if (lastModified.isNotEmpty) return 'last-modified:$lastModified';
    return '';
  }

  String _cleanHeader(String? value) {
    final String trimmed = (value ?? '').trim();
    if (trimmed.isEmpty || trimmed.length > 256) return '';
    if (trimmed.codeUnits.any((int unit) => unit < 0x20 || unit > 0x7e)) {
      return '';
    }
    return trimmed;
  }
}
