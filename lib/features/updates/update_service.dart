import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';

import '../../core/log/ring_log.dart';
import 'update_models.dart';
import 'update_validation.dart';

/// Reads the currently installed app's semantic version and build number.
typedef InstalledVersionReader = Future<AppVersion?> Function();

/// Default [InstalledVersionReader] backed by `package_info_plus`.
Future<AppVersion?> readInstalledAppVersion({RingLog? log}) async {
  try {
    final info = await PackageInfo.fromPlatform();
    return AppVersion.tryParse(info.version, buildNumber: info.buildNumber);
  } on Object catch (e) {
    (log ?? RingLog.instance).warn('Installed app version unavailable: $e');
    return null;
  }
}

/// Provides the staging directory under cache for downloaded update APKs.
abstract interface class UpdateStorage {
  /// Returns (creating if needed) `<cacheDir>/updates`.
  Future<Directory> updatesDirectory();
}

/// Default cache-backed storage using `path_provider`'s temporary/cache dir.
class CacheUpdateStorage implements UpdateStorage {
  const CacheUpdateStorage();

  @override
  Future<Directory> updatesDirectory() async {
    final cacheRoot = await getTemporaryDirectory();
    final dir = Directory('${cacheRoot.path}${Platform.pathSeparator}updates');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }
}

/// Result of downloading and verifying an official release APK.
class VerifiedApkDownload {
  const VerifiedApkDownload({
    required this.apkPath,
    required this.sha256Hex,
    required this.bytes,
  });

  final String apkPath;
  final String sha256Hex;
  final int bytes;
}

/// Fetches official release metadata and checksums from GitHub, downloads an
/// official APK into `<cache>/updates/` with strict HTTPS/host/size/time
/// bounds, and validates its SHA-256 digest before staging the final file.
class UpdateService {
  UpdateService({
    Dio? dio,
    this.storage = const CacheUpdateStorage(),
    RingLog? log,
    this.maxMetadataBytes = kMaxMetadataBytes,
    this.maxChecksumBytes = kMaxChecksumBytes,
    this.maxApkBytes = kMaxApkBytes,
    this.maxRedirects = kMaxUpdateRedirects,
    this.metadataTotalTimeout = kMetadataTotalTimeout,
    this.apkTotalTimeout = kApkTotalTimeout,
  }) : _dio = dio ?? _createUpdateDio(),
       _ownsDio = dio == null,
       _log = log ?? RingLog.instance;

  final Dio _dio;
  final bool _ownsDio;
  final UpdateStorage storage;
  final RingLog _log;
  final int maxMetadataBytes;
  final int maxChecksumBytes;
  final int maxApkBytes;
  final int maxRedirects;
  final Duration metadataTotalTimeout;
  final Duration apkTotalTimeout;

  static Dio _createUpdateDio() => Dio(
    BaseOptions(
      connectTimeout: kUpdateConnectTimeout,
      receiveTimeout: kMetadataReceiveTimeout,
      sendTimeout: kUpdateConnectTimeout,
      // Redirects are validated hop-by-hop manually.
      followRedirects: false,
      validateStatus: (status) =>
          status != null && status >= 200 && status < 400,
      headers: const {'User-Agent': 'IPTV-Player-Updater'},
    ),
  );

  /// Closes the internally created [Dio] client, if any.
  void dispose() {
    if (_ownsDio) _dio.close(force: true);
  }

  /// Fetches the latest official non-prerelease release from GitHub.
  Future<UpdateRelease> fetchLatestRelease({CancelToken? cancelToken}) async {
    final uri = Uri.parse(kLatestReleaseApiUrl);
    if (!isTrustedReleaseApiUri(uri)) {
      throw const UpdateException(
        UpdateFailureKind.untrustedUrl,
        'Release API URI is not trusted.',
      );
    }

    final bytes = await _fetchBoundedBytes(
      initialUri: uri,
      accept: 'application/vnd.github+json',
      maxBytes: maxMetadataBytes,
      receiveTimeout: kMetadataReceiveTimeout,
      totalTimeout: metadataTotalTimeout,
      cancelToken: cancelToken,
      validateInitial: isTrustedReleaseApiUri,
    );

    final Object? decoded;
    try {
      decoded = jsonDecode(utf8.decode(bytes));
    } on Object catch (e) {
      throw UpdateException(
        UpdateFailureKind.invalidRelease,
        'Invalid release JSON: $e',
      );
    }
    if (decoded is! Map<Object?, Object?>) {
      throw const UpdateException(
        UpdateFailureKind.invalidRelease,
        'Release payload must be a JSON object.',
      );
    }
    return UpdateRelease.fromGitHubJson(decoded.cast<String, Object?>());
  }

