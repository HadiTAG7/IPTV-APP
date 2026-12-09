// "My matches": the search across the stored guide of every source, its
// time windows and the grouping of one event on several channels.
// Synthetic data only.
import 'package:flutter_test/flutter_test.dart';
import 'package:iptv_player/core/db/app_db.dart';
import 'package:iptv_player/epg/epg_models.dart';
import 'package:iptv_player/features/guide/matches_keywords.dart';
import 'package:iptv_player/features/guide/matches_search.dart';
import 'package:iptv_player/sources/models.dart';

import 'support/guide_fixtures.dart';
import 'support/matches_fixtures.dart';

List<MatchKeyword> _keywords(List<String> names) => [
  for (final n in names) MatchKeyword.tryParse(n)!,
];

/// `source:channel:title` of each airing, sorted (the order among airings
/// that start together is not part of the contract).
List<String> _names(Iterable<MatchAiring> airings) => [
  for (final a in airings)
    '${a.sourceId}:${a.channel.key}:${a.programme.title}',
]..sort();

MatchAiring _airing(
  String channelKey,
  DateTime start,
  String title, {
  int sourceId = 1,
  int? num,
  String? subTitle,
  String? desc,
  Duration length = const Duration(hours: 2),
  List<String> keywords = const ['Al Hilal'],
  bool titleMatch = true,
}) => MatchAiring(
  sourceId: sourceId,
  channel: ChannelRow(key: channelKey, name: 'Channel $channelKey', num: num),
  programme: EpgProgramme(
    channelId: 'x.$channelKey',
    start: start,
    stop: start.add(length),
    title: title,
    subTitle: subTitle,
    desc: desc,
  ),
  keywords: keywords,
  titleMatch: titleMatch,
);

