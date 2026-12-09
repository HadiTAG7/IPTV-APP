// A programme reminder that fires while the fullscreen player shows a live
// channel: on a device with the split screen it also offers to open the
// reminded channel beside the one playing, the sound pinned to the first
// tile. Offered only when that can work; "Watch channel" stays the default.
// Synthetic data only.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iptv_player/app/providers.dart';
import 'package:iptv_player/features/guide/guide_reminders.dart';
import 'package:iptv_player/l10n/gen/app_localizations.dart';
import 'package:iptv_player/player/connection_budget.dart';
import 'package:iptv_player/player/multiview/multiview_handoff.dart';
import 'package:iptv_player/player/multiview/multiview_screen.dart';
import 'package:iptv_player/player/multiview/multiview_tile.dart';
import 'package:iptv_player/player/ui/player_screen.dart';
import 'package:iptv_player/sources/models.dart';

import 'support/multiview_harness.dart';
import 'support/player_harness.dart';

const _due = ValueKey('guide-reminder-due');
const _beside = ValueKey('guide-reminder-due-beside');
const _besideNote = ValueKey('guide-reminder-due-beside-note');
const _watch = ValueKey('guide-reminder-due-watch');
const _dismiss = ValueKey('guide-reminder-due-dismiss');
const _pinned = ValueKey('multiview-pinned');

/// A reminder for [channelKey] of [sourceId] that is due at the rig's time.
GuideReminder _reminder(
  PlayerRig rig,
  int sourceId,
  String channelKey,
  String channelName,
) {
  final now = rig.clock.now();
  return GuideReminder(
    sourceId: sourceId,
    channelKey: channelKey,
    channelName: channelName,
    programmeTitle: 'Big Match',
    startUtc: now.add(const Duration(seconds: 30)),
    stopUtc: now.add(const Duration(hours: 2)),
  );
}

/// The app's provider container (the launcher is under the player).
ProviderContainer _container(WidgetTester tester) => ProviderScope.containerOf(
  tester.element(find.byKey(launcherKey, skipOffstage: false)),
);

/// Saves [reminder] and lets the scheduler show its prompt.
Future<void> _fire(WidgetTester tester, GuideReminder reminder) async {
  final container = _container(tester);
  final scheduler = container.read(guideReminderSchedulerProvider);
  await container.read(guideRemindersProvider.notifier).add(reminder);
  await scheduler.checkDueNow();
  await settle(tester);
}

