import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:iptv_player/features/updates/update_models.dart';
import 'package:iptv_player/features/updates/update_validation.dart';

ReleaseAsset _asset(String name, {int size = 1024}) => ReleaseAsset(
  name: name,
  downloadUrl: Uri.parse(
    'https://github.com/HadiTAG7/IPTV-APP/releases/download/v0.2.0/$name',
  ),
  size: size,
);

void main() {
  group('Trusted HTTPS URL & redirect validation', () {
    test('accepts exact official GitHub API endpoint only', () {
      expect(isTrustedReleaseApiUri(Uri.parse(kLatestReleaseApiUrl)), isTrue);
      expect(
        isTrustedReleaseApiUri(
          Uri.parse(
            'http://api.github.com/repos/HadiTAG7/IPTV-APP/releases/latest',
          ),
        ),
        isFalse,
      );
      expect(
        isTrustedReleaseApiUri(
          Uri.parse(
            'https://api.github.com/repos/OtherUser/IPTV-APP/releases/latest',
          ),
        ),
        isFalse,
      );
      expect(
        isTrustedReleaseApiUri(
          Uri.parse(
            'https://user@api.github.com/repos/HadiTAG7/IPTV-APP/releases/latest',
          ),
        ),
        isFalse,
      );
      expect(
        isTrustedReleaseApiUri(
          Uri.parse(
            'https://api.github.com:8443/repos/HadiTAG7/IPTV-APP/releases/latest',
          ),
        ),
        isFalse,
      );
    });

    test('accepts official GitHub release asset URLs only', () {
      expect(
        isTrustedReleaseAssetUri(
          Uri.parse(
            'https://github.com/HadiTAG7/IPTV-APP/releases/download/v0.2.0/iptv-player-universal.apk',
          ),
        ),
        isTrue,
      );
      expect(
        isTrustedReleaseAssetUri(
          Uri.parse(
            'http://github.com/HadiTAG7/IPTV-APP/releases/download/v0.2.0/iptv-player-universal.apk',
          ),
        ),
        isFalse,
      );
      expect(
        isTrustedReleaseAssetUri(
          Uri.parse(
            'https://github.com/SomeoneElse/IPTV-APP/releases/download/v0.2.0/iptv-player-universal.apk',
          ),
        ),
        isFalse,
      );
      expect(
        isTrustedReleaseAssetUri(
          Uri.parse(
            'https://github.com/HadiTAG7/IPTV-APP/releases/download/v0.2.0/../../evil.apk',
          ),
        ),
        isFalse,
      );
    });

    test('allows only exact trusted HTTPS redirect hosts', () {
      for (final host in [
        'github.com',
        'api.github.com',
        'objects.githubusercontent.com',
        'release-assets.githubusercontent.com',
        'github-releases.githubusercontent.com',
      ]) {
        expect(
          isTrustedRedirectUri(Uri.parse('https://$host/some/path?sig=1')),
          isTrue,
          reason: host,
        );
        expect(
          isTrustedRedirectUri(Uri.parse('http://$host/some/path')),
          isFalse,
          reason: 'http $host',
        );
      }

      for (final untrusted in [
        'https://raw.githubusercontent.com/HadiTAG7/IPTV-APP/main/a.apk',
        'https://user-images.githubusercontent.com/a.apk',
        'https://evil.example.com/iptv-player-universal.apk',
        'https://objects.githubusercontent.com.evil.com/a.apk',
        'https://user:pass@objects.githubusercontent.com/a.apk',
        'https://objects.githubusercontent.com:8443/a.apk',
      ]) {
        expect(
          isTrustedRedirectUri(Uri.parse(untrusted)),
          isFalse,
          reason: untrusted,
        );
      }
    });
  });

  group('Asset selection', () {
    final fullReleaseAssets = [
      _asset('iptv-player-universal-compat.apk'),
      _asset('iptv-player-arm64-v8a.apk'),
      _asset('iptv-player-armeabi-v7a.apk'),
      _asset('iptv-player-universal.apk'),
      _asset('iptv-player-windows-x64.zip'),
      _asset('SHA256SUMS.txt'),
    ];

    test('selects universal APK as safe default for ARM and unknown ABIs', () {
      expect(selectAndroidApkAsset(fullReleaseAssets)?.name, kUniversalApkName);
      expect(
        selectAndroidApkAsset(
          fullReleaseAssets,
          supportedAbis: const ['arm64-v8a', 'armeabi-v7a'],
        )?.name,
        kUniversalApkName,
      );
      expect(
        selectAndroidApkAsset(
          fullReleaseAssets,
          supportedAbis: const ['armeabi-v7a'],
        )?.name,
        kUniversalApkName,
      );
    });

    test(
      'falls back to matching official split APK when universal is absent',
      () {
        final splitOnly = [
          _asset('iptv-player-universal-compat.apk'),
          _asset('iptv-player-arm64-v8a.apk'),
          _asset('iptv-player-armeabi-v7a.apk'),
        ];
        expect(
          selectAndroidApkAsset(
            splitOnly,
            supportedAbis: const ['arm64-v8a', 'armeabi-v7a'],
          )?.name,
          kArm64ApkName,
        );
        expect(
          selectAndroidApkAsset(
            splitOnly,
            supportedAbis: const ['armeabi-v7a'],
          )?.name,
          kArmv7ApkName,
        );
        expect(selectAndroidApkAsset(splitOnly), isNull);
      },
    );

    test('never selects compat, debug-signed, zip, or arbitrary APKs', () {
      final unsafeOnly = [
        _asset('iptv-player-universal-compat.apk'),
        _asset('iptv-player-debug-signed.apk'),
        _asset('iptv-player-windows-x64.zip'),
        _asset('random-app.apk'),
      ];
      expect(
        selectAndroidApkAsset(
          unsafeOnly,
          supportedAbis: const ['arm64-v8a', 'armeabi-v7a'],
        ),
        isNull,
      );
    });

    test('returns null when device reports only unsupported non-ARM ABIs', () {
      expect(
        selectAndroidApkAsset(
          fullReleaseAssets,
          supportedAbis: const ['x86_64', 'x86'],
        ),
        isNull,
      );
    });

    test('selects exact checksum and Windows assets', () {
      expect(selectChecksumAsset(fullReleaseAssets)?.name, 'SHA256SUMS.txt');
      expect(selectChecksumAsset([_asset('SHA256SUMS')])?.name, 'SHA256SUMS');
      expect(selectChecksumAsset([_asset('checksums.txt')]), isNull);
      expect(
        selectWindowsAsset(fullReleaseAssets)?.name,
        'iptv-player-windows-x64.zip',
      );
    });
  });

  group('SHA256SUMS parsing and exact lookup', () {
    const hashA =
        '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef';
    const hashB =
        'ABCDEF0123456789ABCDEF0123456789ABCDEF0123456789ABCDEF0123456789';

    test('parses GNU sha256sum text and binary formats with CRLF/LF', () {
      final sums = parseSha256Sums(
        '$hashA  iptv-player-universal.apk\r\n'
        '$hashB *iptv-player-arm64-v8a.apk\n'
        '\n',
      );
      expect(
        requireChecksumForFilename(sums, 'iptv-player-universal.apk'),
        hashA,
      );
      expect(
        requireChecksumForFilename(sums, 'iptv-player-arm64-v8a.apk'),
        hashB.toLowerCase(),
      );
    });

    test(
      'rejects absent exact filename (no partial or case-insensitive match)',
      () {
        final sums = parseSha256Sums('$hashA  iptv-player-arm64-v8a.apk\n');
        expect(
          () => requireChecksumForFilename(sums, 'iptv-player-universal.apk'),
          throwsA(
            isA<UpdateException>().having(
              (e) => e.kind,
              'kind',
              UpdateFailureKind.checksumMissing,
            ),
          ),
        );
        expect(
          () => requireChecksumForFilename(sums, 'IPTV-PLAYER-ARM64-V8A.APK'),
          throwsA(
            isA<UpdateException>().having(
              (e) => e.kind,
              'kind',
              UpdateFailureKind.checksumMissing,
            ),
          ),
        );
      },
    );

    test('rejects empty, malformed, traversal, or duplicate checksum files', () {
      for (final bad in [
        '',
        '   \n',
        'not-a-hash  iptv-player-universal.apk',
        '${hashA.substring(0, 63)}  iptv-player-universal.apk',
        '$hashA iptv-player-universal.apk', // single space (not GNU format)
        '$hashA  ../iptv-player-universal.apk',
        '$hashA  dist/iptv-player-universal.apk',
        '$hashA  iptv-player-universal.apk\n$hashB  iptv-player-universal.apk',
        '$hashA  iptv-player-universal.apk\ngarbage line',
      ]) {
        expect(
          () => parseSha256Sums(bad),
          throwsA(
            isA<UpdateException>().having(
              (e) => e.kind,
              'kind',
              UpdateFailureKind.checksumMalformed,
            ),
          ),
          reason: bad,
        );
      }
    });

    test('computes chunked SHA-256 over streams', () async {
      final stream = Stream<List<int>>.fromIterable([
        utf8.encode('hello '),
        utf8.encode('world'),
      ]);
      final hex = await computeStreamSha256(stream);
      expect(
        hex,
        'b94d27b9934d3e08a52e52d7da7dabfac484efe37a5380ee9088f7ace2efcde9',
      );
    });
  });
}
