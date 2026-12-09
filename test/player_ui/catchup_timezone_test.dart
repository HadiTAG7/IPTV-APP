import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iptv_player/app/providers.dart';
import 'package:iptv_player/core/secure/secret_store.dart';
import 'package:iptv_player/player/player_providers.dart';
import 'package:iptv_player/player/ui/play_request.dart';
import 'package:iptv_player/player/ui/player_session.dart';
import 'package:iptv_player/sources/models.dart';
import 'package:iptv_player/sources/source_repository.dart';

import '../unit/xtream/support/fake_http_adapter.dart';
import 'support/player_harness.dart';

void main() {
  test(
    'an older source discovers its panel clock on the first replay',
    () async {
      final rig = PlayerRig()..autoPlay();
      addTearDown(rig.db.close);
      final id = await seedXtream(rig);
      final http = FakeHttpAdapter({'': FakeReply.fixture('auth_ok.json')});
      final repo = SourceRepository(
        rig.db,
        DbSecretStore(rig.db),
        dioFactory: ({userAgent, referer}) => fakeDio(http),
      );
      final container = ProviderContainer(
        overrides: [
          databaseProvider.overrideWithValue(rig.db),
          sourceRepositoryProvider.overrideWithValue(repo),
          targetPlatformProvider.overrideWithValue(TargetPlatform.android),
          engineFactoryBuilderProvider.overrideWithValue(
            (_) => rig.engines.call,
          ),
          playerWakelockProvider.overrideWithValue(rig.wakelock.add),
        ],
      );
      addTearDown(container.dispose);
      final controller = container
          .listen(playbackControllerProvider, (_, _) {})
          .read();
      PlayerSession session(PlayRequest request) => PlayerSession(
        request: request,
        controller: controller,
        db: rig.db,
        loadSource: container.read(playerSourceLoaderProvider),
        settings: () => const AppSettings(),
      );

      final live = session(xtreamRequest(id, '501'));
      await live.start();
      await live.tuneTo(xtreamRequest(id, '502'));
      expect(rig.openedUrls.last, endsWith('/502.ts'));
      expect(http.calls, isEmpty);
      live.dispose();
      await controller.stop();

      final replay = PlayRequest(
        sourceId: id,
        item: PlayableRef(
          kind: PlayableKind.live,
          key: '501',
          catchupStart: DateTime.utc(2026, 10, 15, 22, 30),
          catchupDurationMin: 60,
        ),
      );
      for (var i = 0; i < 2; i++) {
        final player = session(replay);
        await player.start();
        expect(
          rig.engine.lastRequest!.url,
          endsWith('/60/2026-10-16:01-30/501.ts'),
        );
        expect(http.calls, ['']);
        player.dispose();
        await controller.stop();
      }
    },
  );
}
