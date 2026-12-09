import 'package:flutter/foundation.dart';

/// Official GitHub repository owner for app releases.
const kUpdateRepoOwner = 'HadiTAG7';

/// Official GitHub repository name for app releases.
const kUpdateRepoName = 'IPTV-APP';

/// Official GitHub REST API endpoint for the latest published non-prerelease.
const kLatestReleaseApiUrl =
    'https://api.github.com/repos/$kUpdateRepoOwner/$kUpdateRepoName/releases/latest';

/// Official GitHub web page for the latest release.
const kLatestReleaseWebUrl =
    'https://github.com/$kUpdateRepoOwner/$kUpdateRepoName/releases/latest';

/// Safe default Android APK asset produced by CI (`build.yml`).
const kUniversalApkName = 'iptv-player-universal.apk';

/// Official ARM64 split APK asset produced by CI (`build.yml`).
const kArm64ApkName = 'iptv-player-arm64-v8a.apk';

/// Official ARMv7 split APK asset produced by CI (`build.yml`).
const kArmv7ApkName = 'iptv-player-armeabi-v7a.apk';

/// Official Windows portable zip asset produced by CI (`build.yml`).
const kWindowsZipName = 'iptv-player-windows-x64.zip';

/// Primary checksums asset produced by CI (`build.yml`).
const kChecksumAssetName = 'SHA256SUMS.txt';

/// Fallback checksums filename if a release omits `.txt`.
const kChecksumAssetFallbackName = 'SHA256SUMS';

/// Maximum bytes accepted for the GitHub release JSON response (1 MiB).
const kMaxMetadataBytes = 1 * 1024 * 1024;

/// Maximum bytes accepted for `SHA256SUMS.txt` (64 KiB).
const kMaxChecksumBytes = 64 * 1024;

/// Maximum bytes accepted for a downloaded APK (120 MiB; CI enforces <= 90 MB).
const kMaxApkBytes = 120 * 1024 * 1024;

/// Maximum number of validated HTTPS redirect hops followed per request.
const kMaxUpdateRedirects = 5;

/// Connect timeout for release metadata and downloads.
const kUpdateConnectTimeout = Duration(seconds: 15);

/// Per-chunk receive timeout for release metadata and checksums.
const kMetadataReceiveTimeout = Duration(seconds: 20);

/// Overall deadline for fetching release metadata or checksums.
const kMetadataTotalTimeout = Duration(seconds: 30);

/// Per-chunk idle timeout while streaming an APK download.
const kApkReceiveTimeout = Duration(seconds: 30);

/// Overall deadline for downloading an APK.
const kApkTotalTimeout = Duration(minutes: 10);

/// Parsed semantic version with optional integer build number (`versionCode`).
///
/// Realistic comparison with CI releases:
/// * CI tags look like `v0.2.0` (no `+buildNumber`), while installed Android
///   builds report `version = 0.1.0` and `buildNumber = <github.run_number>`
///   (and non-tag CI builds report `0.0.0-dev`).
/// * Core SemVer (`major.minor.patch` and prerelease precedence) is compared
///   first.
/// * When both versions carry positive integer build numbers and the candidate
///   has a lower build number, it is never treated as an update (Android
///   rejects versionCode downgrades).
/// * When core SemVer is equal, an update is available only if both carry a
///   build number and the candidate's build number is strictly higher.
@immutable
class AppVersion implements Comparable<AppVersion> {
  const AppVersion({
    required this.major,
    required this.minor,
    required this.patch,
    this.prerelease = const [],
    this.buildNumber,
    required this.raw,
  });

  static final _semverPattern = RegExp(
    r'^[vV]?(\d+)\.(\d+)(?:\.(\d+))?(?:\.(\d+))?(?:-([0-9A-Za-z.-]+))?(?:\+([0-9A-Za-z.-]+))?$',
  );

  static final _strictTagPattern = RegExp(
    r'^[vV]?(\d+)\.(\d+)\.(\d+)(?:-([0-9A-Za-z.-]+))?(?:\+([0-9A-Za-z.-]+))?$',
  );

  static final _numericOnly = RegExp(r'^\d+$');

