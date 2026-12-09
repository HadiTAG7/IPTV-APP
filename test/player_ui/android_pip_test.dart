import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iptv_player/core/platform/device_caps.dart';

import 'support/player_harness.dart';

const _pip = MethodChannel('app/player/pip');
const _pipButton = ValueKey('player-osd-pictureInPicture');

Future<void> _mode(WidgetTester tester, bool active) async {
  await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    _pip.name,
    _pip.codec.encodeMethodCall(MethodCall('modeChanged', active)),
    (_) {},
  );
  await tester.pump();
}

void main() {
  testWidgets(
    'phone PiP keeps the live surface and stream, dismissal stops it',
    (tester) async {
      final rig = PlayerRig()..autoPlay();
      final id = await seedLive(rig);
      final calls = <MethodCall>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(_pip, (
        call,
      ) async {
        calls.add(call);
        return call.method == 'enter' ? true : null;
      });
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          _pip,
          null,
        ),
      );
      await pumpPlayerApp(
        tester,
        rig,
        tv: false,
        caps: const DeviceCaps(pictureInPicture: true),
      );
      await openPlayerFor(tester, liveRequest(id));
      expect(
        calls.where((c) => c.method == 'setEligible').last.arguments,
        true,
      );
      await press(tester, LogicalKeyboardKey.arrowRight);
      final video = tester.element(find.byKey(const ValueKey('player-video')));
      await tester.ensureVisible(find.byKey(_pipButton));
      await tester.tap(find.byKey(_pipButton));
      await settle(tester);
      expect(calls.where((c) => c.method == 'enter'), hasLength(1));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await _mode(tester, true);
      expect(find.byKey(const ValueKey('player-osd')), findsNothing);
      expect(
        tester.element(find.byKey(const ValueKey('player-video'))),
        same(video),
      );
      expect(rig.openedUrls, hasLength(1));
      expect(rig.engine.count('stop'), 0);

      await _mode(tester, false);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(find.byKey(const ValueKey('player-osd')), findsOneWidget);
      expect(rig.openedUrls, hasLength(1));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await _mode(tester, true);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      await settle(tester);
      expect(rig.engine.count('stop'), 1);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await _mode(tester, false);
      await disposeRig(tester, rig);
      expect(
        calls.where((c) => c.method == 'setEligible').last.arguments,
        false,
      );
    },
  );

  testWidgets(
    'paused VOD disables Home PiP and a refused request leaves playback open',
    (tester) async {
      final rig = PlayerRig()..autoPlay(duration: const Duration(hours: 1));
      final id = await seedVod(rig);
      final eligibility = <bool>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(_pip, (
        call,
      ) async {
        if (call.method == 'setEligible') {
          eligibility.add(call.arguments as bool);
        }
        return call.method == 'enter' ? false : null;
      });
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          _pip,
          null,
        ),
      );
      await pumpPlayerApp(
        tester,
        rig,
        tv: false,
        caps: const DeviceCaps(pictureInPicture: true),
      );
      await openPlayerFor(tester, movieRequest(id));
      expect(eligibility.last, true);
      await press(tester, LogicalKeyboardKey.mediaPlayPause);
      expect(eligibility.last, false);
      await press(tester, LogicalKeyboardKey.mediaPlayPause);
      expect(eligibility.last, true);
      await press(tester, LogicalKeyboardKey.select);
      await tester.ensureVisible(find.byKey(_pipButton));
      await tester.tap(find.byKey(_pipButton));
      await settle(tester);
      expect(find.byType(SnackBar), findsOneWidget);
      expect(rig.engine.state.value.playing, true);
      expect(rig.openedUrls, hasLength(1));
      await disposeRig(tester, rig);
    },
  );

  testWidgets('unsupported Android mobile and Android TV omit PiP', (
    tester,
  ) async {
    for (final caps in [
      phoneCaps,
      const DeviceCaps(uiModeTv: true, pictureInPicture: true),
    ]) {
      final rig = PlayerRig()..autoPlay();
      final id = await seedLive(rig);
      await pumpPlayerApp(tester, rig, tv: caps.isTv, caps: caps);
      await openPlayerFor(tester, liveRequest(id));
      await press(tester, LogicalKeyboardKey.arrowRight);
      expect(find.byKey(_pipButton), findsNothing);
      await disposeRig(tester, rig);
    }
  });
}
