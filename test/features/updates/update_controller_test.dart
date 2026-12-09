import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iptv_player/app/providers.dart';
import 'package:iptv_player/core/log/ring_log.dart';
import 'package:iptv_player/core/platform/device_caps.dart';
import 'package:iptv_player/features/updates/update_controller.dart';
import 'package:iptv_player/features/updates/update_installer.dart';
import 'package:iptv_player/features/updates/update_models.dart';
import 'package:iptv_player/features/updates/update_service.dart';

import 'support/fake_update_http.dart';

void main() {
  late Directory tempRoot;
  late TempUpdateStorage storage;

  setUp(() async {
    tempRoot = await Directory.systemTemp.createTemp('iptv_update_ctrl_test_');
    storage = TempUpdateStorage(tempRoot);
  });

  tearDown(() async {
    if (await tempRoot.exists()) {
      await tempRoot.delete(recursive: true);
    }
  });

  ProviderContainer makeContainer({
    required FakeUpdateHttpAdapter adapter,
    required FakeUpdateInstaller installer,
    AppVersion? installed,
    TargetPlatform platform = TargetPlatform.android,
    DeviceCaps caps = const DeviceCaps(
      supportedAbis: ['arm64-v8a', 'armeabi-v7a'],
    ),
  }) {
    final log = RingLog();
    final service = UpdateService(
      dio: fakeUpdateDio(adapter),
      storage: storage,
      log: log,
    );
    final container = ProviderContainer(
      overrides: [
        ringLogProvider.overrideWithValue(log),
        targetPlatformProvider.overrideWithValue(platform),
        deviceCapsProvider.overrideWithValue(caps),
        updateServiceProvider.overrideWithValue(service),
        updateInstallerProvider.overrideWithValue(installer),
        installedAppVersionProvider.overrideWithValue(() async => installed),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  group('UpdateController Android flow', () {
    test('check -> available -> download -> readyToInstall (no auto-install) -> confirmAndInstall', () async {
      final apkBytes = utf8.encode('OFFICIAL-UNIVERSAL-APK-0.2.0');
      final digest = sha256.convert(apkBytes).toString();
      final sums = '$digest  $kUniversalApkName\n';
      const apkUrl =
          'https://github.com/HadiTAG7/IPTV-APP/releases/download/v0.2.0/$kUniversalApkName';
      const sumsUrl =
          'https://github.com/HadiTAG7/IPTV-APP/releases/download/v0.2.0/$kChecksumAssetName';

      final adapter = FakeUpdateHttpAdapter({
        kLatestReleaseApiUrl: FakeUpdateReply.json(
          fakeGitHubReleaseJson(apkBytes: apkBytes, checksumText: sums),
        ),
        sumsUrl: FakeUpdateReply.text(sums),
        apkUrl: FakeUpdateReply(body: apkBytes, chunkSize: 7),
      });
      final installer = FakeUpdateInstaller(canInstall: true);
      final container = makeContainer(
        adapter: adapter,
        installer: installer,
        installed: AppVersion.tryParse('0.1.0', buildNumber: '12'),
      );

      final phases = <UpdatePhase>[];
      container.listen<UpdateState>(
        updateControllerProvider,
        (_, next) => phases.add(next.phase),
        fireImmediately: false,
      );

      final controller = container.read(updateControllerProvider.notifier);
      await controller.checkForUpdates();

      var state = container.read(updateControllerProvider);
      expect(state.phase, UpdatePhase.available);
      expect(state.canSelfUpdate, isTrue);
      expect(state.selectedAsset?.name, kUniversalApkName);
      expect(state.checksumAsset?.name, kChecksumAssetName);

      await controller.downloadUpdate();
      state = container.read(updateControllerProvider);
      expect(state.phase, UpdatePhase.readyToInstall);
      expect(state.verifiedSha256, digest);
      expect(state.apkPath, isNotNull);
      expect(await File(state.apkPath!).exists(), isTrue);
      // Critical safety invariant: never auto-install after download!
      expect(installer.installPaths, isEmpty);

      // User explicitly confirms installation.
      await controller.confirmAndInstall();
      state = container.read(updateControllerProvider);
      expect(state.phase, UpdatePhase.installerOpened);
      expect(installer.installPaths, [state.apkPath]);
      expect(
        phases,
        containsAllInOrder([
          UpdatePhase.checking,
          UpdatePhase.available,
          UpdatePhase.downloading,
          UpdatePhase.readyToInstall,
          UpdatePhase.launchingInstaller,
          UpdatePhase.installerOpened,
        ]),
      );
    });

    test('handles install unknown apps permission and resume without auto-installing', () async {
      final apkBytes = utf8.encode('VERIFIED-APK');
      final digest = sha256.convert(apkBytes).toString();
      final sums = '$digest  $kUniversalApkName\n';
      const apkUrl =
          'https://github.com/HadiTAG7/IPTV-APP/releases/download/v0.2.0/$kUniversalApkName';
      const sumsUrl =
          'https://github.com/HadiTAG7/IPTV-APP/releases/download/v0.2.0/$kChecksumAssetName';

      final adapter = FakeUpdateHttpAdapter({
        kLatestReleaseApiUrl: FakeUpdateReply.json(
          fakeGitHubReleaseJson(apkBytes: apkBytes, checksumText: sums),
        ),
        sumsUrl: FakeUpdateReply.text(sums),
        apkUrl: FakeUpdateReply(body: apkBytes),
      });
      final installer = FakeUpdateInstaller(canInstall: false);
      final container = makeContainer(
        adapter: adapter,
        installer: installer,
        installed: AppVersion.tryParse('0.1.0', buildNumber: '12'),
      );
      final controller = container.read(updateControllerProvider.notifier);

      await controller.checkForUpdates();
      await controller.downloadUpdate();
      expect(
        container.read(updateControllerProvider).phase,
        UpdatePhase.readyToInstall,
      );

      // User confirms install, but permission is missing.
      await controller.confirmAndInstall();
      var state = container.read(updateControllerProvider);
      expect(state.phase, UpdatePhase.permissionRequired);
      expect(installer.installPaths, isEmpty);

      // User opens Android settings.
      await controller.openInstallPermissionSettings();
      state = container.read(updateControllerProvider);
      expect(state.phase, UpdatePhase.permissionRequired);
      expect(state.permissionSettingsOpened, isTrue);
      expect(installer.openSettingsCalls, 1);

      // User returns without granting permission yet -> stays permissionRequired.
      await controller.onAppResumed();
      expect(
        container.read(updateControllerProvider).phase,
        UpdatePhase.permissionRequired,
      );

      // User grants permission and returns to app -> readyToInstall (still no auto-install!).
      installer.canInstall = true;
      await controller.onAppResumed();
      state = container.read(updateControllerProvider);
      expect(state.phase, UpdatePhase.readyToInstall);
      expect(state.permissionGrantedOnReturn, isTrue);
      expect(installer.installPaths, isEmpty);

      // User confirms again -> opens Android package installer.
      await controller.confirmAndInstall();
      expect(
        container.read(updateControllerProvider).phase,
        UpdatePhase.installerOpened,
      );
      expect(installer.installPaths, hasLength(1));
    });

    test('fails fast on missing/malformed SHA256SUMS without downloading APK', () async {
      const apkUrl =
          'https://github.com/HadiTAG7/IPTV-APP/releases/download/v0.2.0/$kUniversalApkName';
      const sumsUrl =
          'https://github.com/HadiTAG7/IPTV-APP/releases/download/v0.2.0/$kChecksumAssetName';
      final adapter = FakeUpdateHttpAdapter({
        kLatestReleaseApiUrl: FakeUpdateReply.json(
          fakeGitHubReleaseJson(
            checksumText: '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef  iptv-player-arm64-v8a.apk\n',
          ),
        ),
        sumsUrl: FakeUpdateReply.text(
          '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef  iptv-player-arm64-v8a.apk\n',
        ),
        apkUrl: FakeUpdateReply(body: utf8.encode('SHOULD-NOT-BE-FETCHED')),
      });
      final installer = FakeUpdateInstaller();
      final container = makeContainer(
        adapter: adapter,
        installer: installer,
        installed: AppVersion.tryParse('0.1.0', buildNumber: '12'),
      );
      final controller = container.read(updateControllerProvider.notifier);

      await controller.checkForUpdates();
      await controller.downloadUpdate();

      final state = container.read(updateControllerProvider);
      expect(state.phase, UpdatePhase.failed);
      expect(state.failureKind, UpdateFailureKind.checksumMissing);
      expect(
        adapter.requestedUris.map((u) => u.toString()),
        isNot(contains(apkUrl)),
      );
      expect(installer.installPaths, isEmpty);
    });

    test('cancelling download returns cleanly to available state', () async {
      final apkBytes = List<int>.filled(400, 9);
      final digest = sha256.convert(apkBytes).toString();
      final sums = '$digest  $kUniversalApkName\n';
      const apkUrl =
          'https://github.com/HadiTAG7/IPTV-APP/releases/download/v0.2.0/$kUniversalApkName';
      const sumsUrl =
          'https://github.com/HadiTAG7/IPTV-APP/releases/download/v0.2.0/$kChecksumAssetName';

      final adapter = FakeUpdateHttpAdapter({
        kLatestReleaseApiUrl: FakeUpdateReply.json(
          fakeGitHubReleaseJson(apkBytes: apkBytes, checksumText: sums),
        ),
        sumsUrl: FakeUpdateReply.text(sums),
        apkUrl: FakeUpdateReply(
          body: apkBytes,
          chunkSize: 50,
          chunkDelay: const Duration(milliseconds: 40),
        ),
      });
      final installer = FakeUpdateInstaller();
      final container = makeContainer(
        adapter: adapter,
        installer: installer,
        installed: AppVersion.tryParse('0.1.0', buildNumber: '12'),
      );
      final controller = container.read(updateControllerProvider.notifier);

      await controller.checkForUpdates();
      final downloadFuture = controller.downloadUpdate();

      // Wait briefly until download starts receiving chunks, then cancel.
      await Future<void>.delayed(const Duration(milliseconds: 60));
      controller.cancelDownload();
      await downloadFuture;

      final state = container.read(updateControllerProvider);
      expect(state.phase, UpdatePhase.available);
      expect(state.wasCancelled, isTrue);
      expect(installer.installPaths, isEmpty);
    });

    test(
      'reports upToDate when installed version matches latest release',
      () async {
        final adapter = FakeUpdateHttpAdapter({
          kLatestReleaseApiUrl: FakeUpdateReply.json(
            fakeGitHubReleaseJson(tagName: 'v0.2.0'),
          ),
        });
        final container = makeContainer(
          adapter: adapter,
          installer: FakeUpdateInstaller(),
          installed: AppVersion.tryParse('0.2.0', buildNumber: '45'),
        );

        await container
            .read(updateControllerProvider.notifier)
            .checkForUpdates();
        final state = container.read(updateControllerProvider);
        expect(state.phase, UpdatePhase.upToDate);
        expect(state.release?.version.canonical, '0.2.0');
      },
    );

    test('maps native installer package mismatch and downgrade errors', () async {
      final apkBytes = utf8.encode('APK-TEST');
      final digest = sha256.convert(apkBytes).toString();
      final sums = '$digest  $kUniversalApkName\n';
      const apkUrl =
          'https://github.com/HadiTAG7/IPTV-APP/releases/download/v0.2.0/$kUniversalApkName';
      const sumsUrl =
          'https://github.com/HadiTAG7/IPTV-APP/releases/download/v0.2.0/$kChecksumAssetName';

      for (final (nativeStatus, expectedKind) in [
        (
          InstallLaunchStatus.packageMismatch,
          UpdateFailureKind.installPackageMismatch,
        ),
        (InstallLaunchStatus.downgrade, UpdateFailureKind.installDowngrade),
        (
          InstallLaunchStatus.noInstallerActivity,
          UpdateFailureKind.installFailed,
        ),
      ]) {
        final adapter = FakeUpdateHttpAdapter({
          kLatestReleaseApiUrl: FakeUpdateReply.json(
            fakeGitHubReleaseJson(apkBytes: apkBytes, checksumText: sums),
          ),
          sumsUrl: FakeUpdateReply.text(sums),
          apkUrl: FakeUpdateReply(body: apkBytes),
        });
        final installer = FakeUpdateInstaller(
          nextInstallResult: InstallLaunchResult(nativeStatus),
        );
        final container = makeContainer(
          adapter: adapter,
          installer: installer,
          installed: AppVersion.tryParse('0.1.0', buildNumber: '12'),
        );
        final controller = container.read(updateControllerProvider.notifier);

        await controller.checkForUpdates();
        await controller.downloadUpdate();
        await controller.confirmAndInstall();

        final state = container.read(updateControllerProvider);
        expect(state.phase, UpdatePhase.failed, reason: nativeStatus.name);
        expect(state.failureKind, expectedKind, reason: nativeStatus.name);
      }
    });
  });

  group('Windows & non-Android behavior', () {
    test('Windows shows latest release info and never self-updates', () async {
      final adapter = FakeUpdateHttpAdapter({
        kLatestReleaseApiUrl: FakeUpdateReply.json(
          fakeGitHubReleaseJson(tagName: 'v0.3.0', body: 'Windows notes'),
        ),
      });
      final installer = FakeUpdateInstaller(supported: false);
      final container = makeContainer(
        adapter: adapter,
        installer: installer,
        installed: AppVersion.tryParse('0.2.0', buildNumber: '30'),
        platform: TargetPlatform.windows,
        caps: const DeviceCaps.desktop(),
      );
      final controller = container.read(updateControllerProvider.notifier);

      await controller.checkForUpdates();
      var state = container.read(updateControllerProvider);
      expect(state.phase, UpdatePhase.available);
      expect(state.canSelfUpdate, isFalse);
      expect(state.selectedAsset?.name, kWindowsZipName);

      // Even if invoked programmatically, Windows refuses self-update.
      await controller.downloadUpdate();
      state = container.read(updateControllerProvider);
      expect(state.phase, UpdatePhase.failed);
      expect(state.failureKind, UpdateFailureKind.installUnsupported);
      expect(installer.installPaths, isEmpty);
    });

    test('Windows downloads and verifies the zip, then installs on '
        'confirmation', () async {
      final zipBytes = List<int>.generate(2048, (i) => i % 251);
      final digest = sha256.convert(zipBytes).toString();
      final sums = '$digest  $kWindowsZipName\n';
      const zipUrl =
          'https://github.com/HadiTAG7/IPTV-APP/releases/download/v0.3.0/$kWindowsZipName';
      const sumsUrl =
          'https://github.com/HadiTAG7/IPTV-APP/releases/download/v0.3.0/$kChecksumAssetName';
      final adapter = FakeUpdateHttpAdapter({
        kLatestReleaseApiUrl: FakeUpdateReply.json(
          fakeGitHubReleaseJson(tagName: 'v0.3.0', checksumText: sums),
        ),
        sumsUrl: FakeUpdateReply.text(sums),
        zipUrl: FakeUpdateReply(body: zipBytes, chunkSize: 300),
      });
      final installer = FakeUpdateInstaller();
      final container = makeContainer(
        adapter: adapter,
        installer: installer,
        installed: AppVersion.tryParse('0.2.0', buildNumber: '30'),
        platform: TargetPlatform.windows,
        caps: const DeviceCaps.desktop(),
      );
      final controller = container.read(updateControllerProvider.notifier);

      await controller.checkForUpdates();
      var state = container.read(updateControllerProvider);
      expect(state.phase, UpdatePhase.available);
      expect(state.canSelfUpdate, isTrue);
      expect(state.selectedAsset?.name, kWindowsZipName);

      await controller.downloadUpdate();
      state = container.read(updateControllerProvider);
      expect(state.phase, UpdatePhase.readyToInstall);
      expect(state.verifiedSha256, digest);
      expect(state.apkPath, endsWith(kWindowsZipName));
      expect(installer.installPaths, isEmpty, reason: 'waits for the user');

      await controller.confirmAndInstall();
      expect(installer.installPaths, [state.apkPath]);
    });

    test('Windows refuses a zip whose checksum does not match', () async {
      final zipBytes = List<int>.filled(2048, 7);
      final sums = '${'0' * 64}  $kWindowsZipName\n';
      const zipUrl =
          'https://github.com/HadiTAG7/IPTV-APP/releases/download/v0.3.0/$kWindowsZipName';
      const sumsUrl =
          'https://github.com/HadiTAG7/IPTV-APP/releases/download/v0.3.0/$kChecksumAssetName';
      final adapter = FakeUpdateHttpAdapter({
        kLatestReleaseApiUrl: FakeUpdateReply.json(
          fakeGitHubReleaseJson(tagName: 'v0.3.0', checksumText: sums),
        ),
        sumsUrl: FakeUpdateReply.text(sums),
        zipUrl: FakeUpdateReply(body: zipBytes),
      });
      final installer = FakeUpdateInstaller();
      final container = makeContainer(
        adapter: adapter,
        installer: installer,
        installed: AppVersion.tryParse('0.2.0', buildNumber: '30'),
        platform: TargetPlatform.windows,
        caps: const DeviceCaps.desktop(),
      );
      final controller = container.read(updateControllerProvider.notifier);
      await controller.checkForUpdates();
      await controller.downloadUpdate();
      final state = container.read(updateControllerProvider);
      expect(state.phase, UpdatePhase.failed);
      expect(state.failureKind, UpdateFailureKind.checksumMismatch);
      expect(installer.installPaths, isEmpty);
    });

    test(
      'PlatformUpdateInstaller gracefully reports unsupported outside Android',
      () async {
        for (final platform in [
          TargetPlatform.linux,
          TargetPlatform.macOS,
          TargetPlatform.iOS,
        ]) {
          final installer = PlatformUpdateInstaller(
            platform: platform,
            methodChannel: const MethodChannel('test/unused_update'),
          );
          expect(await installer.isSupported(), isFalse, reason: platform.name);
          expect(await installer.canRequestPackageInstalls(), isFalse);
          expect(await installer.openInstallPermissionSettings(), isFalse);
          expect(
            (await installer.installApk('/tmp/fake.apk')).status,
            InstallLaunchStatus.unsupported,
          );
        }
      },
    );
  });
}
