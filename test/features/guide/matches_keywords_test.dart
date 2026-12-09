// "My matches" keywords: how names are folded and matched (Latin and
// Arabic), and how they are saved. Synthetic data only.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iptv_player/app/providers.dart';
import 'package:iptv_player/core/log/ring_log.dart';
import 'package:iptv_player/features/guide/matches_keywords.dart';

import '../../unit/db/db_test_utils.dart';

/// Whether the keyword typed as [keyword] is found in the guide text [text].
bool _found(String keyword, String text) =>
    MatchKeyword.tryParse(keyword)!.matches(foldForMatches(text));

void main() {
  group('foldForMatches', () {
    test('lower-cases and turns punctuation into single spaces', () {
      expect(foldForMatches('Al-Hilal'), 'al hilal');
      expect(foldForMatches('  AL   HILAL  '), 'al hilal');
      expect(
        foldForMatches('Al_Hilal (KSA) vs. Al-Nassr!'),
        'al hilal ksa vs al nassr',
      );
      expect(foldForMatches('Real Madrid/Barcelona'), 'real madrid barcelona');
    });

    test('folds Arabic diacritics, letter variants and digits', () {
      expect(foldForMatches('الهِلَال'), foldForMatches('الهلال'));
      expect(foldForMatches('الأهلي'), foldForMatches('الاهلى'));
      expect(foldForMatches('إتحاد'), foldForMatches('اتحاد'));
      expect(foldForMatches('الاتّحاد'), foldForMatches('الاتحاد'));
      expect(foldForMatches('القادسية'), foldForMatches('القادسيه'));
      // Tatweel.
      expect(foldForMatches('الهـــلال'), foldForMatches('الهلال'));
      expect(foldForMatches('دوري ٢٠٢٦'), 'دوري 2026');
    });

    test('unifies the Persian kaf and yeh with the Arabic ones', () {
      final persianKaf = String.fromCharCode(0x06A9);
      final persianYeh = String.fromCharCode(0x06CC);
      expect(foldForMatches('$persianKafاس'), foldForMatches('كاس'));
      expect(foldForMatches('دور$persianYeh'), foldForMatches('دوري'));
    });

    test(
      'drops invisible direction marks and splits on Arabic punctuation',
      () {
        final rlm = String.fromCharCode(0x200F);
        final lrm = String.fromCharCode(0x200E);
        final isolate = String.fromCharCode(0x2068);
        final pop = String.fromCharCode(0x2069);
        expect(foldForMatches('$rlmالهلال$lrm'), 'الهلال');
        expect(foldForMatches('${isolate}Al Hilal$pop'), 'al hilal');
        expect(
          foldForMatches('الهلال، النصر؛ الاتحاد؟'),
          'الهلال النصر الاتحاد',
        );
        expect(foldForMatches('الهلال×النصر'), 'الهلال النصر');
      },
    );
  });

  group('MatchKeyword', () {
    test('keeps what was typed, trimmed, and folds it', () {
      final keyword = MatchKeyword.tryParse('  Al   Hilal ')!;
      expect(keyword.text, 'Al Hilal');
      expect(keyword.norm, 'al hilal');
    });

    test('refuses empty, one-letter, punctuation-only and too long names', () {
      expect(MatchKeyword.tryParse(''), isNull);
      expect(MatchKeyword.tryParse('   '), isNull);
      expect(MatchKeyword.tryParse('a'), isNull);
      expect(MatchKeyword.tryParse('ه'), isNull);
      expect(MatchKeyword.tryParse('--'), isNull);
      expect(
        MatchKeyword.tryParse('x' * (kMatchesKeywordMaxLength + 1)),
        isNull,
      );
      expect(MatchKeyword.tryParse('x' * kMatchesKeywordMaxLength), isNotNull);
      expect(MatchKeyword.tryParse('F1'), isNotNull);
    });

    test('Latin names match whole words only, whatever the punctuation', () {
      expect(_found('Al Hilal', 'Al-Hilal v Al-Nassr'), isTrue);
      expect(_found('al-hilal', 'LIVE: AL HILAL - AL NASSR'), isTrue);
      expect(_found('Inter', 'Inter Milan vs Juventus'), isTrue);
      expect(_found('Inter', 'Serie A: Juventus-Inter'), isTrue);
      expect(_found('Inter', 'International Friendly'), isFalse);
      expect(_found('Inter', 'Winter Games'), isFalse);
      expect(_found('Nice', 'Venice Film Festival'), isFalse);
      expect(_found('F1', 'F1: Monaco Grand Prix'), isTrue);
      expect(_found('F1', 'F12 road test'), isFalse);
    });

    test('a phrase needs its words next to each other and in order', () {
      expect(_found('Real Madrid', 'Real Madrid - Sevilla'), isTrue);
      expect(
        _found('Real Madrid', 'Real Sociedad vs Atletico Madrid'),
        isFalse,
      );
      expect(_found('Real Madrid', 'Madrid Real'), isFalse);
    });

    test('Arabic names match with diacritics, variants and prefixes', () {
      expect(_found('الهلال', 'الهِلال × النصر'), isTrue);
      expect(_found('الهلال', 'مباراة النصر والهلال'), isTrue);
      expect(_found('هلال', 'الهلال'), isTrue);
      expect(_found('هلال', 'للهلال'), isTrue);
      expect(_found('الأهلي', 'الاهلى والزمالك'), isTrue);
      expect(_found('نصر', 'النصر'), isTrue);
      expect(_found('نصر', 'بالنصر'), isTrue);
      // Inside another word, not after a prefix.
      expect(_found('نصر', 'عنصر المفاجأة'), isFalse);
      expect(_found('الهلال', 'دوري روشن'), isFalse);
    });

    test('a name in one script is not found in the other', () {
      expect(_found('Al Hilal', 'الهلال × النصر'), isFalse);
      expect(_found('الهلال', 'Al-Hilal v Al-Nassr'), isFalse);
    });
  });

  group('MatchesKeywordStore', () {
    test('saves in order, survives a new store, refuses duplicates', () async {
      final db = openTestDb();
      addTearDown(db.close);
      final store = MatchesKeywordStore(db.settingsDao);
      expect(await store.load(), isEmpty);

      expect((await store.add('Al Hilal')).$1, MatchKeywordAdd.added);
      expect((await store.add('الهلال')).$1, MatchKeywordAdd.added);
      expect(
        (await store.add(' Champions  League ')).$1,
        MatchKeywordAdd.added,
      );
      // The same names written another way.
      expect((await store.add('AL-HILAL')).$1, MatchKeywordAdd.duplicate);
      expect((await store.add('الهِلال')).$1, MatchKeywordAdd.duplicate);
      expect((await store.add('a')).$1, MatchKeywordAdd.invalid);
      expect((await store.add('')).$1, MatchKeywordAdd.invalid);

      // Read by another store on the same settings: as typed, in order.
      final again = await MatchesKeywordStore(db.settingsDao).load();
      expect(again.map((k) => k.text), [
        'Al Hilal',
        'الهلال',
        'Champions League',
      ]);
      expect(await db.settingsDao.getJson(kMatchesKeywordsKey), {
        'version': 1,
        'keywords': ['Al Hilal', 'الهلال', 'Champions League'],
      });
    });

    test('removes by folded name and leaves the others', () async {
      final db = openTestDb();
      addTearDown(db.close);
      final store = MatchesKeywordStore(db.settingsDao);
      await store.add('Al Hilal');
      await store.add('الهلال');
      final left = await store.remove(foldForMatches('AL HILAL'));
      expect(left.map((k) => k.text), ['الهلال']);
      expect((await store.load()).map((k) => k.text), ['الهلال']);
      // Removing what is not there changes nothing.
      expect((await store.remove('zamalek')).map((k) => k.text), ['الهلال']);
    });

    test('stops at the limit', () async {
      final db = openTestDb();
      addTearDown(db.close);
      final store = MatchesKeywordStore(db.settingsDao);
      for (var i = 0; i < kMatchesKeywordLimit; i++) {
        expect((await store.add('Team $i')).$1, MatchKeywordAdd.added);
      }
      final (result, keywords) = await store.add('One more');
      expect(result, MatchKeywordAdd.full);
      expect(keywords, hasLength(kMatchesKeywordLimit));
      // A duplicate is told apart from a full list.
      expect((await store.add('team 3')).$1, MatchKeywordAdd.duplicate);
    });

    test('ignores damaged saved data', () async {
      final db = openTestDb();
      addTearDown(db.close);
      final store = MatchesKeywordStore(db.settingsDao);
      await db.settingsDao.setJson(kMatchesKeywordsKey, {
        'version': 1,
        'keywords': ['Al Hilal', 7, null, 'a', 'AL-HILAL', 'Zamalek'],
      });
      expect((await store.load()).map((k) => k.text), ['Al Hilal', 'Zamalek']);
      await db.settingsDao.setJson(kMatchesKeywordsKey, {'version': 99});
      expect(await store.load(), isEmpty);
    });
  });

  test('matchesKeywordsProvider reads, adds and removes; a later session '
      'finds what was saved', () async {
    final db = openTestDb();
    addTearDown(db.close);
    ProviderContainer open() {
      final container = ProviderContainer(
        overrides: [
          databaseProvider.overrideWithValue(db),
          ringLogProvider.overrideWithValue(RingLog()),
        ],
      );
      addTearDown(container.dispose);
      return container;
    }

    final first = open();
    // Not read yet.
    expect(first.read(matchesKeywordsProvider), isNull);
    final controller = first.read(matchesKeywordsProvider.notifier);
    await controller.ready();
    expect(first.read(matchesKeywordsProvider), isEmpty);
    expect(await controller.add('Al Hilal'), MatchKeywordAdd.added);
    expect(await controller.add('الهلال'), MatchKeywordAdd.added);
    expect(await controller.add('al hilal'), MatchKeywordAdd.duplicate);
    expect(first.read(matchesKeywordsProvider)!.map((k) => k.text), [
      'Al Hilal',
      'الهلال',
    ]);
    await controller.remove(first.read(matchesKeywordsProvider)!.first);
    expect(first.read(matchesKeywordsProvider)!.map((k) => k.text), ['الهلال']);

    final second = open();
    await second.read(matchesKeywordsProvider.notifier).ready();
    expect(second.read(matchesKeywordsProvider)!.map((k) => k.text), [
      'الهلال',
    ]);
  });
}
