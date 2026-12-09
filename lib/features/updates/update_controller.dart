import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import 'update_installer.dart';
import 'update_models.dart';
import 'update_service.dart';
import 'update_validation.dart';

/// Service that talks to GitHub Releases and stages verified APKs in cache.
final updateServiceProvider = Provider<UpdateService>((ref) {
  final service = UpdateService(log: ref.watch(ringLogProvider));
  ref.onDispose(service.dispose);
  return service;
}, name: 'updateServiceProvider');

/// Native platform installer bridge (gracefully unsupported outside Android).
final updateInstallerProvider = Provider<UpdateInstaller>(
  (ref) => PlatformUpdateInstaller(
    platform: ref.watch(targetPlatformProvider),
    log: ref.watch(ringLogProvider),
  ),
  name: 'updateInstallerProvider',
);

/// Reads the installed app's semantic version and build number.
final installedAppVersionProvider = Provider<InstalledVersionReader>((ref) {
  final log = ref.watch(ringLogProvider);
  return () => readInstalledAppVersion(log: log);
}, name: 'installedAppVersionProvider');

/// State machine driving the Settings "Check for updates" flow.
final updateControllerProvider =
    NotifierProvider<UpdateController, UpdateState>(
      UpdateController.new,
      name: 'updateControllerProvider',
    );

/// Coordinates checking GitHub Releases, downloading and SHA-256-verifying the
/// official Android APK, handling Android's "Install unknown apps" permission
/// return flow, and opening the system installer only upon explicit user
/// confirmation.
class UpdateController extends Notifier<UpdateState> {
  CancelToken? _activeCancelToken;
  int _operationId = 0;

  @override
  UpdateState build() {
    ref.onDispose(() {
      _cancelActiveToken();
    });
    return const UpdateState();
  }

  void _cancelActiveToken() {
    final token = _activeCancelToken;
    _activeCancelToken = null;
    if (token != null && !token.isCancelled) {
      token.cancel('cancelled');
    }
  }

  /// Checks `HadiTAG7/IPTV-APP` latest official release and compares it against
  /// the installed version/build.
  Future<void> checkForUpdates() async {
    _cancelActiveToken();
    final opId = ++_operationId;
    final token = CancelToken();
    _activeCancelToken = token;

    final service = ref.read(updateServiceProvider);
    final installer = ref.read(updateInstallerProvider);
    final readInstalled = ref.read(installedAppVersionProvider);
    final platform = ref.read(targetPlatformProvider);
    final caps = ref.read(deviceCapsProvider);
    final log = ref.read(ringLogProvider);

    state = UpdateState(
      phase: UpdatePhase.checking,
      installedVersion: state.installedVersion,
    );

    try {
      final installed = await readInstalled();
      if (!ref.mounted || opId != _operationId) return;

      final release = await service.fetchLatestRelease(cancelToken: token);
      if (!ref.mounted || opId != _operationId) return;
      _activeCancelToken = null;

      if (installed != null && !release.version.isNewerThan(installed)) {
        state = UpdateState(
          phase: UpdatePhase.upToDate,
          installedVersion: installed,
          release: release,
        );
        return;
      }

      if (platform == TargetPlatform.android) {
        final installerSupported = await installer.isSupported();
        if (!ref.mounted || opId != _operationId) return;

        final apk = selectAndroidApkAsset(
          release.assets,
          supportedAbis: caps.supportedAbis,
        );
        final checksums = selectChecksumAsset(release.assets);
        final canSelfUpdate =
            installerSupported && apk != null && checksums != null;

        state = UpdateState(
          phase: UpdatePhase.available,
          installedVersion: installed,
          release: release,
          selectedAsset: apk,
          checksumAsset: checksums,
          canSelfUpdate: canSelfUpdate,
        );
        return;
      }

      // Windows installs the verified zip and restarts; other platforms
      // show the release only.
      final windowsAsset = selectWindowsAsset(release.assets);
      final checksums = selectChecksumAsset(release.assets);
      final windowsSupported =
          platform == TargetPlatform.windows && await installer.isSupported();
      if (!ref.mounted || opId != _operationId) return;
      state = UpdateState(
        phase: UpdatePhase.available,
        installedVersion: installed,
        release: release,
        selectedAsset: windowsAsset,
        checksumAsset: checksums,
        canSelfUpdate:
            windowsSupported && windowsAsset != null && checksums != null,
      );
    } on DioException catch (e) {
      if (!ref.mounted || opId != _operationId) return;
      _activeCancelToken = null;
      if (e.type == DioExceptionType.cancel) {
        state = UpdateState(
          phase: UpdatePhase.idle,
          installedVersion: state.installedVersion,
        );
        return;
      }
      log.warn('Update check failed: ${e.message ?? e.type.name}');
      state = UpdateState(
        phase: UpdatePhase.failed,
        installedVersion: state.installedVersion,
        failureKind: UpdateFailureKind.network,
        failureDetail: e.message ?? e.type.name,
      );
    } on UpdateException catch (e) {
      if (!ref.mounted || opId != _operationId) return;
      _activeCancelToken = null;
      log.warn('Update check failed (${e.kind.name}): ${e.detail ?? ''}');
      state = UpdateState(
        phase: UpdatePhase.failed,
        installedVersion: state.installedVersion,
        failureKind: e.kind,
        failureDetail: e.detail,
      );
    } on Object catch (e) {
      if (!ref.mounted || opId != _operationId) return;
      _activeCancelToken = null;
      log.error('Unexpected update check error', e);
      state = UpdateState(
        phase: UpdatePhase.failed,
        installedVersion: state.installedVersion,
        failureKind: UpdateFailureKind.network,
        failureDetail: '$e',
      );
    }
  }

