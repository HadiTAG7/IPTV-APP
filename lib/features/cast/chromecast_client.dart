// "Cast to TV" over Google Cast: the CASTV2 protocol (TLS on port 8009,
// length-prefixed protobuf `CastMessage`s with JSON payloads), enough to
// start the Default Media Receiver, load a stream and control it.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show visibleForTesting;

import 'cast_models.dart';
import 'cast_transport.dart';

/// Google's Default Media Receiver: plays HLS, DASH and MP4 by URL.
const kDefaultMediaReceiver = 'CC1AD845';

const _nsConnection = 'urn:x-cast:com.google.cast.tp.connection';
const _nsHeartbeat = 'urn:x-cast:com.google.cast.tp.heartbeat';
const _nsReceiver = 'urn:x-cast:com.google.cast.receiver';
const _nsMedia = 'urn:x-cast:com.google.cast.media';
const _sender = 'sender-0';
const _receiver = 'receiver-0';

/// One `CastMessage` (string payloads only).
class CastMessage {
  const CastMessage({
    required this.source,
    required this.destination,
    required this.namespace,
    required this.payload,
  });

  final String source;
  final String destination;
  final String namespace;
  final String payload;

  Map<String, Object?>? get json {
    try {
      final decoded = jsonDecode(payload);
      return decoded is Map<String, Object?> ? decoded : null;
    } on FormatException {
      return null;
    }
  }

  /// The protobuf bytes, with the 4-byte big-endian length in front.
  Uint8List encodeFrame() {
    final body = BytesBuilder();
    void varint(int value) {
      var v = value;
      while (v >= 0x80) {
        body.addByte((v & 0x7F) | 0x80);
        v >>= 7;
      }
      body.addByte(v);
    }

    void string(int field, String value) {
      final bytes = utf8.encode(value);
      varint((field << 3) | 2);
      varint(bytes.length);
      body.add(bytes);
    }

    varint(1 << 3); // protocol_version
    varint(0); // CASTV2_1_0
    string(2, source);
    string(3, destination);
    string(4, namespace);
    varint(5 << 3); // payload_type
    varint(0); // STRING
    string(6, payload);
    final bytes = body.takeBytes();
    final out = ByteData(4 + bytes.length)..setUint32(0, bytes.length);
    final frame = out.buffer.asUint8List()
      ..setRange(4, 4 + bytes.length, bytes);
    return frame;
  }

  /// Reads one protobuf body (without the length).
  static CastMessage decode(Uint8List bytes) {
    var at = 0;
    int varint() {
      var result = 0;
      var shift = 0;
      while (true) {
        if (at >= bytes.length) throw const FormatException('Short varint');
        final b = bytes[at++];
        result |= (b & 0x7F) << shift;
        if (b < 0x80) return result;
        shift += 7;
        if (shift > 63) throw const FormatException('Long varint');
      }
    }

    final strings = <int, String>{};
    while (at < bytes.length) {
      final key = varint();
      final field = key >> 3;
      switch (key & 7) {
        case 0:
          varint();
        case 2:
          final length = varint();
          if (at + length > bytes.length) {
            throw const FormatException('Short field');
          }
          strings[field] = utf8.decode(
            bytes.sublist(at, at + length),
            allowMalformed: true,
          );
          at += length;
        case 1:
          at += 8;
        case 5:
          at += 4;
        default:
          throw const FormatException('Unknown wire type');
      }
    }
    return CastMessage(
      source: strings[2] ?? '',
      destination: strings[3] ?? '',
      namespace: strings[4] ?? '',
      payload: strings[6] ?? '',
    );
  }
}

/// Splits a byte stream into [CastMessage]s.
@visibleForTesting
class CastFrameReader {
  final _buffer = BytesBuilder(copy: false);
  Uint8List _pending = Uint8List(0);

  /// The whole messages [chunk] completes.
  List<CastMessage> add(List<int> chunk) {
    _buffer
      ..add(_pending)
      ..add(chunk);
    var data = _buffer.takeBytes();
    final out = <CastMessage>[];
    while (data.length >= 4) {
      final length = ByteData.sublistView(data, 0, 4).getUint32(0);
      if (length > 1 << 20) throw const FormatException('Frame too large');
      if (data.length < 4 + length) break;
      out.add(CastMessage.decode(Uint8List.sublistView(data, 4, 4 + length)));
      data = Uint8List.sublistView(data, 4 + length);
    }
    _pending = Uint8List.fromList(data);
    return out;
  }
}