  /// Parses an installed or release version string.
  ///
  /// When [strictTag] is true (used for GitHub release tags), requires three
  /// numeric parts (`major.minor.patch`) and non-empty prerelease identifiers.
  static AppVersion? tryParse(
    String raw, {
    String? buildNumber,
    bool strictTag = false,
  }) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    final match = (strictTag ? _strictTagPattern : _semverPattern).firstMatch(
      trimmed,
    );
    if (match == null) return null;

    final major = int.tryParse(match.group(1)!);
    final minor = int.tryParse(match.group(2)!);
    final patch = strictTag
        ? int.tryParse(match.group(3)!)
        : (match.group(3) == null ? 0 : int.tryParse(match.group(3)!));
    if (major == null || minor == null || patch == null) return null;

    final preRaw = strictTag ? match.group(4) : match.group(5);
    final buildRaw = strictTag ? match.group(5) : match.group(6);

    final prerelease = <String>[];
    if (preRaw != null) {
      final parts = preRaw.split('.');
      if (parts.any((p) => p.isEmpty)) return null;
      prerelease.addAll(parts);
    }

    int? parsedBuild;
    if (buildNumber != null && buildNumber.trim().isNotEmpty) {
      parsedBuild = int.tryParse(buildNumber.trim());
    }
    if (parsedBuild == null && buildRaw != null && buildRaw.isNotEmpty) {
      parsedBuild = int.tryParse(buildRaw);
    }
    if (parsedBuild != null && parsedBuild <= 0) {
      parsedBuild = null;
    }

    return AppVersion(
      major: major,
      minor: minor,
      patch: patch,
      prerelease: List<String>.unmodifiable(prerelease),
      buildNumber: parsedBuild,
      raw: trimmed,
    );
  }

  final int major;
  final int minor;
  final int patch;
  final List<String> prerelease;
  final int? buildNumber;
  final String raw;

  bool get isPrerelease => prerelease.isNotEmpty;

  /// Canonical SemVer string without leading `v`, e.g. `0.2.0` or `0.2.0-beta.1`.
  String get canonical {
    final core = '$major.$minor.$patch';
    return prerelease.isEmpty ? core : '$core-${prerelease.join('.')}';
  }

  /// Human-readable label, e.g. `0.2.0` or `0.1.0 (45)`.
  String get displayLabel =>
      buildNumber == null ? canonical : '$canonical ($buildNumber)';

  /// Compares SemVer precedence (`major.minor.patch` + prerelease) only.
  int compareSemverTo(AppVersion other) {
    final byMajor = major.compareTo(other.major);
    if (byMajor != 0) return byMajor;
    final byMinor = minor.compareTo(other.minor);
    if (byMinor != 0) return byMinor;
    final byPatch = patch.compareTo(other.patch);
    if (byPatch != 0) return byPatch;

    if (prerelease.isEmpty && other.prerelease.isEmpty) return 0;
    if (prerelease.isEmpty) return 1;
    if (other.prerelease.isEmpty) return -1;

    final len = prerelease.length < other.prerelease.length
        ? prerelease.length
        : other.prerelease.length;
    for (var i = 0; i < len; i++) {
      final a = prerelease[i];
      final b = other.prerelease[i];
      if (a == b) continue;
      final aNum = _numericOnly.hasMatch(a);
      final bNum = _numericOnly.hasMatch(b);
      if (aNum && bNum) {
        final cmp = int.parse(a).compareTo(int.parse(b));
        if (cmp != 0) return cmp;
      } else if (aNum != bNum) {
        // SemVer 2.0.0: numeric identifiers always have lower precedence.
        return aNum ? -1 : 1;
      } else {
        final cmp = a.compareTo(b);
        if (cmp != 0) return cmp;
      }
    }
    return prerelease.length.compareTo(other.prerelease.length);
  }

  /// Whether this release version should be offered as an update over [installed].
  bool isNewerThan(AppVersion installed) {
    final myBuild = buildNumber;
    final installedBuild = installed.buildNumber;
    if (myBuild != null && installedBuild != null && myBuild < installedBuild) {
      // Never offer a versionCode downgrade even if SemVer appears higher.
      return false;
    }
    final semverCmp = compareSemverTo(installed);
    if (semverCmp != 0) return semverCmp > 0;
    if (myBuild != null && installedBuild != null) {
      return myBuild > installedBuild;
    }
    return false;
  }

  @override
  int compareTo(AppVersion other) {
    final semverCmp = compareSemverTo(other);
    if (semverCmp != 0) return semverCmp;
    final a = buildNumber;
    final b = other.buildNumber;
    if (a != null && b != null) return a.compareTo(b);
    return 0;
  }

  @override
  bool operator ==(Object other) =>
      other is AppVersion &&
      other.major == major &&
      other.minor == minor &&
      other.patch == patch &&
      listEquals(other.prerelease, prerelease) &&
      other.buildNumber == buildNumber;

  @override
  int get hashCode =>
      Object.hash(major, minor, patch, Object.hashAll(prerelease), buildNumber);

  @override
  String toString() => 'AppVersion($displayLabel)';
}

