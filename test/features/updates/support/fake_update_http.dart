import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:iptv_player/features/updates/update_installer.dart';
import 'package:iptv_player/features/updates/update_models.dart';
import 'package:iptv_player/features/updates/update_service.dart';

/// Canned response for [FakeUpdateHttpAdapter].
class FakeUpdateReply {
  FakeUpdateReply({
    required this.body,
    this.status = 200,
    this.headers = const {},
    this.chunkSize,
    this.chunkDelay = Duration.zero,
    this.delay = Duration.zero,
  });

  FakeUpdateReply.json(Object? value, {int status = 200})
    : this(
        body: utf8.encode(jsonEncode(value)),
        status: status,
        headers: const {
          Headers.contentTypeHeader: ['application/json'],
        },
      );

  FakeUpdateReply.text(String value, {int status = 200})
    : this(
        body: utf8.encode(value),
        status: status,
        headers: const {
          Headers.contentTypeHeader: ['text/plain'],
        },
      );

  FakeUpdateReply.redirect(String location, {int status = 302})
    : this(
        body: const [],
        status: status,
        headers: {
          HttpHeaders.locationHeader: [location],
        },
      );

  final List<int> body;
  final int status;
  final Map<String, List<String>> headers;
  final int? chunkSize;
  final Duration chunkDelay;
  final Duration delay;
}

/// Dio [HttpClientAdapter] keyed by full request URL, honoring cancellation
/// and supporting chunked streaming and redirects without touching the network.
class FakeUpdateHttpAdapter implements HttpClientAdapter {
  FakeUpdateHttpAdapter([Map<String, FakeUpdateReply>? routes])
    : routes = {...?routes};

  final Map<String, FakeUpdateReply> routes;
  final requestedUris = <Uri>[];
  var cancelledCount = 0;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requestedUris.add(options.uri);
    var cancelled = false;
    unawaited(
      cancelFuture?.then((_) {
        cancelled = true;
        cancelledCount++;
      }),
    );

    final reply = routes[options.uri.toString()];
    if (reply == null) {
      return ResponseBody.fromString('Not Found', 404);
    }

    if (reply.delay > Duration.zero) {
      await _sleep(reply.delay, cancelFuture);
    }
    if (cancelled) {
      throw DioException.requestCancelled(
        requestOptions: options,
        reason: 'cancelled',
      );
    }

    final responseHeaders = <String, List<String>>{...reply.headers};
    return ResponseBody(
      _stream(reply, cancelFuture, () => cancelled),
      reply.status,
      headers: responseHeaders,
    );
  }

  Stream<Uint8List> _stream(
    FakeUpdateReply reply,
    Future<void>? cancelFuture,
    bool Function() isCancelled,
  ) async* {
    final bytes = Uint8List.fromList(reply.body);
    final size = reply.chunkSize ?? (bytes.isEmpty ? 1 : bytes.length);
    for (var i = 0; i < bytes.length; i += size) {
      if (i > 0 && reply.chunkDelay > Duration.zero) {
        await _sleep(reply.chunkDelay, cancelFuture);
      }
      if (isCancelled()) return;
      final end = i + size > bytes.length ? bytes.length : i + size;
      yield Uint8List.sublistView(bytes, i, end);
    }
  }

  static Future<void> _sleep(Duration duration, Future<void>? cancelFuture) {
    final completer = Completer<void>();
    final timer = Timer(duration, () {
      if (!completer.isCompleted) completer.complete();
    });
    unawaited(
      cancelFuture?.then((_) {
        timer.cancel();
        if (!completer.isCompleted) completer.complete();
      }),
    );
    return completer.future;
  }

  @override
  void close({bool force = false}) {}
}

/// Temp-directory implementation of [UpdateStorage] for isolated file tests.
class TempUpdateStorage implements UpdateStorage {
  TempUpdateStorage(this.rootDir);

  final Directory rootDir;

  @override
  Future<Directory> updatesDirectory() async {
    final dir = Directory('${rootDir.path}${Platform.pathSeparator}updates');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }
}

/// Recording fake [UpdateInstaller] for controller and widget tests.
class FakeUpdateInstaller implements UpdateInstaller {
  FakeUpdateInstaller({
    this.supported = true,
    this.canInstall = true,
    this.openSettingsReturns = true,
    this.nextInstallResult = const InstallLaunchResult(
      InstallLaunchStatus.launched,
    ),
  });

  bool supported;
  bool canInstall;
  bool openSettingsReturns;
  InstallLaunchResult nextInstallResult;

  final installPaths = <String>[];
  int openSettingsCalls = 0;
  int canInstallChecks = 0;

  @override
  Future<bool> isSupported() async => supported;

  @override
  Future<bool> canRequestPackageInstalls() async {
    canInstallChecks++;
    return canInstall;
  }

  @override
  Future<bool> openInstallPermissionSettings() async {
    openSettingsCalls++;
    return openSettingsReturns;
  }

  @override
  Future<InstallLaunchResult> installApk(String filePath) async {
    installPaths.add(filePath);
    return nextInstallResult;
  }

  final openedPages = <Uri>[];

  @override
  Future<bool> openReleasePage(Uri url) async {
    openedPages.add(url);
    return true;
  }
}

/// Builds a fake release JSON map matching GitHub's `/releases/latest` schema.
Map<String, Object?> fakeGitHubReleaseJson({
  String tagName = 'v0.2.0',
  String body = 'Bug fixes and performance improvements.',
  List<int>? apkBytes,
  int? declaredApkSize,
  String? checksumText,
  bool includeChecksumAsset = true,
  bool includeUniversalApk = true,
  bool includeWindowsZip = true,
  String? apkDownloadUrl,
  String? checksumDownloadUrl,
}) {
  final payload = apkBytes ?? utf8.encode('FAKE-APK-BYTES-0.2.0');
  final digest = sha256.convert(payload).toString();
  final sums = checksumText ?? '$digest  $kUniversalApkName\n';
  final assets = <Map<String, Object?>>[
    if (includeUniversalApk)
      {
        'name': kUniversalApkName,
        'browser_download_url':
            apkDownloadUrl ??
            'https://github.com/$kUpdateRepoOwner/$kUpdateRepoName/releases/download/$tagName/$kUniversalApkName',
        'size': declaredApkSize ?? payload.length,
        'content_type': 'application/vnd.android.package-archive',
      },
    if (includeWindowsZip)
      {
        'name': kWindowsZipName,
        'browser_download_url':
            'https://github.com/$kUpdateRepoOwner/$kUpdateRepoName/releases/download/$tagName/$kWindowsZipName',
        'size': 2048,
        'content_type': 'application/zip',
      },
    if (includeChecksumAsset)
      {
        'name': kChecksumAssetName,
        'browser_download_url':
            checksumDownloadUrl ??
            'https://github.com/$kUpdateRepoOwner/$kUpdateRepoName/releases/download/$tagName/$kChecksumAssetName',
        'size': utf8.encode(sums).length,
        'content_type': 'text/plain',
      },
  ];
  return {
    'tag_name': tagName,
    'name': 'IPTV Player $tagName',
    'body': body,
    'draft': false,
    'prerelease': false,
    'html_url':
        'https://github.com/$kUpdateRepoOwner/$kUpdateRepoName/releases/tag/$tagName',
    'published_at': '2026-12-01T12:00:00Z',
    'assets': assets,
  };
}

Dio fakeUpdateDio(FakeUpdateHttpAdapter adapter) => Dio(
  BaseOptions(
    followRedirects: false,
    validateStatus: (s) => s != null && s >= 200 && s < 500,
  ),
)..httpClientAdapter = adapter;
