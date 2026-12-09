import 'package:fake_async/fake_async.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iptv_player/l10n/gen/app_localizations.dart';
import 'package:iptv_player/player/ui/video_output_trial.dart';
import 'package:iptv_player/theme/app_theme.dart';
import 'package:iptv_player/tv/dpad_shortcuts.dart';

void main() {
  group('VideoOutputTrialTimer', () {
    test('counts down each second and reverts at zero', () {
      fakeAsync((async) {
        var timeouts = 0;
        final ticks = <int>[];
        final timer = VideoOutputTrialTimer(
          onTimeout: () => timeouts++,
          duration: const Duration(seconds: 3),
        );
        timer.addListener(() => ticks.add(timer.secondsLeft));
        expect(timer.secondsLeft, 3);
        expect(timer.active, isTrue);

        async.elapse(const Duration(milliseconds: 999));
        expect(timer.secondsLeft, 3);
        async.elapse(const Duration(milliseconds: 1));
        expect(timer.secondsLeft, 2);
        async.elapse(const Duration(seconds: 1));
        expect(timer.secondsLeft, 1);
        expect(timeouts, 0);
        async.elapse(const Duration(seconds: 1));
        expect(timer.secondsLeft, 0);
        expect(timer.active, isFalse);
        expect(timeouts, 1);
        expect(ticks, [2, 1, 0]);

        // Nothing fires after the trial ended.
        async.elapse(const Duration(seconds: 10));
        timer
          ..keep()
          ..revert()
          ..cancel();
        expect(timeouts, 1);
        expect(ticks, [2, 1, 0]);
        timer.dispose();
      });
    });

    test('defaults to 15 seconds', () {
      fakeAsync((async) {
        var timeouts = 0;
        final timer = VideoOutputTrialTimer(onTimeout: () => timeouts++);
        expect(timer.duration, kVideoOutputTrialDuration);
        expect(timer.secondsLeft, 15);
        async.elapse(const Duration(seconds: 14));
        expect(timeouts, 0);
        async.elapse(const Duration(seconds: 1));
        expect(timeouts, 1);
        timer.dispose();
      });
    });

    test('keep stops the countdown and calls onKeep once', () {
      fakeAsync((async) {
        var timeouts = 0;
        var keeps = 0;
        final timer = VideoOutputTrialTimer(
          onTimeout: () => timeouts++,
          onKeep: () => keeps++,
          duration: const Duration(seconds: 5),
        );
        async.elapse(const Duration(seconds: 2));
        timer.keep();
        timer.keep();
        expect(keeps, 1);
        expect(timer.active, isFalse);
        expect(timer.secondsLeft, 3);
        async.elapse(const Duration(seconds: 10));
        expect(timeouts, 0);
        timer.dispose();
      });
    });

    test('revert calls onRevert, or onTimeout without one', () {
      fakeAsync((async) {
        var timeouts = 0;
        var reverts = 0;
        final withRevert = VideoOutputTrialTimer(
          onTimeout: () => timeouts++,
          onRevert: () => reverts++,
        );
        withRevert
          ..revert()
          ..revert();
        expect(reverts, 1);
        expect(timeouts, 0);

        final fallback = VideoOutputTrialTimer(onTimeout: () => timeouts++);
        fallback.revert();
        expect(timeouts, 1);
        async.elapse(const Duration(seconds: 30));
        expect(timeouts, 1);
        expect(reverts, 1);
        withRevert.dispose();
        fallback.dispose();
      });
    });

    test('cancel and dispose stop without callbacks', () {
      fakeAsync((async) {
        var calls = 0;
        final cancelled = VideoOutputTrialTimer(
          onTimeout: () => calls++,
          onKeep: () => calls++,
          onRevert: () => calls++,
        )..cancel();
        expect(cancelled.active, isFalse);
        final disposed = VideoOutputTrialTimer(onTimeout: () => calls++)
          ..dispose();
        expect(disposed.active, isFalse);
        async.elapse(const Duration(seconds: 30));
        expect(calls, 0);
        expect(async.pendingTimers, isEmpty);
        cancelled.dispose();
      });
    });
  });

  group('PlayerVideoOutputTrialCard', () {
    Future<_Card> pumpCard(
      WidgetTester tester, {
      Locale locale = const Locale('en'),
      int secondsLeft = 12,
    }) async {
      final card = _Card();
      addTearDown(card.keepNode.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark(tv: true),
          locale: locale,
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          shortcuts: appShortcuts,
          home: Scaffold(
            body: Center(
              child: PlayerVideoOutputTrialCard(
                viewLabel: 'Platform view',
                secondsLeft: secondsLeft,
                keepNode: card.keepNode,
                onKeep: () => card.keeps++,
                onRevert: () => card.reverts++,
              ),
            ),
          ),
        ),
      );
      card.keepNode.requestFocus();
      await tester.pumpAndSettle();
      return card;
    }

    for (final lang in ['en', 'ar']) {
      testWidgets('shows the title, countdown and buttons ($lang)', (
        tester,
      ) async {
        final locale = Locale(lang);
        await pumpCard(tester, locale: locale);
        final l10n = lookupAppLocalizations(locale);
        expect(find.text(l10n.playerVideoOutputKeepTitle), findsOneWidget);
        expect(
          find.text(l10n.playerVideoOutputKeepBody('Platform view', 12)),
          findsOneWidget,
        );
        expect(find.text(l10n.playerVideoOutputKeep), findsOneWidget);
        expect(find.text(l10n.playerVideoOutputRevert), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('the remote keeps with OK and reverts with right + OK', (
      tester,
    ) async {
      final card = await pumpCard(tester);
      expect(card.keepNode.hasFocus, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.select);
      await tester.pumpAndSettle();
      expect(card.keeps, 1);
      expect(card.reverts, 0);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      expect(card.keepNode.hasFocus, isFalse);
      await tester.sendKeyEvent(LogicalKeyboardKey.select);
      await tester.pumpAndSettle();
      expect(card.reverts, 1);
      expect(card.keeps, 1);
    });

    testWidgets('taps work too', (tester) async {
      final card = await pumpCard(tester);
      await tester.tap(
        find.byKey(const ValueKey('player-video-output-revert')),
      );
      await tester.pumpAndSettle();
      expect(card.reverts, 1);
      await tester.tap(find.byKey(const ValueKey('player-video-output-keep')));
      await tester.pumpAndSettle();
      expect(card.keeps, 1);
    });

    testWidgets('negative seconds show as zero', (tester) async {
      await pumpCard(tester, secondsLeft: -3);
      final l10n = lookupAppLocalizations(const Locale('en'));
      expect(
        find.text(l10n.playerVideoOutputKeepBody('Platform view', 0)),
        findsOneWidget,
      );
    });

    testWidgets('drives the card from the timer', (tester) async {
      final keepNode = FocusNode();
      addTearDown(keepNode.dispose);
      var reverted = false;
      final timer = VideoOutputTrialTimer(
        onTimeout: () => reverted = true,
        duration: const Duration(seconds: 2),
      );
      addTearDown(timer.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark(tv: true),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: Scaffold(
            body: ListenableBuilder(
              listenable: timer,
              builder: (context, _) => timer.active
                  ? PlayerVideoOutputTrialCard(
                      viewLabel: 'Texture view',
                      secondsLeft: timer.secondsLeft,
                      keepNode: keepNode,
                      onKeep: timer.keep,
                      onRevert: timer.revert,
                    )
                  : const SizedBox.shrink(),
            ),
          ),
        ),
      );
      final l10n = lookupAppLocalizations(const Locale('en'));
      expect(
        find.text(l10n.playerVideoOutputKeepBody('Texture view', 2)),
        findsOneWidget,
      );
      await tester.pump(const Duration(seconds: 1));
      expect(
        find.text(l10n.playerVideoOutputKeepBody('Texture view', 1)),
        findsOneWidget,
      );
      await tester.pump(const Duration(seconds: 1));
      expect(reverted, isTrue);
      expect(find.byType(PlayerVideoOutputTrialCard), findsNothing);
    });
  });
}

class _Card {
  final keepNode = FocusNode();
  var keeps = 0;
  var reverts = 0;
}
