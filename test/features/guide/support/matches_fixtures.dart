// Two sources with guides for the "My matches" tests. Synthetic data only
// (127.0.0.1 URLs, made-up channels).
import 'package:iptv_player/core/db/app_db.dart';
import 'package:iptv_player/epg/epg_models.dart';
import 'package:iptv_player/sources/models.dart';

import 'guide_fixtures.dart';

typedef SeededMatches = ({
  int home,
  int second,
  int homeGuide,
  int secondGuide,
  int offGuide,
});

/// [hour]:[minute] local time, [day] days after the day of [guideNow]
/// (18:47 local).
DateTime matchTime(int hour, {int minute = 0, int day = 0}) =>
    DateTime(2026, 10, 15 + day, hour, minute).toUtc();

EpgProgramme _programme(
  String channel,
  DateTime start,
  DateTime stop,
  String title, {
  String? subTitle,
  String? desc,
}) => EpgProgramme(
  channelId: channel,
  start: start,
  stop: stop,
  title: title,
  subTitle: subTitle,
  desc: desc,
);

Future<int> _source(
  AppDatabase db,
  String name,
  List<ChannelData> channels,
) async {
  final id = await db.sourcesDao.create(
    SourceConfig(
      kind: SourceKind.m3uUrl,
      url: 'http://127.0.0.1:9/${name.toLowerCase()}.m3u',
      name: name,
    ),
  );
  await db.sourcesDao.markSynced(id, guideNow);
  final catalog = db.catalogDao;
  final gen = await catalog.beginGeneration(id);
  await catalog.upsertCategories(id, gen, const [
    CategoryData(kind: ContentKind.live, key: 'sports', name: 'Sports'),
  ]);
  await catalog.upsertChannels(id, gen, channels);
  await catalog.commitGeneration(id, gen);
  return id;
}

ChannelData _channel(
  String key,
  String name,
  int num,
  String tvgId, {
  int shift = 0,
}) => ChannelData(
  key: key,
  name: name,
  num: num,
  tvgId: tvgId,
  url: 'http://127.0.0.1:9/live/$key.ts',
  categoryKeys: const ['sports'],
  tvgShiftMin: shift,
);

/// Two sources, "Home" (created first, so the active one) and "Second".
///
/// Home: `s1` "Sports One" and `s1hd` "Sports One HD" (both on the guide
/// channel `x.s1`), `news` "News 24" (`x.news`) and `late` "Late Feed"
/// (`x.late`, shown 60 minutes later). Second: `arena` "Arena" (`y.arena`,
/// its own guide) and `off` "Off Air" (`z.off`, on a disabled guide).
///
/// At [guideNow] (18:47):
///
/// * on air: "Al-Hilal v Al-Nassr" on Arena (18:00-20:00) and the Arabic
///   "الهِلال × النصر" on Late Feed (stored 17:00-18:30, shown 18:00-19:30);
/// * over: "Al Hilal Classic" (yesterday) and "Al Hilal Warm-up" on `x.s1`
///   (17:00-18:30);
/// * later today: "Al Hilal Studio" at 21:00 with the same text on `x.s1`
///   and on Arena (three channels), "Sports Tonight" at 22:00 on News 24
///   (names the team in its description only), and "Evening News";
/// * tomorrow: "Al Hilal Training" at 21:00 on `x.s1`;
/// * never shown: "Al Hilal Hidden" on the disabled guide.
Future<SeededMatches> seedMatches(AppDatabase db) async {
  final home = await _source(db, 'Home', [
    _channel('s1', 'Sports One', 1, 'x.s1'),
    _channel('s1hd', 'Sports One HD', 2, 'x.s1'),
    _channel('news', 'News 24', 3, 'x.news'),
    _channel('late', 'Late Feed', 4, 'x.late', shift: 60),
  ]);
  final second = await _source(db, 'Second', [
    _channel('arena', 'Arena', 7, 'y.arena'),
    _channel('off', 'Off Air', 8, 'z.off'),
  ]);

  final homeGuide = await db.epgDao.addEpgSource(
    home,
    'http://127.0.0.1:9/home.xml',
    EpgOrigin.manual,
  );
  final secondGuide = await db.epgDao.addEpgSource(
    second,
    'http://127.0.0.1:9/second.xml',
    EpgOrigin.manual,
  );
  final offGuide = await db.epgDao.addEpgSource(
    second,
    'http://127.0.0.1:9/off.xml',
    EpgOrigin.manual,
    enabled: false,
  );

  await db.epgDao.insertProgrammes(homeGuide, [
    _programme(
      'x.s1',
      matchTime(20, day: -1),
      matchTime(22, day: -1),
      'Al Hilal Classic',
    ),
    _programme(
      'x.s1',
      matchTime(17),
      matchTime(18, minute: 30),
      'Al Hilal Warm-up',
    ),
    _programme(
      'x.s1',
      matchTime(21),
      matchTime(23),
      'Al Hilal Studio',
      desc: 'Build-up and line-ups',
    ),
    _programme(
      'x.s1',
      matchTime(21, day: 1),
      matchTime(23, day: 1),
      'Al Hilal Training',
    ),
    _programme(
      'x.news',
      matchTime(19),
      matchTime(20),
      'Evening News',
      desc: 'Headlines',
    ),
    _programme(
      'x.news',
      matchTime(22),
      matchTime(23),
      'Sports Tonight',
      desc: 'Highlights of Al-Hilal against Al-Nassr',
    ),
    _programme(
      'x.late',
      matchTime(17),
      matchTime(18, minute: 30),
      'الهِلال × النصر',
      subTitle: 'دوري روشن',
    ),
  ]);
  await db.epgDao.insertProgrammes(secondGuide, [
    _programme(
      'y.arena',
      matchTime(18),
      matchTime(20),
      'Al-Hilal v Al-Nassr',
      desc: 'Saudi Pro League, round 7',
    ),
    _programme(
      'y.arena',
      matchTime(21),
      matchTime(23),
      'Al Hilal Studio',
      desc: 'Build-up and line-ups',
    ),
  ]);
  await db.epgDao.insertProgrammes(offGuide, [
    _programme('z.off', matchTime(19), matchTime(20), 'Al Hilal Hidden'),
  ]);

  EpgLink link(int guide, String id) =>
      (epgSourceId: guide, xmltvId: id, kind: EpgMatchKind.tvgId);
  await db.epgDao.replaceChannelMap(home, {
    's1': link(homeGuide, 'x.s1'),
    's1hd': link(homeGuide, 'x.s1'),
    'news': link(homeGuide, 'x.news'),
    'late': link(homeGuide, 'x.late'),
  });
  await db.epgDao.replaceChannelMap(second, {
    'arena': link(secondGuide, 'y.arena'),
    'off': link(offGuide, 'z.off'),
  });
  await db.sourcesDao.markEpgFetched(home, guideNow);
  await db.sourcesDao.markEpgFetched(second, guideNow);
  return (
    home: home,
    second: second,
    homeGuide: homeGuide,
    secondGuide: secondGuide,
    offGuide: offGuide,
  );
}
