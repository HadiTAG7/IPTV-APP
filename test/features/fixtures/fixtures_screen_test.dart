// "Matches": the week's schedule page, its days and competitions, the
// channels of a match and tuning to one, with touch and with a remote.
// Synthetic data only (a fake feed, made-up channels).
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iptv_player/features/fixtures/fixtures_feed.dart';
import 'package:iptv_player/features/fixtures/fixtures_model.dart';
import 'package:iptv_player/features/fixtures/fixtures_screen.dart';
import 'package:iptv_player/features/fixtures/fixtures_store.dart';
import 'package:iptv_player/features/guide/matches_keywords.dart';
import 'package:iptv_player/l10n/gen/app_localizations.dart';

import '../guide/support/guide_fixtures.dart';
import '../guide/support/matches_fixtures.dart';

class _FakeFeed extends FixturesFeed {
  _FakeFeed(this.fixtures) : super(dio: Dio());

  List<Fixture> fixtures;
  Object? error;
  int calls = 0;

  @override
  Future<List<Fixture>> fetchDays(List<String> days) async {
    calls++;
    final e = error;
    if (e != null) throw e;
    return fixtures;
  }
}

Fixture _fixture(
  String id,
  DateTime start, {
  int? league,
  String leagueName = '',
  required (String, String) home,
  required (String, String) away,
}) => Fixture(
  id: id,
  start: start,
  leagueId: league,
  leagueName: leagueName,
  home: FixtureTeam(id: home.$1, name: home.$2),
  away: FixtureTeam(id: away.$1, name: away.$2),
);

/// On at [guideNow] (18:47): the derby (kick-off 18:00); later: Arsenal v
/// Real Madrid (22:00) and a minor league match (20:00); tomorrow:
/// Chelsea v Arsenal.
List<Fixture> _week() => [
  _fixture(
    'derby',
    matchTime(18),
    league: 21231,
    home: ('929', 'Al Hilal'),
    away: ('817', 'Al Nassr'),
  ),
  _fixture(
    'minor',
    matchTime(20),
    league: 99999,
    leagueName: 'ASEAN Club Championship',
    home: ('', 'Lion City Sailors'),
    away: ('', 'Persib Bandung'),
  ),
  _fixture(
    'ucl',
    matchTime(22),
    league: 775,
    home: ('359', 'Arsenal'),
    away: ('86', 'Real Madrid'),
  ),
  _fixture(
    'epl',
    matchTime(17, day: 1),
    league: 700,
    home: ('363', 'Chelsea'),
    away: ('359', 'Arsenal'),
  ),
];

Finder _row(int i) => find.byKey(ValueKey('fixtures-row-$i'));

Finder _inRow(int i, Finder finder) =>
    find.descendant(of: _row(i), matching: finder);

Future<void> _routeSettled(WidgetTester tester) async {
  await settle(tester);
  await tester.pump(const Duration(milliseconds: 400));
  await settle(tester);
}