/// A byte connection to a Cast device.
abstract interface class CastSocket {
  Stream<List<int>> get input;
  void add(List<int> bytes);
  Future<void> close();
}

class _TlsCastSocket implements CastSocket {
  _TlsCastSocket(this._socket);

  final SecureSocket _socket;

  @override
  Stream<List<int>> get input => _socket;

  @override
  void add(List<int> bytes) => _socket.add(bytes);

  @override
  Future<void> close() async {
    try {
      await _socket.close();
    } on Object {
      _socket.destroy();
    }
  }
}

/// Opens the TLS connection: Cast devices present a self-signed
/// certificate, so it is accepted (the device was found on this network).
Future<CastSocket> connectCastSocket(String host, int port) async {
  final socket = await SecureSocket.connect(
    host,
    port,
    timeout: const Duration(seconds: 8),
    onBadCertificate: (_) => true,
  );
  return _TlsCastSocket(socket);
}

typedef CastSocketFactory = Future<CastSocket> Function(String host, int port);

/// Plays on one Google Cast device.
class ChromecastTransport extends CastTransport {
  ChromecastTransport(
    this.device, {
    CastSocketFactory connect = connectCastSocket,
    this.timeout = const Duration(seconds: 15),
  }) : _connect = connect; // ignore: prefer_initializing_formals

  final CastDevice device;
  final CastSocketFactory _connect;
  final Duration timeout;

  CastSocket? _socket;
  StreamSubscription<List<int>>? _sub;
  Timer? _heartbeat;
  final _reader = CastFrameReader();
  var _requestId = 0;
  final _waiting = <int, Completer<Map<String, Object?>>>{};
  String? _transportId;
  String? _sessionId;
  int? _mediaSessionId;
  bool _closed = false;

  Future<void> _open() async {
    final socket = await _connect(device.host, device.port);
    _socket = socket;
    _sub = socket.input.listen(
      _onData,
      onError: (Object e) => _fail('$e'),
      onDone: () {
        if (!_closed) _fail('disconnected');
      },
    );
    _send(_receiver, _nsConnection, {'type': 'CONNECT'});
    _heartbeat = Timer.periodic(const Duration(seconds: 5), (_) {
      _send(_receiver, _nsHeartbeat, {'type': 'PING'});
    });
  }

  void _fail(String reason) {
    for (final c in _waiting.values) {
      if (!c.isCompleted) c.completeError(CastException(reason));
    }
    _waiting.clear();
    if (!_closed) emit(phase: CastPhase.failed, error: reason);
  }

  void _send(String destination, String namespace, Map<String, Object?> body) {
    final socket = _socket;
    if (socket == null || _closed) return;
    try {
      socket.add(
        CastMessage(
          source: _sender,
          destination: destination,
          namespace: namespace,
          payload: jsonEncode(body),
        ).encodeFrame(),
      );
    } on Object catch (e) {
      // The connection is gone (a heartbeat must not throw from a timer).
      _fail('$e');
    }
  }

  Future<Map<String, Object?>> _request(
    String destination,
    String namespace,
    Map<String, Object?> body,
  ) {
    final id = ++_requestId;
    final completer = Completer<Map<String, Object?>>();
    _waiting[id] = completer;
    _send(destination, namespace, {...body, 'requestId': id});
    return completer.future.timeout(
      timeout,
      onTimeout: () {
        _waiting.remove(id);
        throw const CastException('timeout');
      },
    );
  }

  void _onData(List<int> chunk) {
    final List<CastMessage> messages;
    try {
      messages = _reader.add(chunk);
    } on FormatException catch (e) {
      _fail('bad data: ${e.message}');
      return;
    }
    for (final m in messages) {
      final json = m.json;
      if (json == null) continue;
      final type = json['type'];
      if (m.namespace == _nsHeartbeat && type == 'PING') {
        _send(m.source, _nsHeartbeat, {'type': 'PONG'});
        continue;
      }
      if (m.namespace == _nsConnection && type == 'CLOSE') {
        if (m.source == _transportId) {
          emit(phase: CastPhase.idle);
        }
        continue;
      }
      if (type == 'RECEIVER_STATUS') _onReceiverStatus(json);
      if (type == 'MEDIA_STATUS') _onMediaStatus(json);
      final id = json['requestId'];
      if (id is int && id != 0) {
        final waiting = _waiting.remove(id);
        if (waiting != null && !waiting.isCompleted) {
          if (type == 'LOAD_FAILED' ||
              type == 'LAUNCH_ERROR' ||
              type == 'INVALID_REQUEST' ||
              type == 'LOAD_CANCELLED') {
            waiting.completeError(
              CastException('${json['reason'] ?? type}'.toLowerCase()),
            );
          } else {
            waiting.complete(json);
          }
        }
      }
    }
  }

