import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iptv_player/core/secure/secret_store.dart';
import 'package:iptv_player/features/companion/companion_catalog.dart';
import 'package:iptv_player/features/companion/companion_service.dart';
import 'package:iptv_player/player/ui/player_screen.dart';
import 'package:iptv_player/sources/source_repository.dart';

import 'support/player_harness.dart';

class _RecordingCompanion extends CompanionService {
  _RecordingCompanion(PlayerRig rig)
    : super(
        catalog: CompanionCatalog(
          rig.db,
          SourceRepository(rig.db, InMemorySecretStore()),
        ),
        accountId: () => null,
        proof: (_) async => throw StateError('No account used in this test'),
        context: () => null,
        fits: (_) => true,
        open: (_) async {},
      );

  CompanionPlaybackBinding? binding;

  @override
  VoidCallback register(CompanionPlaybackBinding value) {
    binding = value;
    final unregister = super.register(value);
    return () {
      if (identical(binding, value)) binding = null;
      unregister();
    };
  }
}

void main() {
  testWidgets('handoff waits for actual stop and keeps the send dialog alive', (
    tester,
  ) async {
    final rig = PlayerRig()..autoPlay();
    final source = await seedLive(rig);
    final companion = _RecordingCompanion(rig);
    addTearDown(companion.dispose);
    await pumpPlayerApp(
      tester,
      rig,
      overrides: [companionServiceProvider.overrideWithValue(companion)],
    );
    await openPlayerFor(tester, liveRequest(source));
    final binding = companion.binding!;
    final old = rig.engine..stopDelay = const Duration(seconds: 2);
    final context = tester.element(find.byType(PlayerScreen));
    unawaited(
      showDialog<void>(
        context: context,
        builder: (_) => const AlertDialog(content: Text('Sending playback')),
      ),
    );
    await tester.pumpAndSettle();
    var done = false;
    final stopped = binding.stop().then((_) => done = true);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(done, isFalse);
    expect(old.streamOpen, isTrue);
    expect(companion.binding, isNull);
    await tester.pump(const Duration(seconds: 2));
    await stopped;
    await settle(tester);
    expect(old.streamOpen, isFalse);
    expect(find.byType(PlayerScreen), findsNothing);
    expect(find.text('Sending playback'), findsOneWidget);
    Navigator.of(tester.element(find.byType(AlertDialog))).pop();
    await settle(tester);
    await disposeRig(tester, rig);
  });

  testWidgets(
    'remote channel tuning reuses player and controls active engine',
    (tester) async {
      final rig = PlayerRig()..autoPlay();
      final source = await seedLive(rig);
      final companion = _RecordingCompanion(rig);
      addTearDown(companion.dispose);
      await pumpPlayerApp(
        tester,
        rig,
        overrides: [companionServiceProvider.overrideWithValue(companion)],
      );
      await openPlayerFor(tester, liveRequest(source));
      final binding = companion.binding!;
      await binding.control(CompanionControl.toggle);
      expect(rig.engine.calls, contains('pause'));
      final switching = binding.play(liveRequest(source, key: 'ch2'));
      await settle(tester);
      await switching;
      expect(find.byType(PlayerScreen), findsOneWidget);
      expect(binding.request().item.key, 'ch2');
      expect(rig.openedUrls.last, contains('ch2'));
      await disposeRig(tester, rig);
    },
  );
}
