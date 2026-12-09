// The "My matches" page: opened from the guide, editing the saved teams,
// the matches of every source, tuning, reminders and the empty states, with
// touch and with a remote. Synthetic data only.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iptv_player/features/guide/guide_reminders.dart';
import 'package:iptv_player/features/guide/matches_keywords.dart';
import 'package:iptv_player/features/guide/matches_page.dart';
import 'package:iptv_player/l10n/gen/app_localizations.dart';

import 'support/guide_fixtures.dart';
import 'support/matches_fixtures.dart';

const _matchesButton = ValueKey('guide-matches');

/// Lets a pushed or popped route finish and its data load.
Future<void> _routeSettled(WidgetTester tester) async {
  await settle(tester);
  await tester.pump(const Duration(milliseconds: 400));
  await settle(tester);
}

Future<void> _openOnPhone(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('nav-guide')));
  await settle(tester);
  await tester.tap(find.byKey(_matchesButton));
  await _routeSettled(tester);
}

Finder _inRow(int i, Finder finder) => find.descendant(
  of: find.byKey(ValueKey('matches-event-$i')),
  matching: finder,
);

Future<void> _typeKeyword(WidgetTester tester, String name) async {
  await tester.enterText(
    find.byKey(const ValueKey('matches-keyword-field')),
    name,
  );
  await tester.tap(find.byKey(const ValueKey('matches-keyword-add')));
  await settle(tester);
}