  void _onReceiverStatus(Map<String, Object?> json) {
    final status = json['status'];
    if (status is! Map) return;
    final volume = status['volume'];
    if (volume is Map && volume['level'] is num) {
      emit(volume: (volume['level'] as num).toDouble());
    }
  }

  void _onMediaStatus(Map<String, Object?> json) {
    final list = json['status'];
    if (list is! List || list.isEmpty) return;
    final s = list.first;
    if (s is! Map) return;
    if (s['mediaSessionId'] case final int id) _mediaSessionId = id;
    final phase = switch (s['playerState']) {
      'PLAYING' => CastPhase.playing,
      'PAUSED' => CastPhase.paused,
      'BUFFERING' || 'LOADING' => CastPhase.buffering,
      'IDLE' => s['idleReason'] == 'ERROR' ? CastPhase.failed : CastPhase.idle,
      _ => null,
    };
    if (phase == CastPhase.failed) {
      emit(phase: phase, error: 'the TV could not play this stream');
    } else if (phase != null) {
      emit(phase: phase);
    }
  }

  /// Launches the receiver (or joins it when it runs) and loads [media].
  @override
  Future<void> start(CastMedia media) async {
    final cast = castMediaForChromecast(media);
    await _open();
    final status = await _request(_receiver, _nsReceiver, {
      'type': 'LAUNCH',
      'appId': kDefaultMediaReceiver,
    });
    _onReceiverStatus(status);
    final apps = (status['status'] as Map?)?['applications'];
    final app = apps is List
        ? apps.whereType<Map<Object?, Object?>>().firstWhere(
            (a) => a['appId'] == kDefaultMediaReceiver,
            orElse: () => const {},
          )
        : const <Object?, Object?>{};
    final transportId = app['transportId'];
    if (transportId is! String) {
      throw const CastException('the TV did not start the player');
    }
    _transportId = transportId;
    _sessionId = app['sessionId'] as String?;
    _send(transportId, _nsConnection, {'type': 'CONNECT'});
    final loaded = await _request(transportId, _nsMedia, {
      'type': 'LOAD',
      'sessionId': ?_sessionId,
      'autoplay': true,
      if (!cast.live && cast.startAt != null)
        'currentTime': cast.startAt!.inMilliseconds / 1000,
      'media': {
        'contentId': cast.url,
        'contentUrl': cast.url,
        'streamType': cast.live ? 'LIVE' : 'BUFFERED',
        'contentType': cast.contentType ?? 'video/mp2t',
        'metadata': {
          'metadataType': 0,
          'title': cast.title,
          if (cast.imageUrl != null)
            'images': [
              {'url': cast.imageUrl},
            ],
        },
      },
    });
    _onMediaStatus(loaded);
  }

  Future<void> _media(String type, [Map<String, Object?> extra = const {}]) {
    final transport = _transportId;
    final session = _mediaSessionId;
    if (transport == null || session == null) return Future.value();
    return _request(transport, _nsMedia, {
      'type': type,
      'mediaSessionId': session,
      ...extra,
    });
  }

  @override
  Future<void> play() => _media('PLAY');

  @override
  Future<void> pause() => _media('PAUSE');

  @override
  Future<void> stop() async {
    final transport = _transportId;
    final session = _sessionId;
    try {
      await _media('STOP');
      if (transport != null && session != null) {
        await _request(_receiver, _nsReceiver, {
          'type': 'STOP',
          'sessionId': session,
        });
      }
    } finally {
      emit(phase: CastPhase.idle);
    }
  }

  @override
  Future<void> setVolume(double level) async {
    final status = await _request(_receiver, _nsReceiver, {
      'type': 'SET_VOLUME',
      'volume': {'level': level.clamp(0.0, 1.0)},
    });
    _onReceiverStatus(status);
  }

  @override
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    _heartbeat?.cancel();
    final transport = _transportId;
    if (transport != null) {
      try {
        _socket?.add(
          CastMessage(
            source: _sender,
            destination: transport,
            namespace: _nsConnection,
            payload: jsonEncode({'type': 'CLOSE'}),
          ).encodeFrame(),
        );
      } on Object {
        // Gone already.
      }
    }
    for (final c in _waiting.values) {
      if (!c.isCompleted) c.completeError(const CastException('closed'));
    }
    _waiting.clear();
    await _sub?.cancel();
    await _socket?.close();
    await super.close();
  }
}
