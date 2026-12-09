// The split screen's pinned sound: one tile keeps the sound whichever tile
// is selected, set with P, the tile's button or the remote's options; it
// ends when its tile is emptied or fails, and is saved with a layout.
// Synthetic data only.
import 'package:flutter/gestures.dart' show kDoubleTapTimeout;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iptv_player/l10n/gen/app_localizations.dart';
import 'package:iptv_player/player/connection_budget.dart';
import 'package:iptv_player/player/multiview/multiview_presets.dart';

import 'support/multiview_harness.dart';
import 'support/player_harness.dart';

const _pinned = ValueKey('multiview-pinned');
const _pinButton = ValueKey('multiview-pin');

/// Lets the message at the bottom go away: it lies over the tiles' buttons
/// while it shows.
Future<void> _messageGone(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 5));
  await settle(tester);
}

/// Moves [mouse] onto [at]: the tile under it shows its buttons.
Future<void> _hover(WidgetTester tester, TestGesture mouse, Offset at) async {
  await mouse.moveTo(at - const Offset(8, 8));
  await mouse.moveTo(at);
  await settle(tester);
}

void main() {
  forLocales((locale) {
    testWidgets('P pins the sound to the active tile: it stays there while '
        'other tiles are selected, M mutes it, P on another tile moves it '
        'and P on its tile releases it (${locale.languageCode})', (
      tester,
    ) async {
      final rig = PlayerRig()..autoPlay();
      final id = await seedLive(rig);
      await pumpSplitApp(tester, rig, locale: locale);
      final l10n = await AppLocalizations.delegate.load(locale);
      final toFirst = locale == ar
          ? LogicalKeyboardKey.arrowRight
          : LogicalKeyboardKey.arrowLeft;
      final toSecond = locale == ar
          ? LogicalKeyboardKey.arrowLeft
          : LogicalKeyboardKey.arrowRight;
      await openSplit(tester, liveRequest(id));
      await addChannel(tester, 1, 'Channel 2');
      final one = engineFor(rig, '/ch1.');
      final two = engineFor(rig, '/ch2.');
      expect(isActive(1), isTrue);
      expect(two.muted, isFalse);
      expect(find.byKey(_pinned), findsNothing);

      await press(tester, LogicalKeyboardKey.keyP);
      expect(inSlot(1, find.byKey(_pinned)), findsOneWidget);
      expect(find.text(l10n.multiviewPinSet(2)), findsOneWidget);
      // Selecting the other tile no longer moves the sound, nor the cache.
      await press(tester, toFirst);
      expect(isActive(0), isTrue);
      expect(two.muted, isFalse);
      expect(one.muted, isTrue);
      expect(two.lite, isFalse);
      expect(one.lite, isTrue);
      // The speaker stays on the tile that is heard.
      expect(
        inSlot(1, find.byKey(const ValueKey('multiview-audible'))),
        findsOneWidget,
      );
      expect(
        inSlot(0, find.byKey(const ValueKey('multiview-audible'))),
        findsNothing,
      );

      // M is the sound that is heard, not the selected tile's.
      await press(tester, LogicalKeyboardKey.keyM);
      expect(two.muted, isTrue);
      expect(one.muted, isTrue);
      expect(
        inSlot(1, find.byKey(const ValueKey('multiview-muted'))),
        findsOneWidget,
      );
      await press(tester, LogicalKeyboardKey.keyM);
      expect(two.muted, isFalse);
      expect(one.muted, isTrue);

      // P on another tile moves the pin there.
      await press(tester, LogicalKeyboardKey.keyP);
      expect(inSlot(0, find.byKey(_pinned)), findsOneWidget);
      expect(inSlot(1, find.byKey(_pinned)), findsNothing);
      expect(one.muted, isFalse);
      expect(two.muted, isTrue);
      await press(tester, toSecond);
      expect(isActive(1), isTrue);
      expect(one.muted, isFalse);
      expect(two.muted, isTrue);

      // P on the pinned tile releases it: the sound follows the selection.
      await press(tester, toFirst);
      await press(tester, LogicalKeyboardKey.keyP);
      expect(find.byKey(_pinned), findsNothing);
      // Shown once the message before it has left.
      await settle(tester);
      expect(find.text(l10n.multiviewPinCleared), findsOneWidget);
      expect(one.muted, isFalse);
      await press(tester, toSecond);
      expect(two.muted, isFalse);
      expect(one.muted, isTrue);
      expect(one.lite, isTrue);
      await disposeRig(tester, rig);
    });
  });

  testWidgets("the tile's button pins and releases with the mouse; an empty "
      'tile has none', (tester) async {
    final rig = PlayerRig()..autoPlay();
    final id = await seedLive(rig);
    await pumpSplitApp(tester, rig);
    final l10n = await AppLocalizations.delegate.load(en);
    await openSplit(tester, liveRequest(id));
    await addChannel(tester, 1, 'Channel 2');
    final one = engineFor(rig, '/ch1.');
    final two = engineFor(rig, '/ch2.');
    expect(two.muted, isFalse);

    final mouse = await mouseAt(tester, tester.getCenter(slot(0)));
    expect(inSlot(0, find.byTooltip(l10n.multiviewPinAudio)), findsOneWidget);
    await tester.tap(inSlot(0, find.byKey(_pinButton)));
    await settle(tester);
    expect(inSlot(0, find.byKey(_pinned)), findsOneWidget);
    expect(one.muted, isFalse);
    expect(two.muted, isTrue);
    // Whichever tile is selected.
    await press(tester, LogicalKeyboardKey.arrowRight);
    expect(isActive(1), isTrue);
    expect(one.muted, isFalse);
    expect(two.muted, isTrue);

    // The same button, now "release".
    await _messageGone(tester);
    await _hover(tester, mouse, tester.getCenter(slot(0)));
    expect(inSlot(0, find.byTooltip(l10n.multiviewPinRelease)), findsOneWidget);
    await tester.tap(inSlot(0, find.byKey(_pinButton)));
    await settle(tester);
    expect(find.byKey(_pinned), findsNothing);
    await press(tester, LogicalKeyboardKey.arrowRight);
    expect(isActive(1), isTrue);
    expect(two.muted, isFalse);
    expect(one.muted, isTrue);

    // Nothing to pin in an empty tile: P does nothing there.
    await press(tester, LogicalKeyboardKey.delete);
    expect(
      inSlot(1, find.byKey(const ValueKey('multiview-add'))),
      findsOneWidget,
    );
    await _hover(tester, mouse, tester.getCenter(slot(1)));
    expect(inSlot(1, find.byKey(_pinButton)), findsNothing);
    await press(tester, LogicalKeyboardKey.keyP);
    expect(find.byKey(_pinned), findsNothing);
    await disposeRig(tester, rig);
  });

  testWidgets('removing the pinned tile ends the pin: the selected tile is '
      'heard again, and the next channel there is not pinned', (tester) async {
    final rig = PlayerRig()..autoPlay();
    final id = await seedLive(rig);
    await pumpSplitApp(tester, rig);
    await openSplit(tester, liveRequest(id));
    await addChannel(tester, 1, 'Channel 2');
    final one = engineFor(rig, '/ch1.');
    final two = engineFor(rig, '/ch2.');
    await press(tester, LogicalKeyboardKey.keyP); // tile 2 keeps the sound
    await press(tester, LogicalKeyboardKey.arrowLeft);
    expect(isActive(0), isTrue);
    expect(one.muted, isTrue);
    expect(two.muted, isFalse);

    // Its Remove button, while tile 1 stays selected.
    await _messageGone(tester);
    await mouseAt(tester, tester.getCenter(slot(1)));
    await tester.tap(inSlot(1, find.byKey(const ValueKey('multiview-remove'))));
    await settle(tester);
    expect(two.disposed, isTrue);
    expect(find.byKey(_pinned), findsNothing);
    expect(isActive(0), isTrue);
    expect(one.muted, isFalse);
    expect(one.lite, isFalse);
    expect(containerOf(tester).read(multiViewTilesProvider), {0: id});

    // A new channel in that tile takes the sound as any picked channel
    // does, without a pin: selecting tile 1 moves it back.
    await addChannel(tester, 1, 'Channel 3');
    final three = engineFor(rig, '/ch3.');
    expect(find.byKey(_pinned), findsNothing);
    expect(three.muted, isFalse);
    expect(one.muted, isTrue);
    await press(tester, LogicalKeyboardKey.arrowLeft);
    expect(one.muted, isFalse);
    expect(three.muted, isTrue);
    await disposeRig(tester, rig);
  });

  testWidgets('a pinned tile whose stream fails ends the pin and says so; '
      'the selected tile is heard', (tester) async {
    final rig = PlayerRig();
    var failing = false;
    rig.engines.onCreate = (e) => e.onOpen = (e, r) {
      if (failing && r.url.contains('/ch3.')) {
        e.emitError('HTTP error 500 Internal Server Error', httpStatus: 500);
      } else {
        e.emitFirstFrame();
      }
    };
    final id = await seedLive(rig);
    await pumpSplitApp(tester, rig);
    final l10n = await AppLocalizations.delegate.load(en);
    await openSplit(tester, liveRequest(id));
    await addChannel(tester, 1, 'Channel 2');
    final one = engineFor(rig, '/ch1.');
    await press(tester, LogicalKeyboardKey.keyP); // tile 2 keeps the sound
    expect(inSlot(1, find.byKey(_pinned)), findsOneWidget);

    // Tile 2 changes to a channel that does not open.
    failing = true;
    await press(tester, LogicalKeyboardKey.keyC);
    await openedPicker(tester);
    await pickChannel(tester, 'Channel 3');
    await settleSplit(tester);
    expect(
      inSlot(1, find.byKey(const ValueKey('multiview-failure'))),
      findsOneWidget,
    );
    expect(find.byKey(_pinned), findsNothing);
    expect(find.text(l10n.multiviewPinEnded), findsOneWidget);
    // Nothing is pinned any more: the sound follows the selection.
    await press(tester, LogicalKeyboardKey.arrowLeft);
    expect(isActive(0), isTrue);
    expect(one.muted, isFalse);
    expect(one.lite, isFalse);
    await disposeRig(tester, rig);
  });

  forLocales((locale) {
    testWidgets("TV: the remote's tile options pin and release the sound "
        '(${locale.languageCode})', (tester) async {
      final rig = PlayerRig()..autoPlay();
      final id = await seedLive(rig);
      await pumpSplitApp(
        tester,
        rig,
        tv: true,
        locale: locale,
        platform: TargetPlatform.android,
      );
      final l10n = await AppLocalizations.delegate.load(locale);
      final toFirst = locale == ar
          ? LogicalKeyboardKey.arrowRight
          : LogicalKeyboardKey.arrowLeft;
      final toSecond = locale == ar
          ? LogicalKeyboardKey.arrowLeft
          : LogicalKeyboardKey.arrowRight;
      await openSplit(tester, liveRequest(id));
      await press(tester, toSecond);
      expect(isActive(1), isTrue);
      await press(tester, LogicalKeyboardKey.select);
      await openedPicker(tester);
      await press(tester, LogicalKeyboardKey.arrowDown);
      await press(tester, LogicalKeyboardKey.select);
      await settleSplit(tester);
      final first = engineFor(rig, '/ch1.');
      final second = engineFor(rig, '/ch2.');
      expect(second.muted, isFalse);

      // Down: the selected tile's options, the pin after the old ones.
      await press(tester, LogicalKeyboardKey.arrowDown);
      expect(find.text(l10n.multiviewRemoveChannel), findsOneWidget);
      expect(find.text(l10n.multiviewPinAudio), findsOneWidget);
      expect(find.text(l10n.multiviewPinRelease), findsNothing);
      for (var i = 0; i < 3; i++) {
        await press(tester, LogicalKeyboardKey.arrowDown);
      }
      await press(tester, LogicalKeyboardKey.select);
      expect(find.byType(AlertDialog), findsNothing);
      expect(inSlot(1, find.byKey(_pinned)), findsOneWidget);

      // Selecting tile 1 keeps tile 2's sound.
      await press(tester, toFirst);
      expect(isActive(0), isTrue);
      expect(second.muted, isFalse);
      expect(first.muted, isTrue);

      // Tile 1's options: pin it instead, or release the pin.
      await press(tester, LogicalKeyboardKey.arrowDown);
      expect(find.text(l10n.multiviewPinAudio), findsOneWidget);
      expect(find.text(l10n.multiviewPinRelease), findsOneWidget);
      for (var i = 0; i < 4; i++) {
        await press(tester, LogicalKeyboardKey.arrowDown);
      }
      await press(tester, LogicalKeyboardKey.select);
      expect(find.byKey(_pinned), findsNothing);
      expect(first.muted, isFalse);
      expect(second.muted, isTrue);

      // On the pinned tile itself only "release" is offered.
      await press(tester, LogicalKeyboardKey.arrowDown);
      for (var i = 0; i < 3; i++) {
        await press(tester, LogicalKeyboardKey.arrowDown);
      }
      await press(tester, LogicalKeyboardKey.select);
      expect(inSlot(0, find.byKey(_pinned)), findsOneWidget);
      await press(tester, LogicalKeyboardKey.arrowDown);
      expect(find.text(l10n.multiviewPinAudio), findsNothing);
      expect(find.text(l10n.multiviewPinRelease), findsOneWidget);
      await tester.binding.handlePopRoute();
      await settle(tester);
      expect(find.byType(AlertDialog), findsNothing);
      expect(inSlot(0, find.byKey(_pinned)), findsOneWidget);
      await disposeRig(tester, rig);
    });
  });

  testWidgets('a saved layout remembers the pinned tile and pins it again '
      'when opened', (tester) async {
    final rig = PlayerRig()..autoPlay();
    final free = await seedFree(rig);
    await pumpSplitApp(tester, rig);
    final l10n = await AppLocalizations.delegate.load(en);
    await openSplit(tester, freeRequest(free, 'f1'));
    await addChannel(tester, 1, 'Free 2');
    // Tile 1 keeps the sound; tile 2 is the selected one.
    await press(tester, LogicalKeyboardKey.arrowLeft);
    await press(tester, LogicalKeyboardKey.keyP);
    await press(tester, LogicalKeyboardKey.arrowRight);
    expect(isActive(1), isTrue);

    await mouseAt(tester, const Offset(800, 50));
    await click(tester, find.byTooltip(l10n.multiviewSaveLayout));
    await tester.enterText(find.byType(TextField), 'Derby night');
    await tester.pump(kDoubleTapTimeout);
    await click(tester, find.text(l10n.commonSave));
    final saved = (await MultiViewPresetStore(
      rig.db.settingsDao,
    ).load()).single;
    expect(saved.activeSlot, 1);
    expect(saved.audioSlot, 0);

    // Release the pin, then open the layout: it is back on tile 1.
    await press(tester, LogicalKeyboardKey.arrowLeft);
    await press(tester, LogicalKeyboardKey.keyP);
    expect(find.byKey(_pinned), findsNothing);
    await press(tester, LogicalKeyboardKey.keyO);
    await tester.pump(kDoubleTapTimeout);
    expect(find.text('Derby night'), findsOneWidget);
    await press(tester, LogicalKeyboardKey.enter);
    await settleSplit(tester);
    expect(isActive(1), isTrue);
    expect(inSlot(0, find.byKey(_pinned)), findsOneWidget);
    expect(engineFor(rig, freeUrl('f1')).muted, isFalse);
    expect(engineFor(rig, freeUrl('f2')).muted, isTrue);
    await disposeRig(tester, rig);
  });

  group('MultiViewPreset.audioSlot', () {
    MultiViewPreset preset({int? audio, List<MultiViewPresetSlot?>? slots}) =>
        MultiViewPreset(
          id: 'p',
          name: 'Evening',
          layout: MultiViewLayout.two,
          slots:
              slots ??
              const [
                MultiViewPresetSlot(sourceId: 1, channelKey: 'a'),
                MultiViewPresetSlot(sourceId: 1, channelKey: 'b'),
              ],
          activeSlot: 1,
          audioSlot: audio,
        );

    test('round-trips through JSON; older layouts have none', () {
      final pinned = preset(audio: 0);
      expect(pinned.toJson()['audioSlot'], 0);
      expect(MultiViewPreset.fromJson(pinned.toJson())!.audioSlot, 0);
      final plain = preset();
      expect(plain.toJson().containsKey('audioSlot'), isFalse);
      expect(MultiViewPreset.fromJson(plain.toJson())!.audioSlot, isNull);
    });

    test('an out of range, empty or malformed pinned tile is dropped', () {
      expect(preset(audio: 2).audioSlot, isNull);
      expect(preset(audio: -1).audioSlot, isNull);
      expect(
        preset(
          audio: 1,
          slots: const [
            MultiViewPresetSlot(sourceId: 1, channelKey: 'a'),
            null,
          ],
        ).audioSlot,
        isNull,
      );
      final json = preset(audio: 0).toJson();
      expect(
        MultiViewPreset.fromJson({...json, 'audioSlot': 'first'})!.audioSlot,
        isNull,
      );
      expect(
        MultiViewPreset.fromJson({...json, 'audioSlot': 7})!.audioSlot,
        isNull,
      );
    });
  });
}