void main() {
  group('matchesWindow', () {
    test('today runs from now into the late night after it', () {
      final w = matchesWindow(MatchesRange.today, guideNow);
      expect(w.from, guideNow);
      expect(w.to, matchTime(0, day: 1).add(kMatchesLateNight));
    });

    test('tomorrow is the whole next local day', () {
      final w = matchesWindow(MatchesRange.tomorrow, guideNow);
      expect(w.from, matchTime(0, day: 1));
      expect(w.to, matchTime(0, day: 2));
    });

    test('the week runs from now to the end of the sixth day after', () {
      final w = matchesWindow(MatchesRange.week, guideNow);
      expect(w.from, guideNow);
      expect(w.to, matchTime(0, day: 7));
    });
  });

  group('MatchesQueries.matchAirings', () {
    late AppDatabase db;
    late SeededMatches seeded;

    setUp(() async {
      db = openGuideDb();
      seeded = await seedMatches(db);
    });
    tearDown(() => db.close());

    Future<MatchSearchResult> search(
      List<String> names, {
      MatchesRange range = MatchesRange.today,
      int limit = kMatchesProgrammeLimit,
    }) {
      final window = matchesWindow(range, guideNow);
      return db.matchAirings(
        _keywords(names),
        from: window.from,
        to: window.to,
        limit: limit,
      );
    }

    test('finds Latin and Arabic names in the guides of every source, with '
        'each channel of a guide entry and its tvg-shift', () async {
      final found = await search(['Al Hilal', 'الهلال']);
      final home = seeded.home;
      final second = seeded.second;
      expect(
        _names(found.airings),
        [
          '$home:late:الهِلال × النصر',
          '$home:news:Sports Tonight',
          '$home:s1:Al Hilal Studio',
          '$home:s1hd:Al Hilal Studio',
          '$second:arena:Al Hilal Studio',
          '$second:arena:Al-Hilal v Al-Nassr',
        ]..sort(),
      );
      expect(found.truncated, isFalse);
      // Soonest first.
      final starts = [for (final a in found.airings) a.programme.start];
      expect(starts, [...starts]..sort());

      MatchAiring of(String key, String title) => found.airings.singleWhere(
        (a) => a.channel.key == key && a.programme.title == title,
      );
      // Stored 17:00-18:30, shown an hour later on the shifted channel: on
      // air at 18:47.
      final late = of('late', 'الهِلال × النصر');
      expect(late.programme.start, matchTime(18));
      expect(late.programme.stop, matchTime(19, minute: 30));
      expect(late.programme.isOnAt(guideNow), isTrue);
      expect(late.programme.subTitle, 'دوري روشن');
      expect(late.keywords, ['الهلال']);
      expect(late.titleMatch, isTrue);
      expect(late.channel.name, 'Late Feed');
      // From the other source's guide, with its channel to tune to.
      final arena = of('arena', 'Al-Hilal v Al-Nassr');
      expect(arena.sourceId, second);
      expect(arena.channel.url, 'http://127.0.0.1:9/live/arena.ts');
      expect(arena.keywords, ['Al Hilal']);
      // Named in the description only.
      final tonight = of('news', 'Sports Tonight');
      expect(tonight.titleMatch, isFalse);
      expect(tonight.keywords, ['Al Hilal']);
    });

    test('leaves out what is over, later days, other programmes and a '
        'disabled guide', () async {
      final titles = {
        for (final a in (await search(['Al Hilal', 'الهلال'])).airings)
          a.programme.title,
      };
      expect(titles, isNot(contains('Al Hilal Classic'))); // yesterday
      // The same stored times as the Arabic match, without the shift: over.
      expect(titles, isNot(contains('Al Hilal Warm-up')));
      expect(titles, isNot(contains('Al Hilal Training'))); // tomorrow
      expect(titles, isNot(contains('Evening News')));
      expect(titles, isNot(contains('Al Hilal Hidden')));
    });

    test('tomorrow and the week show the later days', () async {
      final home = seeded.home;
      final tomorrow = await search(['Al Hilal'], range: MatchesRange.tomorrow);
      expect(_names(tomorrow.airings), [
        '$home:s1:Al Hilal Training',
        '$home:s1hd:Al Hilal Training',
      ]);
      expect(tomorrow.airings.first.programme.start, matchTime(21, day: 1));

      final week = await search(['Al Hilal'], range: MatchesRange.week);
      final titles = {for (final a in week.airings) a.programme.title};
      expect(titles, {
        'Al-Hilal v Al-Nassr',
        'Al Hilal Studio',
        'Sports Tonight',
        'Al Hilal Training',
      });
    });

    test('an Arabic name alone finds the Arabic programme only; a name '
        'nobody plays finds nothing', () async {
      final arabic = await search(['الهلال']);
      expect(_names(arabic.airings), ['${seeded.home}:late:الهِلال × النصر']);
      // Written without the diacritics, with a prefix, or with the alef
      // variants: the same match.
      expect((await search(['هلال'])).airings, hasLength(1));
      expect((await search(['النصر'])).airings, hasLength(1));

      final none = await search(['Zamalek']);
      expect(none.airings, isEmpty);
      expect(none.truncated, isFalse);
      // "Hilal" inside another word is not the team.
      expect((await search(['Hila'])).airings, isEmpty);
    });

    test('without keywords or with an empty window nothing is read', () async {
      expect((await search([])).airings, isEmpty);
      final nothing = await db.matchAirings(
        _keywords(['Al Hilal']),
        from: guideNow,
        to: guideNow,
      );
      expect(nothing.airings, isEmpty);
    });

    test('says when more programmes matched than it keeps', () async {
      final found = await search(['Al Hilal', 'الهلال'], limit: 1);
      expect(found.truncated, isTrue);
      expect({for (final a in found.airings) a.programme.title}, hasLength(1));
      final all = await search(['Al Hilal', 'الهلال'], limit: 5);
      expect(all.truncated, isFalse);
    });

    test('channels of a sync that was not committed are not shown', () async {
      final home = seeded.home;
      final catalog = db.catalogDao;
      final gen = await catalog.beginGeneration(home);
      await catalog.upsertChannels(home, gen, const [
        ChannelData(
          key: 'draft',
          name: 'Draft',
          num: 9,
          tvgId: 'x.s1',
          url: 'http://127.0.0.1:9/live/draft.ts',
          categoryKeys: ['sports'],
        ),
      ]);
      EpgLink link(String id) => (
        epgSourceId: seeded.homeGuide,
        xmltvId: id,
        kind: EpgMatchKind.tvgId,
      );
      await db.epgDao.replaceChannelMap(home, {
        's1': link('x.s1'),
        's1hd': link('x.s1'),
        'news': link('x.news'),
        'late': link('x.late'),
        'draft': link('x.s1'),
      });
      final found = await search(['Al Hilal']);
      expect(found.airings.map((a) => a.channel.key), isNot(contains('draft')));
      expect(found.airings.map((a) => a.channel.key), contains('s1'));
    });

    test(
      'an enabled guide turned off drops out; hasAnyGuideData follows',
      () async {
        expect(await db.hasAnyGuideData(), isTrue);
        await db.epgDao.setEpgSourceEnabled(seeded.secondGuide, false);
        final found = await search(['Al Hilal']);
        expect(found.airings.map((a) => a.sourceId).toSet(), {seeded.home});
        expect(await db.hasAnyGuideData(), isTrue);
        await db.epgDao.setEpgSourceEnabled(seeded.homeGuide, false);
        expect(await db.hasAnyGuideData(), isFalse);
        expect((await search(['Al Hilal'])).airings, isEmpty);
      },
    );

    test('grouped: one event per match, the same guide text on several '
        'channels together, the active source first', () async {
      final found = await search(['Al Hilal', 'الهلال']);
      final events = groupMatchAirings(
        found.airings,
        sourceOrder: [seeded.second, seeded.home],
      );
      expect(events.map((e) => e.programme.title), [
        'Al-Hilal v Al-Nassr',
        'الهِلال × النصر',
        'Al Hilal Studio',
        'Sports Tonight',
      ]);
      // On air together, never merged: different matches.
      expect(events[0].airings.single.channel.key, 'arena');
      expect(events[1].airings.single.channel.key, 'late');
      expect(events[0].isOnAt(guideNow), isTrue);
      expect(events[1].isOnAt(guideNow), isTrue);
      // The studio show: the other source first as asked, then by number.
      expect(events[2].airings.map((a) => a.channel.key), [
        'arena',
        's1',
        's1hd',
      ]);
      expect(events[2].keywords, ['Al Hilal']);
      expect(events[2].start, matchTime(21));
      expect(events[2].isOnAt(guideNow), isFalse);
      expect(events[3].titleMatch, isFalse);
    });
  });

  test('hasAnyGuideData is false without sources, guides or links', () async {
    final db = openGuideDb();
    addTearDown(db.close);
    expect(await db.hasAnyGuideData(), isFalse);
    await seedGuide(db, guide: false);
    expect(await db.hasAnyGuideData(), isFalse);
    expect(
      (await db.matchAirings(
        _keywords(['Show']),
        from: guideNow,
        to: guideNow.add(const Duration(days: 1)),
      )).airings,
      isEmpty,
    );
  });

  group('groupMatchAirings', () {
    final start = matchTime(22);

    test('never merges on the start time alone', () {
      final events = groupMatchAirings([
        _airing('a', start, 'Al Hilal v Al Nassr'),
        _airing('b', start, 'Al Hilal Women v Al Ahli'),
        _airing('c', start, 'Champions League', desc: 'Al Hilal v Pohang'),
        _airing('d', start, 'Champions League', desc: 'Al Hilal v Urawa'),
      ]);
      expect(events, hasLength(4));
      expect(events.every((e) => e.airings.length == 1), isTrue);
    });

    test('merges the same title, subtitle and description near the same '
        'start, however they are written', () {
      final events = groupMatchAirings([
        _airing('a', start, 'Al-Hilal v Al-Nassr', desc: 'Round 7'),
        _airing(
          'b',
          start.add(const Duration(minutes: 3)),
          'AL HILAL V AL NASSR',
          desc: 'round 7',
          sourceId: 2,
        ),
        // Too far apart: a repeat, not the same event.
        _airing(
          'c',
          start.add(const Duration(minutes: 30)),
          'Al-Hilal v Al-Nassr',
          desc: 'Round 7',
        ),
        // Another subtitle.
        _airing(
          'd',
          start,
          'Al-Hilal v Al-Nassr',
          subTitle: 'Replay',
          desc: 'Round 7',
        ),
      ]);
      expect(events, hasLength(3));
      final merged = events.firstWhere((e) => e.airings.length == 2);
      expect(merged.airings.map((a) => a.channel.key), ['a', 'b']);
      expect(merged.start, start);
      expect(merged.stop, start.add(const Duration(hours: 2, minutes: 3)));
    });

    test('the same channel twice is one airing', () {
      final events = groupMatchAirings([
        _airing('a', start, 'Al Hilal v Al Nassr'),
        _airing('a', start, 'Al Hilal v Al Nassr'),
        _airing('a', start, 'Al Hilal v Al Nassr', sourceId: 2),
      ]);
      expect(events.single.airings, hasLength(2));
      expect(events.single.airings.map((a) => a.sourceId), [1, 2]);
    });

    test('orders channels by the asked sources, then number and name; '
        'events by start, title matches first', () {
      final events = groupMatchAirings(
        [
          _airing('z', start, 'Same', sourceId: 1, num: 9),
          _airing('y', start, 'Same', sourceId: 1, num: 2),
          _airing('x', start, 'Same', sourceId: 1),
          _airing('w', start, 'Same', sourceId: 3, num: 1),
          _airing('v', start, 'Same', sourceId: 2, num: 5),
          _airing(
            'n',
            start,
            'A talk show',
            desc: 'About Al Hilal',
            titleMatch: false,
          ),
          _airing(
            'e',
            start.subtract(const Duration(hours: 1)),
            'Earlier',
            keywords: ['Earlier', 'Al Hilal'],
          ),
        ],
        sourceOrder: [2, 1],
      );
      expect(events.map((e) => e.programme.title), [
        'Earlier',
        'Same',
        'A talk show',
      ]);
      expect(events[1].airings.map((a) => a.channel.key), [
        'v', // source 2, asked first
        'y', // source 1 by number
        'z',
        'x', // without a number
        'w', // a source that was not asked for comes last
      ]);
      expect(events[0].keywords, ['Earlier', 'Al Hilal']);
    });
  });
}
