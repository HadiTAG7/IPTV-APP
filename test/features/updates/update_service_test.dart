import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iptv_player/core/log/ring_log.dart';
import 'package:iptv_player/features/updates/update_models.dart';
import 'package:iptv_player/features/updates/update_service.dart';

import 'support/fake_update_http.dart';

void main() {
  late Directory tempRoot;
  late TempUpdateStorage storage;
  late RingLog log;

  setUp(() async {
    tempRoot = await Directory.systemTemp.createTemp('iptv_update_svc_test_');
    storage = TempUpdateStorage(tempRoot);
    log = RingLog();
  });

  tearDown(() async {
    if (await tempRoot.exists()) {
      await tempRoot.delete(recursive: true);
    }
  });

  group('UpdateService release & checksum fetching', () {
    test('fetches official release JSON and follows trusted CDN redirect', () async {
      final apkBytes = utf8.encode('APK-BINARY-PAYLOAD-FOR-TEST');
      final digest = sha256.convert(apkBytes).toString();
      final sumsText = '$digest  $kUniversalApkName\n';
      const apkGitHubUrl =
          'https://github.com/HadiTAG7/IPTV-APP/releases/download/v0.2.0/$kUniversalApkName';
      const apkCdnUrl =
          'https://objects.githubusercontent.com/github-production-release-asset/12345';
      const sumsGitHubUrl =
          'https://github.com/HadiTAG7/IPTV-APP/releases/download/v0.2.0/$kChecksumAssetName';
      const sumsCdnUrl =
          'https://release-assets.githubusercontent.com/github-production-release-asset/99999';

      final adapter = FakeUpdateHttpAdapter({
        kLatestReleaseApiUrl: FakeUpdateReply.json(
          fakeGitHubReleaseJson(apkBytes: apkBytes, checksumText: sumsText),
        ),
        sumsGitHubUrl: FakeUpdateReply.redirect(sumsCdnUrl),
        sumsCdnUrl: FakeUpdateReply.text(sumsText),
        apkGitHubUrl: FakeUpdateReply.redirect(apkCdnUrl),
        apkCdnUrl: FakeUpdateReply(
          body: apkBytes,
          chunkSize: 5,
          headers: {
            Headers.contentLengthHeader: ['${apkBytes.length}'],
          },
        ),
      });

      final service = UpdateService(
        dio: fakeUpdateDio(adapter),
        storage: storage,
        log: log,
      );

      // Sibling file outside updates/ must stay untouched.
      final siblingData = File(
        '${tempRoot.path}${Platform.pathSeparator}user_data.db',
      );
      await siblingData.writeAsString('KEEP-ME');

      final release = await service.fetchLatestRelease();
      expect(release.version.canonical, '0.2.0');

      final sumsAsset = release.assets.singleWhere(
        (a) => a.name == kChecksumAssetName,
      );
      final sums = await service.fetchChecksums(sumsAsset);
      expect(sums[kUniversalApkName], digest);

      final apkAsset = release.assets.singleWhere(
        (a) => a.name == kUniversalApkName,
      );
      final progressEvents = <(int, int)>[];
      final verified = await service.downloadAndVerifyApk(
        asset: apkAsset,
        expectedSha256: digest,
        onProgress: (r, t) => progressEvents.add((r, t)),
      );

      expect(verified.sha256Hex, digest);
      expect(verified.bytes, apkBytes.length);
      expect(progressEvents, isNotEmpty);
      expect(progressEvents.last, (apkBytes.length, apkBytes.length));

      final staged = File(verified.apkPath);
      expect(await staged.exists(), isTrue);
      expect(await staged.readAsBytes(), apkBytes);
      expect(
        await File('${verified.apkPath}.part').exists(),
        isFalse,
        reason: 'temporary .part file must be renamed/cleaned up',
      );
      expect(await siblingData.readAsString(), 'KEEP-ME');
    });

    test('blocks untrusted redirect hosts and HTTP downgrades', () async {
      const apkUrl =
          'https://github.com/HadiTAG7/IPTV-APP/releases/download/v0.2.0/$kUniversalApkName';
      final asset = ReleaseAsset(
        name: kUniversalApkName,
        downloadUrl: Uri.parse(apkUrl),
        size: 10,
      );
      const dummyHash =
          '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef';

      for (final badTarget in [
        'https://evil.example.com/iptv-player-universal.apk',
        'https://raw.githubusercontent.com/HadiTAG7/IPTV-APP/main/fake.apk',
        'http://objects.githubusercontent.com/downgrade',
      ]) {
        final adapter = FakeUpdateHttpAdapter({
          apkUrl: FakeUpdateReply.redirect(badTarget),
          badTarget: FakeUpdateReply(body: utf8.encode('0123456789')),
        });
        final service = UpdateService(
          dio: fakeUpdateDio(adapter),
          storage: storage,
          log: log,
        );

        await expectLater(
          service.downloadAndVerifyApk(asset: asset, expectedSha256: dummyHash),
          throwsA(
            isA<UpdateException>().having(
              (e) => e.kind,
              'kind',
              UpdateFailureKind.untrustedUrl,
            ),
          ),
          reason: badTarget,
        );
        expect(
          adapter.requestedUris.map((u) => u.toString()),
          isNot(contains(badTarget)),
          reason: 'must never connect to untrusted target $badTarget',
        );
      }
    });

    test('blocks redirect loops exceeding maxRedirects', () async {
      const urlA =
          'https://github.com/HadiTAG7/IPTV-APP/releases/download/v0.2.0/$kUniversalApkName';
      const urlB = 'https://objects.githubusercontent.com/loop-b';
      final adapter = FakeUpdateHttpAdapter({
        urlA: FakeUpdateReply.redirect(urlB),
        urlB: FakeUpdateReply.redirect(urlA),
      });
      final service = UpdateService(
        dio: fakeUpdateDio(adapter),
        storage: storage,
        log: log,
        maxRedirects: 2,
      );

      await expectLater(
        service.downloadAndVerifyApk(
          asset: ReleaseAsset(
            name: kUniversalApkName,
            downloadUrl: Uri.parse(urlA),
            size: 10,
          ),
          expectedSha256: '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef',
        ),
        throwsA(
          isA<UpdateException>().having(
            (e) => e.kind,
            'kind',
            UpdateFailureKind.untrustedUrl,
          ),
        ),
      );
    });

    test('rejects oversized release JSON and APK payloads and deletes temp file', () async {
      final bigJsonAdapter = FakeUpdateHttpAdapter({
        kLatestReleaseApiUrl: FakeUpdateReply.text('{' * 200),
      });
      final smallMetaService = UpdateService(
        dio: fakeUpdateDio(bigJsonAdapter),
        storage: storage,
        log: log,
        maxMetadataBytes: 64,
      );
      await expectLater(
        smallMetaService.fetchLatestRelease(),
        throwsA(
          isA<UpdateException>().having(
            (e) => e.kind,
            'kind',
            UpdateFailureKind.sizeLimitExceeded,
          ),
        ),
      );

      // Streaming overflow without Content-Length header.
      const apkUrl =
          'https://github.com/HadiTAG7/IPTV-APP/releases/download/v0.2.0/$kUniversalApkName';
      final streamAdapter = FakeUpdateHttpAdapter({
        apkUrl: FakeUpdateReply(body: List<int>.filled(200, 65), chunkSize: 40),
      });
      final smallApkService = UpdateService(
        dio: fakeUpdateDio(streamAdapter),
        storage: storage,
        log: log,
        maxApkBytes: 100,
      );

      await expectLater(
        smallApkService.downloadAndVerifyApk(
          asset: ReleaseAsset(
            name: kUniversalApkName,
            downloadUrl: Uri.parse(apkUrl),
            size: 0,
          ),
          expectedSha256: '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef',
        ),
        throwsA(
          isA<UpdateException>().having(
            (e) => e.kind,
            'kind',
            UpdateFailureKind.sizeLimitExceeded,
          ),
        ),
      );

      final updatesDir = await storage.updatesDirectory();
      expect(await updatesDir.list().toList(), isEmpty);
    });

    test('rejects SHA-256 mismatch and deletes temporary .part file', () async {
      const apkUrl =
          'https://github.com/HadiTAG7/IPTV-APP/releases/download/v0.2.0/$kUniversalApkName';
      final bytes = utf8.encode('TAMPERED-APK-BYTES');
      final adapter = FakeUpdateHttpAdapter({
        apkUrl: FakeUpdateReply(body: bytes),
      });
      final service = UpdateService(
        dio: fakeUpdateDio(adapter),
        storage: storage,
        log: log,
      );

      await expectLater(
        service.downloadAndVerifyApk(
          asset: ReleaseAsset(
            name: kUniversalApkName,
            downloadUrl: Uri.parse(apkUrl),
            size: bytes.length,
          ),
          expectedSha256: 'ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff',
        ),
        throwsA(
          isA<UpdateException>().having(
            (e) => e.kind,
            'kind',
            UpdateFailureKind.checksumMismatch,
          ),
        ),
      );

      final updatesDir = await storage.updatesDirectory();
      expect(await updatesDir.list().toList(), isEmpty);
    });

    test('cancels in-flight chunked download and cleans up partial file', () async {
      const apkUrl =
          'https://github.com/HadiTAG7/IPTV-APP/releases/download/v0.2.0/$kUniversalApkName';
      final bytes = List<int>.filled(1000, 42);
      final digest = sha256.convert(bytes).toString();
      final adapter = FakeUpdateHttpAdapter({
        apkUrl: FakeUpdateReply(
          body: bytes,
          chunkSize: 100,
          chunkDelay: const Duration(milliseconds: 30),
        ),
      });
      final service = UpdateService(
        dio: fakeUpdateDio(adapter),
        storage: storage,
        log: log,
      );
      final cancelToken = CancelToken();

      final future = service.downloadAndVerifyApk(
        asset: ReleaseAsset(
          name: kUniversalApkName,
          downloadUrl: Uri.parse(apkUrl),
          size: bytes.length,
        ),
        expectedSha256: digest,
        cancelToken: cancelToken,
        onProgress: (received, _) {
          if (received >= 200 && !cancelToken.isCancelled) {
            cancelToken.cancel('user cancelled');
          }
        },
      );

      await expectLater(
        future,
        throwsA(
          isA<DioException>().having(
            (e) => e.type,
            'type',
            DioExceptionType.cancel,
          ),
        ),
      );

      final updatesDir = await storage.updatesDirectory();
      expect(await updatesDir.list().toList(), isEmpty);
    });

    test('enforces total timeout bound on stalled download', () async {
      const apkUrl =
          'https://github.com/HadiTAG7/IPTV-APP/releases/download/v0.2.0/$kUniversalApkName';
      final bytes = List<int>.filled(400, 7);
      final digest = sha256.convert(bytes).toString();
      final adapter = FakeUpdateHttpAdapter({
        apkUrl: FakeUpdateReply(
          body: bytes,
          chunkSize: 50,
          chunkDelay: const Duration(milliseconds: 80),
        ),
      });
      final service = UpdateService(
        dio: fakeUpdateDio(adapter),
        storage: storage,
        log: log,
        apkTotalTimeout: const Duration(milliseconds: 60),
      );

      await expectLater(
        service.downloadAndVerifyApk(
          asset: ReleaseAsset(
            name: kUniversalApkName,
            downloadUrl: Uri.parse(apkUrl),
            size: bytes.length,
          ),
          expectedSha256: digest,
        ),
        throwsA(
          isA<UpdateException>().having(
            (e) => e.kind,
            'kind',
            UpdateFailureKind.network,
          ),
        ),
      );

      final updatesDir = await storage.updatesDirectory();
      expect(await updatesDir.list().toList(), isEmpty);
    });
  });
}
