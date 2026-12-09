import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';

import 'update_models.dart';

/// Exact allowlist of HTTPS hosts permitted during GitHub release asset
/// downloads and redirects.
///
/// Wildcard `*.githubusercontent.com` is intentionally NOT used so user-hosted
/// content hosts like `raw.githubusercontent.com` are never trusted.
const kTrustedUpdateHosts = <String>{
  'github.com',
  'api.github.com',
  'objects.githubusercontent.com',
  'release-assets.githubusercontent.com',
  'github-releases.githubusercontent.com',
};

final _sha256LinePattern = RegExp(r'^([0-9a-fA-F]{64})(?:  | \*)([^\r\n]+)$');
final _safeFilenamePattern = RegExp(r'^[A-Za-z0-9._-]+$');

bool _isStrictHttpsBase(Uri uri) {
  if (uri.scheme.toLowerCase() != 'https') return false;
  if (uri.host.isEmpty) return false;
  if (uri.userInfo.isNotEmpty) return false;
  if (uri.hasPort && uri.port != 443) return false;
  return true;
}

bool _hasPathTraversal(Uri uri) =>
    uri.pathSegments.any((segment) => segment == '..' || segment == '.') ||
    uri.path.contains('\\') ||
    uri.path.contains('..');

/// Whether [uri] is the exact official GitHub latest-release API endpoint.
bool isTrustedReleaseApiUri(Uri uri) {
  if (!_isStrictHttpsBase(uri)) return false;
  if (uri.host.toLowerCase() != 'api.github.com') return false;
  if (_hasPathTraversal(uri)) return false;
  return uri.path ==
      '/repos/$kUpdateRepoOwner/$kUpdateRepoName/releases/latest';
}

/// Whether [uri] is an official release asset download URL under
/// `https://github.com/HadiTAG7/IPTV-APP/releases/download/...`.
bool isTrustedReleaseAssetUri(Uri uri) {
  if (!_isStrictHttpsBase(uri)) return false;
  if (uri.host.toLowerCase() != 'github.com') return false;
  if (_hasPathTraversal(uri)) return false;
  final prefix = '/$kUpdateRepoOwner/$kUpdateRepoName/releases/download/';
  if (!uri.path.startsWith(prefix)) return false;
  return uri.path.length > prefix.length;
}

/// Whether [uri] is an official release page or file of this app (opened
/// in the browser when installing in the app is not possible).
bool isTrustedReleasePageUri(Uri uri) {
  if (!_isStrictHttpsBase(uri)) return false;
  if (uri.host.toLowerCase() != 'github.com') return false;
  if (_hasPathTraversal(uri)) return false;
  return uri.path.startsWith('/$kUpdateRepoOwner/$kUpdateRepoName/releases');
}

/// Whether [uri] is a trusted HTTPS redirect target during release checks or
/// asset downloads.
bool isTrustedRedirectUri(Uri uri) {
  if (!_isStrictHttpsBase(uri)) return false;
  if (_hasPathTraversal(uri)) return false;
  return kTrustedUpdateHosts.contains(uri.host.toLowerCase());
}

/// Selects the official Android APK asset for this device.
///
/// Defaults safely to [kUniversalApkName] (`iptv-player-universal.apk`) when
/// available and compatible with [supportedAbis] (empty [supportedAbis] is
/// treated as unknown and safely selects the universal APK). If the universal
/// APK is absent from the release, falls back to the first matching official
/// split APK (`arm64-v8a` or `armeabi-v7a`).
///
/// Never selects `-compat.apk`, `-debug-signed.apk`, `.zip`, or non-official
/// filenames. Returns null if no compatible official APK exists.
ReleaseAsset? selectAndroidApkAsset(
  List<ReleaseAsset> assets, {
  List<String> supportedAbis = const [],
}) {
  final normalizedAbis = [
    for (final abi in supportedAbis) abi.trim().toLowerCase(),
  ].where((a) => a.isNotEmpty).toList(growable: false);

  final knowsAbis = normalizedAbis.isNotEmpty;
  final supportsArm64 = normalizedAbis.contains('arm64-v8a');
  final supportsArmv7 = normalizedAbis.contains('armeabi-v7a');
  if (knowsAbis && !supportsArm64 && !supportsArmv7) {
    return null;
  }

  ReleaseAsset? byExactName(String name) {
    for (final asset in assets) {
      if (asset.name == name) return asset;
    }
    return null;
  }

  // Universal APK is always the safe default when present.
  final universal = byExactName(kUniversalApkName);
  if (universal != null) return universal;

  // Fallback to matching official split APK in device ABI preference order.
  for (final abi in normalizedAbis) {
    if (abi == 'arm64-v8a') {
      final arm64 = byExactName(kArm64ApkName);
      if (arm64 != null) return arm64;
    } else if (abi == 'armeabi-v7a') {
      final armv7 = byExactName(kArmv7ApkName);
      if (armv7 != null) return armv7;
    }
  }
  return null;
}

