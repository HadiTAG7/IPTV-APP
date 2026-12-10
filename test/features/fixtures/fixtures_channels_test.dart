// "Matches": the channels of every source found for a match, from the
// stored TV guides and the usual broadcasters' channel names. Synthetic
// data only.
import 'package:flutter_test/flutter_test.dart';
import 'package:iptv_player/core/db/app_db.dart';
import 'package:iptv_player/features/fixtures/fixtures_catalog.dart';
import 'package:iptv_player/features/fixtures/fixtures_channels.dart';
import 'package:iptv_player/features/fixtures/fixtures_model.dart';
import 'package:iptv_player/sources/models.dart';

import '../guide/support/guide_fixtures.dart';
import '../guide/support/matches_fixtures.dart';

/// A third source with sports channels named like the broadcasters'.
Future<int> addBroadcasterSource(AppDatabase db) async {
  final id = await db.sourcesDao.create(
    const SourceConfig(
      kind: SourceKind.m3uUrl,
      url: 'http://127.0.0.1:9/third.m3u',
      name: 'Third',
    ),
  );
  await db.sourcesDao.markSynced(id, guideNow);
  final catalog = db.catalogDao;
  final gen = await catalog.beginGeneration(id);
  await catalog.upsertCategories(id, gen, const [
    CategoryData(kind: ContentKind.live, key: 'sports', name: 'Sports'),
  ]);
  ChannelData channel(String key, String name, int num) => ChannelData(
    key: key,
    name: name,
    num: num,
    url: 'http://127.0.0.1:9/live/$key.ts',
    categoryKeys: const ['sports'],
  );
  await catalog.upsertChannels(id, gen, [
    channel('b1', 'beIN SPORTS 1 HD', 1),
    channel('bm', 'beIN MOVIES 1', 2),
    channel('ssc1', 'SSC 1 HD', 3),
    channel('th', 'ثمانية 1', 4),
  ]);
  await catalog.commitGeneration(id, gen);
  return id;
}

Fixture _fixture({
  int league = 21231,
  String homeId = '929',
  String home = 'Al Hilal',
  String awayId = '817',
  String away = 'Al Nassr',
  DateTime? start,
}) => Fixture(
  id: '1',
  start: start ?? matchTime(18),
  leagueId: league,
  leagueName: '',
  home: FixtureTeam(id: homeId, name: home),
  away: FixtureTeam(id: awayId, name: away),
);

List<String> _keys(List<FixtureChannel> channels) => [
  for (final c in channels) '${c.kind.name}:${c.sourceId}:${c.channel.key}',
];