void main() {
  forLocales((locale) {
    testWidgets('Windows: the prompt offers "beside"; it hands the channel '
        'playing to tile 1 with the sound pinned there and opens the '
        'reminded one in tile 2 (${locale.languageCode})', (tester) async {
      final rig = PlayerRig()..autoPlay();
      final id = await seedLive(rig);
      await pumpSplitApp(tester, rig, locale: locale);
      final l10n = await AppLocalizations.delegate.load(locale);
      await openPlayerFor(tester, liveRequest(id));
      final played = engineFor(rig, '/ch1.');
      final reminder = _reminder(rig, id, 'ch3', 'Channel 3');
      final scheduler = _container(tester).read(guideReminderSchedulerProvider);
      expect(scheduler.besideFor(reminder), isNotNull);

      await _fire(tester, reminder);
      expect(find.byKey(_due), findsOneWidget);
      expect(find.byKey(_beside), findsOneWidget);
      expect(find.text(l10n.multiviewPinBeside), findsOneWidget);
      expect(find.byKey(_besideNote), findsOneWidget);
      // "Watch channel" is still the default action.
      expect(focusedIn(_watch), isTrue);
      // The channel keeps playing behind the prompt.
      expect(find.byType(PlayerScreen), findsOneWidget);
      expect(played.count('stop'), 0);

      await tester.tap(find.byKey(_beside));
      await settleSplit(tester);
      expect(find.byKey(_due), findsNothing);
      expect(find.byType(PlayerScreen), findsNothing);
      expect(find.byType(MultiViewScreen), findsOneWidget);
      expect(inSlot(0, find.text('Channel 1')), findsOneWidget);
      expect(inSlot(1, find.text('Channel 3')), findsOneWidget);
      // The player let its stream go; the tile plays it on its own engine.
      expect(played.disposed, isTrue);
      final one = engineFor(rig, '/ch1.');
      final three = engineFor(rig, '/ch3.');
      expect(identical(one, played), isFalse);
      expect(containerOf(tester).read(multiViewTilesProvider), {0: id, 1: id});
      // The new tile is selected, the sound stays with what was playing.
      expect(isActive(1), isTrue);
      expect(inSlot(0, find.byKey(_pinned)), findsOneWidget);
      expect(one.muted, isFalse);
      expect(three.muted, isTrue);
      expect(one.lite, isFalse);

      // Selecting tiles does not move it; P on its tile releases it.
      final toFirst = locale == ar
          ? LogicalKeyboardKey.arrowRight
          : LogicalKeyboardKey.arrowLeft;
      final toSecond = locale == ar
          ? LogicalKeyboardKey.arrowLeft
          : LogicalKeyboardKey.arrowRight;
      await press(tester, toFirst);
      await press(tester, toSecond);
      expect(isActive(1), isTrue);
      expect(one.muted, isFalse);
      expect(three.muted, isTrue);
      await press(tester, toFirst);
      await press(tester, LogicalKeyboardKey.keyP);
      expect(find.byKey(_pinned), findsNothing);
      await press(tester, toSecond);
      expect(three.muted, isFalse);
      expect(one.muted, isTrue);
      await disposeRig(tester, rig);
    });
  });

  testWidgets('"Watch channel" still replaces the channel playing; Dismiss '
      'keeps it', (tester) async {
    final rig = PlayerRig()..autoPlay();
    final id = await seedLive(rig);
    await pumpSplitApp(tester, rig);
    await openPlayerFor(tester, liveRequest(id));

    await _fire(tester, _reminder(rig, id, 'ch2', 'Channel 2'));
    expect(find.byKey(_beside), findsOneWidget);
    await tester.tap(find.byKey(_dismiss));
    await settle(tester);
    expect(find.byKey(_due), findsNothing);
    expect(find.byType(PlayerScreen), findsOneWidget);
    expect(rig.openedUrls.last, contains('/ch1.'));

    await _fire(tester, _reminder(rig, id, 'ch3', 'Channel 3'));
    expect(focusedIn(_watch), isTrue);
    await tester.tap(find.byKey(_watch));
    await settleSplit(tester);
    expect(find.byKey(_due), findsNothing);
    expect(find.byType(MultiViewScreen), findsNothing);
    expect(find.byType(PlayerScreen), findsOneWidget);
    expect(rig.openedUrls.last, contains('/ch3.'));
    await disposeRig(tester, rig);
  });

  testWidgets('not offered for the channel already playing, nor without a '
      'connection for both; another source with a free one is', (tester) async {
    final rig = PlayerRig()..autoPlay();
    final xtream = await seedXtream(rig); // one connection
    final free = await seedFree(rig);
    await pumpSplitApp(tester, rig);
    // The harness has no home screen: watch the sources as it does, so
    // their connection limits are loaded when a reminder fires.
    final sources = _container(tester).listen(sourcesProvider, (_, _) {});
    await openPlayerFor(tester, xtreamRequest(xtream, '501'));
    final scheduler = _container(tester).read(guideReminderSchedulerProvider);
    await settleSplit(tester);
    expect(
      _container(tester).read(connectionBudgetProvider).limitOf(xtream),
      1,
    );

    final same = _reminder(rig, xtream, '501', 'Panel News');
    final sameSource = _reminder(rig, xtream, '502', 'Panel Sport');
    final other = _reminder(rig, free, 'f1', 'Free 1');
    expect(scheduler.besideFor(same), isNull);
    expect(scheduler.besideFor(sameSource), isNull);
    expect(scheduler.besideFor(other), isNotNull);

    // The prompt for the same subscription: the two usual actions only.
    await _fire(tester, sameSource);
    expect(find.byKey(_due), findsOneWidget);
    expect(find.byKey(_beside), findsNothing);
    expect(find.byKey(_besideNote), findsNothing);
    expect(find.byKey(_watch), findsOneWidget);
    await tester.tap(find.byKey(_dismiss));
    await settle(tester);

    // The free list's channel opens beside the subscription's.
    await _fire(tester, other);
    expect(find.byKey(_beside), findsOneWidget);
    await tester.tap(find.byKey(_beside));
    await settleSplit(tester);
    expect(find.byType(MultiViewScreen), findsOneWidget);
    expect(inSlot(0, find.text('Panel News')), findsOneWidget);
    expect(inSlot(1, find.text('Free 1')), findsOneWidget);
    expect(containerOf(tester).read(multiViewTilesProvider), {
      0: xtream,
      1: free,
    });
    expect(engineFor(rig, '/501.').muted, isFalse);
    expect(engineFor(rig, freeUrl('f1')).muted, isTrue);
    sources.close();
    await disposeRig(tester, rig);
  });

  testWidgets('not offered without a player, nor while the split screen is '
      'already open', (tester) async {
    final rig = PlayerRig()..autoPlay();
    final id = await seedLive(rig);
    await pumpSplitApp(tester, rig);
    final scheduler = _container(tester).read(guideReminderSchedulerProvider);
    final reminder = _reminder(rig, id, 'ch3', 'Channel 3');
    // Nothing is playing.
    expect(scheduler.besideFor(reminder), isNull);
    await _fire(tester, _reminder(rig, id, 'ch4', 'Channel 4'));
    expect(find.byKey(_due), findsOneWidget);
    expect(find.byKey(_beside), findsNothing);
    await tester.tap(find.byKey(_dismiss));
    await settle(tester);

    // In the split screen the player is gone: its tiles have the picker.
    await openSplit(tester, liveRequest(id));
    expect(find.byType(MultiViewScreen), findsOneWidget);
    expect(scheduler.besideFor(reminder), isNull);
    await disposeRig(tester, rig);
  });

  testWidgets('not offered while a movie plays', (tester) async {
    final rig = PlayerRig()..autoPlay();
    final id = await seedLive(rig);
    final vod = await seedVod(rig);
    await pumpSplitApp(tester, rig);
    await openPlayerFor(tester, movieRequest(vod));
    expect(find.byType(PlayerScreen), findsOneWidget);
    final scheduler = _container(tester).read(guideReminderSchedulerProvider);
    expect(scheduler.besideFor(_reminder(rig, id, 'ch3', 'Channel 3')), isNull);
    await _fire(tester, _reminder(rig, id, 'ch3', 'Channel 3'));
    expect(find.byKey(_due), findsOneWidget);
    expect(find.byKey(_beside), findsNothing);
    await tester.tap(find.byKey(_dismiss));
    await settle(tester);
    await disposeRig(tester, rig);
  });

  testWidgets('not offered on a phone', (tester) async {
    final rig = PlayerRig()..autoPlay();
    final id = await seedLive(rig);
    await pumpPlayerApp(tester, rig, tv: false);
    await openPlayerFor(tester, liveRequest(id));
    final scheduler = _container(tester).read(guideReminderSchedulerProvider);
    expect(scheduler.besideFor(_reminder(rig, id, 'ch3', 'Channel 3')), isNull);
    await _fire(tester, _reminder(rig, id, 'ch3', 'Channel 3'));
    expect(find.byKey(_due), findsOneWidget);
    expect(find.byKey(_beside), findsNothing);
    await tester.tap(find.byKey(_dismiss));
    await settle(tester);
    await disposeRig(tester, rig);
  });

  testWidgets('Android TV with the split screen offers it to the remote', (
    tester,
  ) async {
    final rig = PlayerRig()..autoPlay();
    final id = await seedLive(rig);
    await pumpSplitApp(tester, rig, tv: true, platform: TargetPlatform.android);
    await openPlayerFor(tester, liveRequest(id));
    await _fire(tester, _reminder(rig, id, 'ch2', 'Channel 2'));
    expect(find.byKey(_beside), findsOneWidget);
    expect(focusedIn(_watch), isTrue);
    // Reachable with the arrows, whichever side it is laid out on.
    for (final key in const [
      LogicalKeyboardKey.arrowLeft,
      LogicalKeyboardKey.arrowLeft,
      LogicalKeyboardKey.arrowRight,
      LogicalKeyboardKey.arrowRight,
      LogicalKeyboardKey.arrowUp,
      LogicalKeyboardKey.arrowDown,
    ]) {
      if (focusedIn(_beside)) break;
      await press(tester, key);
    }
    expect(focusedIn(_beside), isTrue);
    await press(tester, LogicalKeyboardKey.select);
    await settleSplit(tester);
    expect(find.byType(MultiViewScreen), findsOneWidget);
    expect(inSlot(0, find.text('Channel 1')), findsOneWidget);
    expect(inSlot(1, find.text('Channel 2')), findsOneWidget);
    expect(inSlot(0, find.byKey(_pinned)), findsOneWidget);
    expect(engineFor(rig, '/ch1.').muted, isFalse);
    expect(engineFor(rig, '/ch2.').muted, isTrue);
    await disposeRig(tester, rig);
  });

  testWidgets('a registered hand-over is asked with the reminded channel; '
      'when it cannot open beside any more, the channel is tuned to instead', (
    tester,
  ) async {
    final rig = PlayerRig()..autoPlay();
    final id = await seedLive(rig);
    await pumpSplitApp(tester, rig);
    final container = _container(tester);
    final scheduler = container.read(guideReminderSchedulerProvider);
    final asked = <MultiViewChannel>[];
    MultiViewChannel? current = MultiViewChannel(
      sourceId: id,
      item: const PlayableRef(kind: PlayableKind.live, key: 'ch1'),
      name: 'Channel 1',
    );
    final owner = Object();
    container
        .read(playerSplitHandoffProvider.notifier)
        .register(
          owner,
          PlayerSplitHandoff(
            current: () => current,
            openBeside: (beside) async {
              asked.add(beside);
              return false;
            },
          ),
        );
    final reminder = _reminder(rig, id, 'ch3', 'Channel 3');
    expect(scheduler.besideFor(reminder), isNotNull);
    expect(scheduler.besideFor(_reminder(rig, id, 'ch1', 'Channel 1')), isNull);
    // Nothing to hand over (not live any more): not offered.
    final live = current;
    current = null;
    expect(scheduler.besideFor(reminder), isNull);
    current = live;

    await _fire(tester, reminder);
    expect(find.byKey(_beside), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(_besideNote)).data,
      contains('Channel 1'),
    );
    await tester.tap(find.byKey(_beside));
    await settleSplit(tester);
    // Asked with the catalog's channel, then tuned to it as "Watch" does.
    expect(asked.single.sourceId, id);
    expect(asked.single.key, 'ch3');
    expect(asked.single.name, 'Channel 3');
    expect(asked.single.item.url, 'http://127.0.0.1:9/live/ch3.ts');
    expect(find.byType(MultiViewScreen), findsNothing);
    expect(find.byType(PlayerScreen), findsOneWidget);
    expect(rig.openedUrls.last, contains('/ch3.'));

    // The player that opened offers its own hand-over now; someone else
    // unregistering does not remove it.
    container.read(playerSplitHandoffProvider.notifier).unregister(Object());
    expect(container.read(playerSplitHandoffProvider), isNotNull);
    await disposeRig(tester, rig);
  });
}
