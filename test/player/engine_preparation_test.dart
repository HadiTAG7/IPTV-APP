import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:iptv_player/player/engine/engine_policy.dart';
import 'package:iptv_player/player/session/playback_controller.dart';
import 'package:iptv_player/sources/models.dart';

import '../support/fake_engine.dart';

const stream = StreamRequest(
  url: 'https://example.test/live',
  kind: PlayableKind.live,
);

void main() {
  test('output change recreates engine after closing old stream', () async {
    final engines = FakeEngineFactory();
    String? last;
    final controller = PlaybackController(
      factory: engines.call,
      policyInput: () =>
          const EnginePolicyInput(platform: TargetPlatformKind.android),
      prepareEngine: (key) async {
        final changed = last != null && last != key;
        last = key;
        return changed;
      },
    );
    addTearDown(controller.dispose);
    await controller.play(stream, itemKey: 'a');
    final first = engines.last;
    await controller.play(stream, itemKey: 'a');
    expect(engines.created, hasLength(1));
    await controller.play(stream, itemKey: 'b');
    expect(first.disposed, isTrue);
    expect(engines.created, hasLength(2));
    expect(first.streamOpen, isFalse);
    await controller.stop();
  });

  test(
    'stopping during async preference load never opens stale stream',
    () async {
      final engines = FakeEngineFactory();
      final gate = Completer<bool>();
      final entered = Completer<void>();
      final controller = PlaybackController(
        factory: engines.call,
        policyInput: () =>
            const EnginePolicyInput(platform: TargetPlatformKind.android),
        prepareEngine: (_) {
          entered.complete();
          return gate.future;
        },
      );
      addTearDown(controller.dispose);
      final play = controller.play(stream, itemKey: 'a');
      await entered.future;
      final stop = controller.stop();
      gate.complete(true);
      await Future.wait([play, stop]);
      expect(engines.created, isEmpty);
    },
  );
}
