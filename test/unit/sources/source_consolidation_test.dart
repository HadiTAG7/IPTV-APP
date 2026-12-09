// Duplicate source detection and merging, and moving lists to a renewed
// subscription. All data is synthetic.
import 'package:flutter_test/flutter_test.dart';
import 'package:iptv_player/core/db/app_db.dart';
import 'package:iptv_player/core/log/ring_log.dart';
import 'package:iptv_player/core/secure/secret_store.dart';
import 'package:iptv_player/core/time/clock.dart';
import 'package:iptv_player/player/engine/player_engine.dart';
import 'package:iptv_player/sources/models.dart';
import 'package:iptv_player/sources/source_consolidation.dart';
import 'package:iptv_player/sources/source_repository.dart';

import '../db/db_test_utils.dart';

SourceRow _row(int id, {AccountStatus status = AccountStatus.unknown}) =>
    SourceRow(
      id: id,
      name: 'S$id',
      kind: SourceKind.xtream,
      url: 'http://tv.example',
      accountStatus: status,
      sortIndex: id,
    );

SourceConfig _xtream(String url, String? user, {String password = 'pw'}) =>
    SourceConfig(
      kind: SourceKind.xtream,
      url: url,
      name: 'x',
      username: user,
      password: password,
    );

void main() {
  group('identity', () {
    test('same server spelling and username are one subscription', () {
      expect(
        sourceIdentity(_xtream('HTTP://TV.example:80/', 'u')),
        sourceIdentity(_xtream('http://tv.example', 'u', password: 'new')),
      );
    });

    test('a different username, port, path case or query is not', () {
      final base = sourceIdentity(_xtream('http://tv.example', 'u'));
      for (final other in [
        _xtream('http://tv.example', 'U'),
        _xtream('http://tv.example:8080', 'u'),
        _xtream('http://tv.example/Panel', 'u'),
        _xtream('http://other.example', 'u'),
      ]) {
        expect(sourceIdentity(other), isNot(base));
      }
      expect(
        sourceIdentity(
          const SourceConfig(
            kind: SourceKind.m3uUrl,
            url: 'http://tv.example/get.php?token=A',
            name: 'm',
          ),
        ),
        isNot(
          sourceIdentity(
            const SourceConfig(
              kind: SourceKind.m3uUrl,
              url: 'http://tv.example/get.php?token=a',
              name: 'm',
            ),
          ),
        ),
      );
    });

    test('files and Xtream entries without a username never match', () {
      expect(sourceIdentity(_xtream('http://tv.example', null)), isNull);
      expect(sourceIdentity(_xtream('http://tv.example', '  ')), isNull);
      expect(
        sourceIdentity(
          const SourceConfig(
            kind: SourceKind.m3uFile,
            url: '/data/list.m3u',
            name: 'f',
          ),
        ),
        isNull,
      );
    });
  });

  group('findDuplicateSources', () {
    final now = DateTime.utc(2026, 12, 9);

    test('keeps the usable account over the active expired one', () {
      final groups = findDuplicateSources(
        [
          (
            _row(1, status: AccountStatus.expired),
            _xtream('http://tv.example', 'u'),
          ),
          (_row(2), _xtream('http://TV.example/', 'u')),
          (_row(3), _xtream('http://tv.example', 'someone-else')),
        ],
        activeId: 1,
        now: now,
      );
      expect(groups, hasLength(1));
      expect(groups.single.keep.id, 2);
      expect(groups.single.others.map((r) => r.id), [1]);
    });

    test('then the active source, then the first one', () {
      List<int> order(int? active) => [
        for (final r in findDuplicateSources(
          [
            (_row(1), _xtream('http://tv.example', 'u')),
            (_row(2), _xtream('http://tv.example', 'u')),
            (_row(3), _xtream('http://tv.example', 'u')),
          ],
          activeId: active,
          now: now,
        ).single.all)
          r.id,
      ];
      expect(order(3), [3, 1, 2]);
      expect(order(null), [1, 2, 3]);
    });
  });

  group('transfer and merge', () {
    late AppDatabase db;
    late SourceRepository repo;
    late SourceConsolidator consolidator;
    late FakeClock clock;

    setUp(() {
      clock = FakeClock(testEpoch);
      db = openTestDb(clock: clock);
      repo = SourceRepository(
        db,
        DbSecretStore(db),
        clock: clock,
        log: RingLog(),
      );
      consolidator = SourceConsolidator(db, repo, clock: clock);
    });

    tearDown(() => db.close());

    Future<int> addXtream(String name, String user) => repo.add(
      SourceConfig(
        kind: SourceKind.xtream,
        url: 'http://tv.example',
        name: name,
        username: user,
        password: 'pw',
      ),
    );

    test('merging duplicates keeps every list, favourite and progress, '
        'then removes the copy', () async {
      final keep = await addXtream('Main', 'u');
      final copy = await addXtream('Main again', 'u');
      for (final id in [keep, copy]) {
        await syncCatalog(
          db,
          id,
          channels: [
            channel('1', name: 'One'),
            channel('2', name: 'Two'),
            channel('3', name: 'Three'),
          ],
          movies: [movie('m1')],
        );
      }
      final lists = db.channelListsDao;
      final keepSports = await lists.createList(
        keep,
        'Sports',
        channels: ['1'],
      );
      final copySports = await lists.createList(
        copy,
        'sports',
        channels: ['2', '1'],
      );
      final copyNews = await lists.createList(copy, 'News', channels: ['3']);
      expect(copySports, isNot(keepSports));
      await db.favoritesDao.setFavorite(copy, ContentKind.live, '3', true);
      await db.favoritesDao.setFavorite(copy, ContentKind.movie, 'm1', true);
      await db.progressDao.saveProgress(
        copy,
        PlayableKind.movie,
        'm1',
        300000,
        5400000,
      );
      await db.prefsDao.setEngine(copy, '2', EngineKind.mpv);
      await db.sourcesDao.setActive(copy);

      final groups = await consolidator.findDuplicates();
      expect(groups.single.all.map((r) => r.id), [copy, keep]);
      // Keep the older source, as the user would after looking.
      final report = await consolidator.merge(
        DuplicateSourceGroup(
          keep: groups.single.others.single,
          others: [groups.single.keep],
        ),
      );

      expect(await repo.byId(copy), isNull);
      expect(await db.sourcesDao.activeSourceId(), keep);
      final kept = await lists.lists(keep);
      expect(kept.map((l) => (l.name, l.count)), [('Sports', 2), ('News', 1)]);
      expect(await lists.channelKeys(kept.first.id), ['1', '2']);
      expect(await lists.listById(copyNews), isNull);
      expect(await db.favoritesDao.favoriteKeys(keep, ContentKind.live), ['3']);
      expect(await db.favoritesDao.favoriteKeys(keep, ContentKind.movie), [
        'm1',
      ]);
      expect(
        (await db.progressDao.progressFor(
          keep,
          PlayableKind.movie,
          'm1',
        ))?.position,
        const Duration(minutes: 5),
      );
      expect((await db.prefsDao.prefsFor(keep, '2')).engine, EngineKind.mpv);
      expect(report.lists, 1);
      expect(report.listEntries, 2);
      expect(report.favorites, 2);
      expect(await consolidator.findDuplicates(), isEmpty);
    });

    test('a group that changed meanwhile is left alone', () async {
      final a = await addXtream('A', 'u');
      final b = await addXtream('B', 'u');
      final group = (await consolidator.findDuplicates()).single;
      await repo.update(
        b,
        _xtream('http://tv.example', 'other').copyWith(name: 'B'),
      );
      await consolidator.merge(group);
      expect(await repo.byId(a), isNotNull);
      expect(await repo.byId(b), isNotNull);
    });

    test(
      'a source edited while the active import stops survives the merge',
      () async {
        final keep = await addXtream('Main', 'u');
        final copy = await addXtream('Duplicate', 'u');
        final group = (await consolidator.findDuplicates()).single;
        repo.beforeDelete = (_) =>
            repo.update(copy, _xtream('http://other.example', 'u'));
        await consolidator.merge(group);
        expect(await repo.byId(keep), isNotNull);
        expect(await repo.byId(copy), isNotNull);
      },
    );

    test('moving lists to a renewed account re-links by name and keeps '
        'the old source', () async {
      final old = await addXtream('Old', 'old-user');
      final renewed = await addXtream('Renewed', 'new-user');
      await syncCatalog(
        db,
        old,
        channels: [
          channel('o1', name: 'Alpha', tvgId: 'alpha'),
          channel('o2', name: 'Beta'),
          channel('o3', name: 'Gone'),
        ],
      );
      await syncCatalog(
        db,
        renewed,
        channels: [
          channel('o1', name: 'Unrelated', tvgId: 'unrelated'),
          channel('o3', name: 'Another channel'),
          channel('n1', name: 'Alpha HD', tvgId: 'alpha'),
          channel('n2', name: 'Beta'),
        ],
      );
      final lists = db.channelListsDao;
      await lists.createList(old, 'Mine', channels: ['o3', 'o2', 'o1']);
      await db.favoritesDao.setFavorite(old, ContentKind.live, 'o1', true);
      await db.favoritesDao.setFavorite(old, ContentKind.movie, '10', true);
      await db.progressDao.saveProgress(
        old,
        PlayableKind.movie,
        '10',
        10000,
        60000,
      );

      final report = await consolidator.moveUserData(old, renewed);
      expect(report.relinked, 2);
      expect(report.unmatched, 1);
      final mine = (await lists.lists(renewed)).single;
      final copied = await lists.channelKeys(mine.id);
      final pending = copied.first;
      expect(pending, startsWith('unmatched:'));
      expect(copied, [pending, 'n2', 'n1']);
      expect(await db.favoritesDao.favoriteKeys(renewed, ContentKind.live), [
        'n1',
      ]);
      expect(
        await db.favoritesDao.favoriteKeys(renewed, ContentKind.movie),
        isEmpty,
      );
      expect(
        await db.progressDao.progressFor(renewed, PlayableKind.movie, '10'),
        isNull,
      );
      // The old source is untouched.
      expect(await lists.channelKeys((await lists.lists(old)).single.id), [
        'o3',
        'o2',
        'o1',
      ]);
      // The unmatched channel keeps its backup name on the new source, so
      // a later sync can still re-link it.
      expect(
        (await db.channelBackupsDao.backupOf(renewed, pending))?.name,
        'Gone',
      );
      await syncCatalog(
        db,
        renewed,
        channels: [
          channel('n1', name: 'Alpha HD', tvgId: 'alpha'),
          channel('n2', name: 'Beta'),
          channel('n3', name: 'Gone'),
        ],
      );
      expect(
        await db.channelBackupsDao.repair(renewed),
        const ChannelRepairReport(relinked: 1),
      );
      expect(await lists.channelKeys(mine.id), ['n3', 'n2', 'n1']);

      // Moving again adds nothing new.
      final again = await consolidator.moveUserData(old, renewed);
      expect(again.listEntries, 0);
      expect(again.favorites, 0);
      expect(await lists.channelKeys(mine.id), ['n3', 'n2', 'n1']);
    });
  });
}
