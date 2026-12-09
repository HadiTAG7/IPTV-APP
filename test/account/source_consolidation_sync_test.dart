// What account sync uploads after a merge of duplicate sources and after a
// renewal re-linked list entries. All data is synthetic.
import 'package:flutter_test/flutter_test.dart';
import 'package:iptv_player/account/local_sync_store.dart';
import 'package:iptv_player/account/sync_model.dart';
import 'package:iptv_player/core/log/ring_log.dart';
import 'package:iptv_player/core/secure/secret_store.dart';
import 'package:iptv_player/sources/models.dart';
import 'package:iptv_player/sources/source_consolidation.dart';
import 'package:iptv_player/sources/source_repository.dart';

import '../unit/db/db_test_utils.dart';

Iterable<Map<String, Object?>> _ofType(SyncData data, String type) =>
    data.values.where((r) => r['type'] == type);

void main() {
  test('a merge uploads the kept source with every list and removes the '
      'copy', () async {
    final db = openTestDb();
    addTearDown(db.close);
    final repo = SourceRepository(db, DbSecretStore(db), log: RingLog());
    Future<int> add(String name) => repo.add(
      SourceConfig(
        kind: SourceKind.xtream,
        url: 'http://tv.example',
        name: name,
        username: 'u',
        password: 'pw',
      ),
    );
    final keep = await add('Main');
    final copy = await add('Main copy');
    for (final id in [keep, copy]) {
      await syncCatalog(db, id, channels: [channel('1'), channel('2')]);
    }
    await db.channelListsDao.createList(keep, 'Sports', channels: ['1']);
    await db.channelListsDao.createList(copy, 'SPORTS', channels: ['2']);
    await db.channelListsDao.createList(copy, 'News', channels: ['1']);
    final store = LocalSyncStore(db);
    final before = await store.export();
    expect(_ofType(before, 'source'), hasLength(2));

    final consolidator = SourceConsolidator(db, repo);
    await consolidator.merge((await consolidator.findDuplicates()).single);
    final after = await store.export();

    final sources = _ofType(after, 'source').toList();
    expect(sources.single['name'], 'Main');
    final sid = sources.single['source'];
    final lists = _ofType(after, 'list').toList();
    expect(lists.map((l) => l['name']), unorderedEquals(['Sports', 'News']));
    expect(lists.every((l) => l['source'] == sid), isTrue);
    final sports = lists.firstWhere((l) => l['name'] == 'Sports')['list'];
    expect(
      _ofType(
        after,
        'item',
      ).where((i) => i['list'] == sports).map((i) => i['key']),
      unorderedEquals(['1', '2']),
    );
    // The copy's records go: the account deletes them on other devices.
    final changes = syncChanges(before, after);
    final copySid = _ofType(
      before,
      'source',
    ).firstWhere((s) => s['source'] != sid)['source'];
    expect(changes['source:$copySid'], isNull);
    expect(changes.containsKey('source:$copySid'), isTrue);
  });

  test('a re-link uploads the new key in place of the old one', () async {
    final db = openTestDb();
    addTearDown(db.close);
    final src = await addSource(db);
    await syncCatalog(db, src, channels: [channel('old', name: 'Alpha')]);
    final list = await db.channelListsDao.createList(
      src,
      'Mine',
      channels: ['old'],
    );
    await db.channelBackupsDao.snapshot(src);
    final store = LocalSyncStore(db);
    final before = await store.export();
    await syncCatalog(db, src, channels: [channel('new', name: 'Alpha')]);
    await db.channelBackupsDao.repair(src);
    final after = await store.export();

    final items = _ofType(after, 'item').toList();
    expect(items.single['key'], 'new');
    expect(items.single['position'], 0);
    final lid = _ofType(before, 'list').single['list'];
    expect(_ofType(after, 'list').single['list'], lid);
    final changes = syncChanges(before, after);
    expect(changes.keys, unorderedEquals(['item:$lid:old', 'item:$lid:new']));
    expect(await db.channelListsDao.channelKeys(list), ['new']);
  });
}
