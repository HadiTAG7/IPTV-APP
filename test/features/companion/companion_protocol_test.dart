import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iptv_player/features/companion/companion_protocol.dart';

import '../../support/real_http.dart';

Future<String> _proof(String message) async =>
    Hmac(sha256, List.filled(32, 17)).convert(utf8.encode(message)).toString();
final _item = CompanionHandoff(
  source: 'a' * 64,
  item: 'b' * 64,
  kind: 'movie',
  positionMs: 90000,
);

void main() {
  useRealHttp();
  late CompanionServer server;
  late HttpClient http;
  late DateTime now;
  late List<String> events;
  late bool accept;
  late String? uid;
  CompanionHandoff? received;

  setUp(() async {
    now = DateTime.now();
    events = [];
    accept = true;
    uid = 'same-account';
    received = null;
    server = CompanionServer(
      now: () => now,
      accountId: () => uid,
      proof: _proof,
      remote: (body) async {
        events.add('remote');
        return {'ok': true};
      },
      prepare: (item) async {
        events.add('accept');
        return accept;
      },
      commit: (item) async {
        events.add('open');
        received = item;
      },
    );
    await server.start(address: InternetAddress.loopbackIPv4);
    http = HttpClient();
  });
  tearDown(() async {
    http.close(force: true);
    await server.close();
  });

  Future<(int, Map<String, Object?>)> post(
    String path,
    Object body, {
    String? authorization,
    String? origin,
    String? host,
  }) async {
    final uri = server.pairingUri!;
    final request = await http.postUrl(uri.replace(path: path, fragment: ''));
    request.headers.contentType = ContentType.json;
    request.headers.set(
      'authorization',
      authorization ?? 'Bearer ${uri.fragment}',
    );
    if (origin != null) request.headers.set('origin', origin);
    if (host != null) request.headers.set('host', host);
    final encoded = body is String ? body : jsonEncode(body);
    request.contentLength = utf8.encode(encoded).length;
    request.write(encoded);
    final response = await request.close();
    return (
      response.statusCode,
      jsonDecode(await utf8.decoder.bind(response).join())
          as Map<String, Object?>,
    );
  }

  Future<Map<String, Object?>> signed(
    String path,
    Map<String, Object?> payload, {
    String account = 'same-account',
    int? stamp,
  }) async {
    final nonce = companionNonce();
    final timestamp = stamp ?? now.millisecondsSinceEpoch;
    return {
      'account': account,
      'nonce': nonce,
      'timestamp': timestamp,
      'payload': payload,
      'proof': await _proof(
        proofMessage(
          path,
          server.pairingUri!.fragment,
          account,
          nonce,
          timestamp,
          payload,
        ),
      ),
    };
  }

  test('remote requires bearer, exact origin and exact host', () async {
    expect(
      (await post(
        '/remote',
        {'action': 'state'},
        authorization: 'Bearer wrong',
        origin: server.pairingUri!.origin,
      )).$1,
      403,
    );
    expect((await post('/remote', {'action': 'state'})).$1, 403);
    expect(
      (await post('/remote', {
        'action': 'state',
      }, origin: 'https://evil.invalid')).$1,
      403,
    );
    expect(
      (await post(
        '/remote',
        {'action': 'state'},
        origin: server.pairingUri!.origin,
        host: 'rebind.invalid',
      )).$1,
      400,
    );
    expect(events, isEmpty);
    expect(
      (await post('/remote', {
        'action': 'state',
      }, origin: server.pairingUri!.origin)).$1,
      200,
    );
    expect(events, ['remote']);
  });

  test(
    'HTTP shell has no token or external resources; QR fragment is erased',
    () async {
      final uri = server.pairingUri!;
      final response = await (await http.getUrl(uri.replace(fragment: '')))
          .close();
      final page = await utf8.decoder.bind(response).join();
      expect(response.headers.value('cache-control'), 'no-store');
      expect(response.headers.value('referrer-policy'), 'no-referrer');
      expect(page, isNot(contains(uri.fragment)));
      expect(page, contains('history.replaceState'));
      expect(page, isNot(contains('<script src=')));
    },
  );

  test('bounded bodies and expired QR never reach a command', () async {
    expect(
      (await post(
        '/remote',
        jsonEncode({'text': 'x' * 17000}),
        origin: server.pairingUri!.origin,
      )).$1,
      400,
    );
    now = now.add(const Duration(hours: 3));
    expect(
      (await post('/remote', {}, origin: server.pairingUri!.origin)).$1,
      400,
    );
    expect(events, isEmpty);
  });

  test(
    'same UID alone is not proof; signed item mutations are rejected',
    () async {
      final request = await signed('/handoff/prepare', _item.toJson());
      request['payload'] = {..._item.toJson(), 'positionMs': 3};
      expect((await post('/handoff/prepare', request)).$1, 400);
      final other = await signed(
        '/handoff/prepare',
        _item.toJson(),
        account: 'other',
      );
      expect((await post('/handoff/prepare', other)).$1, 400);
      final wrongSecret = await signed('/handoff/prepare', _item.toJson());
      wrongSecret['proof'] = '0' * 64;
      expect((await post('/handoff/prepare', wrongSecret)).$1, 400);
      expect(events, isEmpty);
    },
  );

  test(
    'stale timestamp and replay are rejected before receiver opens',
    () async {
      final stale = await signed(
        '/handoff/prepare',
        _item.toJson(),
        stamp: now.subtract(const Duration(minutes: 2)).millisecondsSinceEpoch,
      );
      expect((await post('/handoff/prepare', stale)).$1, 400);
      final request = await signed('/handoff/prepare', _item.toJson());
      expect((await post('/handoff/prepare', request)).$1, 200);
      expect((await post('/handoff/prepare', request)).$1, 400);
      expect(events, ['accept']);
    },
  );

  test('commit is one-use and requires prior accepted item', () async {
    final prepared = await post(
      '/handoff/prepare',
      await signed('/handoff/prepare', _item.toJson()),
    );
    final id = prepared.$2['id'];
    final commit = await signed('/handoff/commit', {
      'id': id,
      'positionMs': 93000,
    });
    expect((await post('/handoff/commit', commit)).$1, 200);
    expect((await post('/handoff/commit', commit)).$1, 400);
    expect(
      (await post(
        '/handoff/commit',
        await signed('/handoff/commit', {'id': id, 'positionMs': 0}),
      )).$1,
      400,
    );
    expect(events, ['accept', 'open']);
    expect(received!.positionMs, 93000);
  });

  test('pending acceptance expires and signout prevents commit', () async {
    final prepared = await post(
      '/handoff/prepare',
      await signed('/handoff/prepare', _item.toJson()),
    );
    now = now.add(const Duration(minutes: 3));
    expect(
      (await post(
        '/handoff/commit',
        await signed('/handoff/commit', {
          'id': prepared.$2['id'],
          'positionMs': 0,
        }),
      )).$1,
      400,
    );
    uid = null;
    expect(
      (await post(
        '/handoff/prepare',
        await signed('/handoff/prepare', _item.toJson()),
      )).$1,
      400,
    );
    expect(events, ['accept']);
  });

  test(
    'sender waits for acceptance and actual stop before receiver opens',
    () async {
      final stopped = Completer<void>();
      final stopping = Completer<void>();
      final sender = CompanionSender(accountId: () => uid, proof: _proof);
      final sending = sender.send(server.pairingUri!, _item, () async {
        events.add('stopping');
        stopping.complete();
        await stopped.future;
        events.add('stopped');
      }, position: () => const Duration(seconds: 97));
      await stopping.future;
      expect(events, ['accept', 'stopping']);
      stopped.complete();
      await sending;
      expect(events, ['accept', 'stopping', 'stopped', 'open']);
      expect(received!.positionMs, 97000);
    },
  );

  test('decline and failed stop never open a receiver', () async {
    final sender = CompanionSender(accountId: () => uid, proof: _proof);
    accept = false;
    await expectLater(
      sender.send(server.pairingUri!, _item, () async {
        events.add('stop');
      }),
      throwsA(isA<CompanionException>()),
    );
    expect(events, ['accept']);
    accept = true;
    await expectLater(
      sender.send(server.pairingUri!, _item, () async {
        throw StateError('synthetic failure');
      }),
      throwsStateError,
    );
    expect(events, ['accept', 'accept']);
  });

  test('closing and restarting revokes old bearer', () async {
    final old = server.pairingUri!.fragment;
    await server.start(address: InternetAddress.loopbackIPv4);
    expect(
      (await post(
        '/remote',
        {},
        authorization: 'Bearer $old',
        origin: server.pairingUri!.origin,
      )).$1,
      403,
    );
    expect(events, isEmpty);
  });

  test(
    'pairing parser rejects DNS, public addresses, credentials and redirects',
    () {
      final token = companionNonce();
      expect(
        parseCompanionPairing('http://192.168.1.5:4000/#$token').host,
        '192.168.1.5',
      );
      for (final url in [
        'http://example.com:80/#$token',
        'http://8.8.8.8:80/#$token',
        'http://127.0.0.1:80/#$token',
        'http://user:pass@192.168.1.5:80/#$token',
        'http://192.168.1.5:80/next#$token',
        'http://192.168.1.5:80/?url=x#$token',
      ]) {
        expect(
          () => parseCompanionPairing(url),
          throwsA(isA<CompanionException>()),
        );
      }
    },
  );

  test(
    'handoff whitelist never serializes raw URLs and live ignores position',
    () {
      expect(
        () => CompanionHandoff.fromJson({
          ..._item.toJson(),
          'item': 'https://user:password@host/stream',
        }),
        throwsA(isA<CompanionException>()),
      );
      final live = CompanionHandoff.fromJson({
        ..._item.toJson(),
        'kind': 'live',
      });
      expect(live.positionMs, 0);
      expect(
        companionItemId('http://user:password@host/stream'),
        matches(RegExp(r'^[a-f0-9]{64}$')),
      );
    },
  );
}
