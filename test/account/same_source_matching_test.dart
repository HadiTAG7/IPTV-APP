import 'package:flutter_test/flutter_test.dart';
import 'package:iptv_player/account/local_sync_store.dart';
import 'package:iptv_player/sources/models.dart';
import 'package:iptv_player/sources/source_repository.dart'
    show normalizeSourceUrlForMatch;

import '../unit/db/db_test_utils.dart';

void main() {
  test('HTTP spelling normalizes while endpoint and credential differences survive', () {
    const base = 'https://tv.example/Live/list';
    for (final url in [
      'HTTP://TV.EXAMPLE:80/Live//list/',
      'https://Tv.Example:443/Live/./other/../list',
      'http://tv.example/Live/list',
    ]) {
      expect(normalizeSourceUrlForMatch(url), normalizeSourceUrlForMatch(base));
    }
    for (final url in [
      'https://tv.example/live/list',
      'https://tv.example/Live%2Flist',
      'https://tv.example:80/Live/list',
      'http://tv.example:443/Live/list',
      'https://tv.example:8080/Live/list',
      'https://user@tv.example/Live/list',
      '$base?token=AbC',
      '$base#part',
    ]) {
      expect(
        normalizeSourceUrlForMatch(url),
        isNot(normalizeSourceUrlForMatch(base)),
      );
    }
    expect(
      normalizeSourceUrlForMatch('$base?token=A%2Fb'),
      isNot(normalizeSourceUrlForMatch('$base?token=A/b')),
    );
    expect(normalizeSourceUrlForMatch('relative/path/'), 'relative/path/');
  });

  test('first link adopts only the source with matching kind, URL and exact Xtream username', () async {
    final local = openTestDb();
    final account = openTestDb();
    addTearDown(local.close);
    addTearDown(account.close);
    for (final name in ['User', 'user', 'another']) {
      await account.sourcesDao.create(
        SourceConfig(
          kind: SourceKind.xtream,
          url: 'http://tv.example:80/Panel/',
          name: name,
          username: name,
          password: 'old',
        ),
      );
    }
    await account.sourcesDao.create(
      const SourceConfig(
        kind: SourceKind.m3uUrl,
        url: 'http://tv.example:80/Panel/',
        name: 'playlist',
      ),
    );
    for (final name in ['user', 'User', 'local']) {
      await local.sourcesDao.create(
        SourceConfig(
          kind: SourceKind.xtream,
          url: 'https://TV.example:443//Panel',
          name: name,
          username: name,
          password: 'new',
        ),
      );
    }
    final remote = await LocalSyncStore(account).export();
    final sync = LocalSyncStore(local);
    await sync.export();
    await sync.link(remote);
    final result = await sync.export();
    final linked = result.entries.where((e) => e.value['type'] == 'source');
    expect(linked, hasLength(3));
    for (final entry in linked) {
      final name = entry.value['username'];
      if (name == 'local') {
        expect(remote.containsKey(entry.key), isFalse);
      } else {
        expect(remote[entry.key]?['username'], name);
      }
    }
  });

  test('playlist links keep query credentials and incomplete Xtream accounts separate', () async {
    final local = openTestDb();
    final account = openTestDb();
    addTearDown(local.close);
    addTearDown(account.close);
    for (final (db, base) in [
      (account, 'http://TV.example:80//list/'),
      (local, 'https://tv.example/list'),
    ]) {
      await db.sourcesDao.create(
        SourceConfig(
          kind: SourceKind.xtream,
          url: '$base?token=A',
          name: 'incomplete',
        ),
      );
      await db.sourcesDao.create(
        SourceConfig(
          kind: SourceKind.m3uUrl,
          url: '$base?token=A',
          name: 'playlist',
        ),
      );
    }
    await local.sourcesDao.create(
      const SourceConfig(
        kind: SourceKind.m3uUrl,
        url: 'https://tv.example/list?token=a',
        name: 'other token',
      ),
    );
    final remote = await LocalSyncStore(account).export();
    final sync = LocalSyncStore(local);
    await sync.link(remote);
    final linked = (await sync.export()).entries.where(
      (e) => e.value['type'] == 'source',
    );
    expect(linked, hasLength(3));
    for (final entry in linked) {
      expect(remote.containsKey(entry.key), entry.value['name'] == 'playlist');
    }
  });
}
