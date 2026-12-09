// "Cast to TV" over DLNA / UPnP: the device description of a media
// renderer, and the AVTransport and RenderingControl SOAP actions that
// play a URL on it.
import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:xml/xml.dart';

import 'cast_models.dart';
import 'cast_transport.dart';

const _avTransport = 'urn:schemas-upnp-org:service:AVTransport:1';
const _renderingControl = 'urn:schemas-upnp-org:service:RenderingControl:1';

/// The renderer described by the XML at [location], or null when it has
/// no AVTransport service.
CastDevice? parseDlnaDescription(String xml, Uri location) {
  final XmlDocument doc;
  try {
    doc = XmlDocument.parse(xml);
  } on XmlException {
    return null;
  }
  String? text(XmlElement parent, String name) {
    final e = parent.findElements(name).firstOrNull;
    final t = e?.innerText.trim();
    return t == null || t.isEmpty ? null : t;
  }

  final root = doc.rootElement;
  final base = text(root, 'URLBase');
  final baseUri = base != null ? Uri.tryParse(base) ?? location : location;
  final device = root.findElements('device').firstOrNull;
  if (device == null) return null;

  Uri? avTransport;
  Uri? rendering;
  // The services of the device and of its embedded devices.
  for (final service in device.findAllElements('service')) {
    final type = text(service, 'serviceType') ?? '';
    final control = text(service, 'controlURL');
    if (control == null) continue;
    final url = baseUri.resolve(control);
    // Only the TV that answered is ever called.
    if (url.scheme != 'http' || url.host != location.host) continue;
    if (type.startsWith('urn:schemas-upnp-org:service:AVTransport:')) {
      avTransport ??= url;
    } else if (type.startsWith(
      'urn:schemas-upnp-org:service:RenderingControl:',
    )) {
      rendering ??= url;
    }
  }
  if (avTransport == null) return null;
  final name =
      text(device, 'friendlyName') ??
      text(device, 'modelName') ??
      location.host;
  final model = [
    text(device, 'manufacturer'),
    text(device, 'modelName'),
  ].whereType<String>().join(' ');
  return CastDevice(
    kind: CastKind.dlna,
    id: text(device, 'UDN') ?? location.toString(),
    name: name,
    host: location.host,
    port: location.port,
    model: model.isEmpty ? null : model,
    avTransportUrl: avTransport,
    renderingControlUrl: rendering,
  );
}

/// `&`, `<`, `>`, quotes escaped for XML text.
String _escape(String s) => s
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;')
    .replaceAll("'", '&apos;');

/// The DIDL-Lite metadata TVs show (title) and use to pick a player
/// (protocolInfo).
@visibleForTesting
String dlnaMetadata(CastMedia media) {
  final type = media.contentType ?? castContentTypeFor(media.url);
  return '<DIDL-Lite xmlns="urn:schemas-upnp-org:metadata-1-0/DIDL-Lite/" '
      'xmlns:dc="http://purl.org/dc/elements/1.1/" '
      'xmlns:upnp="urn:schemas-upnp-org:metadata-1-0/upnp/">'
      '<item id="0" parentID="-1" restricted="1">'
      '<dc:title>${_escape(media.title)}</dc:title>'
      '<upnp:class>object.item.videoItem</upnp:class>'
      '<res protocolInfo="http-get:*:$type:*">${_escape(media.url)}</res>'
      '</item></DIDL-Lite>';
}

/// A SOAP envelope calling [action] of [service] with [args].
@visibleForTesting
String soapEnvelope(String service, String action, Map<String, String> args) {
  final body = StringBuffer('<u:$action xmlns:u="$service">');
  args.forEach((k, v) => body.write('<$k>${_escape(v)}</$k>'));
  body.write('</u:$action>');
  return '<?xml version="1.0" encoding="utf-8"?>'
      '<s:Envelope xmlns:s="http://schemas.xmlsoap.org/soap/envelope/" '
      's:encodingStyle="http://schemas.xmlsoap.org/soap/encoding/">'
      '<s:Body>$body</s:Body></s:Envelope>';
}

/// Plays on one DLNA renderer.
class DlnaTransport extends CastTransport {
  DlnaTransport(this.device, {Dio? dio})
    : _dio =
          dio ??
          Dio(
            BaseOptions(
              connectTimeout: const Duration(seconds: 6),
              receiveTimeout: const Duration(seconds: 12),
              responseType: ResponseType.plain,
              validateStatus: (s) => s != null && s >= 200 && s < 300,
            ),
          );

