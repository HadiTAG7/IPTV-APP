// "Matches": one football match of the weekly schedule, as read from the
// public feed (fixtures_feed.dart) and kept in the local cache.
import 'package:flutter/foundation.dart' show immutable;

import 'fixtures_catalog.dart';

/// Where a match stands.
enum FixtureState {
  scheduled,
  live,
  finished,

  /// Postponed, cancelled, abandoned or suspended.
  off;

  static FixtureState parse(String? name) => FixtureState.values.firstWhere(
    (s) => s.name == name,
    orElse: () => FixtureState.scheduled,
  );
}

/// One side of a match.
@immutable
class FixtureTeam {
  const FixtureTeam({
    required this.id,
    required this.name,
    this.shortName,
    this.abbreviation,
    this.logo,
  });

  /// The feed's team id ('' when it has none).
  final String id;

  /// The feed's (English) name.
  final String name;
  final String? shortName;
  final String? abbreviation;
  final String? logo;

  /// Its Arabic names (the first is shown), empty when the app has none.
  List<String> get arabicNames => kFixtureTeamNamesAr[id] ?? const [];

  /// The name to show: the Arabic one in Arabic when known.
  String display(bool arabic) {
    if (arabic) {
      final ar = arabicNames;
      if (ar.isNotEmpty) return ar.first;
    }
    return name;
  }

  /// Every name this team may go by in a TV guide, without repeats.
  List<String> get guideNames {
    final names = <String>[
      name,
      ?shortName,
      ...?kFixtureTeamAliasesEn[id],
      ...arabicNames,
    ];
    final out = <String>[];
    final seen = <String>{};
    void add(String n) {
      final t = n.trim();
      if (t.isEmpty) return;
      if (seen.add(t.toLowerCase())) out.add(t);
    }

    for (final n in names) {
      add(n);
      final plain = stripLatinAccents(n);
      if (plain != n) add(plain);
      // "AFC Bournemouth", "SC Freiburg", "1. FC Union Berlin": also
      // without the club-type words.
      final bare = n
          .split(' ')
          .where((w) => !_clubWords.contains(w.toLowerCase()))
          .join(' ');
      if (bare != n && bare.replaceAll(' ', '').length >= 4) add(bare);
    }
    return out;
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    if (shortName != null) 'short': shortName,
    if (abbreviation != null) 'abbr': abbreviation,
    if (logo != null) 'logo': logo,
  };

  static FixtureTeam? fromJson(Object? json) {
    if (json case {'id': final String id, 'name': final String name}) {
      return FixtureTeam(
        id: id,
        name: name,
        shortName: json['short'] as String?,
        abbreviation: json['abbr'] as String?,
        logo: json['logo'] as String?,
      );
    }
    return null;
  }

  @override
  bool operator ==(Object other) =>
      other is FixtureTeam &&
      other.id == id &&
      other.name == name &&
      other.shortName == shortName &&
      other.abbreviation == abbreviation &&
      other.logo == logo;

  @override
  int get hashCode => Object.hash(id, name, shortName, abbreviation, logo);
}

const _clubWords = {'fc', 'afc', 'cf', 'sc', 'ac', 'as', 'ssc', '1.', 'sv'};

/// `Atlético` → `Atletico`, `München` → `Munchen`: TV guides often drop
/// the accents.
String stripLatinAccents(String input) {
  const from = 'àáâãäåçèéêëìíîïñòóôõöøùúûüýÿÀÁÂÃÄÅÇÈÉÊËÌÍÎÏÑÒÓÔÕÖØÙÚÛÜÝ';
  const to = 'aaaaaaceeeeiiiinoooooouuuuyyAAAAAACEEEEIIIINOOOOOOUUUUY';
  final out = StringBuffer();
  for (final ch in input.split('')) {
    final i = from.indexOf(ch);
    out.write(i < 0 ? ch : to[i]);
  }
  return out.toString();
}

/// A match of the schedule.
@immutable
class Fixture {
  const Fixture({
    required this.id,
    required this.start,
    required this.leagueId,
    required this.leagueName,
    required this.home,
    required this.away,
    this.state = FixtureState.scheduled,
    this.homeScore,
    this.awayScore,
    this.clock,
  });

  /// The feed's event id.
  final String id;

  /// Kick-off (UTC).
  final DateTime start;

  /// The feed's league id (null when it gave none).
  final int? leagueId;

  /// The feed's name for the competition (shown when [competition] is
  /// null).
  final String leagueName;
  final FixtureTeam home;
  final FixtureTeam away;
  final FixtureState state;
  final String? homeScore;
  final String? awayScore;

  /// The minute or the break while live (`67'`, `HT`).
  final String? clock;

  FixtureCompetition? get competition =>
      leagueId == null ? null : kFixtureCompetitions[leagueId];

  bool get featured => competition?.featured ?? false;

  String competitionName(bool arabic) =>
      competition?.name(arabic) ?? leagueName;

  bool get hasScore =>
      (state == FixtureState.live || state == FixtureState.finished) &&
      homeScore != null &&
      awayScore != null;

  /// When the match should be over, for the "on now" test without a feed
  /// update: two hours after kick-off.
  DateTime get expectedEnd => start.add(const Duration(hours: 2));

  /// Live by the feed, or by the clock when the feed has not said yet.
  bool isOnAt(DateTime now) {
    if (state == FixtureState.live) return true;
    if (state != FixtureState.scheduled) return false;
    return !now.isBefore(start) && now.isBefore(expectedEnd);
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'start': start.toUtc().millisecondsSinceEpoch ~/ 1000,
    if (leagueId != null) 'league': leagueId,
    'leagueName': leagueName,
    'home': home.toJson(),
    'away': away.toJson(),
    'state': state.name,
    if (homeScore != null) 'hs': homeScore,
    if (awayScore != null) 'as': awayScore,
    if (clock != null) 'clock': clock,
  };

  static Fixture? fromJson(Object? json) {
    if (json case {
      'id': final String id,
      'start': final int start,
      'leagueName': final String leagueName,
    }) {
      final home = FixtureTeam.fromJson(json['home']);
      final away = FixtureTeam.fromJson(json['away']);
      if (home == null || away == null) return null;
      return Fixture(
        id: id,
        start: DateTime.fromMillisecondsSinceEpoch(start * 1000, isUtc: true),
        leagueId: json['league'] as int?,
        leagueName: leagueName,
        home: home,
        away: away,
        state: FixtureState.parse(json['state'] as String?),
        homeScore: json['hs'] as String?,
        awayScore: json['as'] as String?,
        clock: json['clock'] as String?,
      );
    }
    return null;
  }

  @override
  bool operator ==(Object other) =>
      other is Fixture &&
      other.id == id &&
      other.start == start &&
      other.leagueId == leagueId &&
      other.leagueName == leagueName &&
      other.home == home &&
      other.away == away &&
      other.state == state &&
      other.homeScore == homeScore &&
      other.awayScore == awayScore &&
      other.clock == clock;

  @override
  int get hashCode => Object.hash(
    id,
    start,
    leagueId,
    leagueName,
    home,
    away,
    state,
    homeScore,
    awayScore,
    clock,
  );

  @override
  String toString() => 'Fixture($id ${home.name} v ${away.name} @ $start)';
}
