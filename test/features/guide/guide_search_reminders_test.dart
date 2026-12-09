// Programme search (EN/AR folding, ranking, actions) and programme reminders
// (persistence, UI management, and firing on clock trigger).
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iptv_player/core/db/app_db.dart';
import 'package:iptv_player/core/db/queries/guide_queries.dart';
import 'package:iptv_player/core/time/clock.dart';
import 'package:iptv_player/epg/epg_models.dart';
import 'package:iptv_player/features/guide/guide_reminders.dart';
import 'package:iptv_player/features/guide/guide_search.dart';
import 'package:iptv_player/l10n/gen/app_localizations.dart';
import 'package:iptv_player/sources/models.dart';

import 'support/guide_fixtures.dart';

Future<({int sourceId, int epgSourceId})> _seedRichGuide(AppDatabase db) async {
  final sourceId = await db.sourcesDao.create(
    const SourceConfig(
      kind: SourceKind.xtream,
      url: 'http://panel.example.com:8080',
      name: 'Rich XC',
      username: 'u',
      password: 'p',
    ),
  );
  await db.sourcesDao.markSynced(sourceId, guideNow);
  final catalog = db.catalogDao;
  final gen = await catalog.beginGeneration(sourceId);
  await catalog.upsertCategories(sourceId, gen, const [
    CategoryData(kind: ContentKind.live, key: 'all', name: 'General'),
  ]);
  await catalog.upsertChannels(sourceId, gen, const [
    ChannelData(
      key: 'c1',
      name: 'Sports One',
      num: 1,
      tvgId: 'x.c1',
      categoryKeys: ['all'],
      catchupMode: 'xc',
      catchupDays: 2,
    ),
    ChannelData(
      key: 'c2',
      name: 'News Arabia',
      num: 2,
      tvgId: 'x.c2',
      categoryKeys: ['all'],
      tvgShiftMin: 60,
    ),
  ]);
  await catalog.commitGeneration(sourceId, gen);

  final epgSourceId = await db.epgDao.addEpgSource(
    sourceId,
    'http://panel.example.com/guide.xml',
    EpgOrigin.xtream,
  );
  final disabledEpgId = await db.epgDao.addEpgSource(
    sourceId,
    'http://panel.example.com/disabled.xml',
    EpgOrigin.manual,
    enabled: false,
  );

  // guideNow = 18:47 local.
  final base = guideViewStart.subtract(const Duration(minutes: 30)); // 18:00
  await db.epgDao.insertProgrammes(epgSourceId, [
    // Past (16:00-17:00), within 2-day catch-up window.
    EpgProgramme(
      channelId: 'x.c1',
      start: base.subtract(const Duration(hours: 2)),
      stop: base.subtract(const Duration(hours: 1)),
      title: 'Derby Classic Match',
      desc: 'Historic football match replay',
    ),
    // On air now (18:00-19:00).
    EpgProgramme(
      channelId: 'x.c1',
      start: base,
      stop: base.add(const Duration(hours: 1)),
      title: 'Champions Match Live',
      desc: 'Live coverage',
    ),
    // Upcoming (20:00-21:00).
    EpgProgramme(
      channelId: 'x.c1',
      start: base.add(const Duration(hours: 2)),
      stop: base.add(const Duration(hours: 3)),
      title: 'Post-Match Analysis',
      desc: 'Studio review of tonight match',
    ),
    // Channel 2 has +60 min tvg-shift, so stored 19:00 becomes 20:00.
    EpgProgramme(
      channelId: 'x.c2',
      start: base.add(const Duration(hours: 1)),
      stop: base.add(const Duration(hours: 2)),
      title: 'أَخبار المساء ٢٠٢٦',
      subTitle: 'نشرة إخبارية شاملة',
      desc: 'تغطية خاصة لأهم الأحداث',
    ),
  ]);
  await db.epgDao.insertProgrammes(disabledEpgId, [
    EpgProgramme(
      channelId: 'x.off',
      start: base,
      stop: base.add(const Duration(hours: 1)),
      title: 'Hidden Match',
    ),
  ]);
  await db.epgDao.replaceChannelMap(sourceId, {
    'c1': (epgSourceId: epgSourceId, xmltvId: 'x.c1', kind: EpgMatchKind.tvgId),
    'c2': (epgSourceId: epgSourceId, xmltvId: 'x.c2', kind: EpgMatchKind.tvgId),
  });
  await db.sourcesDao.markEpgFetched(sourceId, guideNow);
  return (sourceId: sourceId, epgSourceId: epgSourceId);
}

