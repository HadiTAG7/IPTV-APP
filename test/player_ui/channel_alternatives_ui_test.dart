import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iptv_player/player/ui/player_screen.dart';
import 'package:iptv_player/sources/models.dart';

import 'support/player_harness.dart';

void main() {
  testWidgets(
    'alternative from another source replaces player after stopping',
    (tester) async {
      final rig = PlayerRig()..autoPlay();
      final source = await seedLive(rig, count: 1);
      final other = await rig.db.sourcesDao.create(
        const SourceConfig(
          kind: SourceKind.m3uUrl,
          url: 'https://example.test/list',
          name: 'Backup',
        ),
      );
      final gen = await rig.db.catalogDao.beginGeneration(other);
      await rig.db.catalogDao.upsertChannels(other, gen, const [
        ChannelData(
          key: 'backup1',
          name: 'Channel 1 HD',
          url: 'https://example.test/live/backup1',
        ),
      ]);
      await rig.db.catalogDao.commitGeneration(other, gen);
      await pumpPlayerApp(tester, rig);
      await openPlayerFor(tester, liveRequest(source));
      final old = rig.engine;
      await press(tester, LogicalKeyboardKey.arrowRight);
      await tester.tap(find.byKey(const ValueKey('player-osd-alternatives')));
      await settle(tester);
      expect(find.text('Channel 1 HD · Backup'), findsOneWidget);
      await tester.tap(find.text('Channel 1 HD · Backup'));
      await settle(tester);
      expect(find.byType(PlayerScreen), findsOneWidget);
      expect(
        tester.widget<PlayerScreen>(find.byType(PlayerScreen)).request.sourceId,
        other,
      );
      expect(old.calls, contains('stop'));
      expect(rig.openedUrls.last, 'https://example.test/live/backup1');
      await disposeRig(tester, rig);
    },
  );

  testWidgets('no alternatives leaves current channel playing', (tester) async {
    final rig = PlayerRig()..autoPlay();
    final source = await seedLive(rig, count: 1);
    await pumpPlayerApp(tester, rig);
    await openPlayerFor(tester, liveRequest(source));
    await press(tester, LogicalKeyboardKey.arrowRight);
    await tester.tap(find.byKey(const ValueKey('player-osd-alternatives')));
    await settle(tester);
    expect(
      find.text(
        'No matching alternatives in the downloaded channel catalogues.',
      ),
      findsOneWidget,
    );
    expect(rig.openedUrls, hasLength(1));
    await tester.tap(find.text('Close'));
    await settle(tester);
    expect(find.byType(PlayerScreen), findsOneWidget);
    await disposeRig(tester, rig);
  });
}
