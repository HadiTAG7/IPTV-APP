// Backup names of kept channels and the safe re-linking after a renewal.
// All data is synthetic.
import 'package:flutter_test/flutter_test.dart';
import 'package:iptv_player/core/db/app_db.dart';
import 'package:iptv_player/core/time/clock.dart';
import 'package:iptv_player/sources/models.dart';

import 'db_test_utils.dart';

void main() {
  late AppDatabase db;
  late ChannelBackupsDao dao;
  late int src;

  setUp(() async {
    db = openTestDb(clock: FakeClock(testEpoch));
    dao = db.channelBackupsDao;
    src = await addSource(db);
  });

  tearDown(() => db.close());

  Future<void> keep(String key, {int? list}) async {
    if (list == null) {
      await db.favoritesDao.setFavorite(src, ContentKind.live, key, true);
    } else {
      await db.channelListsDao.setChannel(list, key, true);
    }
  }

  test('snapshot saves kept channels only and drops released ones', () async {
    await syncCatalog(
      db,
      src,
      channels: [
        channel('1', name: 'News One', tvgId: 'news.one'),
        channel('2', name: 'Sport Two'),
        channel('3', name: 'Not kept'),
      ],
    );
    final list = await db.channelListsDao.createList(src, 'Mine');
    await keep('1');
    await keep('2', list: list);
    await dao.snapshot(src);

    expect((await dao.backupOf(src, '1'))?.name, 'News One');
    expect((await dao.backupOf(src, '1'))?.tvgId, 'news.one');
    expect((await dao.backupOf(src, '2'))?.nameNorm, 'sport two');
    expect(await dao.backupOf(src, '3'), isNull);

    await db.favoritesDao.setFavorite(src, ContentKind.live, '1', false);
    await dao.snapshot(src);
    expect(await dao.backupOf(src, '1'), isNull);
    expect(await dao.backupOf(src, '2'), isNotNull);
  });

  test('a renewed catalog re-links entries by guide ID, then by name, '
      'keeping positions and dates', () async {
    await syncCatalog(
      db,
      src,
      channels: [
        channel('old-a', name: 'Alpha HD', tvgId: 'alpha'),
        channel('old-b', name: 'Beta'),
        channel('stay', name: 'Stay'),
      ],
    );
    final list = await db.channelListsDao.createList(src, 'Mine');
    for (final k in ['old-b', 'stay', 'old-a']) {
      await keep(k, list: list);
    }
    await keep('old-a');
    await db.prefsDao.setAudioLang(src, 'old-a', 'ar');
    await dao.snapshot(src);

    // The renewed account: new keys, and Alpha renamed but same guide ID.
    await syncCatalog(
      db,
      src,
      channels: [
        channel('new-a', name: 'Alpha FHD', tvgId: 'alpha'),
        channel('new-b', name: 'Beta'),
        channel('stay', name: 'Stay'),
      ],
    );
    final report = await dao.repair(src);

    expect(report, const ChannelRepairReport(relinked: 3));
    expect(await db.channelListsDao.channelKeys(list), [
      'new-b',
      'stay',
      'new-a',
    ]);
    expect(await db.favoritesDao.favoriteKeys(src, ContentKind.live), [
      'new-a',
    ]);
    final page = await db.channelListsDao.channelsPage(list);
    expect(page.every((i) => i.available), isTrue);
    expect(page.first.addedAt, testEpoch);
    expect((await db.prefsDao.prefsFor(src, 'new-a')).audioLang, 'ar');
    // The new keys are backed up for the next renewal.
    expect((await dao.backupOf(src, 'new-a'))?.name, 'Alpha FHD');
  });

  test('ambiguous, unknown and already-kept matches are left as they '
      'were; nothing is deleted', () async {
    await syncCatalog(
      db,
      src,
      channels: [
        channel('dup', name: 'Twin'),
        channel('gone', name: 'Vanished'),
        channel('held', name: 'Held'),
        channel('x1', name: 'Same'),
        channel('x2', name: 'Same Other'),
      ],
    );
    final list = await db.channelListsDao.createList(src, 'Mine');
    for (final k in ['dup', 'gone', 'held', 'x1', 'x2']) {
      await keep(k, list: list);
    }
    await dao.snapshot(src);

    await syncCatalog(
      db,
      src,
      channels: [
        // Two channels now carry the name: ambiguous.
        channel('t1', name: 'Twin'),
        channel('t2', name: 'twin'),
        // `held` came back under a key the list already holds.
        channel('held-new', name: 'Held'),
        // `x1` is back under a new key; `x2` has no channel any more.
        channel('same', name: 'Same'),
      ],
    );
    await db.channelListsDao.setChannel(list, 'held-new', true);
    final before = await db.channelListsDao.channelKeys(list);
    final report = await dao.repair(src);

    expect(report.relinked, 1); // Only x1 → same (x2 has another name).
    expect(report.unmatched, 4);
    final after = await db.channelListsDao.channelKeys(list);
    expect(after.length, before.length);
    expect(after, containsAll(['dup', 'gone', 'held', 'held-new', 'same']));
  });

  test('two missing channels with one match are both left alone', () async {
    await syncCatalog(
      db,
      src,
      channels: [
        channel('a', name: 'Same', tvgId: 'id.same'),
        channel('b', name: 'Same', tvgId: 'id.same'),
        channel('c', name: 'Keep me'),
      ],
    );
    final list = await db.channelListsDao.createList(src, 'Mine');
    await keep('a', list: list);
    await keep('b', list: list);
    await dao.snapshot(src);
    await syncCatalog(
      db,
      src,
      channels: [
        channel('n', name: 'Same', tvgId: 'id.same'),
        channel('c', name: 'Keep me'),
      ],
    );
    expect(await dao.repair(src), const ChannelRepairReport(unmatched: 2));
    expect(await db.channelListsDao.channelKeys(list), ['a', 'b']);
  });

  test('no repair against a source without live channels', () async {
    await syncCatalog(db, src, channels: [channel('a', name: 'A')]);
    await keep('a');
    await dao.snapshot(src);
    await syncCatalog(db, src, movies: [movie('m')]);
    expect(await dao.repair(src), const ChannelRepairReport(unmatched: 1));
    expect(await db.favoritesDao.favoriteKeys(src, ContentKind.live), ['a']);
  });

  test('backups follow their source when it is deleted', () async {
    await syncCatalog(db, src, channels: [channel('a', name: 'A')]);
    await keep('a');
    await dao.snapshot(src);
    await db.sourcesDao.deleteSource(src);
    expect(await countRows(db, 'channel_backups'), 0);
  });
}
