// "Cast to TV": the wire formats (Cast frames, DLNA descriptions and SOAP,
// SSDP and mDNS answers) and the two transports against fake TVs.
// Synthetic data only (made-up devices, addresses and streams).
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iptv_player/features/cast/cast_discovery.dart';
import 'package:iptv_player/features/cast/cast_models.dart';
import 'package:iptv_player/features/cast/cast_transport.dart';
import 'package:iptv_player/features/cast/chromecast_client.dart';
import 'package:iptv_player/features/cast/dlna_client.dart';

const _media = 'urn:x-cast:com.google.cast.media';
const _receiverNs = 'urn:x-cast:com.google.cast.receiver';

/// A Google Cast receiver that launches the default player and plays what
/// it is sent (or refuses it when [failLoad]).
class _FakeCastTv implements CastSocket {
  _FakeCastTv({this.failLoad = false});

  final bool failLoad;
  final _out = StreamController<List<int>>();
  final _reader = CastFrameReader();
  final sent = <CastMessage>[];
  var closed = false;

  @override
  Stream<List<int>> get input => _out.stream;

  void _reply(CastMessage to, Map<String, Object?> body) {
    _out.add(
      CastMessage(
        source: to.destination,
        destination: to.source,
        namespace: to.namespace,
        payload: jsonEncode(body),
      ).encodeFrame(),
    );
  }

  @override
  void add(List<int> bytes) {
    for (final m in _reader.add(bytes)) {
      sent.add(m);
      final json = m.json ?? const {};
      final id = json['requestId'];
      switch (json['type']) {
        case 'LAUNCH':
          _reply(m, {
            'type': 'RECEIVER_STATUS',
            'requestId': id,
            'status': {
              'volume': {'level': 0.4},
              'applications': [
                {
                  'appId': kDefaultMediaReceiver,
                  'transportId': 'web-7',
                  'sessionId': 'session-7',
                },
              ],
            },
          });
        case 'LOAD':
          if (failLoad) {
            _reply(m, {'type': 'LOAD_FAILED', 'requestId': id});
          } else {
            _reply(m, {
              'type': 'MEDIA_STATUS',
              'requestId': id,
              'status': [
                {'mediaSessionId': 3, 'playerState': 'BUFFERING'},
              ],
            });
          }
        case 'PAUSE' || 'PLAY' || 'STOP':
          _reply(m, {
            'type': 'MEDIA_STATUS',
            'requestId': id,
            'status': [
              {
                'mediaSessionId': 3,
                'playerState': json['type'] == 'PAUSE'
                    ? 'PAUSED'
                    : json['type'] == 'PLAY'
                    ? 'PLAYING'
                    : 'IDLE',
              },
            ],
          });
        case 'SET_VOLUME':
          _reply(m, {
            'type': 'RECEIVER_STATUS',
            'requestId': id,
            'status': {'volume': json['volume']},
          });
        case 'STOP_RECEIVER':
          break;
        default:
          if (m.namespace == _receiverNs && json['type'] == 'STOP') {
            _reply(m, {'type': 'RECEIVER_STATUS', 'requestId': id});
          }
      }
    }
  }

  /// The TV reports on its own.
  void push(String namespace, Map<String, Object?> body) => _out.add(
    CastMessage(
      source: 'web-7',
      destination: 'sender-0',
      namespace: namespace,
      payload: jsonEncode(body),
    ).encodeFrame(),
  );

  @override
  Future<void> close() async {
    closed = true;
    await _out.close();
  }
}

