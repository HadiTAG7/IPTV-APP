// Sources screen: merging duplicate sources, renewing a subscription and
// the re-link notice after a sync. All data is synthetic.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iptv_player/app/home_shell.dart';
import 'package:iptv_player/core/db/app_db.dart';
import 'package:iptv_player/core/time/clock.dart';
import 'package:iptv_player/features/sources/source_editor_screen.dart';
import 'package:iptv_player/features/sources/sources_screen.dart';
import 'package:iptv_player/sources/models.dart';
import 'package:iptv_player/sources/sync/sync_progress.dart';

import '../../unit/db/db_test_utils.dart' show channel, syncCatalog;
import 'support.dart';

final _now = DateTime(2026, 12, 9, 12);

Widget _pages(HomeTab tab) =>
    tab == HomeTab.sources ? const SourcesScreen() : FakeTabPage(tab);

Future<int> _xtream(AppDatabase db, String name, String user) =>
    db.sourcesDao.create(
      SourceConfig(
        kind: SourceKind.xtream,
        url: 'http://127.0.0.1:9',
        name: name,
        username: user,
        password: 'pw-$user',
      ),
    );

Future<void> _openSources(WidgetTester tester) async {
  await tapKey(tester, 'nav-more');
  await tapKey(tester, 'more-sources');
  await settleRoute(tester);
  expect(find.byType(SourcesScreen), findsOneWidget);
}

/// Lets database work started by a tap finish.
Future<void> _settleDb(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await settle(tester);
  }
}

void main() {
  final l10n = enL10n;

  testWidgets('duplicates: the banner merges them and keeps the lists', (
    tester,
  ) async {
    final db = openAppTestDb();
    final main = await _xtream(db, 'Main', 'user1');
    final copy = await _xtream(db, 'Main copy', 'user1');
    final other = await _xtream(db, 'Other', 'user2');
    for (final id in [main, copy]) {
      await syncCatalog(db, id, channels: [channel('1'), channel('2')]);
    }
    await db.sourcesDao.setActive(main);
    await db.channelListsDao.createList(copy, 'Sports', channels: ['2']);
    await db.favoritesDao.setFavorite(copy, ContentKind.live, '1', true);

    await pumpAppWith(
      tester,
      db: db,
      clock: FakeClock(_now),
      runner: ManualSyncRunner(),
      pages: _pages,
    );
    await _openSources(tester);
    await _settleDb(tester);
    expect(find.byKey(const ValueKey('sources-duplicates')), findsOneWidget);
    expect(find.text(l10n.sourcesDuplicatesTitle), findsOneWidget);

    // Cancel keeps both.
    await tapKey(tester, 'sources-merge');
    expect(find.text(l10n.sourcesMergeKeep('Main')), findsOneWidget);
    expect(find.text(l10n.sourcesMergeRemove('Main copy')), findsOneWidget);
    expect(find.textContaining('Other'), findsOneWidget); // Only its card.
    await tapKey(tester, 'merge-cancel');
    await settleRoute(tester);
    expect(await db.sourcesDao.byId(copy), isNotNull);

    await tapKey(tester, 'sources-merge');
    await tapKey(tester, 'merge-confirm');
    await _settleDb(tester);
    expect(find.text(l10n.sourcesMergeDone), findsOneWidget);
    expect(await db.sourcesDao.byId(copy), isNull);
    expect(await db.sourcesDao.byId(other), isNotNull);
    final lists = await db.channelListsDao.lists(main);
    expect(lists.map((l) => (l.name, l.count)), [('Sports', 1)]);
    expect(await db.favoritesDao.favoriteKeys(main, ContentKind.live), ['1']);
    expect(find.byKey(const ValueKey('sources-duplicates')), findsNothing);
    await disposeApp(tester, db);
  });

  testWidgets('renew: an expired source opens the editor or copies its '
      'lists to another source', (tester) async {
    final db = openAppTestDb();
    final old = await _xtream(db, 'Old account', 'old');
    final renewed = await _xtream(db, 'New account', 'new');
    await db.sourcesDao.updateAccount(
      old,
      const AccountInfo(status: AccountStatus.expired),
    );
    await db.sourcesDao.updateAccount(
      renewed,
      AccountInfo(expiresAt: _now.add(const Duration(days: 300))),
    );
    await syncCatalog(db, old, channels: [channel('o1', name: 'Alpha')]);
    await syncCatalog(db, renewed, channels: [channel('n1', name: 'Alpha')]);
    await db.channelListsDao.createList(old, 'Mine', channels: ['o1']);

    await pumpAppWith(
      tester,
      db: db,
      clock: FakeClock(_now),
      runner: ManualSyncRunner(),
      pages: _pages,
    );
    await _openSources(tester);
    expect(find.byKey(ValueKey('source-$renewed-renew')), findsNothing);

    // Update login details opens the editor of that source.
    await tapKey(tester, 'source-$old-renew');
    expect(find.text(l10n.sourcesRenewBody), findsOneWidget);
    await tapKey(tester, 'renew-edit');
    await settleRoute(tester);
    expect(find.byType(SourceEditorScreen), findsOneWidget);
    expect(fieldText(tester, 'field-name'), 'Old account');
    await back(tester);

    // Copy the lists to the renewed account.
    await tapKey(tester, 'source-$old-renew');
    await tapKey(tester, 'renew-move');
    expect(
      find.text(l10n.sourcesRenewMoveTitle('Old account')),
      findsOneWidget,
    );
    await tapKey(tester, 'move-to-$renewed');
    await _settleDb(tester);
    expect(find.text(l10n.sourcesRenewMoveDone(0)), findsOneWidget);
    final mine = (await db.channelListsDao.lists(renewed)).single;
    expect(await db.channelListsDao.channelKeys(mine.id), ['n1']);
    // The old source stays until the user deletes it.
    expect(await db.sourcesDao.byId(old), isNotNull);
    await disposeApp(tester, db);
  });

  testWidgets('a sync that re-linked channels says so on the card', (
    tester,
  ) async {
    final db = openAppTestDb();
    final id = await _xtream(db, 'Panel', 'user');
    final runner = ManualSyncRunner();
    await pumpAppWith(
      tester,
      db: db,
      clock: FakeClock(_now),
      runner: runner,
      pages: _pages,
    );
    await _openSources(tester);
    await tapKey(tester, 'source-$id-refresh');
    runner.finish(
      SyncProgress(
        sourceId: id,
        phase: SyncPhase.done,
        channels: 10,
        relinked: 2,
        unmatched: 1,
      ),
    );
    await settle(tester);
    expect(find.text(l10n.sourcesRelinked(2)), findsOneWidget);
    expect(find.text(l10n.sourcesUnmatched(1)), findsOneWidget);
    await disposeApp(tester, db);
  });
}
