// "Cast to TV": the TVs found on the local network and what is sent to
// them.
import 'package:flutter/foundation.dart' show immutable;

/// How a TV is reached.
enum CastKind {
  /// Google Cast: Chromecast, Google TV and TVs with Chromecast built in.
  chromecast,

  /// DLNA / UPnP media renderers: most Samsung, LG, Sony and Hisense TVs.
  dlna,
}

/// A TV found on the network.
@immutable
class CastDevice {
  const CastDevice({
    required this.kind,
    required this.id,
    required this.name,
    required this.host,
    required this.port,
    this.model,
    this.avTransportUrl,
    this.renderingControlUrl,
  });

  final CastKind kind;

  /// Stable per device (the Cast id, or the UPnP UDN).
  final String id;
  final String name;
  final String host;
  final int port;
  final String? model;

  /// DLNA only: the control URLs of its AVTransport and RenderingControl
  /// services.
  final Uri? avTransportUrl;
  final Uri? renderingControlUrl;

  @override
  bool operator ==(Object other) =>
      other is CastDevice &&
      other.kind == kind &&
      other.id == id &&
      other.name == name &&
      other.host == host &&
      other.port == port &&
      other.model == model &&
      other.avTransportUrl == avTransportUrl &&
      other.renderingControlUrl == renderingControlUrl;

  @override
  int get hashCode => Object.hash(
    kind,
    id,
    name,
    host,
    port,
    model,
    avTransportUrl,
    renderingControlUrl,
  );

  @override
  String toString() => 'CastDevice(${kind.name} $name @ $host:$port)';
}

/// What is sent to a TV.
@immutable
class CastMedia {
  const CastMedia({
    required this.url,
    required this.title,
    required this.live,
    this.contentType,
    this.startAt,
    this.imageUrl,
  });

  final String url;
  final String title;

  /// A live channel (no seeking, no duration).
  final bool live;

  /// The MIME type when known from the URL (`application/x-mpegURL`,
  /// `video/mp2t`, `video/mp4`...).
  final String? contentType;

  /// Where a film or episode resumes.
  final Duration? startAt;
  final String? imageUrl;

  CastMedia copyWith({String? url, String? contentType}) => CastMedia(
    url: url ?? this.url,
    title: title,
    live: live,
    contentType: contentType ?? this.contentType,
    startAt: startAt,
    imageUrl: imageUrl,
  );
}

/// The MIME type of a stream from its URL's extension.
String castContentTypeFor(String url) {
  final path = Uri.tryParse(url)?.path.toLowerCase() ?? url.toLowerCase();
  if (path.endsWith('.m3u8') || path.endsWith('.m3u')) {
    return 'application/x-mpegURL';
  }
  if (path.endsWith('.mpd')) return 'application/dash+xml';
  if (path.endsWith('.mp4') || path.endsWith('.m4v')) return 'video/mp4';
  if (path.endsWith('.mkv')) return 'video/x-matroska';
  if (path.endsWith('.webm')) return 'video/webm';
  if (path.endsWith('.avi')) return 'video/x-msvideo';
  if (path.endsWith('.mov')) return 'video/quicktime';
  if (path.endsWith('.ts')) return 'video/mp2t';
  // Live panels without an extension send MPEG-TS.
  return 'video/mp2t';
}

/// [media] as a Chromecast can play it: its default receiver plays HLS
/// and MP4 but not raw MPEG-TS, and panels (Xtream) serve the same live
/// channel as HLS when `.ts` becomes `.m3u8`.
CastMedia castMediaForChromecast(CastMedia media) {
  final uri = Uri.tryParse(media.url);
  if (uri != null && media.live && uri.path.toLowerCase().endsWith('.ts')) {
    final path = '${uri.path.substring(0, uri.path.length - 3)}.m3u8';
    final url = uri.replace(path: path).toString();
    return media.copyWith(url: url, contentType: 'application/x-mpegURL');
  }
  return media.copyWith(
    contentType: media.contentType ?? castContentTypeFor(media.url),
  );
}

/// Where a cast stands.
enum CastPhase { connecting, playing, paused, buffering, idle, failed }

/// The cast in progress, as the remote shows it.
@immutable
class CastStatus {
  const CastStatus({
    required this.device,
    required this.media,
    this.phase = CastPhase.connecting,
    this.volume,
    this.error,
  });

  final CastDevice device;
  final CastMedia media;
  final CastPhase phase;

  /// 0..1, when the TV said.
  final double? volume;

  /// Why it failed (shown as is; never holds credentials).
  final String? error;

  CastStatus copyWith({CastPhase? phase, double? volume, String? error}) =>
      CastStatus(
        device: device,
        media: media,
        phase: phase ?? this.phase,
        volume: volume ?? this.volume,
        error: error ?? this.error,
      );
}
