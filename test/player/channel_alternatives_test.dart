import 'package:flutter_test/flutter_test.dart';
import 'package:iptv_player/player/channel_alternatives.dart';

import '../unit/db/db_test_utils.dart';

void main() {
  test('quality variants match but channel numbers never collapse', () {
    expect(
      isChannelAlternative(
        originalName: 'beIN Sports 1 4K',
        candidateName: 'beIN Sports ١ FHD',
      ),
      isTrue,
    );
    expect(
      isChannelAlternative(
        originalName: 'Sports (1) HD',
        candidateName: 'Sports (2) HD',
      ),
      isFalse,
    );
    expect(
      isChannelAlternative(
        originalName: 'Sports 1',
        candidateName: 'Sports 2',
        originalGuideId: 'shared',
        candidateGuideId: 'shared',
      ),
      isFalse,
    );
    expect(
      isChannelAlternative(originalName: 'HD', candidateName: '4K'),
      isFalse,
    );
    expect(
      isChannelAlternative(
        originalName: 'News Arabic HD',
        candidateName: 'News English HD',
      ),
      isFalse,
    );
  });

  test(
    'returns committed alternatives across sources, original excluded',
    () async {
      final db = openTestDb();
      addTearDown(db.close);
      final first = await addSource(db, name: 'First');
      final second = await addSource(db, name: 'Second');
      await syncCatalog(
        db,
        first,
        channels: [
          channel('a', name: 'Sports 1 4K'),
          channel('b', name: 'Sports 1 HD'),
          channel('wrong', name: 'Sports 2 HD'),
        ],
      );
      await syncCatalog(
        db,
        second,
        channels: [channel('c', name: 'Sports 1 SD')],
      );
      final gen = await db.catalogDao.beginGeneration(second);
      await db.catalogDao.upsertChannels(second, gen, [
        channel('pending', name: 'Sports 1 FHD'),
      ]);
      final original = (await db.catalogDao.channelByKey(first, 'a'))!;
      final found = await findChannelAlternatives(
        db,
        sourceId: first,
        channel: original,
      );
      expect(found.map((e) => e.key), ['b', 'c']);
      expect(found.map((e) => e.sourceName), ['First', 'Second']);
      expect(
        (await findChannelAlternatives(
          db,
          sourceId: first,
          channel: original,
          limit: 1,
        )).single.key,
        'b',
      );
    },
  );
}
