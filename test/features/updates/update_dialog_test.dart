import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iptv_player/core/platform/device_caps.dart';
import 'package:iptv_player/features/updates/update_controller.dart';
import 'package:iptv_player/features/updates/update_models.dart';
import 'package:iptv_player/features/updates/update_service.dart';

import '../settings/settings_harness.dart';
import 'support/fake_update_http.dart';

/// In-memory fake [UpdateService] suitable for Flutter FakeAsync widget tests
/// without touching disk or real HTTP.
class _FakeWidgetUpdateService extends UpdateService {
  _FakeWidgetUpdateService({required this.release, required this.checksums});

  final verifiedDownload = const VerifiedApkDownload(
    apkPath: '/cache/updates/iptv-player-universal.apk',
    sha256Hex:
        '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef',
    bytes: 42000000,
  );

  final UpdateRelease release;
  final Map<String, String> checksums;

  @override
  Future<UpdateRelease> fetchLatestRelease({CancelToken? cancelToken}) async =>
      release;

  @override
  Future<Map<String, String>> fetchChecksums(
    ReleaseAsset checksumAsset, {
    CancelToken? cancelToken,
  }) async => checksums;

  @override
  Future<VerifiedApkDownload> downloadAndVerifyApk({
    required ReleaseAsset asset,
    required String expectedSha256,
    CancelToken? cancelToken,
    void Function(int receivedBytes, int totalBytes)? onProgress,
  }) async {
    onProgress?.call(verifiedDownload.bytes ~/ 2, verifiedDownload.bytes);
    onProgress?.call(verifiedDownload.bytes, verifiedDownload.bytes);
    return verifiedDownload;
  }
}

void main() {
  const sampleDigest =
      '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef';

  UpdateRelease sampleRelease() => UpdateRelease.fromGitHubJson(
    fakeGitHubReleaseJson(
      tagName: 'v0.2.0',
      body: 'Improved Android TV focus and playback stability.',
    ),
  );

  testWidgets(
    'Android Settings: Check for updates -> download -> explicit confirm -> permission return -> install',
    (tester) async {
      final installer = FakeUpdateInstaller(canInstall: false);
      final service = _FakeWidgetUpdateService(
        release: sampleRelease(),
        checksums: const {kUniversalApkName: sampleDigest},
      );
      addTearDown(service.dispose);

      final h = await pumpSettingsApp(
        tester,
        tv: true,
        platform: TargetPlatform.android,
        caps: const DeviceCaps(
          uiModeTv: true,
          leanback: true,
          touch: false,
          supportedAbis: ['arm64-v8a', 'armeabi-v7a'],
        ),
        overrides: [
          updateServiceProvider.overrideWithValue(service),
          updateInstallerProvider.overrideWithValue(installer),
          installedAppVersionProvider.overrideWithValue(
            () async => AppVersion.tryParse('0.1.0', buildNumber: '12'),
          ),
        ],
      );

      await openSettingsTv(tester);
      await moveTo(tester, const ValueKey('settings-updates'));
      await press(tester, LogicalKeyboardKey.select);

      expect(find.byKey(const ValueKey('update-dialog')), findsOneWidget);
      expect(
        find.text('Improved Android TV focus and playback stability.'),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('update-download')), findsOneWidget);

      // Start download; must stop at readyToInstall and NEVER auto-install.
      await tester.tap(find.byKey(const ValueKey('update-download')));
      await settle(tester);

      expect(find.byKey(const ValueKey('update-install')), findsOneWidget);
      expect(installer.installPaths, isEmpty);

      // User confirms install -> missing permission -> prompts to open Settings.
      await tester.tap(find.byKey(const ValueKey('update-install')));
      await settle(tester);

      expect(
        find.byKey(const ValueKey('update-open-settings')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('update-open-settings')));
      await settle(tester);
      expect(installer.openSettingsCalls, 1);

      // User enables permission in Android settings and returns to app.
      installer.canInstall = true;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await settle(tester);

      expect(
        find.byKey(const ValueKey('update-permission-granted-note')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('update-install')), findsOneWidget);
      // Still must wait for explicit user confirmation!
      expect(installer.installPaths, isEmpty);

      // User confirms -> opens Android system installer.
      await tester.tap(find.byKey(const ValueKey('update-install')));
      await settle(tester);

      expect(installer.installPaths, [
        '/cache/updates/iptv-player-universal.apk',
      ]);
      expect(
        find.byKey(const ValueKey('update-open-installer-again')),
        findsOneWidget,
      );

      await h.dispose(tester);
    },
  );

  testWidgets(
    'Windows Settings: shows latest release notes & manual notice without self-update controls',
    (tester) async {
      final installer = FakeUpdateInstaller(supported: false);
      final service = _FakeWidgetUpdateService(
        release: sampleRelease(),
        checksums: const {kUniversalApkName: sampleDigest},
      );
      addTearDown(service.dispose);

      final h = await pumpSettingsApp(
        tester,
        tv: true,
        platform: TargetPlatform.windows,
        caps: const DeviceCaps.desktop(),
        overrides: [
          updateServiceProvider.overrideWithValue(service),
          updateInstallerProvider.overrideWithValue(installer),
          installedAppVersionProvider.overrideWithValue(
            () async => AppVersion.tryParse('0.1.0', buildNumber: '12'),
          ),
        ],
      );

      await openSettingsTv(tester);
      await moveTo(tester, const ValueKey('settings-updates'));
      await press(tester, LogicalKeyboardKey.select);

      expect(find.byKey(const ValueKey('update-dialog')), findsOneWidget);
      expect(
        find.text('Improved Android TV focus and playback stability.'),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('update-windows-notice')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('update-release-url')), findsOneWidget);
      expect(find.byKey(const ValueKey('update-download')), findsNothing);
      expect(find.byKey(const ValueKey('update-install')), findsNothing);
      expect(installer.installPaths, isEmpty);

      await h.dispose(tester);
    },
  );

  testWidgets('Windows Settings: offers download and install when the app '
      'folder is writable', (tester) async {
    final installer = FakeUpdateInstaller();
    final service = _FakeWidgetUpdateService(
      release: sampleRelease(),
      checksums: const {kUniversalApkName: sampleDigest},
    );
    addTearDown(service.dispose);

    final h = await pumpSettingsApp(
      tester,
      tv: true,
      platform: TargetPlatform.windows,
      caps: const DeviceCaps.desktop(),
      overrides: [
        updateServiceProvider.overrideWithValue(service),
        updateInstallerProvider.overrideWithValue(installer),
        installedAppVersionProvider.overrideWithValue(
          () async => AppVersion.tryParse('0.1.0', buildNumber: '12'),
        ),
      ],
    );

    await openSettingsTv(tester);
    await moveTo(tester, const ValueKey('settings-updates'));
    await press(tester, LogicalKeyboardKey.select);

    expect(find.byKey(const ValueKey('update-dialog')), findsOneWidget);
    expect(find.byKey(const ValueKey('update-download')), findsOneWidget);
    expect(find.text('Download and install'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('update-windows-restart-note')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('update-windows-notice')), findsNothing);
    expect(installer.installPaths, isEmpty);

    await h.dispose(tester);
  });
}