/// A DLNA TV answering SOAP calls.
class _FakeDlnaTv implements HttpClientAdapter {
  final calls = <(String, String)>[];
  var refuse = false;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final body = requestStream == null
        ? ''
        : utf8.decode(
            await requestStream.expand((c) => c).toList(),
            allowMalformed: true,
          );
    final action = '${options.headers['SOAPAction']}'.split('#').last;
    calls.add((action.replaceAll('"', ''), body));
    if (refuse && action.startsWith('SetAVTransportURI')) {
      return ResponseBody.fromString('fault', 500);
    }
    final reply = switch (action.replaceAll('"', '')) {
      'GetVolume' => '<CurrentVolume>30</CurrentVolume>',
      'GetTransportInfo' =>
        '<CurrentTransportState>PLAYING</CurrentTransportState>',
      _ => '',
    };
    return ResponseBody.fromString('<s:Envelope>$reply</s:Envelope>', 200);
  }

  @override
  void close({bool force = false}) {}
}

const _tv = CastDevice(
  kind: CastKind.chromecast,
  id: 'cast-1',
  name: 'Living room TV',
  host: '192.168.1.40',
  port: 8009,
);

const _live = CastMedia(
  url: 'http://panel.example/live/user/pass/101.ts',
  title: 'Sports 1',
  live: true,
);