/// One downloadable file attached to a GitHub release.
@immutable
class ReleaseAsset {
  const ReleaseAsset({
    required this.name,
    required this.downloadUrl,
    required this.size,
    this.contentType,
  });

  final String name;
  final Uri downloadUrl;
  final int size;
  final String? contentType;

  @override
  bool operator ==(Object other) =>
      other is ReleaseAsset &&
      other.name == name &&
      other.downloadUrl == downloadUrl &&
      other.size == size &&
      other.contentType == contentType;

  @override
  int get hashCode => Object.hash(name, downloadUrl, size, contentType);

  @override
  String toString() => 'ReleaseAsset($name, $size bytes)';
}

/// Parsed official GitHub release metadata.
@immutable
class UpdateRelease {
  const UpdateRelease({
    required this.tagName,
    required this.version,
    required this.name,
    required this.body,
    required this.htmlUrl,
    required this.assets,
    this.publishedAt,
  });

  /// Parses the JSON object from `GET /repos/HadiTAG7/IPTV-APP/releases/latest`.
  ///
  /// Rejects drafts, prereleases, missing/invalid SemVer tags, and malformed
  /// payloads.
  factory UpdateRelease.fromGitHubJson(Map<String, Object?> json) {
    final draft = json['draft'] == true;
    final prerelease = json['prerelease'] == true;
    if (draft || prerelease) {
      throw const UpdateException(
        UpdateFailureKind.invalidRelease,
        'Only published non-prerelease releases are supported.',
      );
    }

    final tagRaw = json['tag_name'];
    if (tagRaw is! String || tagRaw.trim().isEmpty) {
      throw const UpdateException(
        UpdateFailureKind.invalidRelease,
        'Release tag_name is missing.',
      );
    }
    final tagName = tagRaw.trim();
    final version = AppVersion.tryParse(tagName, strictTag: true);
    if (version == null || version.isPrerelease) {
      throw UpdateException(
        UpdateFailureKind.invalidRelease,
        'Release tag "$tagName" is not a stable semantic version.',
      );
    }

    final nameRaw = json['name'];
    final name = nameRaw is String && nameRaw.trim().isNotEmpty
        ? nameRaw.trim()
        : tagName;
    final bodyRaw = json['body'];
    final body = bodyRaw is String ? bodyRaw.trim() : '';

    final htmlRaw = json['html_url'];
    final parsedHtml = htmlRaw is String ? Uri.tryParse(htmlRaw.trim()) : null;
    final htmlUrl =
        parsedHtml != null &&
            parsedHtml.scheme.toLowerCase() == 'https' &&
            parsedHtml.host.toLowerCase() == 'github.com' &&
            parsedHtml.path.startsWith(
              '/$kUpdateRepoOwner/$kUpdateRepoName/releases/',
            )
        ? parsedHtml
        : Uri.parse(kLatestReleaseWebUrl);

    final publishedRaw = json['published_at'];
    final publishedAt = publishedRaw is String
        ? DateTime.tryParse(publishedRaw)
        : null;

    final rawAssets = json['assets'];
    if (rawAssets is! List<Object?>) {
      throw const UpdateException(
        UpdateFailureKind.invalidRelease,
        'Release assets list is missing.',
      );
    }

    final assets = <ReleaseAsset>[];
    for (final entry in rawAssets) {
      if (entry is! Map<Object?, Object?>) continue;
      final assetName = entry['name'];
      final urlRaw = entry['browser_download_url'];
      final sizeRaw = entry['size'];
      final contentTypeRaw = entry['content_type'];
      if (assetName is! String || assetName.trim().isEmpty) continue;
      if (urlRaw is! String || urlRaw.trim().isEmpty) continue;
      final uri = Uri.tryParse(urlRaw.trim());
      if (uri == null) continue;
      final size = sizeRaw is int
          ? sizeRaw
          : sizeRaw is num
          ? sizeRaw.toInt()
          : 0;
      assets.add(
        ReleaseAsset(
          name: assetName.trim(),
          downloadUrl: uri,
          size: size,
          contentType: contentTypeRaw is String ? contentTypeRaw : null,
        ),
      );
    }

    return UpdateRelease(
      tagName: tagName,
      version: version,
      name: name,
      body: body,
      htmlUrl: htmlUrl,
      assets: List<ReleaseAsset>.unmodifiable(assets),
      publishedAt: publishedAt,
    );
  }