  /// Downloads `SHA256SUMS.txt` first, verifies an exact entry exists for the
  /// selected official APK, downloads the APK with progress updates, and
  /// validates its SHA-256 digest.
  ///
  /// Transitions to [UpdatePhase.readyToInstall] and waits for explicit user
  /// confirmation ([confirmAndInstall]); never auto-installs.
  Future<void> downloadUpdate() async {
    final current = state;
    final release = current.release;
    if (release == null) return;
    if (current.phase != UpdatePhase.available &&
        current.phase != UpdatePhase.failed) {
      return;
    }

    final platform = ref.read(targetPlatformProvider);
    final installer = ref.read(updateInstallerProvider);
    final service = ref.read(updateServiceProvider);
    final log = ref.read(ringLogProvider);

    final selfUpdating =
        platform == TargetPlatform.android ||
        platform == TargetPlatform.windows;
    if (!selfUpdating || !await installer.isSupported()) {
      state = UpdateState(
        phase: UpdatePhase.failed,
        installedVersion: current.installedVersion,
        release: release,
        selectedAsset: current.selectedAsset,
        checksumAsset: current.checksumAsset,
        canSelfUpdate: false,
        failureKind: UpdateFailureKind.installUnsupported,
      );
      return;
    }

    final apk = current.selectedAsset;
    final packageSuffix = platform == TargetPlatform.windows ? '.zip' : '.apk';
    if (apk == null || !apk.name.endsWith(packageSuffix)) {
      state = UpdateState(
        phase: UpdatePhase.failed,
        installedVersion: current.installedVersion,
        release: release,
        checksumAsset: current.checksumAsset,
        canSelfUpdate: false,
        failureKind: UpdateFailureKind.noCompatibleAsset,
      );
      return;
    }

    final checksumAsset = current.checksumAsset;
    if (checksumAsset == null) {
      state = UpdateState(
        phase: UpdatePhase.failed,
        installedVersion: current.installedVersion,
        release: release,
        selectedAsset: apk,
        canSelfUpdate: false,
        failureKind: UpdateFailureKind.checksumMissing,
      );
      return;
    }

    _cancelActiveToken();
    final opId = ++_operationId;
    final token = CancelToken();
    _activeCancelToken = token;

    state = UpdateState(
      phase: UpdatePhase.downloading,
      installedVersion: current.installedVersion,
      release: release,
      selectedAsset: apk,
      checksumAsset: checksumAsset,
      canSelfUpdate: true,
      receivedBytes: 0,
      totalBytes: apk.size > 0 ? apk.size : 0,
    );

    try {
      // Fetch and validate SHA256SUMS.txt BEFORE downloading the APK so
      // missing or malformed checksums fail fast without wasting bandwidth.
      final sums = await service.fetchChecksums(
        checksumAsset,
        cancelToken: token,
      );
      if (!ref.mounted || opId != _operationId) return;

      final expectedSha256 = requireChecksumForFilename(sums, apk.name);

      final verified = await service.downloadAndVerifyApk(
        asset: apk,
        expectedSha256: expectedSha256,
        cancelToken: token,
        onProgress: (received, total) {
          if (!ref.mounted || opId != _operationId) return;
          final effectiveTotal = total > 0 ? total : apk.size;
          final nextPhase = effectiveTotal > 0 && received >= effectiveTotal
              ? UpdatePhase.verifying
              : UpdatePhase.downloading;
          state = UpdateState(
            phase: nextPhase,
            installedVersion: current.installedVersion,
            release: release,
            selectedAsset: apk,
            checksumAsset: checksumAsset,
            canSelfUpdate: true,
            receivedBytes: received,
            totalBytes: effectiveTotal,
          );
        },
      );
      if (!ref.mounted || opId != _operationId) return;
      _activeCancelToken = null;

      // Always stop at readyToInstall and wait for explicit user confirmation.
      state = UpdateState(
        phase: UpdatePhase.readyToInstall,
        installedVersion: current.installedVersion,
        release: release,
        selectedAsset: apk,
        checksumAsset: checksumAsset,
        canSelfUpdate: true,
        receivedBytes: verified.bytes,
        totalBytes: verified.bytes,
        apkPath: verified.apkPath,
        verifiedSha256: verified.sha256Hex,
      );
    } on DioException catch (e) {
      if (!ref.mounted || opId != _operationId) return;
      _activeCancelToken = null;
      if (e.type == DioExceptionType.cancel) {
        state = UpdateState(
          phase: UpdatePhase.available,
          installedVersion: current.installedVersion,
          release: release,
          selectedAsset: apk,
          checksumAsset: checksumAsset,
          canSelfUpdate: true,
          wasCancelled: true,
        );
        return;
      }
      log.warn('Update download failed: ${e.message ?? e.type.name}');
      state = UpdateState(
        phase: UpdatePhase.failed,
        installedVersion: current.installedVersion,
        release: release,
        selectedAsset: apk,
        checksumAsset: checksumAsset,
        canSelfUpdate: true,
        failureKind: UpdateFailureKind.network,
        failureDetail: e.message ?? e.type.name,
      );
    } on UpdateException catch (e) {
      if (!ref.mounted || opId != _operationId) return;
      _activeCancelToken = null;
      log.warn('Update download failed (${e.kind.name}): ${e.detail ?? ''}');
      state = UpdateState(
        phase: UpdatePhase.failed,
        installedVersion: current.installedVersion,
        release: release,
        selectedAsset: apk,
        checksumAsset: checksumAsset,
        canSelfUpdate: true,
        failureKind: e.kind,
        failureDetail: e.detail,
      );
    } on Object catch (e) {
      if (!ref.mounted || opId != _operationId) return;
      _activeCancelToken = null;
      log.error('Unexpected update download error', e);
      state = UpdateState(
        phase: UpdatePhase.failed,
        installedVersion: current.installedVersion,
        release: release,
        selectedAsset: apk,
        checksumAsset: checksumAsset,
        canSelfUpdate: true,
        failureKind: UpdateFailureKind.network,
        failureDetail: '$e',
      );
    }
  }

