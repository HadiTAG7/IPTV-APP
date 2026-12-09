import 'package:flutter_test/flutter_test.dart';
import 'package:iptv_player/features/updates/update_models.dart';

void main() {
  group('AppVersion parsing', () {
    test('parses standard SemVer, leading v, and build numbers', () {
      final v1 = AppVersion.tryParse('v0.2.0', strictTag: true)!;
      expect(v1.major, 0);
      expect(v1.minor, 2);
      expect(v1.patch, 0);
      expect(v1.prerelease, isEmpty);
      expect(v1.buildNumber, isNull);
      expect(v1.canonical, '0.2.0');
      expect(v1.displayLabel, '0.2.0');

      final installed = AppVersion.tryParse('0.1.0', buildNumber: '45')!;
      expect(installed.canonical, '0.1.0');
      expect(installed.buildNumber, 45);
      expect(installed.displayLabel, '0.1.0 (45)');

      final withInlineBuild = AppVersion.tryParse('1.2.3+99')!;
      expect(withInlineBuild.buildNumber, 99);
      expect(withInlineBuild.displayLabel, '1.2.3 (99)');

      final devBuild = AppVersion.tryParse('0.0.0-dev', buildNumber: '12')!;
      expect(devBuild.isPrerelease, isTrue);
      expect(devBuild.prerelease, ['dev']);
      expect(devBuild.buildNumber, 12);
    });

    test('rejects malformed tags when strictTag is true', () {
      expect(AppVersion.tryParse('', strictTag: true), isNull);
      expect(AppVersion.tryParse('release-1', strictTag: true), isNull);
      expect(AppVersion.tryParse('v1.2', strictTag: true), isNull);
      expect(AppVersion.tryParse('v1.2.3-', strictTag: true), isNull);
      expect(AppVersion.tryParse('v1.2.3-beta..1', strictTag: true), isNull);
      expect(AppVersion.tryParse('v1.2.3.4', strictTag: true), isNull);
    });
  });

  group('AppVersion realistic CI comparison', () {
    test('newer SemVer release over installed CI build is an update', () {
      final installed = AppVersion.tryParse('0.1.0', buildNumber: '42')!;
      final release = AppVersion.tryParse('v0.2.0', strictTag: true)!;
      expect(release.isNewerThan(installed), isTrue);
    });

    test('same SemVer without build number in CI tag is up to date', () {
      final installed = AppVersion.tryParse('0.2.0', buildNumber: '42')!;
      final release = AppVersion.tryParse('v0.2.0', strictTag: true)!;
      expect(release.isNewerThan(installed), isFalse);
    });

    test('same SemVer with explicit build number compares versionCode', () {
      final installed = AppVersion.tryParse('0.2.0', buildNumber: '42')!;
      final newer = AppVersion.tryParse('v0.2.0+43', strictTag: true)!;
      final older = AppVersion.tryParse('v0.2.0+41', strictTag: true)!;
      final same = AppVersion.tryParse('v0.2.0+42', strictTag: true)!;
      expect(newer.isNewerThan(installed), isTrue);
      expect(older.isNewerThan(installed), isFalse);
      expect(same.isNewerThan(installed), isFalse);
    });

    test('blocks versionCode downgrade even if SemVer appears higher', () {
      final installed = AppVersion.tryParse('0.1.0', buildNumber: '100')!;
      final downgrade = AppVersion.tryParse('v0.2.0+50', strictTag: true)!;
      expect(downgrade.isNewerThan(installed), isFalse);
    });

    test('CI dev build (0.0.0-dev) sees official release as newer', () {
      final dev = AppVersion.tryParse('0.0.0-dev', buildNumber: '88')!;
      final release = AppVersion.tryParse('v0.1.0', strictTag: true)!;
      expect(release.isNewerThan(dev), isTrue);
    });

    test('stable release is newer than prerelease of same core version', () {
      final beta = AppVersion.tryParse('1.0.0-beta.2', buildNumber: '10')!;
      final beta10 = AppVersion.tryParse('1.0.0-beta.10')!;
      final stable = AppVersion.tryParse('v1.0.0', strictTag: true)!;
      expect(beta10.isNewerThan(beta), isTrue);
      expect(stable.isNewerThan(beta), isTrue);
      expect(stable.isNewerThan(beta10), isTrue);
      expect(beta10.isNewerThan(stable), isFalse);
    });

    test('installed newer than latest release is not an update', () {
      final installed = AppVersion.tryParse('0.3.0', buildNumber: '60')!;
      final olderRelease = AppVersion.tryParse('v0.2.9', strictTag: true)!;
      expect(olderRelease.isNewerThan(installed), isFalse);
    });
  });

  group('UpdateRelease.fromGitHubJson', () {
    Map<String, Object?> sampleJson({
      bool draft = false,
      bool prerelease = false,
      String tagName = 'v0.2.0',
      String htmlUrl =
          'https://github.com/HadiTAG7/IPTV-APP/releases/tag/v0.2.0',
    }) => {
      'tag_name': tagName,
      'name': 'IPTV Player $tagName',
      'body': 'Improved stability and playback.',
      'draft': draft,
      'prerelease': prerelease,
      'html_url': htmlUrl,
      'published_at': '2026-12-01T10:00:00Z',
      'assets': [
        {
          'name': 'iptv-player-universal.apk',
          'browser_download_url':
              'https://github.com/HadiTAG7/IPTV-APP/releases/download/$tagName/iptv-player-universal.apk',
          'size': 42000000,
          'content_type': 'application/vnd.android.package-archive',
        },
        {
          'name': 'SHA256SUMS.txt',
          'browser_download_url':
              'https://github.com/HadiTAG7/IPTV-APP/releases/download/$tagName/SHA256SUMS.txt',
          'size': 380,
          'content_type': 'text/plain',
        },
      ],
    };

    test('parses valid official GitHub release JSON', () {
      final release = UpdateRelease.fromGitHubJson(sampleJson());
      expect(release.tagName, 'v0.2.0');
      expect(release.version.canonical, '0.2.0');
      expect(release.body, 'Improved stability and playback.');
      expect(release.assets, hasLength(2));
      expect(
        release.htmlUrl.toString(),
        'https://github.com/HadiTAG7/IPTV-APP/releases/tag/v0.2.0',
      );
    });

    test('rejects draft and prerelease payloads', () {
      expect(
        () => UpdateRelease.fromGitHubJson(sampleJson(draft: true)),
        throwsA(
          isA<UpdateException>().having(
            (e) => e.kind,
            'kind',
            UpdateFailureKind.invalidRelease,
          ),
        ),
      );
      expect(
        () => UpdateRelease.fromGitHubJson(sampleJson(prerelease: true)),
        throwsA(
          isA<UpdateException>().having(
            (e) => e.kind,
            'kind',
            UpdateFailureKind.invalidRelease,
          ),
        ),
      );
      expect(
        () => UpdateRelease.fromGitHubJson(sampleJson(tagName: 'v0.2.0-rc.1')),
        throwsA(
          isA<UpdateException>().having(
            (e) => e.kind,
            'kind',
            UpdateFailureKind.invalidRelease,
          ),
        ),
      );
    });

    test('sanitizes untrusted html_url back to official releases page', () {
      final release = UpdateRelease.fromGitHubJson(
        sampleJson(htmlUrl: 'https://evil.example.com/phishing'),
      );
      expect(release.htmlUrl.toString(), kLatestReleaseWebUrl);
    });
  });
}
