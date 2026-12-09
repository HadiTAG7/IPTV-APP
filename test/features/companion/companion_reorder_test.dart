import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:iptv_player/core/secure/secret_store.dart';
import 'package:iptv_player/features/companion/companion_catalog.dart';
import 'package:iptv_player/features/companion/companion_service.dart';
import 'package:iptv_player/player/ui/play_request.dart';
import 'package:iptv_player/sources/source_repository.dart';

import '../../support/real_http.dart';
import '../../unit/db/db_test_utils.dart';

void main() {
  useRealHttp();
  test(
    'rapid remote tunes cannot stack players before binding registration',
    () async {
      final db = openTestDb();
      final source = await addSource(db);
      final gen = await db.catalogDao.beginGeneration(source);
      await db.catalogDao.upsertChannels(source, gen, [channel('one')]);
      await db.catalogDao.commitGeneration(source, gen);
      final catalog = CompanionCatalog(
        db,
        SourceRepository(db, InMemorySecretStore()),
      );
      final page = await catalog.channels(source, 'all', '', 0);
      final handle = ((page['channels'] as List).single as Map)['handle'];
      final opening = Completer<PlayRequest>();
      var opens = 0;
      final service = CompanionService(
        catalog: catalog,
        accountId: () => null,
        proof: (_) async => throw StateError('not needed'),
        context: () => null,
        fits: (_) => true,
        open: (request) async {
          opens++;
          opening.complete(request);
        },
      );
      final client = HttpClient();
      try {
        await service.server.start(address: InternetAddress.loopbackIPv4);
        final uri = service.server.pairingUri!;
        Future<int> tune() async {
          final request = await client.postUrl(
            uri.replace(path: '/remote', fragment: ''),
          );
          request.headers
            ..contentType = ContentType.json
            ..set('Origin', uri.origin)
            ..set('Authorization', 'Bearer ${uri.fragment}');
          request.write(jsonEncode({'action': 'tune', 'handle': handle}));
          final response = await request.close();
          await response.drain<void>();
          return response.statusCode;
        }

        final first = tune();
        final request = await opening.future;
        expect(await tune(), 400);
        expect(opens, 1);
        final unregister = service.register(
          CompanionPlaybackBinding(
            request: () => request,
            position: () => Duration.zero,
            control: (_) async {},
            stop: () async {},
            play: (_) async {},
          ),
        );
        expect(await first, 200);
        expect(opens, 1);
        unregister();
      } finally {
        client.close(force: true);
        await service.stop();
        service.dispose();
        await db.close();
      }
    },
  );
  test('phone list move authenticates, validates source and rejects stale order atomically', () async {
    final db = openTestDb();
    final source = await addSource(db);
    final other = await addSource(db, name: 'Other');
    final a = await db.channelListsDao.createList(source, 'News');
    final b = await db.channelListsDao.createList(source, 'Sports');
    final c = await db.channelListsDao.createList(source, 'Films');
    final foreign = await db.channelListsDao.createList(other, 'Other list');
    final service = CompanionService(
      catalog: CompanionCatalog(
        db,
        SourceRepository(db, InMemorySecretStore()),
      ),
      accountId: () => null,
      proof: (_) async => throw StateError('not needed'),
      context: () => null,
      fits: (_) => true,
      open: (_) async {},
    );
    final client = HttpClient();
    try {
      await service.server.start(address: InternetAddress.loopbackIPv4);
      final uri = service.server.pairingUri!;
      Future<(int, Map<String, Object?>)> move(
        int id,
        List<int> expected, {
        bool authorized = true,
      }) async {
        final request = await client.postUrl(
          uri.replace(path: '/remote', fragment: ''),
        );
        request.headers
          ..contentType = ContentType.json
          ..set('Origin', uri.origin)
          ..set(
            'Authorization',
            authorized ? 'Bearer ${uri.fragment}' : 'Bearer wrong',
          );
        request.write(
          jsonEncode({
            'action': 'moveList',
            'source': source,
            'listId': id,
            'direction': -1,
            'expected': expected,
          }),
        );
        final response = await request.close();
        return (
          response.statusCode,
          jsonDecode(await utf8.decoder.bind(response).join())
              as Map<String, Object?>,
        );
      }

      Future<List<int>> order() async => [
        for (final row in await db.channelListsDao.lists(source)) row.id,
      ];
      expect((await move(b, [a, b, c], authorized: false)).$1, 403);
      expect(await order(), [a, b, c]);
      expect((await move(foreign, [a, b, c])).$1, 400);
      expect((await move(b, [a, b, foreign])).$2['error'], 'staleOrder');
      expect(await order(), [a, b, c]);
      expect((await move(b, [a, b, c])).$1, 200);
      expect(await order(), [b, a, c]);
      expect((await move(c, [a, b, c])).$2['error'], 'staleOrder');
      expect(await order(), [b, a, c]);
      expect((await move(c, [b, a, c])).$1, 200);
      expect(await order(), [b, c, a]);
      expect(
        [for (final row in await db.channelListsDao.lists(other)) row.id],
        [foreign],
      );
    } finally {
      client.close(force: true);
      await service.stop();
      service.dispose();
      await db.close();
    }
  });
}
