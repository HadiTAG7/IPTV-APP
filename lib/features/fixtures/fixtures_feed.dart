// "Matches": downloads the week's football schedule from ESPN's public
// scoreboard (no account, no key) and reads it into [Fixture]s.
//
// One request per day: `soccer/all/scoreboard?dates=YYYYMMDD` lists every
// competition's matches of that (US Eastern) day. The schedule asks for
// the day before the local today up to the day after the last local day
// shown, so every local day is complete in any time zone.
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show compute, visibleForTesting;

import '../../core/net/http.dart';
import 'fixtures_model.dart';

/// The scoreboard of one day.
const kFixturesFeedBase =
    'https://site.api.espn.com/apis/site/v2/sports/soccer/all/scoreboard';

/// How many local days the schedule shows (today and the next six).
const kFixturesDays = 7;

/// `20261210`.
String fixturesFeedDay(DateTime localDay) =>
    '${localDay.year.toString().padLeft(4, '0')}'
    '${localDay.month.toString().padLeft(2, '0')}'
    '${localDay.day.toString().padLeft(2, '0')}';

/// The feed days asked for when the local day is [now]'s: one before it,
/// the [kFixturesDays] shown and one after.
List<String> fixturesFeedDays(DateTime now) {
  final l = now.toLocal();
  return [
    for (var i = -1; i <= kFixturesDays; i++)
      fixturesFeedDay(DateTime(l.year, l.month, l.day + i)),
  ];
}

/// Reads the schedule's days from the network.
class FixturesFeed {
  FixturesFeed({Dio? dio, this.parse = parseFixturesInBackground})
    : _dio =
          dio ??
          createDio(
            userAgent: 'Mozilla/5.0 (IPTV Player)',
            receiveTimeout: const Duration(seconds: 40),
          );

  final Dio _dio;

  /// Reads one day's response body (a background isolate in the app).
  final Future<List<Fixture>> Function(String body) parse;

  /// The matches of the feed [day] (`YYYYMMDD`).
  Future<List<Fixture>> fetchDay(String day) async {
    final response = await _dio.get<String>(
      kFixturesFeedBase,
      queryParameters: {'dates': day, 'limit': '1000'},
      options: Options(responseType: ResponseType.plain),
    );
    return parse(response.data ?? '');
  }

  /// The matches of every one of [days], without repeats. One retry per
  /// day; a day that still fails fails the whole read (the cached
  /// schedule is kept then).
  Future<List<Fixture>> fetchDays(List<String> days) async {
    final byId = <String, Fixture>{};
    // Three at a time: a TV box on a slow line still finishes quickly.
    for (var i = 0; i < days.length; i += 3) {
      final part = days.sublist(i, (i + 3).clamp(0, days.length));
      final results = await Future.wait([
        for (final day in part) _fetchWithRetry(day),
      ]);
      for (final list in results) {
        for (final f in list) {
          byId[f.id] = f;
        }
      }
    }
    final out = byId.values.toList()
      ..sort((a, b) {
        final byStart = a.start.compareTo(b.start);
        return byStart != 0 ? byStart : a.id.compareTo(b.id);
      });
    return out;
  }

  Future<List<Fixture>> _fetchWithRetry(String day) async {
    try {
      return await fetchDay(day);
    } on DioException catch (e) {
      if (e.type == DioExceptionType.cancel) rethrow;
      return fetchDay(day);
    }
  }

  void close() => _dio.close(force: true);
}

/// [parseFixtures] on a background isolate (a busy day is 1.5 MB of JSON).
Future<List<Fixture>> parseFixturesInBackground(String body) =>
    compute(parseFixtures, body);

final _leagueInUid = RegExp(r'~l:(\d+)~');
final _seasonYear = RegExp(r'^\d{4}(-\d{2})?-');

/// Season slugs that only name a stage, not the competition.
const _stageWords = {
  'regular',
  'season',
  'league',
  'phase',
  'round',
  'group',
  'stage',
  'final',
  'finals',
  'grand',
  'semifinals',
  'quarterfinals',
  'playoffs',
  'playoff',
  'apertura',
  'clausura',
  'first',
  'second',
  'third',
  'of',
  'and',
};