void main() {
  final en = lookupAppLocalizations(const Locale('en'));

  group('GuideQueries.searchProgrammes', () {
    test(
      'ranks on-air, upcoming, earlier; folds Arabic and applies tvg-shift',
      () async {
        final db = openGuideDb();
        addTearDown(db.close);
        final seeded = await _seedRichGuide(db);

        final hits = await db.searchProgrammes(
          seeded.sourceId,
          'match',
          now: guideNow,
        );
        expect(hits.map((h) => h.programme.title), [
          'Champions Match Live', // on air
          'Post-Match Analysis', // upcoming
          'Derby Classic Match', // earlier
        ]);

        // Arabic folding: plain alef + no harakat + Western digits matches
        // hamza + fatha + Arabic-Indic digits.
        final arHits = await db.searchProgrammes(
          seeded.sourceId,
          'اخبار 2026',
          now: guideNow,
        );
        expect(arHits, hasLength(1));
        expect(arHits.single.channel.key, 'c2');
        // tvg-shift (+60 min) applied: stored 19:00 -> 20:00 local.
        final expectedStart = guideViewStart
            .subtract(const Duration(minutes: 30))
            .add(const Duration(hours: 2));
        expect(arHits.single.programme.start, expectedStart);

        // Subtitle / description match works too.
        final descHits = await db.searchProgrammes(
          seeded.sourceId,
          'تغطيه خاصه',
          now: guideNow,
        );
        expect(descHits.map((h) => h.channel.key), ['c2']);
        expect(descHits.single.titleMatch, isFalse);
      },
    );
  });

  group('GuideReminderStore', () {
    test(
      'saves, deduplicates, sorts, removes and prunes expired reminders',
      () async {
        final db = openGuideDb();
        addTearDown(db.close);
        final store = GuideReminderStore(db.settingsDao);
        final now = DateTime.utc(2026, 10, 15, 18, 0);

        final r1 = GuideReminder(
          sourceId: 1,
          channelKey: 'c1',
          channelName: 'Sports One',
          programmeTitle: 'Late Show',
          startUtc: now.add(const Duration(hours: 3)),
          stopUtc: now.add(const Duration(hours: 4)),
        );
        final r2 = GuideReminder(
          sourceId: 1,
          channelKey: 'c2',
          channelName: 'News',
          programmeTitle: 'Early Show',
          startUtc: now.add(const Duration(hours: 1)),
          stopUtc: now.add(const Duration(hours: 2)),
        );
        final expired = GuideReminder(
          sourceId: 1,
          channelKey: 'c3',
          channelName: 'Old',
          programmeTitle: 'Ended',
          startUtc: now.subtract(const Duration(hours: 2)),
          stopUtc: now.subtract(const Duration(hours: 1)),
        );

        await store.save(r1);
        await store.save(r2);
        await store.save(r2); // duplicate ignored
        await store.save(expired);

        final loaded = await store.load(now: now);
        expect(loaded.map((r) => r.programmeTitle), [
          'Early Show',
          'Late Show',
        ]);

        expect(
          r2.isDueAt(r2.startUtc.subtract(const Duration(minutes: 2))),
          isFalse,
        );
        expect(
          r2.isDueAt(r2.startUtc.subtract(const Duration(minutes: 1))),
          isTrue,
        );
        expect(r2.isDueAt(r2.stopUtc), isFalse);

        await store.remove(r2.id, now: now);
        expect((await store.load(now: now)).map((r) => r.id), [r1.id]);
      },
    );
  });

  testWidgets(
    'Phone: programme search plays live, catch-up and sets reminder',
    (tester) async {
      final db = openGuideDb();
      await _seedRichGuide(db);
      final player = PlayerLog();
      await pumpGuideApp(tester, db: db, player: player, caps: phoneCaps);

      await tester.tap(find.byKey(const ValueKey('nav-guide')));
      await settle(tester);
      await tester.tap(find.byKey(const ValueKey('guide-search')));
      await settle(tester);
      await tester.pump(const Duration(milliseconds: 400));
      await settle(tester);
      expect(find.byType(GuideSearchPage), findsOneWidget);

      await tester.enterText(
        find.byKey(const ValueKey('guide-search-field')),
        'match',
      );
      await tester.pump(const Duration(milliseconds: 350));
      await settle(tester);

      expect(find.text('Champions Match Live'), findsOneWidget);
      expect(find.text('Post-Match Analysis'), findsOneWidget);
      expect(find.text('Derby Classic Match'), findsOneWidget);

      // On-air hit plays live directly.
      await tester.tap(find.text('Champions Match Live'));
      await settle(tester);
      expect(player.requests, hasLength(1));
      expect(player.requests.last.isLive, isTrue);
      expect(player.requests.last.item.key, 'c1');

      // Past hit inside catch-up window opens details -> Watch catch-up.
      await tester.tap(find.text('Derby Classic Match'));
      await settle(tester);
      expect(find.byKey(const ValueKey('guide-info-catchup')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('guide-info-catchup')));
      await settle(tester);
      expect(player.requests, hasLength(2));
      expect(player.requests.last.isCatchup, isTrue);

      // Upcoming hit opens details -> Set reminder.
      await tester.tap(find.text('Post-Match Analysis'));
      await settle(tester);
      expect(find.byKey(const ValueKey('guide-info-reminder')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('guide-info-reminder')));
      await settle(tester);
      expect(find.text(en.guideRemoveReminder), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('guide-info-close')));
      await settle(tester);

      // Back to Guide -> Reminders dialog shows the saved reminder.
      await tester.binding.handlePopRoute();
      await settle(tester);
      await tester.pump(const Duration(milliseconds: 400));
      await settle(tester);
      await tester.tap(find.byKey(const ValueKey('guide-reminders')));
      await settle(tester);
      expect(
        find.byKey(const ValueKey('guide-reminders-dialog')),
        findsOneWidget,
      );
      expect(find.text('Post-Match Analysis'), findsOneWidget);

      // Remove it from the reminders dialog.
      await tester.tap(find.byKey(const ValueKey('guide-reminder-remove-0')));
      await settle(tester);
      expect(find.text(en.guideRemindersEmpty), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('guide-reminders-close')));
      await settle(tester);
      await disposeApp(tester, db);
    },
  );

  testWidgets('TV: set reminder from guide grid and fire alert when due', (
    tester,
  ) async {
    final db = openGuideDb();
    final seeded = await _seedRichGuide(db);
    final clock = FakeClock(guideNow);
    final player = PlayerLog();
    await pumpGuideApp(tester, db: db, player: player, clock: clock);

    await press(tester, LogicalKeyboardKey.arrowDown); // rail: Guide
    await press(tester, LogicalKeyboardKey.arrowRight); // into grid

    // Move right to upcoming programme (20:00 Post-Match Analysis; 19:00 is gap).
    await press(tester, LogicalKeyboardKey.arrowRight); // 19:00-20:00 gap
    await press(tester, LogicalKeyboardKey.arrowRight); // 20:00-21:00
    await press(tester, LogicalKeyboardKey.select); // open details
    expect(find.byKey(const ValueKey('guide-info')), findsOneWidget);
    expect(find.text(en.guideSetReminder), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('guide-info-reminder')));
    await settle(tester);
    expect(find.text(en.guideRemoveReminder), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('guide-info-close')));
    await settle(tester);

    // Header badge reflects 1 reminder and info panel shows Reminder badge.
    expect(find.text(en.guideRemindersCount(1)), findsOneWidget);
    expect(
      find.byKey(const ValueKey('guide-info-badge-reminder')),
      findsOneWidget,
    );

    // Advance clock to 1 minute before the 20:00 programme (19:59) and check due.
    final dueTime = guideViewStart
        .subtract(const Duration(minutes: 30))
        .add(const Duration(hours: 2))
        .subtract(kReminderLead);
    clock.advance(dueTime.difference(clock.now()));
    final container = ProviderScope.containerOf(
      tester.element(find.byType(MaterialApp)),
    );
    await container.read(guideReminderSchedulerProvider).checkDueNow();
    await settle(tester);

    expect(find.byKey(const ValueKey('guide-reminder-due')), findsOneWidget);
    expect(find.text(en.guideReminderDueTitle), findsOneWidget);
    expect(focusedIn(const ValueKey('guide-reminder-due-watch')), isTrue);

    // Confirming "Watch channel" tunes the player and clears the reminder.
    await press(tester, LogicalKeyboardKey.select);
    expect(find.byKey(const ValueKey('guide-reminder-due')), findsNothing);
    expect(player.requests, hasLength(1));
    expect(player.requests.single.sourceId, seeded.sourceId);
    expect(player.requests.single.item.key, 'c1');
    expect(player.requests.single.isLive, isTrue);
    expect(container.read(guideRemindersProvider), isEmpty);
    await disposeApp(tester, db);
  });
}
