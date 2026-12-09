// Xtream catch-up/archive eligibility, retention, and TV/Phone playback UX.
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iptv_player/core/db/app_db.dart';
import 'package:iptv_player/core/time/clock.dart';
import 'package:iptv_player/epg/epg_models.dart';
import 'package:iptv_player/epg/epg_service.dart';
import 'package:iptv_player/features/guide/guide_catchup.dart';
import 'package:iptv_player/features/guide/guide_grid.dart';
import 'package:iptv_player/features/guide/guide_phone.dart';
import 'package:iptv_player/l10n/gen/app_localizations.dart';
import 'package:iptv_player/sources/models.dart';
import 'package:iptv_player/widgets/bidi_text.dart';

import 'support/guide_fixtures.dart';

/// Seeds an Xtream source where channel 1 has 2-day catch-up (`xc`) and
/// channel 2 has no catch-up, with programmes spanning 4 days back through
/// tomorrow.
Future<({int sourceId, int epgSourceId})> _seedXtreamCatchup(
  AppDatabase db, {
  int catchupDays = 2,
}) async {
  final sourceId = await db.sourcesDao.create(
    const SourceConfig(
      kind: SourceKind.xtream,
      url: 'http://panel.example.com:8080',
      name: 'Xtream Home',
      username: 'demo',
      password: 'secret',
    ),
  );
  await db.sourcesDao.markSynced(sourceId, guideNow);
  final catalog = db.catalogDao;
  final gen = await catalog.beginGeneration(sourceId);
  await catalog.upsertCategories(sourceId, gen, const [
    CategoryData(kind: ContentKind.live, key: 'news', name: 'News'),
  ]);
  await catalog.upsertChannels(sourceId, gen, [
    ChannelData(
      key: '101',
      name: 'Archive News',
      num: 1,
      tvgId: 'x.101',
      categoryKeys: const ['news'],
      catchupMode: 'xc',
      catchupDays: catchupDays,
    ),
    const ChannelData(
      key: '102',
      name: 'Live Only',
      num: 2,
      tvgId: 'x.102',
      categoryKeys: ['news'],
    ),
  ]);
  await catalog.commitGeneration(sourceId, gen);

  final epgSourceId = await db.epgDao.addEpgSource(
    sourceId,
    'http://panel.example.com:8080/xmltv.php?username=demo&password=secret',
    EpgOrigin.xtream,
  );
  // Hourly programmes from 72 hours before guideViewStart through +24 hours.
  final base = guideViewStart.subtract(const Duration(minutes: 30)); // 18:00
  final programmes = <EpgProgramme>[];
  for (final id in ['x.101', 'x.102']) {
    for (var h = -72; h <= 24; h++) {
      final start = base.add(Duration(hours: h));
      programmes.add(
        EpgProgramme(
          channelId: id,
          start: start,
          stop: start.add(const Duration(hours: 1)),
          title: '$id Show $h',
          desc: 'Desc $id $h',
        ),
      );
    }
  }
  await db.epgDao.insertProgrammes(epgSourceId, programmes);
  await db.epgDao.replaceChannelMap(sourceId, {
    '101': (
      epgSourceId: epgSourceId,
      xmltvId: 'x.101',
      kind: EpgMatchKind.tvgId,
    ),
    '102': (
      epgSourceId: epgSourceId,
      xmltvId: 'x.102',
      kind: EpgMatchKind.tvgId,
    ),
  });
  await db.sourcesDao.markEpgFetched(sourceId, guideNow);
  return (sourceId: sourceId, epgSourceId: epgSourceId);
}

class _SingleXmlAdapter implements HttpClientAdapter {
  _SingleXmlAdapter(this.xml);

  final String xml;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async => ResponseBody.fromBytes(
    utf8.encode(xml),
    200,
    headers: {
      Headers.contentTypeHeader: ['application/xml'],
    },
  );

  @override
  void close({bool force = false}) {}
}

String _xmltvTime(DateTime utc) {
  String p(int v, [int w = 2]) => v.toString().padLeft(w, '0');
  final t = utc.toUtc();
  return '${p(t.year, 4)}${p(t.month)}${p(t.day)}'
      '${p(t.hour)}${p(t.minute)}${p(t.second)} +0000';
}