/// Selects the official checksums asset (`SHA256SUMS.txt`, or `SHA256SUMS` if
/// absent).
ReleaseAsset? selectChecksumAsset(List<ReleaseAsset> assets) {
  for (final asset in assets) {
    if (asset.name == kChecksumAssetName) return asset;
  }
  for (final asset in assets) {
    if (asset.name == kChecksumAssetFallbackName) return asset;
  }
  return null;
}

/// Selects the official Windows portable archive for informational display.
ReleaseAsset? selectWindowsAsset(List<ReleaseAsset> assets) {
  for (final asset in assets) {
    if (asset.name == kWindowsZipName) return asset;
  }
  return null;
}

/// Validates that [filename] is a single safe basename with no path separators.
bool isSafeAssetFilename(String filename) =>
    filename.isNotEmpty &&
    filename != '.' &&
    filename != '..' &&
    !filename.contains('..') &&
    _safeFilenamePattern.hasMatch(filename);

/// Strictly parses a GNU `sha256sum` file into a map of exact filename to
/// lowercase 64-character hex digest.
///
/// Rejects empty files, malformed lines, unsafe/path-containing filenames, and
/// duplicate filename entries with [UpdateFailureKind.checksumMalformed].
Map<String, String> parseSha256Sums(String content) {
  final result = <String, String>{};
  final lines = content.split(RegExp(r'\r?\n'));
  for (final rawLine in lines) {
    if (rawLine.trim().isEmpty) continue;
    final match = _sha256LinePattern.firstMatch(rawLine);
    if (match == null) {
      throw const UpdateException(
        UpdateFailureKind.checksumMalformed,
        'SHA256SUMS contains a malformed line.',
      );
    }
    final digest = match.group(1)!.toLowerCase();
    final filename = match.group(2)!;
    if (!isSafeAssetFilename(filename)) {
      throw const UpdateException(
        UpdateFailureKind.checksumMalformed,
        'SHA256SUMS contains an invalid filename.',
      );
    }
    if (result.containsKey(filename)) {
      throw UpdateException(
        UpdateFailureKind.checksumMalformed,
        'SHA256SUMS contains duplicate entry for $filename.',
      );
    }
    result[filename] = digest;
  }
  if (result.isEmpty) {
    throw const UpdateException(
      UpdateFailureKind.checksumMalformed,
      'SHA256SUMS file is empty.',
    );
  }
  return Map<String, String>.unmodifiable(result);
}

/// Looks up the exact [filename] digest in [sums], throwing
/// [UpdateFailureKind.checksumMissing] if absent.
String requireChecksumForFilename(Map<String, String> sums, String filename) {
  final digest = sums[filename];
  if (digest == null || digest.length != 64) {
    throw UpdateException(
      UpdateFailureKind.checksumMissing,
      'No SHA-256 entry found for $filename.',
    );
  }
  return digest;
}

/// Computes the lowercase hex SHA-256 digest of a byte stream using constant
/// memory.
Future<String> computeStreamSha256(Stream<List<int>> stream) async {
  late Digest digest;
  final digestSink = _SingleDigestSink((d) => digest = d);
  final inputSink = sha256.startChunkedConversion(digestSink);
  await for (final chunk in stream) {
    inputSink.add(chunk);
  }
  inputSink.close();
  return digest.toString().toLowerCase();
}

/// Creates a chunked SHA-256 accumulator for incremental hashing while writing
/// a download to disk.
({ByteConversionSink input, Digest Function() finish}) createSha256Hasher() {
  Digest? result;
  final sink = _SingleDigestSink((d) => result = d);
  final input = sha256.startChunkedConversion(sink);
  return (
    input: input,
    finish: () {
      input.close();
      final d = result;
      if (d == null) {
        throw StateError('SHA-256 digest was not finalized');
      }
      return d;
    },
  );
}

class _SingleDigestSink implements Sink<Digest> {
  _SingleDigestSink(this._onValue);

  final void Function(Digest) _onValue;

  @override
  void add(Digest data) => _onValue(data);

  @override
  void close() {}
}

/// Formats a byte size into compact ASCII units (e.g. `42.3 MB`, `820 KB`).
String formatUpdateBytes(int bytes) {
  if (bytes <= 0) return '0 B';
  const kb = 1024;
  const mb = 1024 * 1024;
  if (bytes >= mb) {
    return '${(bytes / mb).toStringAsFixed(1)} MB';
  }
  if (bytes >= kb) {
    return '${(bytes / kb).toStringAsFixed(0)} KB';
  }
  return '$bytes B';
}
