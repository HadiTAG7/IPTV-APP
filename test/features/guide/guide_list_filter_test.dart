import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iptv_player/core/db/app_db.dart';
import 'package:iptv_player/core/db/queries/guide_queries.dart';
import 'package:iptv_player/features/guide/guide_data.dart';
import 'package:iptv_player/features/guide/guide_screen.dart';
import 'package:iptv_player/features/guide/guide_widgets.dart';
import 'package:iptv_player/features/guide/providers.dart';
import 'package:iptv_player/features/live/live_models.dart';
import 'package:iptv_player/l10n/gen/app_localizations.dart';
import 'package:iptv_player/sources/models.dart';

import 'support/guide_fixtures.dart';

void main() {
  final en = lookupAppLocalizations(const Locale('en'));

  group('Custom channel lists in Guide', () {
    test('watchAvailableListChannelKeys returns channels in list order and '
        'skips unavailable keys', () async {
      final db = openGuideDb();
      addTearDown(db.close);
      final seeded = await seedGuide(db, channels: 5);
      final listId = await db.channelListsDao.createList(
        seeded.sourceId,
        'Sports 4K',
        channels: const ['c4', 'missing_key', 'c1'],
      );

      final keys = await db
          .watchAvailableListChannelKeys(seeded.sourceId, listId)
          .first;
      expect(keys, ['c4', 'c1']);

      final lists = await db.watchAvailableChannelLists(seeded.sourceId).first;
      expect(lists.single.id, listId);
      expect(lists.single.count, 2);
    });

    test(
      'GuideChannelPager.forFilter loads custom list in exact order',
      () async {
        final db = openGuideDb();
        addTearDown(db.close);
        final seeded = await seedGuide(db, channels: 5);
        final listId = await db.channelListsDao.createList(
          seeded.sourceId,
          'Match Day',
        );
        final pager = GuideChannelPager.forFilter(
          db,
          seeded.sourceId,
          GuideFilter.list(listId),
          listKeys: () => const ['c5', 'c2', 'c3'],
        );
        addTearDown(pager.dispose);

        await pager.init();
        expect(pager.length, 3);
        expect(pager.rowAt(0)?.key, 'c5');
        expect(pager.rowAt(1)?.key, 'c2');
        expect(pager.rowAt(2)?.key, 'c3');
      },
    );

    test('guideFilterOptions places non-empty custom lists after favorites '
        'and before All channels', () {
      final options = guideFilterOptions(
        en,
        favoriteKeys: const ['c1'],
        lists: const [
          ChannelListRow(
            id: 10,
            sourceId: 1,
            name: 'beIN 4K',
            position: 0,
            count: 3,
          ),
          ChannelListRow(
            id: 11,
            sourceId: 1,
            name: 'Empty List',
            position: 1,
            count: 0,
          ),
        ],
        categories: const [
          CategoryRow(
            kind: ContentKind.live,
            key: 'news',
            name: 'News',
            itemCount: 5,
          ),
        ],
      );

      expect(options.map((o) => o.filter).toList(), [
        GuideFilter.favorites,
        const GuideFilter.list(10),
        GuideFilter.all,
        const GuideFilter.category('news'),
      ]);
      expect(options[1].label, 'beIN 4K');
      expect(options[1].count, 3);
    });

    test('effectiveGuideFilter keeps active custom list and falls back when '
        'deleted or emptied', () {
      const activeList = ChannelListRow(
        id: 7,
        sourceId: 1,
        name: 'Sports',
        position: 0,
        count: 2,
      );
      const emptyList = ChannelListRow(
        id: 7,
        sourceId: 1,
        name: 'Sports',
        position: 0,
        count: 0,
      );

      expect(
        effectiveGuideFilter(
          const GuideFilter.list(7),
          const ['c1'],
          const [],
          lists: const [activeList],
        ),
        const GuideFilter.list(7),
      );
      expect(
        effectiveGuideFilter(
          const GuideFilter.list(7),
          const ['c1'],
          const [],
          lists: const [emptyList],
        ),
        GuideFilter.favorites,
      );
      expect(
        effectiveGuideFilter(
          const GuideFilter.list(7),
          const [],
          const [],
          lists: const [],
        ),
        GuideFilter.all,
      );
    });

    test('guidePlayRequest preserves custom list identity and zapKeys', () {
      const channel = ChannelRow(key: 'c2', name: 'Channel 2');
      final req = guidePlayRequest(
        sourceId: 1,
        channel: channel,
        filter: const GuideFilter.list(42),
        listKeys: const ['c3', 'c2', 'c1'],
      );
      expect(req.list, const LiveList.channelList(42));
      expect(req.zapKeys, ['c3', 'c2', 'c1']);
      expect(req.categoryKey, isNull);
    });

    testWidgets('TV guide picker selects a custom list and plays with its '
        'zapKeys', (tester) async {
      final db = openGuideDb();
      final seeded = await seedGuide(db, channels: 6);
      final listId = await db.channelListsDao.createList(
        seeded.sourceId,
        'beIN 4K',
        channels: const ['c5', 'c2'],
      );
      final player = PlayerLog();

      await pumpGuideApp(tester, db: db, player: player);
      await press(tester, LogicalKeyboardKey.arrowDown); // rail: Guide
      expect(find.byType(GuideScreen), findsOneWidget);
      await press(tester, LogicalKeyboardKey.arrowRight); // into grid

      // Open filter picker from the header button.
      await tester.tap(find.byKey(const ValueKey('guide-filter')));
      await settle(tester);
      expect(find.text('beIN 4K'), findsOneWidget);

      await tester.tap(find.text('beIN 4K'));
      await settle(tester);

      // The grid now shows Channel 5 first, then Channel 2.
      expect(find.text('Channel 5'), findsOneWidget);
      expect(find.text('Channel 2'), findsOneWidget);
      expect(find.text('Channel 1'), findsNothing);

      // Tapping Channel 5 plays it with the custom list's zapKeys.
      await tester.tap(find.text('Channel 5'));
      await settle(tester);
      expect(player.requests, hasLength(1));
      expect(player.requests.single.item.key, 'c5');
      expect(player.requests.single.list, LiveList.channelList(listId));
      expect(player.requests.single.zapKeys, ['c5', 'c2']);
      await disposeApp(tester, db);
    });
  });
}