void main() {
  final en = lookupAppLocalizations(const Locale('en'));
  final ar = lookupAppLocalizations(const Locale('ar'));

  group('guide_catchup helpers', () {
    final now = DateTime.utc(2026, 10, 15, 18, 47);
    const xcChannel = ChannelRow(
      key: '101',
      name: 'News HD',
      catchupMode: 'xc',
      catchupDays: 3,
    );
    const noArchive = ChannelRow(key: '102', name: 'Live Only');

    EpgProgramme prog(DateTime start, DateTime stop) => EpgProgramme(
      channelId: 'x',
      start: start,
      stop: stop,
      title: 'Evening Report',
    );

    test(
      'eligibility respects source kind, mode, archive window and state',
      () {
        expect(
          channelSupportsXtreamCatchup(SourceKind.xtream, xcChannel),
          isTrue,
        );
        expect(
          channelSupportsXtreamCatchup(SourceKind.m3uUrl, xcChannel),
          isFalse,
        );
        expect(
          channelSupportsXtreamCatchup(SourceKind.xtream, noArchive),
          isFalse,
        );

        // Completed programme within 3-day window.
        final recentPast = prog(
          DateTime.utc(2026, 10, 15, 16, 0),
          DateTime.utc(2026, 10, 15, 17, 0),
        );
        expect(
          catchupStatusOf(
            sourceKind: SourceKind.xtream,
            channel: xcChannel,
            programme: recentPast,
            now: now,
          ),
          CatchupStatus.available,
        );
        expect(
          catchupStatusOf(
            sourceKind: SourceKind.m3uUrl,
            channel: xcChannel,
            programme: recentPast,
            now: now,
          ),
          CatchupStatus.unavailable,
        );

        // Exact boundary: started exactly 3 days ago -> available.
        final boundary = prog(
          now.subtract(const Duration(days: 3)),
          now.subtract(const Duration(days: 3)).add(const Duration(hours: 1)),
        );
        expect(
          catchupStatusOf(
            sourceKind: SourceKind.xtream,
            channel: xcChannel,
            programme: boundary,
            now: now,
          ),
          CatchupStatus.available,
        );

        // 1 second before the 3-day boundary -> expired.
        final expired = prog(
          now.subtract(const Duration(days: 3, seconds: 1)),
          now.subtract(const Duration(days: 3)).add(const Duration(hours: 1)),
        );
        expect(
          catchupStatusOf(
            sourceKind: SourceKind.xtream,
            channel: xcChannel,
            programme: expired,
            now: now,
          ),
          CatchupStatus.expired,
        );

        // Currently airing -> unavailable (play live instead).
        final live = prog(
          DateTime.utc(2026, 10, 15, 18, 0),
          DateTime.utc(2026, 10, 15, 19, 0),
        );
        expect(
          catchupStatusOf(
            sourceKind: SourceKind.xtream,
            channel: xcChannel,
            programme: live,
            now: now,
          ),
          CatchupStatus.unavailable,
        );

        // Future -> unavailable.
        final future = prog(
          DateTime.utc(2026, 10, 15, 20, 0),
          DateTime.utc(2026, 10, 15, 21, 0),
        );
        expect(
          catchupStatusOf(
            sourceKind: SourceKind.xtream,
            channel: xcChannel,
            programme: future,
            now: now,
          ),
          CatchupStatus.unavailable,
        );
      },
    );

    test('duration rounds up minutes and PlayRequest sets catch-up fields', () {
      final p = prog(
        DateTime.utc(2026, 10, 15, 15, 0),
        DateTime.utc(2026, 10, 15, 15, 45, 30),
      );
      expect(catchupDurationMinutes(p), 46);

      final req = guideCatchupPlayRequest(
        sourceId: 4,
        channel: xcChannel,
        programme: p,
      );
      expect(req.sourceId, 4);
      expect(req.isCatchup, isTrue);
      expect(req.isLive, isFalse);
      expect(req.item.kind, PlayableKind.live);
      expect(req.item.key, '101');
      expect(req.item.catchupStart, DateTime.utc(2026, 10, 15, 15, 0));
      expect(req.item.catchupDurationMin, 46);
      expect(req.title, contains('Evening Report'));
      expect(req.title, contains('News HD'));
    });
  });

  test(
    'EpgService retains past programmes within Xtream archive window',
    () async {
      final db = openGuideDb();
      addTearDown(db.close);
      final sourceId = await db.sourcesDao.create(
        const SourceConfig(
          kind: SourceKind.xtream,
          url: 'http://panel.example.com:8080',
          name: 'XC',
          username: 'u',
          password: 'p',
        ),
      );
      final catalog = db.catalogDao;
      final gen = await catalog.beginGeneration(sourceId);
      await catalog.upsertChannels(sourceId, gen, const [
        ChannelData(
          key: '101',
          name: 'Archive News',
          tvgId: 'news.1',
          catchupMode: 'xc',
          catchupDays: 3,
        ),
      ]);
      await catalog.commitGeneration(sourceId, gen);
      await db.epgDao.addEpgSource(
        sourceId,
        'http://panel.example.com:8080/xmltv.php?username=u&password=p',
        EpgOrigin.xtream,
      );

      final now = DateTime.utc(2026, 10, 15, 18, 0);
      final twoDaysAgo = now.subtract(const Duration(days: 2));
      final fiveDaysAgo = now.subtract(const Duration(days: 5));
      final xml =
          '<tv>'
          '<channel id="news.1"><display-name>Archive News</display-name></channel>'
          '<programme channel="news.1" start="${_xmltvTime(fiveDaysAgo)}" '
          'stop="${_xmltvTime(fiveDaysAgo.add(const Duration(hours: 1)))}">'
          '<title>Too Old</title></programme>'
          '<programme channel="news.1" start="${_xmltvTime(twoDaysAgo)}" '
          'stop="${_xmltvTime(twoDaysAgo.add(const Duration(hours: 1)))}">'
          '<title>Inside Archive</title></programme>'
          '<programme channel="news.1" start="${_xmltvTime(now)}" '
          'stop="${_xmltvTime(now.add(const Duration(hours: 1)))}">'
          '<title>Now</title></programme>'
          '</tv>';

      final service = EpgService(
        db: db,
        dioFactory: ({userAgent, referer}) =>
            Dio()..httpClientAdapter = _SingleXmlAdapter(xml),
        clock: FakeClock(now),
      );
      addTearDown(service.dispose);
      await service.refresh(sourceId, force: true).drain<void>();

      final stored = await db.epgDao.programmesForChannels(
        sourceId,
        ['101'],
        now.subtract(const Duration(days: 7)),
        now.add(const Duration(days: 1)),
      );
      final titles = [
        for (final p in stored['101'] ?? const <EpgProgramme>[]) p.title,
      ];
      expect(titles, contains('Inside Archive'));
      expect(titles, contains('Now'));
      expect(titles, isNot(contains('Too Old')));
    },
  );

  for (final rtl in [false, true]) {
    final name = rtl ? 'ar (RTL)' : 'en';
    final l10n = rtl ? ar : en;
    final forward = rtl
        ? LogicalKeyboardKey.arrowLeft
        : LogicalKeyboardKey.arrowRight;
    final back = rtl
        ? LogicalKeyboardKey.arrowRight
        : LogicalKeyboardKey.arrowLeft;

    testWidgets('$name TV: browse past archive window and play catch-up', (
      tester,
    ) async {
      final db = openGuideDb();
      final seeded = await _seedXtreamCatchup(db, catchupDays: 1);
      final player = PlayerLog();
      await pumpGuideApp(tester, db: db, player: player, rtl: rtl);

      await press(tester, LogicalKeyboardKey.arrowDown); // rail: Guide
      await press(tester, forward); // into grid
      expect(
        tester
            .widget<BidiText>(find.byKey(const ValueKey('guide-info-title')))
            .text,
        'x.101 Show 0',
      );

      // Move back 2 hours (past default 1h past limit): allowed by 1-day archive.
      await press(tester, back); // Show -1 (17:00-18:00)
      await press(tester, back); // Show -2 (16:00-17:00)
      expect(
        tester
            .widget<BidiText>(find.byKey(const ValueKey('guide-info-title')))
            .text,
        'x.101 Show -2',
      );
      expect(
        find.byKey(const ValueKey('guide-info-badge-catchup')),
        findsOneWidget,
      );

      // OK opens details with "Watch catch-up" focused; OK again plays catch-up.
      await press(tester, LogicalKeyboardKey.select);
      expect(find.byKey(const ValueKey('guide-info')), findsOneWidget);
      expect(find.text(l10n.guideWatchCatchup), findsOneWidget);
      expect(focusedIn(const ValueKey('guide-info-catchup')), isTrue);
      await press(tester, LogicalKeyboardKey.select);
      expect(find.byKey(const ValueKey('guide-info')), findsNothing);
      final req = player.requests.single;
      expect(req.sourceId, seeded.sourceId);
      expect(req.isCatchup, isTrue);
      expect(req.isLive, isFalse);
      expect(req.item.key, '101');
      expect(req.item.catchupDurationMin, 60);

      // Return to now, move down to Live Only channel (no catch-up):
      // back stops at default 1-hour past and next press returns to rail.
      await tester.binding.handlePopRoute();
      await settle(tester);
      await press(tester, LogicalKeyboardKey.arrowDown); // row 1: Live Only
      await press(tester, back); // Show -1 (17:00-18:00, clipped to 17:30)
      expect(
        find.byKey(const ValueKey('guide-info-badge-catchup')),
        findsNothing,
      );
      await press(tester, back); // leaves grid to rail
      expect(focusedIn(const ValueKey('rail-guide')), isTrue);
      await disposeApp(tester, db);
    });
  }

  testWidgets(
    'Phone schedule: past archive day plays catch-up; expired blocks it',
    (tester) async {
      final db = openGuideDb();
      await _seedXtreamCatchup(db, catchupDays: 1);
      final player = PlayerLog();
      await pumpGuideApp(tester, db: db, player: player, caps: phoneCaps);

      await tester.tap(find.byKey(const ValueKey('nav-guide')));
      await settle(tester);
      await tester.pump(const Duration(milliseconds: 200));
      await settle(tester);

      await tester.tap(find.text('Archive News'));
      await settle(tester);
      await tester.pump(const Duration(milliseconds: 500));
      await settle(tester);
      expect(find.byType(GuideSchedulePage), findsOneWidget);

      // Day chips include Yesterday (-1), Today (0), Tomorrow (1).
      expect(find.byKey(const ValueKey('guide-day--1')), findsOneWidget);
      expect(find.byKey(const ValueKey('guide-day-0')), findsOneWidget);
      expect(find.byKey(const ValueKey('guide-day-1')), findsOneWidget);

      // Switch to Yesterday: late evening programmes are within 24h (catch-up),
      // while early morning programmes (>24h ago) are outside the 1-day window.
      await tester.tap(find.byKey(const ValueKey('guide-day--1')));
      await settle(tester);

      // First row of yesterday (00:00 local, >42h ago) is outside 1-day archive.
      await tester.tap(find.byKey(const ValueKey('guide-schedule-0')));
      await settle(tester);
      expect(find.byKey(const ValueKey('guide-info')), findsOneWidget);
      expect(find.byKey(const ValueKey('guide-info-catchup')), findsNothing);
      expect(
        find.byKey(const ValueKey('guide-info-catchup-expired')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('guide-info-close')));
      await settle(tester);

      // Switch back to Today and pick a completed programme (e.g. 16:00 -> Show -2).
      await tester.tap(find.byKey(const ValueKey('guide-day-0')));
      await settle(tester);
      await tester.scrollUntilVisible(
        find.text('x.101 Show -2'),
        -200,
        scrollable: find
            .descendant(
              of: find.byType(GuideSchedulePage),
              matching: find.byType(Scrollable),
            )
            .last,
      );
      await tester.tap(find.text('x.101 Show -2'));
      await settle(tester);
      expect(find.byKey(const ValueKey('guide-info-catchup')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('guide-info-catchup')));
      await settle(tester);
      expect(player.requests, hasLength(1));
      expect(player.requests.single.isCatchup, isTrue);
      expect(player.requests.single.item.key, '101');
      await disposeApp(tester, db);
    },
  );

  testWidgets('GuideGrid updates window when catch-up channel is loaded', (
    tester,
  ) async {
    final db = openGuideDb();
    await _seedXtreamCatchup(db, catchupDays: 3);
    await pumpGuideApp(tester, db: db, player: PlayerLog());
    await press(tester, LogicalKeyboardKey.arrowDown);
    await press(tester, LogicalKeyboardKey.arrowRight);
    final grid = tester.state<GuideGridState>(find.byType(GuideGrid));
    expect(grid.window.past, const Duration(days: 3));
    await disposeApp(tester, db);
  });
}