/// The competition name hidden in a season slug
/// (`2026-27-english-premier-league` → `English Premier League`), or ''
/// when it only names a stage (`league-phase`, `round-of-32`).
@visibleForTesting
String leagueNameFromSeasonSlug(String slug) {
  final words = slug
      .replaceFirst(_seasonYear, '')
      .split('-')
      .where((w) => w.isNotEmpty)
      .toList();
  if (words.isEmpty) return '';
  final informative = words.where(
    (w) => !_stageWords.contains(w) && int.tryParse(w) == null,
  );
  if (informative.isEmpty) return '';
  return words
      .map((w) => w.length <= 3 && w != 'cup' ? w.toUpperCase() : _cap(w))
      .join(' ');
}

String _cap(String w) => w[0].toUpperCase() + w.substring(1);

/// Reads a scoreboard response. Events that lack a time or two teams are
/// skipped; a body that is not a scoreboard throws [FormatException].
List<Fixture> parseFixtures(String body) {
  final json = jsonDecode(body);
  if (json is! Map || json['events'] is! List) {
    throw const FormatException('Not a scoreboard');
  }
  final out = <Fixture>[];
  for (final event in json['events'] as List) {
    if (event is! Map) continue;
    final fixture = _fixtureOf(event);
    if (fixture != null) out.add(fixture);
  }
  return out;
}

Fixture? _fixtureOf(Map<Object?, Object?> event) {
  final id = event['id'];
  final date = event['date'];
  if (id is! String || date is! String) return null;
  final start = DateTime.tryParse(date)?.toUtc();
  if (start == null) return null;
  final competitions = event['competitions'];
  if (competitions is! List || competitions.isEmpty) return null;
  final competition = competitions.first;
  if (competition is! Map) return null;
  final competitors = competition['competitors'];
  if (competitors is! List) return null;

  FixtureTeam? home;
  FixtureTeam? away;
  String? homeScore;
  String? awayScore;
  for (final c in competitors) {
    if (c is! Map) continue;
    final team = c['team'];
    if (team is! Map) continue;
    final name = (team['displayName'] ?? team['name']) as String?;
    if (name == null || name.trim().isEmpty) continue;
    final parsed = FixtureTeam(
      id: (team['id'] as String?) ?? '',
      name: name.trim(),
      shortName: _nonEmpty(team['shortDisplayName']),
      abbreviation: _nonEmpty(team['abbreviation']),
      logo: _https(team['logo']),
    );
    final score = _nonEmpty(c['score']);
    if (c['homeAway'] == 'home') {
      home = parsed;
      homeScore = score;
    } else {
      away = parsed;
      awayScore = score;
    }
  }
  if (home == null || away == null) return null;

  final uid = event['uid'];
  final leagueMatch = uid is String ? _leagueInUid.firstMatch(uid) : null;
  final season = event['season'];
  final slug = season is Map ? season['slug'] : null;

  final status = event['status'];
  final type = status is Map ? status['type'] : null;
  final stateName = type is Map ? type['state'] : null;
  final statusName = type is Map ? '${type['name'] ?? ''}' : '';
  final state = switch (stateName) {
    _
        when statusName.contains('POSTPONED') ||
            statusName.contains('CANCELED') ||
            statusName.contains('CANCELLED') ||
            statusName.contains('ABANDONED') ||
            statusName.contains('SUSPENDED') ||
            statusName.contains('DELAYED') =>
      FixtureState.off,
    'in' => FixtureState.live,
    'post' => FixtureState.finished,
    _ => FixtureState.scheduled,
  };
  String? clock;
  if (state == FixtureState.live && type is Map) {
    final short = _nonEmpty(type['shortDetail']);
    final display = status is Map ? _nonEmpty(status['displayClock']) : null;
    clock = short ?? display;
  }

  return Fixture(
    id: id,
    start: start,
    leagueId: leagueMatch == null ? null : int.tryParse(leagueMatch[1]!),
    leagueName: slug is String ? leagueNameFromSeasonSlug(slug) : '',
    home: home,
    away: away,
    state: state,
    homeScore: state == FixtureState.scheduled ? null : homeScore,
    awayScore: state == FixtureState.scheduled ? null : awayScore,
    clock: clock,
  );
}

String? _nonEmpty(Object? v) =>
    v is String && v.trim().isNotEmpty ? v.trim() : null;

String? _https(Object? v) {
  final s = _nonEmpty(v);
  if (s == null) return null;
  return s.startsWith('http://') ? 'https://${s.substring(7)}' : s;
}
