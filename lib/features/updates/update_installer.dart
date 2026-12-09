import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../core/log/ring_log.dart';
import 'update_validation.dart';
import 'windows_updater.dart';

/// Outcome of asking the native platform installer to open a verified APK.
enum InstallLaunchStatus {
  launched,
  permissionRequired,
  unsupported,
  invalidFile,
  packageMismatch,
  downgrade,
  noInstallerActivity,
  failed,
}

/// Result returned by [UpdateInstaller.installApk].
@immutable
class InstallLaunchResult {
  const InstallLaunchResult(this.status, {this.message});

  final InstallLaunchStatus status;
  final String? message;

  @override
  bool operator ==(Object other) =>
      other is InstallLaunchResult &&
      other.status == status &&
      other.message == message;

  @override
  int get hashCode => Object.hash(status, message);

  @override
  String toString() => message == null
      ? 'InstallLaunchResult($status)'
      : 'InstallLaunchResult($status: $message)';
}

/// Platform abstraction for launching the Android system package installer and
/// checking/opening the "Install unknown apps" permission screen.
abstract interface class UpdateInstaller {
  /// Whether this platform supports native APK installation.
  Future<bool> isSupported();

  /// Whether Android currently allows this app to launch package installs.
  Future<bool> canRequestPackageInstalls();

  /// Opens Android's "Install unknown apps" settings screen for this app.
  Future<bool> openInstallPermissionSettings();

  /// Hands a verified APK inside `<cacheDir>/updates/` to the Android system
  /// package installer (the user always confirms in the system prompt); on
  /// Windows, installs the verified zip and restarts the app.
  Future<InstallLaunchResult> installApk(String filePath);

  /// Opens an official release page or file in the browser (the manual
  /// way when installing here is not possible).
  Future<bool> openReleasePage(Uri url);
}

/// Native [MethodChannel] implementation backed by Android `MainActivity`.
///
/// Gracefully reports unsupported on non-Android platforms (Windows, Linux,
/// macOS, iOS, web) without throwing.
class PlatformUpdateInstaller implements UpdateInstaller {
  PlatformUpdateInstaller({
    this.platform,
    this.methodChannel = channel,
    this.web = kIsWeb,
    WindowsUpdateApplier? windows,
    RingLog? log,
  }) : _log = log ?? RingLog.instance,
       _windowsApplier = windows;

  static const channel = MethodChannel('app/update');

  final TargetPlatform? platform;
  final MethodChannel methodChannel;
  final bool web;
  final RingLog _log;
  WindowsUpdateApplier? _windowsApplier;

  bool get _isAndroid =>
      !web && (platform ?? defaultTargetPlatform) == TargetPlatform.android;

  bool get _isWindows =>
      !web && (platform ?? defaultTargetPlatform) == TargetPlatform.windows;

  WindowsUpdateApplier get _windows =>
      _windowsApplier ??= WindowsUpdateApplier(log: _log);

  @override
  Future<bool> openReleasePage(Uri url) async {
    if (!isTrustedReleasePageUri(url)) return false;
    if (_isWindows) {
      try {
        await Process.start('explorer.exe', [url.toString()]);
        return true;
      } on Object {
        return false;
      }
    }
    if (!_isAndroid) return false;
    try {
      return (await methodChannel.invokeMethod<bool>('openReleasePage', {
            'url': url.toString(),
          })) ??
          false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  @override
  Future<bool> isSupported() async {
    if (_isWindows) return _windows.isSupported();
    if (!_isAndroid) return false;
    try {
      return (await methodChannel.invokeMethod<bool>('isSupported')) ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException catch (e) {
      _log.warn('Update installer check failed: ${e.code} ${e.message}');
      return false;
    }
  }

  @override
  Future<bool> canRequestPackageInstalls() async {
    if (_isWindows) return true;
    if (!_isAndroid) return false;
    try {
      return (await methodChannel.invokeMethod<bool>(
            'canRequestPackageInstalls',
          )) ??
          false;
    } on MissingPluginException {
      return false;
    } on PlatformException catch (e) {
      _log.warn('Install permission check failed: ${e.code} ${e.message}');
      return false;
    }
  }

  @override
  Future<bool> openInstallPermissionSettings() async {
    if (!_isAndroid) return false;
    try {
      return (await methodChannel.invokeMethod<bool>(
            'openInstallPermissionSettings',
          )) ??
          false;
    } on MissingPluginException {
      return false;
    } on PlatformException catch (e) {
      _log.warn(
        'Opening install permission settings failed: ${e.code} ${e.message}',
      );
      return false;
    }
  }

  @override
  Future<InstallLaunchResult> installApk(String filePath) async {
    if (_isWindows) return _windows.apply(filePath);
    if (!_isAndroid) {
      return const InstallLaunchResult(InstallLaunchStatus.unsupported);
    }
    try {
      final raw = await methodChannel.invokeMapMethod<Object?, Object?>(
        'installApk',
        <String, Object?>{'path': filePath},
      );
      if (raw == null) {
        return const InstallLaunchResult(InstallLaunchStatus.failed);
      }
      final statusName = raw['status'] as String?;
      final message = raw['message'] as String?;
      final status = switch (statusName) {
        'launched' => InstallLaunchStatus.launched,
        'permissionRequired' => InstallLaunchStatus.permissionRequired,
        'unsupported' => InstallLaunchStatus.unsupported,
        'invalidFile' => InstallLaunchStatus.invalidFile,
        'packageMismatch' => InstallLaunchStatus.packageMismatch,
        'downgrade' => InstallLaunchStatus.downgrade,
        'noInstallerActivity' => InstallLaunchStatus.noInstallerActivity,
        _ => InstallLaunchStatus.failed,
      };
      return InstallLaunchResult(status, message: message);
    } on MissingPluginException {
      return const InstallLaunchResult(InstallLaunchStatus.unsupported);
    } on PlatformException catch (e) {
      _log.warn('Opening APK installer failed: ${e.code} ${e.message}');
      return InstallLaunchResult(
        InstallLaunchStatus.failed,
        message: e.message ?? e.code,
      );
    }
  }
}