void main() {
  final en = lookupAppLocalizations(const Locale('en'));
  final ar = lookupAppLocalizations(const Locale('ar'));

  testWidgets('Phone: from More, the day\'s matches by competition; all '
      'competitions; another day; a live match lists its channels from '
      'the guide and plays one', (tester) async {
    final db = openGuideDb();
    final seeded = await seedMatches(db);
    final feed = _FakeFeed(_week());
    final player = PlayerLog();
    await pumpGuideApp(
      tester,
      db: db,
      player: player,
      caps: phoneCaps,
      overrides: [fixturesFeedProvider.overrideWithValue(feed)],
    );
    await tester.tap(find.byKey(const ValueKey('nav-more')));
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('more-matches')));
    await _routeSettled(tester);
    expect(find.byType(FixturesScreen), findsOneWidget);
    expect(feed.calls, 1);

    // Today, top competitions: the derby (on), then Arsenal v Real Madrid.
    expect(_inRow(0, find.text('Al Hilal')), findsOneWidget);
    expect(_inRow(0, find.text('Al Nassr')), findsOneWidget);
    expect(_inRow(0, find.text(en.fixturesLive)), findsOneWidget);
    expect(_inRow(1, find.text('Real Madrid')), findsOneWidget);
    expect(find.text('Lion City Sailors'), findsNothing);
    // The derby is under "Now"; the rest under their competitions.
    expect(find.text(en.guideNow), findsOneWidget);
    expect(find.text('UEFA Champions League'), findsOneWidget);

    // All competitions: the minor league too, under its feed name.
    await tester.tap(find.byKey(const ValueKey('fixtures-all')));
    await settle(tester);
    expect(find.text('Lion City Sailors'), findsOneWidget);
    expect(find.text('ASEAN Club Championship'), findsOneWidget);

    // Tomorrow.
    await tester.tap(find.byKey(const ValueKey('fixtures-day-1')));
    await settle(tester);
    expect(_inRow(0, find.text('Chelsea')), findsOneWidget);
    expect(find.text('Al Hilal'), findsNothing);

    // Back to today: the derby's channels, both from the guide.
    await tester.tap(find.byKey(const ValueKey('fixtures-day-0')));
    await settle(tester);
    await tester.tap(_row(0));
    await _routeSettled(tester);
    expect(find.byKey(const ValueKey('fixtures-channels')), findsOneWidget);
    expect(find.text(en.fixturesChannelsConfirmed), findsOneWidget);
    expect(find.byKey(const ValueKey('fixtures-channel-0')), findsOneWidget);
    expect(find.byKey(const ValueKey('fixtures-channel-1')), findsOneWidget);
    // On now: choosing a channel plays it.
    await tester.tap(find.byKey(const ValueKey('fixtures-channel-1')));
    await _routeSettled(tester);
    expect(player.requests, hasLength(1));
    expect(player.requests.single.sourceId, seeded.second);
    expect(player.requests.single.title, 'Arena');
    await disposeApp(tester, db);
  });

  testWidgets('Phone: a match no guide names says so', (tester) async {
    final db = openGuideDb();
    await seedMatches(db);
    final feed = _FakeFeed(_week());
    await pumpGuideApp(
      tester,
      db: db,
      player: PlayerLog(),
      caps: phoneCaps,
      overrides: [fixturesFeedProvider.overrideWithValue(feed)],
    );
    await tester.tap(find.byKey(const ValueKey('nav-more')));
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('more-matches')));
    await _routeSettled(tester);
    await tester.tap(find.byKey(const ValueKey('fixtures-all')));
    await settle(tester);
    await tester.tap(find.text('Lion City Sailors'));
    await _routeSettled(tester);
    expect(
      find.byKey(const ValueKey('fixtures-channels-none')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('fixtures-channels-close')));
    await _routeSettled(tester);
    expect(find.byKey(const ValueKey('fixtures-channels')), findsNothing);
    await disposeApp(tester, db);
  });

  testWidgets('TV, Arabic: the rail opens it, Arabic team names, the saved '
      'teams first, the remote picks a match and a channel', (tester) async {
    final db = openGuideDb();
    await seedMatches(db);
    await MatchesKeywordStore(db.settingsDao).add('ريال مدريد');
    final feed = _FakeFeed(_week());
    final player = PlayerLog();
    await pumpGuideApp(
      tester,
      db: db,
      player: player,
      rtl: true,
      overrides: [fixturesFeedProvider.overrideWithValue(feed)],
    );
    await tester.tap(find.byKey(const ValueKey('rail-matches')));
    await _routeSettled(tester);
    expect(find.byType(FixturesScreen), findsOneWidget);

    // The saved team's match comes first, under its own header.
    expect(find.text(ar.fixturesFavoriteSection), findsOneWidget);
    expect(_inRow(0, find.text('ريال مدريد')), findsOneWidget);
    expect(_inRow(0, find.text('أرسنال')), findsOneWidget);

    // The remote: from the header down to the derby (second row).
    await tester.tap(find.byKey(const ValueKey('fixtures-day-0')));
    await settle(tester);
    for (
      var i = 0;
      i < 8 && !focusedIn(const ValueKey('fixtures-row-1'));
      i++
    ) {
      await press(tester, LogicalKeyboardKey.arrowDown);
    }
    expect(focusedIn(const ValueKey('fixtures-row-1')), isTrue);
    expect(_inRow(1, find.text('الهلال')), findsOneWidget);
    expect(_inRow(1, find.text(ar.fixturesLive)), findsOneWidget);
    await press(tester, LogicalKeyboardKey.select);
    await _routeSettled(tester);
    expect(focusedIn(const ValueKey('fixtures-channel-0')), isTrue);
    await press(tester, LogicalKeyboardKey.select);
    await _routeSettled(tester);
    expect(player.requests, hasLength(1));
    expect(player.requests.single.title, 'Late Feed');
    await disposeApp(tester, db);
  });

  testWidgets('No saved schedule and no network: says so, and Retry reads '
      'it again', (tester) async {
    final db = openGuideDb();
    await seedMatches(db);
    final feed = _FakeFeed(_week())..error = Exception('offline');
    await pumpGuideApp(
      tester,
      db: db,
      player: PlayerLog(),
      caps: phoneCaps,
      overrides: [fixturesFeedProvider.overrideWithValue(feed)],
    );
    await tester.tap(find.byKey(const ValueKey('nav-more')));
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('more-matches')));
    await _routeSettled(tester);
    expect(find.byKey(const ValueKey('fixtures-failed')), findsOneWidget);
    expect(find.text(en.fixturesFailedEmpty), findsOneWidget);

    feed.error = null;
    await tester.tap(find.text(en.commonRetry));
    await _routeSettled(tester);
    expect(find.text('Al Hilal'), findsOneWidget);

    // Saved: a later failure keeps the schedule and says so.
    final saved = await db.settingsDao.getJson(kFixturesCacheKey);
    expect(saved, isNotNull);
    feed.error = Exception('offline');
    await tester.tap(find.byKey(const ValueKey('fixtures-refresh')));
    await _routeSettled(tester);
    expect(find.text('Al Hilal'), findsOneWidget);
    expect(find.byKey(const ValueKey('fixtures-stale')), findsOneWidget);
    await disposeApp(tester, db);
  });
}
