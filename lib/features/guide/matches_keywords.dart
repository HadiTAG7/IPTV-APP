// "My matches": the user's favourite teams and competitions (keywords),
// how they are folded for matching, and where they are saved.
//
// The keywords are saved in this device's settings only (not in the account
// sync): the page says so where they are edited.
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../core/db/app_db.dart';
import '../../core/text/normalize.dart';

/// Settings key holding the saved keywords as JSON.
const kMatchesKeywordsKey = 'guide_matches_keywords';

/// How many keywords can be saved.
const kMatchesKeywordLimit = 30;

/// The longest keyword kept (longer input is refused).
const kMatchesKeywordMaxLength = 60;

/// The shortest folded keyword accepted: one letter would match nearly
/// every programme.
const kMatchesKeywordMinLength = 2;

// Hyphens, dots, quotes, brackets, slashes, the "x" signs between team
// names and the Arabic comma, semicolon and question mark.
final _separators = RegExp(
  '[\\-_.,:;!?\'"`~^*+=|/\\\\()\\[\\]{}<>@#%&'
  '«»×،؛؟'
  '‐-―‘-‟•…]',
);
final _spaces = RegExp(r'\s+');

/// Folds [input] for matching team and competition names in guide text.
///
/// On top of [normalizeForSearch] (lower case, Arabic diacritics and
/// tatweel removed, alef, yeh, teh marbuta and hamza carriers unified,
/// Arabic-Indic digits to Western) it unifies the Persian kaf and yeh,
/// drops invisible direction marks and joiners, and turns punctuation into
/// spaces, so `Al-Hilal`, `AL HILAL` and `Al Hilal` are one phrase, and
/// `الهِلال` and `الهلال` too.
String foldForMatches(String input) {
  final out = StringBuffer();
  for (final rune in input.runes) {
    switch (rune) {
      // Zero-width joiners, direction marks and isolates.
      case 0x200B || 0x200C || 0x200D || 0x200E || 0x200F || 0x061C || 0xFEFF:
      case >= 0x202A && <= 0x202E:
      case >= 0x2066 && <= 0x2069:
        break;
      case 0x06A9: // Persian kaf
        out.writeCharCode(0x0643);
      case 0x06CC: // Persian yeh
        out.writeCharCode(0x064A);
      default:
        out.writeCharCode(rune);
    }
  }
  return normalizeForSearch(out.toString())
      .replaceAll(_separators, ' ')
      .replaceAll(_spaces, ' ')
      .trim();
}

const _space = 0x20;

/// The longest Arabic prefix accepted before a keyword (`وبال`).
const _maxArabicPrefix = 4;

/// Letters of the Arabic one-word prefixes, folded: و ف ب ل ك ا.
const _arabicPrefixLetters = {0x0648, 0x0641, 0x0628, 0x0644, 0x0643, 0x0627};

/// Letters and digits of scripts written with spaces between words (Latin,
/// Greek, Cyrillic): a keyword in them has to match whole words.
bool _isSpacedScript(int unit) =>
    (unit >= 0x30 && unit <= 0x39) ||
    (unit >= 0x61 && unit <= 0x7A) ||
    (unit >= 0x41 && unit <= 0x5A) ||
    (unit >= 0xC0 && unit <= 0x24F && unit != 0xD7 && unit != 0xF7) ||
    (unit >= 0x370 && unit <= 0x52F);

bool _isArabic(int unit) => unit >= 0x0600 && unit <= 0x06FF;

/// A saved team or competition name.
@immutable
class MatchKeyword {
  const MatchKeyword._(this.text, this.norm);

  /// The keyword of [input] (trimmed, inner spaces collapsed); null when it
  /// is too short once folded or too long.
  static MatchKeyword? tryParse(String input) {
    final text = input.replaceAll(_spaces, ' ').trim();
    if (text.isEmpty || text.length > kMatchesKeywordMaxLength) return null;
    final norm = foldForMatches(text);
    if (norm.replaceAll(' ', '').length < kMatchesKeywordMinLength) {
      return null;
    }
    return MatchKeyword._(text, norm);
  }

  /// As the user typed it.
  final String text;

  /// [foldForMatches] of [text]: what is looked for, and what tells two
  /// keywords apart.
  final String norm;

  /// Whether [folded] guide text ([foldForMatches]) names this keyword: its
  /// words in order, next to each other, and not inside another word.
  ///
  /// * Latin, Greek and Cyrillic keywords (and numbers) must start and end
  ///   at a word edge: `Inter` is not found in `International`, nor `Nice`
  ///   in `Venice`.
  /// * Arabic keywords may follow the usual one-word prefixes (`ال`, `و`,
  ///   `ب`, `ل`, `لل`, `وال`, `بال`...) and may be followed by anything:
  ///   `هلال` is found in `والهلال` and `الهلالي`, not in `عنصر` for `نصر`.
  /// * Other scripts (written without spaces) match anywhere.
  bool matches(String folded) {
    var at = folded.indexOf(norm);
    while (at >= 0) {
      if (_startsWord(folded, at) && _endsWord(folded, at + norm.length)) {
        return true;
      }
      at = folded.indexOf(norm, at + 1);
    }
    return false;
  }

