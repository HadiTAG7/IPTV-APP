import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:iptv_player/core/db/app_db.dart';
import 'package:iptv_player/core/secure/secret_store.dart';
import 'package:iptv_player/features/companion/companion_catalog.dart';
import 'package:iptv_player/features/companion/companion_protocol.dart';
import 'package:iptv_player/player/ui/play_request.dart';
import 'package:iptv_player/sources/models.dart';
import 'package:iptv_player/sources/source_repository.dart';

import '../../unit/db/db_test_utils.dart';

void main() {
  late AppDatabase db;
  late CompanionCatalog catalog;
  late int source;
  setUp(() async {
    db = openTestDb();
    source = await addSource(db);
    catalog = CompanionCatalog(db, SourceRepository(db, InMemorySecretStore()));
    await db.settingsDao.setJson('account_sync_ids_v1', {
      'source:$source': 'a' * 64,
    });
    final generation = await db.catalogDao.beginGeneration(source);
    await db.catalogDao.upsertChannels(source, generation, [
      ChannelData(
        key: 'http://test-user:test-password@invalid/live/1',
        name: 'News',
        url: 'http://invalid/private-url',
        categoryKeys: ['news'],
      ),
      channel('two', name: 'Arabic News'),
    ]);
    await db.catalogDao.upsertMovies(source, generation, [
      const MovieData(
        key: 'film',
        name: 'Film',
        url: 'http://invalid/private-film',
        ext: 'mp4',
      ),
    ]);
    await db.catalogDao.commitGeneration(source, generation);
  });
  tearDown(() => db.close());

  test(
    'phone response exposes opaque handles, names and no stream credentials',
    () async {
      final response = await catalog.channels(source, 'all', '', 0);
      final encoded = jsonEncode(response);
      expect(encoded, isNot(contains('http')));
      expect(encoded, isNot(contains('test-password')));
      final rows = response['channels'] as List;
      expect(rows, hasLength(2));
      final handle = (rows.first as Map)['handle'] as String;
      expect(catalog.requestFor(handle).sourceId, source);
      catalog.clear();
      expect(
        () => catalog.requestFor(handle),
        throwsA(isA<CompanionException>()),
      );
    },
  );

  test('global channel search returns usable tune requests', () async {
    final response = await catalog.channels(source, 'all', 'Arabic', 0);
    final rows = response['channels'] as List;
    expect(rows, hasLength(1));
    final handle = (rows.single as Map)['handle'] as String;
    expect(catalog.requestFor(handle).item.key, 'two');
  });

  test(
    'handoff resolves stable cloud source and local movie with exact resume',
    () async {
      final row = (await db.catalogDao.movieByKey(source, 'film'))!;
      final handoff = await catalog.describe(
        PlayRequest(sourceId: source, item: row.toPlayable()),
        const Duration(seconds: 123),
      );
      expect(jsonEncode(handoff.toJson()), isNot(contains('private-film')));
      final resolved = await catalog.resolve(handoff);
      expect(resolved.sourceId, source);
      expect(resolved.item.url, 'http://invalid/private-film');
      expect(resolved.startAt, const Duration(seconds: 123));
    },
  );

  test('live handoff cannot carry seek position', () async {
    final row = (await db.catalogDao.channelByKey(source, 'two'))!;
    final handoff = await catalog.describe(
      PlayRequest(sourceId: source, item: row.toPlayable()),
      const Duration(minutes: 5),
    );
    expect(handoff.positionMs, 0);
    final resolved = await catalog.resolve(handoff);
    expect(resolved.isLive, isTrue);
    expect(resolved.startAt, isNull);
  });

  test('missing cloud identity or catalog entry fails rather than accepting raw stream', () async {
    await expectLater(
      catalog.resolve(
        CompanionHandoff(
          source: 'b' * 64,
          item: 'c' * 64,
          kind: 'live',
          positionMs: 0,
        ),
      ),
      throwsA(isA<CompanionException>()),
    );
    await expectLater(
      catalog.resolve(
        CompanionHandoff(
          source: 'a' * 64,
          item: 'c' * 64,
          kind: 'movie',
          positionMs: 0,
        ),
      ),
      throwsA(isA<CompanionException>()),
    );
  });
}
