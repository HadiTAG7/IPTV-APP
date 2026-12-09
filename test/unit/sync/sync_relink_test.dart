// A sync that brings channels under new keys (a renewed subscription)
// re-links the user's lists and favourites. All data is synthetic.
import 'package:flutter_test/flutter_test.dart';
import 'package:iptv_player/core/db/app_db.dart';
import 'package:iptv_player/core/log/ring_log.dart';
import 'package:iptv_player/core/secure/secret_store.dart';
import 'package:iptv_player/core/time/clock.dart';
import 'package:iptv_player/sources/models.dart';
import 'package:iptv_player/sources/source_adapter.dart';
import 'package:iptv_player/sources/source_repository.dart';
import 'package:iptv_player/sources/sync/sync_service.dart';

import '../db/db_test_utils.dart';

void main() {
  late AppDatabase db;
  late SourceRepository repo;
  late SyncService sync;
  var channels = <ChannelData>[];

  setUp(() {
    final clock = FakeClock(DateTime.utc(2026, 12, 9, 9));
    db = openTestDb(clock: clock);
    final log = RingLog();
    repo = SourceRepository(db, DbSecretStore(db), clock: clock, log: log);
    sync = SyncService(
      db,
      repo,
      clock: clock,
      runner: InlineSyncRunner((_) => _ListAdapter(() => channels)),
      log: log,
    );
  });

  tearDown(() async {
    sync.dispose();
    await db.close();
  });

  test('channels under new keys are re-linked; the rest stay', () async {
    final id = await repo.add(
      const SourceConfig(
        kind: SourceKind.m3uUrl,
        url: 'http://127.0.0.1:9/list.m3u',
        name: 'Home',
      ),
    );
    channels = [
      channel('a1', name: 'Alpha', tvgId: 'alpha'),
      channel('b1', name: 'Beta'),
      channel('c1', name: 'Gamma'),
    ];
    final first = await sync.syncAndWait(id);
    expect(first.isDone, isTrue, reason: '${first.error}');
    expect(first.relinked, 0);
    final list = await db.channelListsDao.createList(
      id,
      'Mine',
      channels: ['c1', 'a1', 'b1'],
    );
    await db.favoritesDao.setFavorite(id, ContentKind.live, 'b1', true);

    channels = [
      channel('a2', name: 'Alpha', tvgId: 'alpha'),
      channel('b2', name: 'Beta'),
      channel('b3', name: 'beta'), // Two Betas now: ambiguous.
    ];
    final renewed = await sync.syncAndWait(id);
    expect(renewed.isDone, isTrue, reason: '${renewed.error}');
    expect(renewed.relinked, 1);
    expect(renewed.unmatched, 3); // Gamma, and Beta in the list and favs.
    expect(await db.channelListsDao.channelKeys(list), ['c1', 'a2', 'b1']);
    expect(await db.favoritesDao.favoriteKeys(id, ContentKind.live), ['b1']);

    // A blank answer keeps the stored channels and re-links nothing.
    channels = [];
    final blank = await sync.syncAndWait(id);
    expect(blank.isDone, isFalse);
    expect(await db.channelListsDao.channelKeys(list), ['c1', 'a2', 'b1']);
  });
}

class _ListAdapter implements SourceAdapter {
  _ListAdapter(this.channels);

  final List<ChannelData> Function() channels;

  @override
  SourceCapabilities get caps => const SourceCapabilities();

  @override
  Future<AccountInfo> verify() async =>
      const AccountInfo(status: AccountStatus.active);

  @override
  Stream<SyncBatch> fetchCatalog([SyncScope scope = SyncScope.all]) async* {
    final items = channels();
    if (items.isNotEmpty) {
      yield CategoriesBatch([category(ContentKind.live, 'news')]);
      yield ChannelsBatch(items);
    }
    yield const PhaseDoneBatch(ContentKind.live);
    yield const PhaseDoneBatch(ContentKind.movie);
    yield const PhaseDoneBatch(ContentKind.series);
  }

  @override
  Future<SeriesDetail> seriesDetail(String seriesKey) =>
      throw UnimplementedError();

  @override
  Future<MovieDetail?> movieDetail(String movieKey) async => null;

  @override
  StreamRequest resolve(PlayableRef ref, {Duration? startAt}) =>
      throw UnimplementedError();

  @override
  List<EpgSourceSpec> epgSpecs() => const [];

  @override
  void close() {}
}
