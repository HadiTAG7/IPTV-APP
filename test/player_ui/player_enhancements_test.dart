import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iptv_player/app/providers.dart';
import 'package:iptv_player/core/platform/device_caps.dart';
import 'package:iptv_player/player/channel_video_preferences.dart';
import 'package:iptv_player/player/engine/player_engine.dart';

import 'support/player_harness.dart';

void main() {
  group('PlayerScreen enhancements', () {
    testWidgets('live OSD sets and cancels sleep timer', (tester) async {
      final rig = PlayerRig()..autoPlay();
      final id = await seedLive(rig);
      await seedGuide(rig, id);
      await pumpPlayerApp(tester, rig);
      await openPlayerFor(tester, liveRequest(id));

      await press(tester, LogicalKeyboardKey.arrowRight);
      final sleepButton = find.byKey(const ValueKey('player-osd-sleepTimer'));
      expect(sleepButton, findsOneWidget);

      await tester.tap(sleepButton);
      await settle(tester);

      // Both fixed presets and End of current programme appear.
      expect(find.text('15 min'), findsOneWidget);
      expect(find.text('End of current programme'), findsOneWidget);

      await tester.tap(find.text('15 min'));
      await settle(tester);

      expect(find.byKey(const ValueKey('player-sleep-badge')), findsOneWidget);

      // Open Sleep timer again and turn it off.
      await tester.tap(sleepButton);
      await settle(tester);
      await tester.tap(find.text('Off'));
      await settle(tester);

      expect(find.byKey(const ValueKey('player-sleep-badge')), findsNothing);
      await disposeRig(tester, rig);
    });

    testWidgets('Android ExoPlayer video output trial switches, reverts, and '
        'keeps', (tester) async {
      final rig = PlayerRig()..autoPlay();
      final id = await seedLive(rig);
      await pumpPlayerApp(tester, rig);
      await openPlayerFor(tester, liveRequest(id));

      expect(rig.engine.kind, EngineKind.exo);
      final createdBefore = rig.engines.created.length;

      await press(tester, LogicalKeyboardKey.arrowRight);
      final outputButton = find.byKey(const ValueKey('player-osd-videoOutput'));
      expect(outputButton, findsOneWidget);

      await tester.tap(outputButton);
      await settle(tester);
      await tester.tap(find.text('Try other output for this channel'));
      await settle(tester);

      // Switched in memory only (persisted setting stays auto until Keep) and
      // recreated the engine.
      final container = ProviderScope.containerOf(
        tester.element(find.byType(Scaffold).last),
      );
      expect(
        container.read(videoOutputTrialOverrideProvider),
        ExoViewType.platform,
      );
      expect(container.read(settingsProvider).exoView, ExoViewType.auto);
      expect(rig.engines.created.length, createdBefore + 1);
      expect(
        find.byKey(const ValueKey('player-video-output-trial')),
        findsOneWidget,
      );

      // Revert clears the transient override and recreates again.
      await tester.tap(
        find.byKey(const ValueKey('player-video-output-revert')),
      );
      await settle(tester);
      expect(
        find.byKey(const ValueKey('player-video-output-trial')),
        findsNothing,
      );
      expect(container.read(videoOutputTrialOverrideProvider), isNull);
      expect(container.read(settingsProvider).exoView, ExoViewType.auto);
      expect(rig.engines.created.length, createdBefore + 2);

      // Try again and Keep: persists platform and clears transient override.
      await press(tester, LogicalKeyboardKey.arrowRight);
      await tester.tap(outputButton);
      await settle(tester);
      await tester.tap(find.text('Try other output for this channel'));
      await settle(tester);
      await tester.tap(find.byKey(const ValueKey('player-video-output-keep')));
      await settle(tester);
      expect(
        find.byKey(const ValueKey('player-video-output-trial')),
        findsNothing,
      );
      expect(container.read(videoOutputTrialOverrideProvider), isNull);
      expect(container.read(settingsProvider).exoView, ExoViewType.auto);
      expect(
        await container.read(channelVideoPreferencesProvider).read(id, 'ch1'),
        ExoViewType.platform,
      );
      expect(
        await container.read(channelVideoPreferencesProvider).read(id, 'ch2'),
        isNull,
      );

      await disposeRig(tester, rig);
    });

    testWidgets('VOD OSD changes playback speed', (tester) async {
      final rig = PlayerRig()..autoPlay(duration: const Duration(minutes: 60));
      final id = await seedVod(rig);
      await pumpPlayerApp(tester, rig);
      await openPlayerFor(tester, movieRequest(id));

      await press(tester, LogicalKeyboardKey.arrowRight);
      final speedButton = find.byKey(const ValueKey('player-osd-speed'));
      expect(speedButton, findsOneWidget);

      await tester.tap(speedButton);
      await settle(tester);
      await tester.tap(find.text('1.5x'));
      await settle(tester);

      expect(rig.engine.speed, 1.5);
      expect(find.text('1.5x'), findsOneWidget);

      await disposeRig(tester, rig);
    });

    testWidgets('stats overlay displays HDR display capability when present', (
      tester,
    ) async {
      final rig = PlayerRig()..autoPlay();
      final id = await seedLive(rig);
      await pumpPlayerApp(
        tester,
        rig,
        caps: const DeviceCaps(
          uiModeTv: true,
          leanback: true,
          touch: false,
          hdrTypes: ['hdr10', 'hlg'],
        ),
      );
      await openPlayerFor(tester, liveRequest(id));

      await press(tester, LogicalKeyboardKey.arrowRight);
      await tester.tap(find.byKey(const ValueKey('player-osd-stats')));
      await settle(tester);

      expect(find.byKey(const ValueKey('player-stats')), findsOneWidget);
      expect(find.text('HDR display'), findsOneWidget);
      expect(find.text('hdr10, hlg'), findsOneWidget);

      await disposeRig(tester, rig);
    });
  });
}