  final String tagName;
  final AppVersion version;
  final String name;
  final String body;
  final Uri htmlUrl;
  final List<ReleaseAsset> assets;
  final DateTime? publishedAt;
}

/// Categorized failure reasons for update check, download, verification and
/// installation.
enum UpdateFailureKind {
  network,
  rateLimited,
  invalidRelease,
  untrustedUrl,
  noCompatibleAsset,
  checksumMissing,
  checksumMalformed,
  checksumMismatch,
  sizeLimitExceeded,
  storage,
  installUnsupported,
  installPackageMismatch,
  installDowngrade,
  installFailed,
}

/// Typed exception thrown by the update service and validators.
class UpdateException implements Exception {
  const UpdateException(this.kind, [this.detail]);

  final UpdateFailureKind kind;
  final String? detail;

  @override
  String toString() => detail == null
      ? 'UpdateException($kind)'
      : 'UpdateException($kind: $detail)';
}

/// Lifecycle phase of an in-app update flow.
enum UpdatePhase {
  idle,
  checking,
  upToDate,
  available,
  downloading,
  verifying,
  readyToInstall,
  permissionRequired,
  launchingInstaller,
  installerOpened,
  failed,
}

/// Immutable UI/controller state for the in-app updater.
@immutable
class UpdateState {
  const UpdateState({
    this.phase = UpdatePhase.idle,
    this.installedVersion,
    this.release,
    this.selectedAsset,
    this.checksumAsset,
    this.canSelfUpdate = false,
    this.receivedBytes = 0,
    this.totalBytes = 0,
    this.apkPath,
    this.verifiedSha256,
    this.wasCancelled = false,
    this.permissionSettingsOpened = false,
    this.permissionSettingsUnavailable = false,
    this.permissionGrantedOnReturn = false,
    this.failureKind,
    this.failureDetail,
  });

  final UpdatePhase phase;
  final AppVersion? installedVersion;
  final UpdateRelease? release;
  final ReleaseAsset? selectedAsset;
  final ReleaseAsset? checksumAsset;

  /// True only on Android when the native installer channel is supported and
  /// both a compatible official APK and checksums asset are present.
  final bool canSelfUpdate;

  final int receivedBytes;
  final int totalBytes;
  final String? apkPath;
  final String? verifiedSha256;
  final bool wasCancelled;
  final bool permissionSettingsOpened;
  final bool permissionSettingsUnavailable;
  final bool permissionGrantedOnReturn;
  final UpdateFailureKind? failureKind;
  final String? failureDetail;

  double? get progress {
    if (totalBytes <= 0) return null;
    final ratio = receivedBytes / totalBytes;
    if (ratio < 0) return 0;
    if (ratio > 1) return 1;
    return ratio;
  }

  bool get isBusy =>
      phase == UpdatePhase.checking ||
      phase == UpdatePhase.downloading ||
      phase == UpdatePhase.verifying ||
      phase == UpdatePhase.launchingInstaller;
}