void main() {
  final en = lookupAppLocalizations(const Locale('en'));
  final ar = lookupAppLocalizations(const Locale('ar'));

  testWidgets('Phone: add a team, see its matches on every source, tune to '
      'one, set a reminder on a chosen channel, change the days, remove the '
      'team', (tester) async {
    final db = openGuideDb();
    final seeded = await seedMatches(db);
    final player = PlayerLog();
    await pumpGuideApp(tester, db: db, player: player, caps: phoneCaps);
    await _openOnPhone(tester);
    expect(find.byType(GuideMatchesPage), findsOneWidget);
    expect(find.text(en.matchesTitle), findsOneWidget);

    // Nothing saved yet: asks for a team.
    expect(find.byKey(const ValueKey('matches-no-keywords')), findsOneWidget);
    expect(find.text(en.matchesEmptyKeywords), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('matches-empty-add')));
    await settle(tester);
    expect(find.byKey(const ValueKey('matches-keywords')), findsOneWidget);
    expect(find.text(en.matchesKeywordsEmpty), findsOneWidget);
    // Says where the names are kept.
    expect(find.text(en.matchesLocalNote), findsOneWidget);

    await _typeKeyword(tester, 'a');
    expect(find.text(en.matchesKeywordInvalid), findsOneWidget);
    await _typeKeyword(tester, 'Al Hilal');
    expect(find.text(en.matchesKeywordInvalid), findsNothing);
    expect(
      tester
          .widget<Text>(
            find.descendant(
              of: find.byKey(const ValueKey('matches-keyword-0')),
              matching: find.byType(Text),
            ),
          )
          .data,
      'Al Hilal',
    );
    expect(find.text(en.matchesKeywordsEmpty), findsNothing);
    await _typeKeyword(tester, 'AL-HILAL');
    expect(find.text(en.matchesKeywordDuplicate), findsOneWidget);
    expect(find.byKey(const ValueKey('matches-keyword-1')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('matches-keywords-close')));
    await _routeSettled(tester);
    expect(
      (await MatchesKeywordStore(db.settingsDao).load()).single.text,
      'Al Hilal',
    );

    // On air on the other source; later today on three channels and in a
    // description; nothing from yesterday, tomorrow or a disabled guide.
    expect(find.byKey(const ValueKey('matches-no-keywords')), findsNothing);
    expect(_inRow(0, find.text('Al-Hilal v Al-Nassr')), findsOneWidget);
    expect(_inRow(0, find.byIcon(Icons.play_circle_outline)), findsOneWidget);
    expect(_inRow(0, find.textContaining('Arena')), findsOneWidget);
    expect(_inRow(0, find.textContaining('Second')), findsOneWidget);
    expect(_inRow(1, find.text('Al Hilal Studio')), findsOneWidget);
    expect(
      _inRow(1, find.textContaining(en.matchesChannelsCount(3))),
      findsOneWidget,
    );
    expect(_inRow(1, find.text('Al Hilal')), findsOneWidget); // why it shows
    expect(_inRow(2, find.text('Sports Tonight')), findsOneWidget);
    expect(find.byKey(const ValueKey('matches-event-3')), findsNothing);
    expect(find.text('Al Hilal Classic'), findsNothing);
    expect(find.text('Al Hilal Warm-up'), findsNothing);
    expect(find.text('Al Hilal Training'), findsNothing);
    expect(find.text('Al Hilal Hidden'), findsNothing);
    // Reminders only alert while the app is open: said on the page.
    expect(find.text(en.matchesReminderNote), findsOneWidget);
    expect(find.byKey(const ValueKey('matches-truncated')), findsNothing);

    // The match on air plays on its own source.
    await tester.tap(find.byKey(const ValueKey('matches-event-0')));
    await settle(tester);
    expect(player.requests.single.sourceId, seeded.second);
    expect(player.requests.single.item.key, 'arena');
    expect(player.requests.single.isLive, isTrue);

    // The later one asks which channel: the active source's first.
    await tester.tap(find.byKey(const ValueKey('matches-event-1')));
    await settle(tester);
    expect(find.byKey(const ValueKey('matches-airings')), findsOneWidget);
    expect(find.text(en.matchesChooseChannel), findsOneWidget);
    Finder inAiring(int i, String text) => find.descendant(
      of: find.byKey(ValueKey('matches-airing-$i')),
      matching: find.textContaining(text),
    );
    expect(inAiring(0, 'Sports One'), findsOneWidget);
    expect(inAiring(0, 'Home'), findsOneWidget);
    expect(inAiring(1, 'Sports One HD'), findsOneWidget);
    expect(inAiring(2, 'Arena'), findsOneWidget);
    expect(inAiring(2, 'Second'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('matches-airing-2')));
    await settle(tester);
    expect(find.byKey(const ValueKey('matches-airings')), findsNothing);
    // Its details, as in the guide: reminder and "Watch channel".
    expect(find.byKey(const ValueKey('guide-info')), findsOneWidget);
    expect(find.byKey(const ValueKey('guide-info-watch')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('guide-info-reminder')));
    await settle(tester);
    expect(find.text(en.guideRemoveReminder), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('guide-info-close')));
    await settle(tester);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(GuideMatchesPage)),
    );
    final reminder = container.read(guideRemindersProvider).single;
    expect(reminder.sourceId, seeded.second);
    expect(reminder.channelKey, 'arena');
    expect(reminder.programmeTitle, 'Al Hilal Studio');
    expect(reminder.startUtc, matchTime(21));
    expect(_inRow(1, find.byIcon(Icons.notifications_active)), findsOneWidget);
    expect(player.requests, hasLength(1));

    // Tomorrow, then the whole week.
    await tester.tap(find.byKey(const ValueKey('matches-range-tomorrow')));
    await _routeSettled(tester);
    expect(_inRow(0, find.text('Al Hilal Training')), findsOneWidget);
    expect(
      _inRow(0, find.textContaining(en.matchesChannelsCount(2))),
      findsOneWidget,
    );
    expect(find.text('Al Hilal Studio'), findsNothing);
    expect(find.byKey(const ValueKey('matches-event-1')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('matches-range-week')));
    await _routeSettled(tester);
    expect(_inRow(0, find.text('Al-Hilal v Al-Nassr')), findsOneWidget);
    expect(_inRow(1, find.text('Al Hilal Studio')), findsOneWidget);
    expect(_inRow(3, find.text('Al Hilal Training')), findsOneWidget);

    // Removing the team empties the page again.
    await tester.tap(find.byKey(const ValueKey('matches-edit')));
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('matches-keyword-remove-0')));
    await settle(tester);
    expect(find.text(en.matchesKeywordsEmpty), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('matches-keywords-close')));
    await _routeSettled(tester);
    expect(find.byKey(const ValueKey('matches-no-keywords')), findsOneWidget);
    expect(await MatchesKeywordStore(db.settingsDao).load(), isEmpty);
    await disposeApp(tester, db);
  });

  testWidgets('Phone: without guide data it says so and refreshes the guide; '
      'with a guide that names no saved team it says nothing matches', (
    tester,
  ) async {
    final db = openGuideDb();
    final seeded = await seedGuide(db, guide: false);
    await MatchesKeywordStore(db.settingsDao).add('Al Hilal');
    final epg = FakeEpgService();
    await pumpGuideApp(
      tester,
      db: db,
      player: PlayerLog(),
      caps: phoneCaps,
      epg: epg,
    );
    // Offered even though this source has no guide.
    await _openOnPhone(tester);
    expect(find.byKey(const ValueKey('matches-no-guide')), findsOneWidget);
    expect(find.text(en.matchesNoGuide), findsOneWidget);
    expect(find.text(en.matchesEditKeywordsCount(1)), findsOneWidget);

    final before = epg.calls.length;
    await tester.tap(find.byKey(const ValueKey('matches-refresh-guide')));
    await settle(tester);
    expect(epg.calls, hasLength(before + 1));
    expect(epg.calls.last.sourceId, seeded.sourceId);
    expect(epg.calls.last.force, isTrue);
    expect(find.text(en.guideUpdating), findsOneWidget);

    // The guide arrives: read again, and none of it names the team.
    await addGuide(db, seeded.sourceId);
    await epg.finish(seeded.sourceId);
    await _routeSettled(tester);
    expect(find.byKey(const ValueKey('matches-no-guide')), findsNothing);
    expect(find.byKey(const ValueKey('matches-no-results')), findsOneWidget);
    expect(find.text(en.matchesEmptyResults), findsOneWidget);
    await disposeApp(tester, db);
  });

  testWidgets('TV: the guide header opens it; the remote moves between the '
      'days and the matches, plays one and opens the details of another', (
    tester,
  ) async {
    final db = openGuideDb();
    final seeded = await seedMatches(db);
    final store = MatchesKeywordStore(db.settingsDao);
    await store.add('Al Hilal');
    await store.add('الهلال');
    final player = PlayerLog();
    await pumpGuideApp(tester, db: db, player: player);
    await press(tester, LogicalKeyboardKey.arrowDown); // rail: Guide
    await press(tester, LogicalKeyboardKey.arrowRight); // into the grid
    await press(tester, LogicalKeyboardKey.arrowUp); // the header
    for (var i = 0; i < 6 && !focusedIn(_matchesButton); i++) {
      await press(tester, LogicalKeyboardKey.arrowRight);
    }
    expect(focusedIn(_matchesButton), isTrue);
    await press(tester, LogicalKeyboardKey.select);
    await _routeSettled(tester);
    expect(find.byType(GuideMatchesPage), findsOneWidget);
    expect(focusedIn(const ValueKey('matches-range-today')), isTrue);

    // Both on air: the Latin and the Arabic name each found their match.
    expect(_inRow(0, find.text('Al-Hilal v Al-Nassr')), findsOneWidget);
    expect(_inRow(1, find.text('الهِلال × النصر')), findsOneWidget);
    expect(_inRow(1, find.textContaining('Late Feed')), findsOneWidget);
    await press(tester, LogicalKeyboardKey.arrowDown);
    expect(focusedIn(const ValueKey('matches-event-0')), isTrue);
    await press(tester, LogicalKeyboardKey.arrowDown);
    expect(focusedIn(const ValueKey('matches-event-1')), isTrue);
    await press(tester, LogicalKeyboardKey.select);
    expect(player.requests.single.sourceId, seeded.home);
    expect(player.requests.single.item.key, 'late');

    // The next one is later today on three channels: pick with the remote.
    await press(tester, LogicalKeyboardKey.arrowDown);
    expect(focusedIn(const ValueKey('matches-event-2')), isTrue);
    await press(tester, LogicalKeyboardKey.select);
    expect(find.byKey(const ValueKey('matches-airings')), findsOneWidget);
    expect(focusedIn(const ValueKey('matches-airing-0')), isTrue);
    await press(tester, LogicalKeyboardKey.select);
    expect(find.byKey(const ValueKey('matches-airings')), findsNothing);
    expect(find.byKey(const ValueKey('guide-info')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('guide-info-close')));
    await settle(tester);
    expect(player.requests, hasLength(1));

    // Up from the first match is the header again; Back leaves the page.
    const today = ValueKey('matches-range-today');
    for (var i = 0; i < 4 && !focusedIn(today); i++) {
      await press(tester, LogicalKeyboardKey.arrowUp);
    }
    expect(focusedIn(today), isTrue);
    await tester.binding.handlePopRoute();
    await _routeSettled(tester);
    expect(find.byType(GuideMatchesPage), findsNothing);
    await disposeApp(tester, db);
  });

  testWidgets('Arabic: the page and the editor are laid out right to left', (
    tester,
  ) async {
    final db = openGuideDb();
    await seedMatches(db);
    await MatchesKeywordStore(db.settingsDao).add('الهلال');
    await pumpGuideApp(
      tester,
      db: db,
      player: PlayerLog(),
      caps: phoneCaps,
      rtl: true,
    );
    await _openOnPhone(tester);
    expect(find.text(ar.matchesTitle), findsOneWidget);
    expect(_inRow(0, find.text('الهِلال × النصر')), findsOneWidget);
    expect(_inRow(0, find.text('الهلال')), findsOneWidget);
    expect(find.text(ar.matchesReminderNote), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('matches-edit')));
    await settle(tester);
    expect(find.text(ar.matchesLocalNote), findsOneWidget);
    expect(find.text(ar.matchesKeywordHint), findsWidgets);
    await tester.tap(find.byKey(const ValueKey('matches-keywords-close')));
    await settle(tester);
    await disposeApp(tester, db);
  });
}
