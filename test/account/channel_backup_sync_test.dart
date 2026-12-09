// Backup names of kept channels travel with their account entries, so a new
// device restoring a list can re-link it once its catalog gives the channel
// a new key. All data is synthetic; no remote service is contacted.
import 'package:flutter_test/flutter_test.dart';
import 'package:iptv_player/account/account_controller.dart';
import 'package:iptv_player/account/local_sync_store.dart';
import 'package:iptv_player/account/sync_model.dart';
import 'package:iptv_player/core/db/app_db.dart';
import 'package:iptv_player/sources/models.dart';

import '../unit/db/db_test_utils.dart';
import 'account_sync_test.dart' show Cloud, FakeApi, MemoryVault;

Iterable<Map<String, Object?>> _ofType(SyncData data, String type) =>
    data.values.where((r) => r['type'] == type);

void main() {
  late AppDatabase phone;
  late AppDatabase tv;
  late Cloud cloud;
  late AccountController a;
  late AccountController b;
  setUp(() {
    phone = openTestDb();
    tv = openTestDb();
    cloud = Cloud();
    a = AccountController(db: phone, api: FakeApi(cloud), vault: MemoryVault());
    b = AccountController(db: tv, api: FakeApi(cloud), vault: MemoryVault());
  });
  tearDown(() async {
    a.dispose();
    b.dispose();
    await phone.close();
    await tv.close();
  });
  Future<int> seed(AppDatabase db) => db.sourcesDao.create(
    const SourceConfig(
      kind: SourceKind.xtream,
      name: 'Sports',
      url: 'https://provider.example',
      username: 'sample',
      password: 'private-password',
    ),
  );
  Future<void> login(AccountController c) =>
      c.authenticate('owner@example.test', 'sample-password');

  /// A list and a live favourite of channel `old-a` (and `old-b` in the
  /// list), whose backups the catalog here gives.
  Future<({int id, int list})> keepChannels({bool backups = true}) async {
    final id = await seed(phone);
    if (backups) {
      await syncCatalog(
        phone,
        id,
        channels: [
          channel('old-a', name: 'Alpha HD', tvgId: 'alpha'),
          channel('old-b', name: 'Beta'),
        ],
      );
    }
    final list = await phone.channelListsDao.createList(
      id,
      'Mine',
      channels: ['old-b', 'old-a'],
    );
    await phone.favoritesDao.setFavorite(id, ContentKind.live, 'old-a', true);
    await phone.favoritesDao.setFavorite(id, ContentKind.movie, 'film', true);
    if (backups) await phone.channelBackupsDao.snapshot(id);
    return (id: id, list: list);
  }

  /// What the sync of a renewed catalog does on [db]: backups first, then
  /// the catalog, then the repair.
  Future<ChannelRepairReport> renew(AppDatabase db, int id) async {
    await db.channelBackupsDao.snapshot(id);
    await syncCatalog(
      db,
      id,
      channels: [
        channel('new-a', name: 'Alpha FHD', tvgId: 'alpha'),
        channel('new-b', name: 'Beta'),
      ],
    );
    return db.channelBackupsDao.repair(id);
  }

  test('entries carry only the channel name and guide ID, and only live '
      'ones', () async {
    await keepChannels();
    await login(a);
    final items = _ofType(cloud.data, 'item').toList();
    expect(items, hasLength(2));
    final alpha = items.firstWhere((i) => i['key'] == 'old-a');
    expect(alpha['channelName'], 'Alpha HD');
    expect(alpha['tvgId'], 'alpha');
    final beta = items.firstWhere((i) => i['key'] == 'old-b');
    expect(beta['channelName'], 'Beta');
    expect(beta.containsKey('tvgId'), isFalse);
    final favorites = _ofType(cloud.data, 'favorite').toList();
    final live = favorites.firstWhere((f) => f['kind'] == 'live');
    expect(live['channelName'], 'Alpha HD');
    final movie = favorites.firstWhere((f) => f['kind'] == 'movie');
    expect(movie.keys.any(channelBackupFields.contains), isFalse);
    for (final r in [...items, ...favorites]) {
      expect(
        r.keys.toSet().difference(syncFields[r['type']]!),
        isEmpty,
        reason: '$r',
      );
      expect(r.values, isNot(contains('private-password')));
    }
  });

  test('a list and live favourite restored on a new device re-link once its '
      'catalog gives the channel a new key', () async {
    final phoneIds = await keepChannels();
    await login(a);
    await login(b);
    final tid = (await tv.sourcesDao.all()).single.id;
    // Restored before any catalog here: the backups came from the account.
    expect(
      (await tv.channelBackupsDao.backupOf(tid, 'old-a'))?.name,
      'Alpha HD',
    );
    expect((await tv.channelBackupsDao.backupOf(tid, 'old-a'))?.tvgId, 'alpha');

    // Nothing more to send: what was received exports as received.
    final version = cloud.version;
    await b.sync();
    await b.sync(force: true);
    expect(cloud.version, version);

    expect(await renew(tv, tid), const ChannelRepairReport(relinked: 3));
    final list = (await tv.channelListsDao.lists(tid)).single;
    expect(await tv.channelListsDao.channelKeys(list.id), ['new-b', 'new-a']);
    expect(await tv.favoritesDao.favoriteKeys(tid, ContentKind.live), [
      'new-a',
    ]);

    // The re-link reaches the account and the first device, with the new
    // backups, and the old keys stay deleted.
    await b.sync();
    await a.sync();
    expect(await phone.channelListsDao.channelKeys(phoneIds.list), [
      'new-b',
      'new-a',
    ]);
    expect(
      await phone.favoritesDao.favoriteKeys(phoneIds.id, ContentKind.live),
      ['new-a'],
    );
    final items = _ofType(cloud.data, 'item').toList();
    expect(items.map((i) => i['key']), unorderedEquals(['new-a', 'new-b']));
    expect(
      items.firstWhere((i) => i['key'] == 'new-a')['channelName'],
      'Alpha FHD',
    );
    expect(cloud.deleted.where((k) => k.endsWith(':old-a')), hasLength(2));
  });

  test('records of an earlier version restore as before, and a device '
      'with backups adds them in the background without moving '
      'anything', () async {
    final ids = await keepChannels(backups: false);
    await login(a);
    expect(
      _ofType(cloud.data, 'item').any((i) => i.containsKey('channelName')),
      isFalse,
    );
    await login(b);
    final tid = (await tv.sourcesDao.all()).single.id;
    expect(await tv.channelBackupsDao.all(), isEmpty);
    // Nothing to re-link with: the entries stay as they were.
    expect(await renew(tv, tid), const ChannelRepairReport(unmatched: 3));
    final list = (await tv.channelListsDao.lists(tid)).single;
    expect(await tv.channelListsDao.channelKeys(list.id), ['old-b', 'old-a']);

    // The first device's catalog gives backups; its next sync after a
    // restart sends them with the entries, positions unchanged.
    await syncCatalog(
      phone,
      ids.id,
      channels: [
        channel('old-a', name: 'Alpha HD', tvgId: 'alpha'),
        channel('old-b', name: 'Beta'),
      ],
    );
    await phone.channelBackupsDao.snapshot(ids.id);
    final before = SyncData.of(cloud.data);
    final vault = a.vault;
    a.dispose();
    a = AccountController(db: phone, api: FakeApi(cloud), vault: vault);
    await a.start();
    expect(a.view.error, isNull);
    final changes = syncChanges(before, cloud.data);
    expect(changes.values.every((r) => r != null), isTrue);
    for (final MapEntry(:key, :value) in changes.entries) {
      final old = before[key]!;
      expect(
        {...value!}..removeWhere((k, _) => channelBackupFields.contains(k)),
        old,
      );
    }
    expect(changes.keys.where((k) => k.startsWith('item:')), hasLength(2));
    expect(changes.keys.where((k) => k.startsWith('favorite:')), hasLength(1));
  });

  test(
    'a backup-only change cannot revive an entry deleted elsewhere',
    () async {
      final ids = await keepChannels();
      await login(a);
      await login(b);
      final tid = (await tv.sourcesDao.all()).single.id;
      final list = (await tv.channelListsDao.lists(tid)).single;
      await tv.channelListsDao.setChannel(list.id, 'old-a', false);
      await tv.favoritesDao.setFavorite(tid, ContentKind.live, 'old-a', false);
      await b.sync();
      // Meanwhile the first device's catalog renamed the channel.
      await syncCatalog(
        phone,
        ids.id,
        channels: [
          channel('old-a', name: 'Alpha UHD', tvgId: 'alpha2'),
          channel('old-b', name: 'Beta'),
        ],
      );
      await phone.channelBackupsDao.snapshot(ids.id);
      await phone.favoritesDao.setFavorite(ids.id, ContentKind.live, 'x', true);
      await a.sync();
      await b.sync();
      expect(await phone.channelListsDao.channelKeys(ids.list), ['old-b']);
      expect(await phone.favoritesDao.favoriteKeys(ids.id, ContentKind.live), [
        'x',
      ]);
      expect(await tv.channelListsDao.channelKeys(list.id), ['old-b']);
      expect(cloud.data.values.any((r) => r['key'] == 'old-a'), isFalse);
    },
  );

  test('pending changes: tombstones beat backup-only edits; a real change '
      'merges with them', () {
    const key = 'item:l:k';
    final base = <String, Map<String, Object?>>{
      key: {
        'type': 'item',
        'list': 'l',
        'key': 'k',
        'position': 0,
        'addedAt': 1,
      },
    };
    final named = {
      key: {...base[key]!, 'channelName': 'Alpha', 'tvgId': 'alpha'},
    };
    // Deleted elsewhere: the backup added here does not bring it back.
    expect(pendingSyncChanges(base, {}, {key}, named), isEmpty);
    // Still in the account: the backup goes up.
    expect(pendingSyncChanges(base, base, {}, named), {key: named[key]});
    // Lost without a tombstone: sent again, as before.
    expect(pendingSyncChanges(base, {}, {}, named), {key: named[key]});
    // Changed elsewhere (an older version moved it): both changes kept.
    final moved = {
      key: {...base[key]!, 'position': 3},
    };
    expect(pendingSyncChanges(base, moved, {}, named)[key], {
      ...named[key]!,
      'position': 3,
    });
  });

  test('applying an account copy round-trips backups and keeps local ones '
      'the account lacks', () async {
    final ids = await keepChannels();
    final store = LocalSyncStore(phone);
    final exported = await store.export();
    expect(syncChanges(exported, await store.export()), isEmpty);

    // An earlier version's copy, without backups: they stay here.
    final bare = {
      for (final e in exported.entries)
        e.key: {
          for (final f in e.value.entries)
            if (!channelBackupFields.contains(f.key)) f.key: f.value,
        },
    };
    await store.apply(bare);
    expect(
      (await phone.channelBackupsDao.backupOf(ids.id, 'old-a'))?.name,
      'Alpha HD',
    );

    // The account's backups replace those here, and export as received.
    final renamed = SyncData.of(exported);
    final itemKey = renamed.keys.singleWhere(
      (k) => k.startsWith('item:') && k.endsWith(':old-a'),
    );
    renamed[itemKey] = {
      ...renamed[itemKey]!,
      'channelName': 'Alpha (elsewhere)',
    }..remove('tvgId');
    final favoriteKey = renamed.keys.singleWhere(
      (k) => k.startsWith('favorite:') && k.endsWith(':live:old-a'),
    );
    renamed[favoriteKey] = {
      ...renamed[favoriteKey]!,
      'channelName': 'Alpha (elsewhere)',
    }..remove('tvgId');
    await store.apply(renamed);
    final backup = await phone.channelBackupsDao.backupOf(ids.id, 'old-a');
    expect(backup?.name, 'Alpha (elsewhere)');
    expect(backup?.nameNorm, isNotEmpty);
    expect(backup?.tvgId, isNull);
    expect(syncChanges(renamed, await store.export()), isEmpty);
  });
}