  bool _startsWord(String folded, int at) {
    if (at == 0 || folded.codeUnitAt(at - 1) == _space) return true;
    final first = norm.codeUnitAt(0);
    if (_isSpacedScript(first)) {
      return !_isSpacedScript(folded.codeUnitAt(at - 1));
    }
    if (!_isArabic(first)) return true;
    // Only a short Arabic prefix may stand between the word's start and it.
    var start = at;
    while (start > 0 && folded.codeUnitAt(start - 1) != _space) {
      start--;
      if (at - start > _maxArabicPrefix ||
          !_arabicPrefixLetters.contains(folded.codeUnitAt(start))) {
        return false;
      }
    }
    return true;
  }

  bool _endsWord(String folded, int end) {
    if (end >= folded.length || folded.codeUnitAt(end) == _space) return true;
    final last = norm.codeUnitAt(norm.length - 1);
    return !_isSpacedScript(last) || !_isSpacedScript(folded.codeUnitAt(end));
  }

  @override
  bool operator ==(Object other) =>
      other is MatchKeyword && other.text == text && other.norm == norm;

  @override
  int get hashCode => Object.hash(text, norm);

  @override
  String toString() => 'MatchKeyword($text)';
}

/// What adding a keyword did.
enum MatchKeywordAdd {
  added,

  /// Empty, a single letter, or longer than [kMatchesKeywordMaxLength].
  invalid,

  /// A keyword that folds to the same text is already saved.
  duplicate,

  /// [kMatchesKeywordLimit] keywords are saved already.
  full,
}

/// Persists [MatchKeyword]s in the `settings` table as JSON, in the order
/// they were added.
class MatchesKeywordStore {
  const MatchesKeywordStore(this._settings);

  final SettingsDao _settings;

  Future<List<MatchKeyword>> load() async {
    final json = await _settings.getJson(kMatchesKeywordsKey);
    if (json case {'version': 1, 'keywords': final List<Object?> raw}) {
      final seen = <String>{};
      return [
        for (final entry in raw)
          if (entry is String)
            if (MatchKeyword.tryParse(entry) case final keyword?
                when seen.add(keyword.norm))
              keyword,
      ].take(kMatchesKeywordLimit).toList();
    }
    return const [];
  }

  /// Adds [input] at the end unless it is invalid, already saved or the
  /// list is full; returns what happened and the list after it.
  Future<(MatchKeywordAdd, List<MatchKeyword>)> add(String input) =>
      _settings.transaction(() async {
        final current = await load();
        final keyword = MatchKeyword.tryParse(input);
        if (keyword == null) return (MatchKeywordAdd.invalid, current);
        if (current.any((k) => k.norm == keyword.norm)) {
          return (MatchKeywordAdd.duplicate, current);
        }
        if (current.length >= kMatchesKeywordLimit) {
          return (MatchKeywordAdd.full, current);
        }
        return (MatchKeywordAdd.added, await _write([...current, keyword]));
      });

  /// Removes the keyword that folds to [norm].
  Future<List<MatchKeyword>> remove(String norm) =>
      _settings.transaction(() async {
        final current = await load();
        final next = [
          for (final k in current)
            if (k.norm != norm) k,
        ];
        if (next.length == current.length) return current;
        return _write(next);
      });

  Future<List<MatchKeyword>> _write(List<MatchKeyword> keywords) async {
    await _settings.setJson(kMatchesKeywordsKey, {
      'version': 1,
      'keywords': [for (final k in keywords) k.text],
    });
    return keywords;
  }
}

/// The saved keywords; null until they were read.
final matchesKeywordsProvider =
    NotifierProvider<MatchesKeywordsController, List<MatchKeyword>?>(
      MatchesKeywordsController.new,
    );

class MatchesKeywordsController extends Notifier<List<MatchKeyword>?> {
  int _gen = 0;

  MatchesKeywordStore get _store =>
      MatchesKeywordStore(ref.read(settingsDaoProvider));

  @override
  List<MatchKeyword>? build() {
    _gen = 0;
    unawaited(_init());
    return null;
  }

  Future<void> _init() async {
    final gen = _gen;
    List<MatchKeyword> loaded;
    try {
      loaded = await _store.load();
    } on Object catch (e, st) {
      if (!ref.mounted) return;
      ref.read(ringLogProvider).error('My matches: reading failed', e, st);
      loaded = const [];
    }
    if (!ref.mounted || gen != _gen) return;
    state = List.unmodifiable(loaded);
  }

  /// Completes once the saved keywords were read (useful for tests).
  Future<void> ready() async {
    if (state != null) return;
    await _init();
  }

  Future<MatchKeywordAdd> add(String input) async {
    final gen = ++_gen;
    final (result, keywords) = await _store.add(input);
    if (ref.mounted && gen == _gen) state = List.unmodifiable(keywords);
    return result;
  }

  Future<void> remove(MatchKeyword keyword) async {
    final gen = ++_gen;
    final keywords = await _store.remove(keyword.norm);
    if (ref.mounted && gen == _gen) state = List.unmodifiable(keywords);
  }
}