  final CastDevice device;
  final Dio _dio;
  Timer? _poll;
  double? _volume;

  Future<String> _call(
    Uri? url,
    String service,
    String action,
    Map<String, String> args,
  ) async {
    if (url == null) throw const CastException('not supported by this TV');
    try {
      final response = await _dio.postUri<String>(
        url,
        data: soapEnvelope(service, action, args),
        options: Options(
          headers: {
            'Content-Type': 'text/xml; charset="utf-8"',
            'SOAPAction': '"$service#$action"',
          },
        ),
      );
      return response.data ?? '';
    } on DioException catch (e) {
      final code = e.response?.statusCode;
      throw CastException(
        code == null ? 'the TV did not answer' : 'the TV refused ($code)',
      );
    }
  }

  Future<String> _transport(String action, [Map<String, String>? args]) =>
      _call(device.avTransportUrl, _avTransport, action, {
        'InstanceID': '0',
        ...?args,
      });

  @override
  Future<void> start(CastMedia media) async {
    emit(phase: CastPhase.connecting);
    // Some TVs refuse a new URL while one plays.
    try {
      await _transport('Stop');
    } on CastException {
      // Nothing was playing.
    }
    await _transport('SetAVTransportURI', {
      'CurrentURI': media.url,
      'CurrentURIMetaData': dlnaMetadata(media),
    });
    await _transport('Play', {'Speed': '1'});
    final start = media.startAt;
    if (!media.live && start != null && start > const Duration(seconds: 5)) {
      try {
        await _transport('Seek', {'Unit': 'REL_TIME', 'Target': _hms(start)});
      } on CastException {
        // Plays from the start on TVs that cannot seek.
      }
    }
    emit(phase: CastPhase.playing);
    unawaited(_readVolume());
    _poll = Timer.periodic(const Duration(seconds: 4), (_) => _readState());
  }

  static String _hms(Duration d) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${d.inHours}:${two(d.inMinutes % 60)}:${two(d.inSeconds % 60)}';
  }

  Future<void> _readState() async {
    try {
      final xml = await _transport('GetTransportInfo');
      final state = RegExp(r'<CurrentTransportState>([^<]*)<')
          .firstMatch(xml)?[1];
      final phase = switch (state) {
        'PLAYING' => CastPhase.playing,
        'PAUSED_PLAYBACK' => CastPhase.paused,
        'TRANSITIONING' => CastPhase.buffering,
        'STOPPED' || 'NO_MEDIA_PRESENT' => CastPhase.idle,
        _ => null,
      };
      if (phase != null) emit(phase: phase);
    } on CastException {
      // A missed poll is not an error.
    }
  }

  Future<void> _readVolume() async {
    try {
      final xml = await _call(
        device.renderingControlUrl,
        _renderingControl,
        'GetVolume',
        {'InstanceID': '0', 'Channel': 'Master'},
      );
      final value = int.tryParse(
        RegExp(r'<CurrentVolume>(\d+)<').firstMatch(xml)?[1] ?? '',
      );
      if (value != null) {
        _volume = value / 100;
        emit(volume: _volume);
      }
    } on CastException {
      // Volume is optional.
    }
  }

  @override
  Future<void> play() async {
    await _transport('Play', {'Speed': '1'});
    emit(phase: CastPhase.playing);
  }

  @override
  Future<void> pause() async {
    await _transport('Pause');
    emit(phase: CastPhase.paused);
  }

  @override
  Future<void> stop() async {
    _poll?.cancel();
    try {
      await _transport('Stop');
    } finally {
      emit(phase: CastPhase.idle);
    }
  }

  @override
  Future<void> setVolume(double level) async {
    final value = (level.clamp(0.0, 1.0) * 100).round();
    await _call(device.renderingControlUrl, _renderingControl, 'SetVolume', {
      'InstanceID': '0',
      'Channel': 'Master',
      'DesiredVolume': '$value',
    });
    _volume = value / 100;
    emit(volume: _volume);
  }

  @override
  Future<void> close() async {
    _poll?.cancel();
    _dio.close(force: true);
    await super.close();
  }
}