  /// Downloads and strictly parses `SHA256SUMS.txt` from the official release.
  Future<Map<String, String>> fetchChecksums(
    ReleaseAsset checksumAsset, {
    CancelToken? cancelToken,
  }) async {
    if (checksumAsset.size > maxChecksumBytes) {
      throw const UpdateException(
        UpdateFailureKind.sizeLimitExceeded,
        'Checksum file exceeds size bound.',
      );
    }
    final bytes = await _fetchBoundedBytes(
      initialUri: checksumAsset.downloadUrl,
      accept: 'text/plain, application/octet-stream, */*',
      maxBytes: maxChecksumBytes,
      receiveTimeout: kMetadataReceiveTimeout,
      totalTimeout: metadataTotalTimeout,
      cancelToken: cancelToken,
      validateInitial: isTrustedReleaseAssetUri,
    );

    final String text;
    try {
      text = utf8.decode(bytes);
    } on Object {
      throw const UpdateException(
        UpdateFailureKind.checksumMalformed,
        'SHA256SUMS is not valid UTF-8.',
      );
    }
    return parseSha256Sums(text);
  }

  /// Downloads [asset] to `<cache>/updates/<name>.part`, hashes it while
  /// streaming, verifies it against [expectedSha256], and atomically promotes
  /// it to `<cache>/updates/<name>`.
  ///
  /// Partial or corrupt files are always deleted on failure or cancellation.
  Future<VerifiedApkDownload> downloadAndVerifyApk({
    required ReleaseAsset asset,
    required String expectedSha256,
    CancelToken? cancelToken,
    void Function(int receivedBytes, int totalBytes)? onProgress,
  }) async {
    if (!isSafeAssetFilename(asset.name) ||
        !(asset.name.endsWith('.apk') || asset.name.endsWith('.zip'))) {
      throw const UpdateException(
        UpdateFailureKind.noCompatibleAsset,
        'Invalid APK asset filename.',
      );
    }
    if (!isTrustedReleaseAssetUri(asset.downloadUrl)) {
      throw const UpdateException(
        UpdateFailureKind.untrustedUrl,
        'APK download URL is not trusted.',
      );
    }
    if (asset.size < 0 || asset.size > maxApkBytes) {
      throw const UpdateException(
        UpdateFailureKind.sizeLimitExceeded,
        'Declared APK size exceeds limit.',
      );
    }
    final normalizedExpected = expectedSha256.trim().toLowerCase();
    if (!RegExp(r'^[0-9a-f]{64}$').hasMatch(normalizedExpected)) {
      throw const UpdateException(
        UpdateFailureKind.checksumMalformed,
        'Expected SHA-256 digest is malformed.',
      );
    }

    final updatesDir = await _prepareUpdatesDirectory();
    final partFile = File(
      '${updatesDir.path}${Platform.pathSeparator}${asset.name}.part',
    );
    final finalFile = File(
      '${updatesDir.path}${Platform.pathSeparator}${asset.name}',
    );

    // Clean any stale staged files in updates/ without touching other app data.
    await _cleanUpdatesDirectory(updatesDir);

    final internalCancel = CancelToken();
    void forwardCancel() {
      if (!internalCancel.isCancelled) {
        internalCancel.cancel('cancelled');
      }
    }

    if (cancelToken != null) {
      if (cancelToken.isCancelled) {
        throw DioException.requestCancelled(
          requestOptions: RequestOptions(path: asset.downloadUrl.toString()),
          reason: 'cancelled',
        );
      }
      unawaited(cancelToken.whenCancel.then((_) => forwardCancel()));
    }

    var timedOut = false;
    final deadlineTimer = Timer(apkTotalTimeout, () {
      timedOut = true;
      if (!internalCancel.isCancelled) {
        internalCancel.cancel('timeout');
      }
    });

    IOSink? sink;
    try {
      final response = await _openValidatedStream(
        initialUri: asset.downloadUrl,
        accept: 'application/octet-stream, */*',
        receiveTimeout: kApkReceiveTimeout,
        cancelToken: internalCancel,
        validateInitial: isTrustedReleaseAssetUri,
      );

      final contentLength = _parseContentLength(response.headers);
      if (contentLength != null) {
        if (contentLength <= 0 || contentLength > maxApkBytes) {
          throw const UpdateException(
            UpdateFailureKind.sizeLimitExceeded,
            'APK Content-Length is out of bounds.',
          );
        }
        if (asset.size > 0 && contentLength != asset.size) {
          throw const UpdateException(
            UpdateFailureKind.sizeLimitExceeded,
            'APK Content-Length does not match release asset size.',
          );
        }
      }

      final expectedTotal = contentLength ?? (asset.size > 0 ? asset.size : 0);
      final body = response.data;
      if (body == null) {
        throw const UpdateException(
          UpdateFailureKind.network,
          'Empty download stream.',
        );
      }

      sink = partFile.openWrite(mode: FileMode.writeOnly);
      final hasher = createSha256Hasher();
      var received = 0;

      await for (final chunk in body.stream) {
        if (timedOut) {
          throw const UpdateException(
            UpdateFailureKind.network,
            'APK download timed out.',
          );
        }
        if (internalCancel.isCancelled) {
          throw DioException.requestCancelled(
            requestOptions: response.requestOptions,
            reason: 'cancelled',
          );
        }
        if (chunk.isEmpty) continue;
        received += chunk.length;
        if (received > maxApkBytes) {
          forwardCancel();
          throw const UpdateException(
            UpdateFailureKind.sizeLimitExceeded,
            'Downloaded APK exceeded maximum allowed size.',
          );
        }
        if (asset.size > 0 && received > asset.size) {
          forwardCancel();
          throw const UpdateException(
            UpdateFailureKind.sizeLimitExceeded,
            'Downloaded APK exceeded declared asset size.',
          );
        }
        sink.add(chunk);
        hasher.input.add(chunk);
        onProgress?.call(received, expectedTotal);
      }

      await sink.flush();
      await sink.close();
      sink = null;

      if (timedOut) {
        throw const UpdateException(
          UpdateFailureKind.network,
          'APK download timed out.',
        );
      }
      if (internalCancel.isCancelled) {
        throw DioException.requestCancelled(
          requestOptions: response.requestOptions,
          reason: 'cancelled',
        );
      }
      if (received <= 0) {
        throw const UpdateException(
          UpdateFailureKind.sizeLimitExceeded,
          'Downloaded APK is empty.',
        );
      }
      if (asset.size > 0 && received != asset.size) {
        throw const UpdateException(
          UpdateFailureKind.sizeLimitExceeded,
          'Downloaded APK byte count does not match release metadata.',
        );
      }

      final actualHex = hasher.finish().toString().toLowerCase();
      if (actualHex != normalizedExpected) {
        _log.warn(
          'Update APK SHA-256 mismatch for ${asset.name}: '
          'expected $normalizedExpected, got $actualHex',
        );
        throw const UpdateException(
          UpdateFailureKind.checksumMismatch,
          'Downloaded APK failed SHA-256 verification.',
        );
      }

      if (await finalFile.exists()) {
        await finalFile.delete();
      }
      await partFile.rename(finalFile.path);
      return VerifiedApkDownload(
        apkPath: finalFile.path,
        sha256Hex: actualHex,
        bytes: received,
      );
    } on DioException catch (e) {
      if (timedOut) {
        throw const UpdateException(
          UpdateFailureKind.network,
          'APK download timed out.',
        );
      }
      if (e.type == DioExceptionType.cancel) rethrow;
      throw _mapDioException(e);
    } on FileSystemException catch (e) {
      throw UpdateException(UpdateFailureKind.storage, e.message);
    } finally {
      deadlineTimer.cancel();
      if (sink != null) {
        try {
          await sink.close();
        } on Object {
          // Best-effort cleanup.
        }
      }
      await _safeDelete(partFile);
    }
  }

