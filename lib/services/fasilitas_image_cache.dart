import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:http/http.dart' as http;

class FasilitasImageCacheManager extends CacheManager with ImageCacheManager {
  FasilitasImageCacheManager._()
    : super(
        Config(
          cacheStoreKey,
          stalePeriod: const Duration(days: 90),
          maxNrOfCacheObjects: 100,
          fileService: HttpFileService(httpClient: _FasilitasImageHttpClient()),
        ),
      );

  static const String cacheStoreKey = 'nexpool_facility_images';
  static final FasilitasImageCacheManager instance =
      FasilitasImageCacheManager._();

  static String? cacheKeyFor({
    required String imageUrl,
    String? facilityId,
    String? updatedAt,
  }) {
    final uri = Uri.tryParse(imageUrl.trim());
    if (uri == null ||
        (uri.scheme != 'http' && uri.scheme != 'https') ||
        !uri.hasAuthority ||
        uri.host.isEmpty) {
      return null;
    }

    final timestamp = DateTime.tryParse(updatedAt?.trim() ?? '');
    final version = timestamp?.toUtc().toIso8601String() ?? 'unversioned';
    final id = int.tryParse(facilityId?.trim() ?? '');
    return 'facility:${id ?? "unknown"}:$version:${Uri.encodeComponent(uri.toString())}';
  }

  @override
  Stream<FileResponse> getFileStream(
    String url, {
    String? key,
    Map<String, String>? headers,
    bool withProgress = false,
  }) async* {
    final cacheKey = key ?? url;
    var startedDownload = false;
    try {
      final cachedFile = await getFileFromCache(cacheKey);
      if (cachedFile == null) {
        _log('CACHE MISS');
        _log('DOWNLOAD STARTED');
        startedDownload = true;
      } else {
        _log('CACHE HIT');
      }

      await for (final response in super.getFileStream(
        url,
        key: cacheKey,
        headers: headers,
        withProgress: withProgress,
      )) {
        if (response is DownloadProgress && !startedDownload) {
          _log('DOWNLOAD STARTED');
          startedDownload = true;
        } else if (response is FileInfo &&
            response.source == FileSource.Online) {
          _log('DOWNLOAD SUCCESS');
        }
        yield response;
      }
    } catch (error, stackTrace) {
      _log('LOAD FAILED');
      Error.throwWithStackTrace(error, stackTrace);
    }
  }

  static void logInvalidUrl() {
    if (kDebugMode) {
      debugPrint('[ImageCache Fasilitas] INVALID URL — using placeholder');
    }
  }

  static void logImageFailure() {
    _logImageCache('IMAGE FAILED — using placeholder');
  }

  void _log(String message) {
    _logImageCache(message);
  }
}

class _FasilitasImageHttpClient extends http.BaseClient {
  final http.Client _inner = http.Client();
  static const Duration _timeout = Duration(seconds: 20);

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    late final http.StreamedResponse response;
    try {
      response = await _inner
          .send(request)
          .timeout(
            _timeout,
            onTimeout: () {
              _logImageCache('DOWNLOAD FAILED — timeout');
              throw TimeoutException('Facility image request timed out.');
            },
          );
    } catch (error) {
      if (error is! TimeoutException) {
        _logImageCache('DOWNLOAD FAILED');
      }
      rethrow;
    }
    if (response.statusCode >= 400) {
      _logImageCache('DOWNLOAD FAILED — HTTP ${response.statusCode}');
    }

    final timedStream = response.stream
        .timeout(_timeout)
        .transform(
          StreamTransformer<List<int>, List<int>>.fromHandlers(
            handleError: (error, stackTrace, sink) {
              _logImageCache(
                'DOWNLOAD FAILED — response timeout or stream error',
              );
              sink.addError(error, stackTrace);
            },
          ),
        );
    return http.StreamedResponse(
      timedStream,
      response.statusCode,
      contentLength: response.contentLength,
      request: response.request,
      headers: response.headers,
      isRedirect: response.isRedirect,
      persistentConnection: response.persistentConnection,
      reasonPhrase: response.reasonPhrase,
    );
  }

  @override
  void close() {
    _inner.close();
  }
}

void _logImageCache(String message) {
  if (kDebugMode) {
    debugPrint('[ImageCache Fasilitas] $message');
  }
}
