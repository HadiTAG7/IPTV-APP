import 'package:fake_async/fake_async.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iptv_player/core/time/clock.dart';
import 'package:iptv_player/l10n/gen/app_localizations.dart';
import 'package:iptv_player/player/engine/engine_policy.dart';
import 'package:iptv_player/player/engine/player_engine.dart';
import 'package:iptv_player/player/session/playback_controller.dart';
import 'package:iptv_player/player/ui/sleep_timer.dart';
import 'package:iptv_player/sources/models.dart';

import '../support/fake_engine.dart';

void main() {
  group('SleepTimerController', () {
    test('counts down, enters warning window, and fires onExpired', () {
      fakeAsync((async) {
        final base = DateTime.utc(2026, 12, 9, 20, 0);
        var now = base;
        final clock = FakeClock(now);
        var expired = 0;
        final controller = SleepTimerController(
          onExpired: () => expired++,
          clock: clock,
          warningWindow: const Duration(seconds: 60),
        );

        controller.setMinutes(2);
        expect(controller.active, isTrue);
        expect(controller.confirming, isFalse);
        expect(controller.remaining, const Duration(minutes: 2));

        void advance(Duration d) {
          final steps = d.inSeconds;
          for (var i = 0; i < steps; i++) {
            now = now.add(const Duration(seconds: 1));
            clock.current = now;
            async.elapse(const Duration(seconds: 1));
          }
        }

        advance(const Duration(seconds: 59));
        expect(controller.confirming, isFalse);
        expect(expired, 0);

        advance(const Duration(seconds: 1));
        expect(controller.confirming, isTrue);
        expect(controller.warningSecondsLeft, 60);

        advance(const Duration(seconds: 59));
        expect(controller.confirming, isTrue);
        expect(controller.warningSecondsLeft, 1);
        expect(expired, 0);

        advance(const Duration(seconds: 1));
        expect(expired, 1);
        expect(controller.active, isFalse);
        expect(controller.confirming, isFalse);

        controller.dispose();
      });
    });

    test('cancel stops warning and prevents expiry', () {
      fakeAsync((async) {
        final clock = FakeClock(DateTime.utc(2026, 12, 9, 20, 0));
        var expired = 0;
        final controller = SleepTimerController(
          onExpired: () => expired++,
          clock: clock,
          warningWindow: const Duration(seconds: 60),
        );

        controller.setDuration(const Duration(seconds: 30));
        expect(controller.active, isTrue);
        expect(controller.confirming, isTrue);

        controller.cancel();
        expect(controller.active, isFalse);
        expect(controller.confirming, isFalse);

        clock.advance(const Duration(seconds: 40));
        async.elapse(const Duration(seconds: 40));
        expect(expired, 0);

        controller.dispose();
      });
    });

    test('setEndOfProgramme schedules until stopTime and rejects past', () {
      final start = DateTime.utc(2026, 12, 9, 20, 0);
      final clock = FakeClock(start);
      final controller = SleepTimerController(onExpired: () {}, clock: clock);
      addTearDown(controller.dispose);

      expect(
        controller.setEndOfProgramme(
          start.subtract(const Duration(minutes: 1)),
        ),
        isFalse,
      );
      expect(controller.active, isFalse);

      expect(
        controller.setEndOfProgramme(start.add(const Duration(minutes: 25))),
        isTrue,
      );
      expect(controller.active, isTrue);
      expect(controller.isEndOfProgramme, isTrue);
      expect(controller.remaining, const Duration(minutes: 25));
    });

    test('formatSleepRemaining formats MM:SS and H:MM:SS', () {
      expect(formatSleepRemaining(const Duration(seconds: 5)), '00:05');
      expect(formatSleepRemaining(const Duration(minutes: 15)), '15:00');
      expect(
        formatSleepRemaining(const Duration(hours: 1, minutes: 5, seconds: 9)),
        '1:05:09',
      );
    });
  });

  group('Sleep timer widgets', () {
    testWidgets('PlayerSleepWarningCard handles Keep watching and Stop now', (
      tester,
    ) async {
      var kept = 0;
      var stopped = 0;
      final node = FocusNode();
      addTearDown(node.dispose);

      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('ar'),
          home: Scaffold(
            body: Center(
              child: PlayerSleepWarningCard(
                seconds: 45,
                keepNode: node,
                onKeepWatching: () => kept++,
                onStopNow: () => stopped++,
              ),
            ),
          ),
        ),
      );

      expect(
        find.byKey(const ValueKey('player-sleep-warning')),
        findsOneWidget,
      );
      expect(find.textContaining('45'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('player-sleep-keep')));
      expect(kept, 1);

      await tester.tap(find.byKey(const ValueKey('player-sleep-stop')));
      expect(stopped, 1);
    });
  });

  group('PlaybackController speed & recreateEngine', () {
    test('applies playback speed to VOD, preserves across engine switch, '
        'and resets to 1x on live', () async {
      final factory = FakeEngineFactory();
      final controller = PlaybackController(
        factory: factory.call,
        policyInput: () =>
            const EnginePolicyInput(platform: TargetPlatformKind.android),
      );
      addTearDown(controller.dispose);

      await controller.play(
        const StreamRequest(
          url: 'http://example.test/movie.mp4',
          kind: PlayableKind.movie,
        ),
      );
      await controller.setSpeed(1.5);
      expect(controller.speed, 1.5);
      expect(factory.last.speed, 1.5);

      await controller.switchEngine();
      expect(controller.speed, 1.5);
      expect(factory.last.speed, 1.5);

      await controller.play(
        const StreamRequest(
          url: 'http://example.test/live.ts',
          kind: PlayableKind.live,
        ),
      );
      expect(controller.speed, 1.0);
      expect(factory.last.speed, 1.0);

      // Attempting to change speed on live keeps it at 1.0.
      await controller.setSpeed(2.0);
      expect(controller.speed, 1.0);
    });

    test('recreateEngine disposes old engine and creates a fresh instance of '
        'the same kind', () async {
      final factory = FakeEngineFactory();
      final controller = PlaybackController(
        factory: factory.call,
        policyInput: () =>
            const EnginePolicyInput(platform: TargetPlatformKind.android),
      );
      addTearDown(controller.dispose);

      await controller.play(
        const StreamRequest(
          url: 'http://example.test/live.ts',
          kind: PlayableKind.live,
        ),
      );
      final first = factory.last;
      expect(first.kind, EngineKind.exo);

      await controller.recreateEngine();
      expect(first.disposed, isTrue);
      expect(factory.created, hasLength(2));
      expect(factory.last.kind, EngineKind.exo);
      expect(factory.last, isNot(same(first)));
    });
  });
}