  /// Cancels an active release check or APK download.
  void cancelDownload() {
    final current = state;
    _operationId++;
    _cancelActiveToken();
    if (current.phase == UpdatePhase.downloading ||
        current.phase == UpdatePhase.verifying) {
      state = UpdateState(
        phase: UpdatePhase.available,
        installedVersion: current.installedVersion,
        release: current.release,
        selectedAsset: current.selectedAsset,
        checksumAsset: current.checksumAsset,
        canSelfUpdate: current.canSelfUpdate,
        wasCancelled: true,
      );
    } else if (current.phase == UpdatePhase.checking) {
      state = UpdateState(
        phase: UpdatePhase.idle,
        installedVersion: current.installedVersion,
      );
    }
  }

  /// Called only when the user explicitly confirms installing a verified APK.
  Future<void> confirmAndInstall() async {
    final current = state;
    final apkPath = current.apkPath;
    if (apkPath == null || apkPath.isEmpty) return;
    if (current.phase != UpdatePhase.readyToInstall &&
        current.phase != UpdatePhase.permissionRequired &&
        current.phase != UpdatePhase.installerOpened) {
      return;
    }

    final platform = ref.read(targetPlatformProvider);
    final installer = ref.read(updateInstallerProvider);
    final log = ref.read(ringLogProvider);
    final opId = ++_operationId;

    if (platform != TargetPlatform.android &&
        platform != TargetPlatform.windows) {
      state = UpdateState(
        phase: UpdatePhase.failed,
        installedVersion: current.installedVersion,
        release: current.release,
        selectedAsset: current.selectedAsset,
        checksumAsset: current.checksumAsset,
        canSelfUpdate: false,
        failureKind: UpdateFailureKind.installUnsupported,
      );
      return;
    }

    final allowed = await installer.canRequestPackageInstalls();
    if (!ref.mounted || opId != _operationId) return;
    if (!allowed) {
      state = UpdateState(
        phase: UpdatePhase.permissionRequired,
        installedVersion: current.installedVersion,
        release: current.release,
        selectedAsset: current.selectedAsset,
        checksumAsset: current.checksumAsset,
        canSelfUpdate: true,
        receivedBytes: current.receivedBytes,
        totalBytes: current.totalBytes,
        apkPath: apkPath,
        verifiedSha256: current.verifiedSha256,
      );
      return;
    }

    state = UpdateState(
      phase: UpdatePhase.launchingInstaller,
      installedVersion: current.installedVersion,
      release: current.release,
      selectedAsset: current.selectedAsset,
      checksumAsset: current.checksumAsset,
      canSelfUpdate: true,
      receivedBytes: current.receivedBytes,
      totalBytes: current.totalBytes,
      apkPath: apkPath,
      verifiedSha256: current.verifiedSha256,
    );

    final result = await installer.installApk(apkPath);
    if (!ref.mounted || opId != _operationId) return;

    switch (result.status) {
      case InstallLaunchStatus.launched:
        state = UpdateState(
          phase: UpdatePhase.installerOpened,
          installedVersion: current.installedVersion,
          release: current.release,
          selectedAsset: current.selectedAsset,
          checksumAsset: current.checksumAsset,
          canSelfUpdate: true,
          receivedBytes: current.receivedBytes,
          totalBytes: current.totalBytes,
          apkPath: apkPath,
          verifiedSha256: current.verifiedSha256,
        );
      case InstallLaunchStatus.permissionRequired:
        state = UpdateState(
          phase: UpdatePhase.permissionRequired,
          installedVersion: current.installedVersion,
          release: current.release,
          selectedAsset: current.selectedAsset,
          checksumAsset: current.checksumAsset,
          canSelfUpdate: true,
          receivedBytes: current.receivedBytes,
          totalBytes: current.totalBytes,
          apkPath: apkPath,
          verifiedSha256: current.verifiedSha256,
        );
      case InstallLaunchStatus.packageMismatch:
        log.warn('Rejected APK package mismatch: ${result.message ?? ''}');
        state = _installFailure(
          current,
          UpdateFailureKind.installPackageMismatch,
          result.message,
        );
      case InstallLaunchStatus.downgrade:
        log.warn('Rejected APK downgrade: ${result.message ?? ''}');
        state = _installFailure(
          current,
          UpdateFailureKind.installDowngrade,
          result.message,
        );
      case InstallLaunchStatus.unsupported:
        state = _installFailure(
          current,
          UpdateFailureKind.installUnsupported,
          result.message,
        );
      case InstallLaunchStatus.invalidFile:
      case InstallLaunchStatus.noInstallerActivity:
      case InstallLaunchStatus.failed:
        log.warn(
          'Installer launch failed (${result.status.name}): '
          '${result.message ?? ''}',
        );
        state = _installFailure(
          current,
          UpdateFailureKind.installFailed,
          result.message,
        );
    }
  }