  Future<Directory> _prepareUpdatesDirectory() async {
    try {
      final dir = await storage.updatesDirectory();
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      return dir;
    } on Object catch (e) {
      throw UpdateException(UpdateFailureKind.storage, '$e');
    }
  }

  Future<void> _cleanUpdatesDirectory(Directory dir) async {
    try {
      await for (final entity in dir.list(followLinks: false)) {
        if (entity is File) {
          await _safeDelete(entity);
        }
      }
    } on Object {
      // Best-effort cleanup of stale cache files.
    }
  }

  Future<void> _safeDelete(File file) async {
    try {
      if (await file.exists()) {
        await file.delete();
      }
    } on Object {
      // Ignore cleanup errors.
    }
  }

  Future<Uint8List> _fetchBoundedBytes({
    required Uri initialUri,
    required String accept,
    required int maxBytes,
    required Duration receiveTimeout,
    required Duration totalTimeout,
    required CancelToken? cancelToken,
    required bool Function(Uri uri) validateInitial,
  }) async {
    final internalCancel = CancelToken();
    if (cancelToken != null) {
      if (cancelToken.isCancelled) {
        throw DioException.requestCancelled(
          requestOptions: RequestOptions(path: initialUri.toString()),
          reason: 'cancelled',
        );
      }
      unawaited(
        cancelToken.whenCancel.then((_) {
          if (!internalCancel.isCancelled) internalCancel.cancel('cancelled');
        }),
      );
    }

    var timedOut = false;
    final timer = Timer(totalTimeout, () {
      timedOut = true;
      if (!internalCancel.isCancelled) internalCancel.cancel('timeout');
    });

    try {
      final response = await _openValidatedStream(
        initialUri: initialUri,
        accept: accept,
        receiveTimeout: receiveTimeout,
        cancelToken: internalCancel,
        validateInitial: validateInitial,
      );

      final contentLength = _parseContentLength(response.headers);
      if (contentLength != null && contentLength > maxBytes) {
        throw const UpdateException(
          UpdateFailureKind.sizeLimitExceeded,
          'Response Content-Length exceeds bound.',
        );
      }

      final body = response.data;
      if (body == null) {
        throw const UpdateException(
          UpdateFailureKind.network,
          'Empty response stream.',
        );
      }

      final builder = BytesBuilder(copy: false);
      var total = 0;
      await for (final chunk in body.stream) {
        if (timedOut) {
          throw const UpdateException(
            UpdateFailureKind.network,
            'Request timed out.',
          );
        }
        total += chunk.length;
        if (total > maxBytes) {
          if (!internalCancel.isCancelled) internalCancel.cancel('size');
          throw const UpdateException(
            UpdateFailureKind.sizeLimitExceeded,
            'Response exceeded maximum allowed size.',
          );
        }
        builder.add(chunk);
      }
      return builder.takeBytes();
    } on DioException catch (e) {
      if (timedOut) {
        throw const UpdateException(
          UpdateFailureKind.network,
          'Request timed out.',
        );
      }
      if (e.type == DioExceptionType.cancel) rethrow;
      throw _mapDioException(e);
    } finally {
      timer.cancel();
    }
  }