void main() {
  group('Cast frames', () {
    test('round trip, split across chunks and two per chunk', () {
      const a = CastMessage(
        source: 'sender-0',
        destination: 'receiver-0',
        namespace: _receiverNs,
        payload: '{"type":"LAUNCH","appId":"CC1AD845","name":"قناة"}',
      );
      const b = CastMessage(
        source: 'receiver-0',
        destination: 'sender-0',
        namespace: _media,
        payload: '{"type":"MEDIA_STATUS"}',
      );
      final bytes = [...a.encodeFrame(), ...b.encodeFrame()];
      final reader = CastFrameReader();
      expect(reader.add(bytes.sublist(0, 3)), isEmpty);
      expect(reader.add(bytes.sublist(3, 20)), isEmpty);
      final got = reader.add(bytes.sublist(20));
      expect(got, hasLength(2));
      expect(got[0].payload, a.payload);
      expect(got[0].json?['name'], 'قناة');
      expect(got[1].namespace, _media);
      expect(got[1].destination, 'sender-0');
    });

    test('a frame claiming to be huge is refused', () {
      expect(
        () => CastFrameReader().add([0x7F, 0xFF, 0xFF, 0xFF, 1]),
        throwsFormatException,
      );
    });
  });

  group('media', () {
    test('Chromecast gets HLS for a panel live .ts channel', () {
      final m = castMediaForChromecast(_live);
      expect(m.url, 'http://panel.example/live/user/pass/101.m3u8');
      expect(m.contentType, 'application/x-mpegURL');
    });

    test('films keep their URL and get a type from the extension', () {
      const film = CastMedia(
        url: 'http://panel.example/movie/u/p/5.mp4',
        title: 'Film',
        live: false,
      );
      final m = castMediaForChromecast(film);
      expect(m.url, film.url);
      expect(m.contentType, 'video/mp4');
      expect(
        castContentTypeFor('http://x.example/a.m3u8?t=1'),
        contains('mpegURL'),
      );
      expect(castContentTypeFor('http://x.example/live/1'), 'video/mp2t');
    });
  });

  group('DLNA', () {
    final location = Uri.parse('http://192.168.1.50:7676/desc.xml');
    String description({String control = '/upnp/control/AVTransport1'}) =>
        '''<?xml version="1.0"?>
<root xmlns="urn:schemas-upnp-org:device-1-0">
  <device>
    <friendlyName>[TV] Samsung Living Room</friendlyName>
    <manufacturer>Samsung</manufacturer>
    <modelName>QE55</modelName>
    <UDN>uuid:1234</UDN>
    <serviceList>
      <service>
        <serviceType>urn:schemas-upnp-org:service:RenderingControl:1</serviceType>
        <controlURL>/upnp/control/RenderingControl1</controlURL>
      </service>
      <service>
        <serviceType>urn:schemas-upnp-org:service:AVTransport:1</serviceType>
        <controlURL>$control</controlURL>
      </service>
    </serviceList>
  </device>
</root>''';

    test('a renderer description gives its services', () {
      final d = parseDlnaDescription(description(), location)!;
      expect(d.kind, CastKind.dlna);
      expect(d.name, '[TV] Samsung Living Room');
      expect(d.id, 'uuid:1234');
      expect(d.model, 'Samsung QE55');
      expect(
        d.avTransportUrl.toString(),
        'http://192.168.1.50:7676/upnp/control/AVTransport1',
      );
      expect(d.renderingControlUrl?.path, '/upnp/control/RenderingControl1');
    });

    test('a control URL on another host, or no AVTransport, is refused', () {
      expect(
        parseDlnaDescription(
          description(control: 'http://203.0.113.9/steal'),
          location,
        ),
        isNull,
      );
      expect(parseDlnaDescription('<root><device/></root>', location), isNull);
      expect(parseDlnaDescription('not xml', location), isNull);
    });

    test('SOAP and DIDL-Lite escape what they carry', () {
      const media = CastMedia(
        url: 'http://panel.example/live/1.ts?a=1&b=2',
        title: 'Tom & Jerry <HD>',
        live: true,
      );
      final meta = dlnaMetadata(media);
      expect(meta, contains('Tom &amp; Jerry &lt;HD&gt;'));
      final soap = soapEnvelope(
        'urn:schemas-upnp-org:service:AVTransport:1',
        'SetAVTransportURI',
        {
          'InstanceID': '0',
          'CurrentURI': media.url,
          'CurrentURIMetaData': meta,
        },
      );
      expect(soap, contains('a=1&amp;b=2'));
      expect(soap, isNot(contains('<HD>')));
      expect(soap, contains('<u:SetAVTransportURI'));
    });

    test('the transport loads, plays, pauses and sets the volume', () async {
      final tv = _FakeDlnaTv();
      final dio = Dio(BaseOptions(responseType: ResponseType.plain))
        ..httpClientAdapter = tv;
      final device = parseDlnaDescription(description(), location)!;
      final transport = DlnaTransport(device, dio: dio);
      final phases = <CastPhase?>[];
      final sub = transport.updates.listen((u) => phases.add(u.phase));
      await transport.start(
        const CastMedia(
          url: 'http://panel.example/movie/u/p/5.mp4',
          title: 'Film',
          live: false,
          startAt: Duration(minutes: 61, seconds: 5),
        ),
      );
      final actions = tv.calls.map((c) => c.$1).toList();
      expect(actions.take(4), ['Stop', 'SetAVTransportURI', 'Play', 'Seek']);
      expect(
        tv.calls.firstWhere((c) => c.$1 == 'Seek').$2,
        contains('<Target>1:01:05</Target>'),
      );
      await transport.pause();
      await transport.setVolume(0.55);
      expect(
        tv.calls.firstWhere((c) => c.$1 == 'SetVolume').$2,
        contains('<DesiredVolume>55</DesiredVolume>'),
      );
      await transport.stop();
      await Future<void>.delayed(Duration.zero);
      expect(phases, containsAllInOrder([CastPhase.playing, CastPhase.paused]));
      await sub.cancel();
      await transport.close();
    });

    test('a TV refusing the stream fails start', () async {
      final tv = _FakeDlnaTv()..refuse = true;
      final dio = Dio(
        BaseOptions(
          responseType: ResponseType.plain,
          validateStatus: (s) => s != null && s >= 200 && s < 300,
        ),
      )..httpClientAdapter = tv;
      final device = parseDlnaDescription(description(), location)!;
      final transport = DlnaTransport(device, dio: dio);
      await expectLater(transport.start(_live), throwsA(isA<CastException>()));
      await transport.close();
    });
  });

  group('Chromecast transport', () {
    test(
      'launches the player, loads HLS live, pauses and sets volume',
      () async {
        final tv = _FakeCastTv();
        final transport = ChromecastTransport(
          _tv,
          connect: (host, port) async => tv,
        );
        final updates = <CastUpdate>[];
        final sub = transport.updates.listen(updates.add);
        await transport.start(_live);
        final load = tv.sent.firstWhere((m) => m.json?['type'] == 'LOAD');
        expect(load.destination, 'web-7');
        final media = load.json!['media']! as Map<String, Object?>;
        expect(media['contentId'], endsWith('/101.m3u8'));
        expect(media['streamType'], 'LIVE');
        expect(media['contentType'], 'application/x-mpegURL');
        expect(load.json!['sessionId'], 'session-7');

        tv.push(_media, {
          'type': 'MEDIA_STATUS',
          'requestId': 0,
          'status': [
            {'mediaSessionId': 3, 'playerState': 'PLAYING'},
          ],
        });
        await Future<void>.delayed(Duration.zero);
        expect(updates.map((u) => u.phase), contains(CastPhase.playing));
        expect(updates.map((u) => u.volume), contains(0.4));

        await transport.pause();
        final pause = tv.sent.lastWhere((m) => m.json?['type'] == 'PAUSE');
        expect(pause.json!['mediaSessionId'], 3);
        expect(updates.last.phase, CastPhase.paused);

        await transport.setVolume(0.7);
        expect(updates.last.volume, 0.7);

        await transport.close();
        expect(
          tv.sent.last.json?['type'],
          'CLOSE',
          reason: 'the app lets the TV go',
        );
        await sub.cancel();
      },
    );

    test('a refused stream fails start', () async {
      final tv = _FakeCastTv(failLoad: true);
      final transport = ChromecastTransport(
        _tv,
        connect: (host, port) async => tv,
      );
      await expectLater(transport.start(_live), throwsA(isA<CastException>()));
      await transport.close();
    });

    test('a TV that never answers times out', () async {
      final transport = ChromecastTransport(
        _tv,
        connect: (host, port) async => _SilentSocket(),
        timeout: const Duration(milliseconds: 50),
      );
      await expectLater(transport.start(_live), throwsA(isA<CastException>()));
      await transport.close();
    });
  });

  group('discovery answers', () {
    test('SSDP LOCATION must point at the TV that answered', () {
      const answer =
          'HTTP/1.1 200 OK\r\n'
          'ST: urn:schemas-upnp-org:device:MediaRenderer:1\r\n'
          'Location: http://192.168.1.50:7676/desc.xml\r\n\r\n';
      expect(
        parseSsdpLocation(answer, InternetAddress('192.168.1.50')).toString(),
        'http://192.168.1.50:7676/desc.xml',
      );
      expect(
        parseSsdpLocation(answer, InternetAddress('192.168.1.51')),
        isNull,
      );
      expect(parseSsdpLocation(answer, InternetAddress('8.8.8.8')), isNull);
      expect(
        parseSsdpLocation(
          'HTTP/1.1 200 OK\r\n\r\n',
          InternetAddress('10.0.0.2'),
        ),
        isNull,
      );
    });

    test('Cast TXT fields', () {
      final fields = parseCastTxt(
        'id=abc123\nfn=Bedroom TV\nmd=Chromecast\nbad',
      );
      expect(fields, {'id': 'abc123', 'fn': 'Bedroom TV', 'md': 'Chromecast'});
    });

    test('only private addresses count as local', () {
      expect(isLocalAddress(InternetAddress('192.168.0.5')), isTrue);
      expect(isLocalAddress(InternetAddress('10.1.2.3')), isTrue);
      expect(isLocalAddress(InternetAddress('172.20.0.1')), isTrue);
      expect(isLocalAddress(InternetAddress('172.40.0.1')), isFalse);
      expect(isLocalAddress(InternetAddress('1.1.1.1')), isFalse);
    });
  });
}

/// Accepts everything and never answers.
class _SilentSocket implements CastSocket {
  final _out = StreamController<List<int>>();

  @override
  Stream<List<int>> get input => _out.stream;

  @override
  void add(List<int> bytes) {}

  @override
  Future<void> close() async {
    await _out.close();
  }
}