  /// Opens Android's "Install unknown apps" settings screen for this package.
  Future<void> openInstallPermissionSettings() async {
    final current = state;
    if (current.phase != UpdatePhase.permissionRequired) return;
    final opId = ++_operationId;
    final opened = await ref
        .read(updateInstallerProvider)
        .openInstallPermissionSettings();
    if (!ref.mounted || opId != _operationId) return;
    if (state.phase != UpdatePhase.permissionRequired) return;
    state = UpdateState(
      phase: UpdatePhase.permissionRequired,
      installedVersion: current.installedVersion,
      release: current.release,
      selectedAsset: current.selectedAsset,
      checksumAsset: current.checksumAsset,
      canSelfUpdate: current.canSelfUpdate,
      receivedBytes: current.receivedBytes,
      totalBytes: current.totalBytes,
      apkPath: current.apkPath,
      verifiedSha256: current.verifiedSha256,
      permissionSettingsOpened: opened,
      permissionSettingsUnavailable: !opened,
    );
  }

  /// Opens the release in the browser (when installing here is not
  /// possible).
  Future<bool> openReleasePage() {
    final release = state.release;
    final page = release?.htmlUrl ?? Uri.parse(kLatestReleaseWebUrl);
    return ref.read(updateInstallerProvider).openReleasePage(page);
  }