void main() {
  late AppDatabase db;
  late SeededMatches seeded;

  setUp(() async {
    db = openGuideDb();
    seeded = await seedMatches(db);
  });
  tearDown(() => db.close());

  test('the guide confirms the channels naming both teams, in English or '
      'Arabic, on every source; the warm-up and the studio are left '
      'out', () async {
    final channels = await db.fixtureChannels(
      _fixture(),
      sourceOrder: [seeded.home, seeded.second],
      includeBroadcasters: false,
    );
    expect(_keys(channels), [
      'confirmed:${seeded.home}:late',
      'confirmed:${seeded.second}:arena',
    ]);
    // The programme comes with the channel's shift.
    final late = channels.first;
    expect(late.programme!.title, 'الهِلال × النصر');
    expect(late.programme!.start, matchTime(18));
  });

  test('the source order puts the chosen source first', () async {
    final channels = await db.fixtureChannels(
      _fixture(),
      sourceOrder: [seeded.second],
      includeBroadcasters: false,
    );
    expect(channels.first.sourceId, seeded.second);
  });

  test('one team in the title of a programme on during the match is '
      '"likely"', () async {
    // Against another team: only Al Hilal is named.
    final channels = await db.fixtureChannels(
      _fixture(awayId: '793', away: 'Al Shabab'),
      sourceOrder: [seeded.home, seeded.second],
      includeBroadcasters: false,
    );
    expect(_keys(channels), [
      'likely:${seeded.home}:late',
      'likely:${seeded.second}:arena',
    ]);
  });

  test('the usual broadcasters are found by channel name, sports channels '
      'only, after the guide\'s', () async {
    final third = await addBroadcasterSource(db);
    final saudi = await db.fixtureChannels(
      _fixture(),
      sourceOrder: [seeded.home, seeded.second, third],
    );
    expect(_keys(saudi), [
      'confirmed:${seeded.home}:late',
      'confirmed:${seeded.second}:arena',
      'broadcaster:$third:ssc1',
      'broadcaster:$third:th',
    ]);

    final ucl = await db.fixtureChannels(
      _fixture(
        league: 775,
        homeId: '359',
        home: 'Arsenal',
        awayId: '86',
        away: 'Real Madrid',
      ),
    );
    expect(_keys(ucl), ['broadcaster:$third:b1']);

    // An unknown competition has no usual broadcaster: the guide's only.
    final unknown = await db.fixtureChannels(_fixture(league: 1));
    expect(unknown.map((c) => c.kind).toSet(), {FixtureChannelKind.confirmed});
  });

  test('broadcasterChannels respects its limit', () async {
    await addBroadcasterSource(db);
    final found = await db.broadcasterChannels([
      kBroadcasterSsc,
      kBroadcasterThmanyah,
    ], limit: 1);
    expect(found, hasLength(1));
  });

  test(
    'event channels confirm the match; beIN as providers write it, the '
    "region's feeds first, once each; then other countries' channels",
    () async {
      final id = await db.sourcesDao.create(
        const SourceConfig(
          kind: SourceKind.m3uUrl,
          url: 'http://127.0.0.1:9/fourth.m3u',
          name: 'Fourth',
        ),
      );
      await db.sourcesDao.markSynced(id, guideNow);
      final catalog = db.catalogDao;
      final gen = await catalog.beginGeneration(id);
      await catalog.upsertCategories(id, gen, const [
        CategoryData(kind: ContentKind.live, key: 'all', name: 'All'),
      ]);
      ChannelData channel(String key, String name, int num) => ChannelData(
        key: key,
        name: name,
        num: num,
        url: 'http://127.0.0.1:9/live/$key.ts',
        categoryKeys: const ['all'],
      );
      await catalog.upsertChannels(id, gen, [
        channel('sg1', 'SG: HUB beIN SPORTS 1 RAW', 1),
        channel('fr1', 'FR: BEIN SPORTS 1', 2),
        channel('sep', '##### beIN SP⚽RTS #####', 3),
        channel('sa1', 'SA: beIN SP⚽RTS 1 ᴴᴰ', 10),
        channel('sa1raw', 'SA: beIN SP⚽RTS 1 ᴿᴬᵂ', 11),
        channel('mena1', '8K: beIN SP⚽RTS 1 SD', 12),
        channel('news', 'SA: beIN SP⚽RTS NEWS', 13),
        channel(
          'ev',
          'US (ESPN+ 479) | ESPN+: Malaga vs. Barcelona (2026-12-12 12:00)',
          20,
        ),
        channel('other', 'ESPN+: Malaga vs. Sevilla', 21),
        channel('ml', 'ES: M+ LALIGA HD', 30),
        channel('hyp', 'ES: LALIGA TV HYPERMOTION', 31),
      ]);
      await catalog.commitGeneration(id, gen);

      final found = await db.fixtureChannels(
        _fixture(
          league: 740,
          homeId: '99',
          home: 'Málaga',
          awayId: '83',
          away: 'Barcelona',
        ),
      );
      expect(_keys(found), [
        'confirmed:$id:ev',
        'broadcaster:$id:sa1',
        'broadcaster:$id:sg1',
        'broadcaster:$id:fr1',
        'international:$id:ml',
      ]);
    },
  );

  test('region of a channel by its name prefix', () {
    expect(fixtureRegionRank('sa: bein sports 1'), 0);
    expect(fixtureRegionRank('ar | bein sports'), 0);
    expect(fixtureRegionRank('8k: bein sports 1'), 1);
    expect(fixtureRegionRank('bein sports 1'), 1);
    expect(fixtureRegionRank('fr: bein sports 1'), 2);
    expect(fixtureChannelBase('sa: bein sp⚽rts 1 ᴿᴬᵂ'), 'bein sports 1');
    expect(fixtureChannelBase('8k: bein sp⚽rts 1 sd'), 'bein sports 1');
  });
}