  /// Executes a GET stream request while manually following and validating
  /// every HTTP redirect hop against [isTrustedRedirectUri].
  Future<Response<ResponseBody>> _openValidatedStream({
    required Uri initialUri,
    required String accept,
    required Duration receiveTimeout,
    required CancelToken cancelToken,
    required bool Function(Uri uri) validateInitial,
  }) async {
    if (!validateInitial(initialUri)) {
      throw UpdateException(
        UpdateFailureKind.untrustedUrl,
        'Untrusted update URL: ${initialUri.host}',
      );
    }

    var currentUri = initialUri;
    for (var hop = 0; hop <= maxRedirects; hop++) {
      final response = await _dio.getUri<ResponseBody>(
        currentUri,
        cancelToken: cancelToken,
        options: Options(
          responseType: ResponseType.stream,
          receiveTimeout: receiveTimeout,
          followRedirects: false,
          validateStatus: (code) => code != null && code >= 200 && code < 500,
          headers: <String, Object?>{
            'Accept': accept,
            'User-Agent': 'IPTV-Player-Updater',
          },
        ),
      );

      final status = response.statusCode ?? 0;
      if (status == 200) {
        return response;
      }

      // Drain any small redirect/error body to avoid leaking sockets.
      await _drainBody(response.data);

      if (_isRedirectStatus(status)) {
        if (hop == maxRedirects) {
          throw const UpdateException(
            UpdateFailureKind.untrustedUrl,
            'Too many redirects.',
          );
        }
        final location = response.headers.value(HttpHeaders.locationHeader);
        if (location == null || location.trim().isEmpty) {
          throw const UpdateException(
            UpdateFailureKind.untrustedUrl,
            'Redirect response missing Location header.',
          );
        }
        final nextUri = currentUri.resolve(location.trim());
        if (!isTrustedRedirectUri(nextUri)) {
          _log.warn(
            'Blocked untrusted update redirect to '
            '${nextUri.scheme}://${nextUri.host}',
          );
          throw UpdateException(
            UpdateFailureKind.untrustedUrl,
            'Blocked redirect to untrusted host: ${nextUri.host}',
          );
        }
        currentUri = nextUri;
        continue;
      }

      if (status == 403 || status == 429) {
        throw UpdateException(
          UpdateFailureKind.rateLimited,
          'HTTP $status from ${currentUri.host}',
        );
      }

      throw UpdateException(
        UpdateFailureKind.network,
        'HTTP $status from ${currentUri.host}',
      );
    }

    throw const UpdateException(
      UpdateFailureKind.untrustedUrl,
      'Too many redirects.',
    );
  }

  static bool _isRedirectStatus(int status) =>
      status == 301 ||
      status == 302 ||
      status == 303 ||
      status == 307 ||
      status == 308;

  static int? _parseContentLength(Headers headers) {
    final raw = headers.value(Headers.contentLengthHeader);
    if (raw == null) return null;
    return int.tryParse(raw.trim());
  }

  static Future<void> _drainBody(ResponseBody? body) async {
    if (body == null) return;
    try {
      await body.stream.drain<void>();
    } on Object {
      // Ignore drain errors on aborted redirects.
    }
  }

  static UpdateException _mapDioException(DioException e) {
    final status = e.response?.statusCode;
    if (status == 403 || status == 429) {
      return UpdateException(UpdateFailureKind.rateLimited, 'HTTP $status');
    }
    return UpdateException(UpdateFailureKind.network, e.message ?? e.type.name);
  }
}
