import 'dart:convert';

import 'package:drift/drift.dart'
    show ApplyInterceptor, QueryExecutor, QueryInterceptor;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iptv_player/core/db/app_db.dart';
import 'package:iptv_player/core/db/queries/guide_queries.dart';
import 'package:iptv_player/epg/epg_models.dart';
import 'package:iptv_player/epg/xmltv_parser.dart';
import 'package:iptv_player/sources/models.dart';

import 'db_test_utils.dart';

class _ReadSizes extends QueryInterceptor {
  final sizes = <int>[];
  int metadataRows = 0;

  @override
  Future<List<Map<String, Object?>>> runSelect(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) async {
    final rows = await executor.runSelect(statement, args);
    sizes.add(rows.length);
    if (rows.isNotEmpty &&
        rows.first.keys.any((k) => k.endsWith('headers_json'))) {
      metadataRows += rows.length;
    }
    return rows;
  }
}

void main() {
  late AppDatabase db;
  late _ReadSizes reads;
  late int src;
  late int guide;

  setUp(() async {
    reads = _ReadSizes();
    db = AppDatabase(NativeDatabase.memory().interceptWith(reads));
    src = await addSource(db);
    await syncCatalog(
      db,
      src,
      channels: [
        const ChannelData(
          key: 'sport',
          name: 'Sport',
          tvgShiftMin: 60,
          headers: {'Referer': 'https://example.test/'},
          categoryKeys: [],
        ),
      ],
    );
    guide = await db.epgDao.addEpgSource(
      src,
      'http://localhost/epg',
      EpgOrigin.manual,
    );
    await db.epgDao.replaceChannelMap(src, {
      'sport': (epgSourceId: guide, xmltvId: 's', kind: EpgMatchKind.tvgId),
    });
  });
  tearDown(() => db.close());

  test(
    'ASCII searches find normalized digits, whitespace and decoded XMLTV text',
    () async {
      const xml = r'''<tv><programme channel="s" start="20260110110000 +0000" stop="20260110120000 +0000">
      <title>أَخبار &#x662;٠۲۶ &amp; Sport</title><sub-title>Late\r\nNight</sub-title>
      <desc>Round&#9;   Final 100%_HD</desc></programme></tv>''';
      await for (final batch in const XmltvParser().parse(
        Stream.value(utf8.encode(xml)),
      )) {
        await db.epgDao.insertProgrammes(guide, batch.programmes);
      }
      for (final q in [
        '2026',
        'اخبار 2026 & sport',
        'late night',
        'round final',
        '100%_hd',
      ]) {
        final h = (await db.searchProgrammes(src, q, now: testEpoch)).single;
        expect(h.titleMatch, q == '2026' || q.startsWith('اخبار'), reason: q);
        expect(h.programme.title, 'أَخبار ٢٠۲۶ & Sport');
        expect(h.programme.subTitle, 'Late\nNight');
        expect(h.programme.start, testEpoch);
        expect(h.programme.stop, testEpoch.add(const Duration(hours: 1)));
        expect(h.channel.headers, {'Referer': 'https://example.test/'});
      }
      expect(
        await db.searchProgrammes(src, '100x_hd', now: testEpoch),
        isEmpty,
      );
    },
  );

  test(
    'limits transfer and finishes an on-air tie spanning several batches',
    () async {
      final rawNow = testEpoch.subtract(const Duration(hours: 1));
      final guideEntries = [
        for (var i = 0; i < 360; i++)
          EpgProgramme(
            channelId: 's',
            start: rawNow.subtract(Duration(seconds: 360 - i)),
            stop: rawNow.add(const Duration(minutes: 1)),
            title: i == 359 ? 'أَخبار مباشر' : 'Live $i',
            desc: 'أَخبار',
          ),
        for (var i = 1; i <= 1400; i++)
          EpgProgramme(
            channelId: 's',
            start: rawNow.add(Duration(minutes: i)),
            stop: rawNow.add(Duration(minutes: i + 1)),
            title: 'أَخبار $i',
          ),
      ];
      await db.epgDao.insertProgrammes(guide, guideEntries);
      reads.sizes.clear();
      reads.metadataRows = 0;
      final winner = (await db.searchProgrammes(
        src,
        'اخبار',
        now: testEpoch,
        limit: 1,
      )).single;
      expect(winner.programme.title, 'أَخبار مباشر');
      expect(winner.titleMatch, isTrue);
      expect(reads.metadataRows, lessThanOrEqualTo(1));
      expect(reads.sizes, everyElement(lessThan(360)));
      expect(reads.sizes.fold(0, (int a, b) => a + b), lessThan(700));
    },
  );

  test('orders tied channels by number then Unicode lowercase name', () async {
    await syncCatalog(
      db,
      src,
      channels: [
        channel('z', name: 'Zulu', num: 1, categories: []),
        channel('a', name: 'Alpha', num: 2, categories: []),
        channel('b', name: 'Ä', categories: []),
        channel('c', name: 'Ö', categories: []),
        channel('d', name: 'å', categories: []),
      ],
    );
    final link = (epgSourceId: guide, xmltvId: 's', kind: EpgMatchKind.tvgId);
    await db.epgDao.replaceChannelMap(src, {
      for (final key in ['a', 'b', 'c', 'd', 'z']) key: link,
    });
    await db.epgDao.insertProgrammes(guide, [
      EpgProgramme(
        channelId: 's',
        start: testEpoch,
        stop: testEpoch.add(const Duration(hours: 1)),
        title: 'أَخبار',
      ),
    ]);
    final results = await Future.wait([
      db.searchProgrammes(src, 'اخبار', now: testEpoch, limit: 4),
      db.searchProgrammes(src, 'اخبار', now: testEpoch, limit: 1),
    ]);
    expect(results.first.map((h) => h.channel.key), ['z', 'a', 'b', 'd']);
    expect(results.last.single.channel.key, 'z');
  });

  test(
    'ranks shifted starts before title matches in upcoming and past groups',
    () async {
      final rawNow = testEpoch.subtract(const Duration(hours: 1));
      EpgProgramme at(int minute, String title, {String? desc}) => EpgProgramme(
        channelId: 's',
        start: rawNow.add(Duration(minutes: minute)),
        stop: rawNow.add(Duration(minutes: minute + 1)),
        title: title,
        desc: desc,
      );
      await db.epgDao.insertProgrammes(guide, [
        at(-3, 'earlier match'),
        at(-1, 'just ended', desc: 'match'),
        at(0, 'on air', desc: 'match'),
        at(1, 'next', desc: 'match'),
        at(2, 'later match'),
      ]);
      final hits = await db.searchProgrammes(src, 'match', now: testEpoch);
      expect(hits.map((h) => h.programme.title), [
        'on air',
        'next',
        'later match',
        'just ended',
        'earlier match',
      ]);
      expect(
        await db.searchProgrammes(src, 'match', now: testEpoch, limit: 0),
        isEmpty,
      );
      expect(await db.searchProgrammes(src, '  ', now: testEpoch), isEmpty);
    },
  );
}