  /// Re-checks Android's install-unknown-apps permission when the app resumes
  /// from system Settings.
  ///
  /// When granted, transitions back to [UpdatePhase.readyToInstall] so the
  /// user can explicitly confirm installation (never auto-installs).
  Future<void> onAppResumed() async {
    final current = state;
    if (current.phase != UpdatePhase.permissionRequired ||
        current.apkPath == null) {
      return;
    }
    final opId = ++_operationId;
    final allowed = await ref
        .read(updateInstallerProvider)
        .canRequestPackageInstalls();
    if (!ref.mounted || opId != _operationId) return;
    if (state.phase != UpdatePhase.permissionRequired) return;
    if (allowed) {
      state = UpdateState(
        phase: UpdatePhase.readyToInstall,
        installedVersion: current.installedVersion,
        release: current.release,
        selectedAsset: current.selectedAsset,
        checksumAsset: current.checksumAsset,
        canSelfUpdate: true,
        receivedBytes: current.receivedBytes,
        totalBytes: current.totalBytes,
        apkPath: current.apkPath,
        verifiedSha256: current.verifiedSha256,
        permissionGrantedOnReturn: true,
      );
    }
  }

  static UpdateState _installFailure(
    UpdateState current,
    UpdateFailureKind kind,
    String? detail,
  ) => UpdateState(
    phase: UpdatePhase.failed,
    installedVersion: current.installedVersion,
    release: current.release,
    selectedAsset: current.selectedAsset,
    checksumAsset: current.checksumAsset,
    canSelfUpdate: current.canSelfUpdate,
    failureKind: kind,
    failureDetail: detail,
  );
}
