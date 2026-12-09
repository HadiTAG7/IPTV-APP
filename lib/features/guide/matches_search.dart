// "My matches": finds the saved keywords in the stored TV guide of every
// source (not only the active one) and groups the same event shown on
// several channels.
import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart' show immutable;

import '../../core/db/app_db.dart';
import '../../core/db/daos/query_utils.dart';
import '../../epg/epg_models.dart';
import 'guide_format.dart';
import 'matches_keywords.dart';

/// How many matching guide programmes one search keeps (the soonest ones).
const kMatchesProgrammeLimit = 300;

/// How close the starts of two airings must be to be the same event.
const kMatchesSameEventTolerance = Duration(minutes: 5);

/// Programmes that started longer than this before the window are not
/// looked at (none is that long).
const _maxProgrammeSpan = Duration(hours: 24);

/// What "Today" also shows after midnight: the late-night matches.
const kMatchesLateNight = Duration(hours: 4);

/// The days "My matches" can show.
enum MatchesRange {
  /// From now to the end of the local day, and the first hours after
  /// midnight ([kMatchesLateNight]).
  today,

  /// The whole next local day.
  tomorrow,

  /// From now to the end of the sixth day after today.
  week,
}

/// The time window of [range] at [now] (UTC instants of local days).
({DateTime from, DateTime to}) matchesWindow(MatchesRange range, DateTime now) {
  switch (range) {
    case MatchesRange.today:
      return (
        from: now.toUtc(),
        to: localDayOf(now).end.add(kMatchesLateNight),
      );
    case MatchesRange.tomorrow:
      final day = localDayOf(now, offset: 1);
      return (from: day.start, to: day.end);
    case MatchesRange.week:
      return (from: now.toUtc(), to: localDayOf(now, offset: 6).end);
  }
}

/// One channel showing a matching programme.
@immutable
class MatchAiring {
  const MatchAiring({
    required this.sourceId,
    required this.channel,
    required this.programme,
    required this.keywords,
    required this.titleMatch,
  });

  /// The source the channel belongs to (any of the user's sources).
  final int sourceId;
  final ChannelRow channel;

  /// The programme with the channel's `tvg-shift` applied to its times.
  final EpgProgramme programme;

  /// The saved keywords found in it, as the user typed them.
  final List<String> keywords;

  /// Whether a keyword was found in the title (not only in the subtitle or
  /// the description).
  final bool titleMatch;
}

/// What [MatchesQueries.matchAirings] found.
@immutable
class MatchSearchResult {
  const MatchSearchResult(this.airings, {this.truncated = false});

  static const empty = MatchSearchResult([]);

  /// Soonest first.
  final List<MatchAiring> airings;

  /// More guide programmes matched than were kept: later ones are missing.
  final bool truncated;
}

/// A match: one event, on one or more channels ([airings], never empty).
@immutable
class MatchEvent {
  MatchEvent(List<MatchAiring> airings)
    : assert(airings.isNotEmpty),
      airings = List.unmodifiable(airings);

  final List<MatchAiring> airings;

  /// The first airing's programme: its title and text stand for the event.
  EpgProgramme get programme => airings.first.programme;

  /// The earliest start and the latest stop among the airings.
  DateTime get start => airings
      .map((a) => a.programme.start)
      .reduce((a, b) => a.isBefore(b) ? a : b);
  DateTime get stop => airings
      .map((a) => a.programme.stop)
      .reduce((a, b) => a.isAfter(b) ? a : b);

  /// Every keyword found in one of the airings, in first-seen order.
  List<String> get keywords =>
      {for (final a in airings) ...a.keywords}.toList();

  bool get titleMatch => airings.any((a) => a.titleMatch);

  /// Whether one of the airings is on air at [now].
  bool isOnAt(DateTime now) => airings.any((a) => a.programme.isOnAt(now));
}

/// Groups [airings] into events, soonest first.
///
/// Two airings are the same event only when their title, subtitle and
/// description are the same once folded ([foldForMatches]) and they start
/// within [tolerance] of each other: the same guide entry linked to the SD,
/// HD and 4K channels, or the same text published for several channels or
/// sources. A shared start time alone never merges them, and neither does a
/// shared title: two channels showing "Champions League" at 22:00 with
/// different descriptions are two matches.
///
/// Inside an event the airings follow [sourceOrder] (ids, e.g. the active
/// source first), then the channel number and name.
List<MatchEvent> groupMatchAirings(
  List<MatchAiring> airings, {
  Duration tolerance = kMatchesSameEventTolerance,
  List<int> sourceOrder = const [],
}) {
  final sorted = [...airings]
    ..sort((a, b) => a.programme.start.compareTo(b.programme.start));
  final groups = <List<MatchAiring>>[];
  // Groups per text, each anchored on its first (earliest) airing's start.
  final byText = <String, List<List<MatchAiring>>>{};
  for (final airing in sorted) {
    final p = airing.programme;
    final text = [
      foldForMatches(p.title),
      foldForMatches(p.subTitle ?? ''),
      foldForMatches(p.desc ?? ''),
    ].join('\n');
    final candidates = byText.putIfAbsent(text, () => []);
    final group = candidates
        .where(
          (g) => p.start.difference(g.first.programme.start).abs() <= tolerance,
        )
        .firstOrNull;
    if (group != null) {
      // The same channel twice (two guides linked to it) is one airing.
      final known = group.any(
        (a) =>
            a.sourceId == airing.sourceId &&
            a.channel.key == airing.channel.key,
      );
      if (!known) group.add(airing);
      continue;
    }
    final created = [airing];
    candidates.add(created);
    groups.add(created);
  }

  int rank(int sourceId) {
    final i = sourceOrder.indexOf(sourceId);
    return i < 0 ? sourceOrder.length : i;
  }

  int byChannel(MatchAiring a, MatchAiring b) {
    final bySource = rank(a.sourceId).compareTo(rank(b.sourceId));
    if (bySource != 0) return bySource;
    if (a.sourceId != b.sourceId) return a.sourceId.compareTo(b.sourceId);
    final an = a.channel.num;
    final bn = b.channel.num;
    if (an != bn) {
      if (an == null) return 1;
      if (bn == null) return -1;
      return an.compareTo(bn);
    }
    return a.channel.name.toLowerCase().compareTo(b.channel.name.toLowerCase());
  }

  final events = [
    for (final group in groups) MatchEvent(group..sort(byChannel)),
  ];
  // Stable for equal starts: title matches first, then by title.
  events.sort((a, b) {
    final byStart = a.start.compareTo(b.start);
    if (byStart != 0) return byStart;
    if (a.titleMatch != b.titleMatch) return a.titleMatch ? -1 : 1;
    return a.programme.title.toLowerCase().compareTo(
      b.programme.title.toLowerCase(),
    );
  });
  return events;
}

/// A guide programme that names a keyword, before its channels are known.
class _Hit {
  _Hit({
    required this.epgSourceId,
    required this.xmltvId,
    required this.start,
    required this.stop,
    required this.title,
    required this.subTitle,
    required this.desc,
    required this.keywords,
    required this.titleMatch,
  });

  final int epgSourceId;
  final String xmltvId;

  /// Epoch seconds, as stored (no channel shift).
  final int start;
  final int stop;
  final String title;
  final String? subTitle;
  final String? desc;
  final List<String> keywords;
  final bool titleMatch;
}

/// Reads "My matches" needs from the guide tables.
extension MatchesQueries on AppDatabase {
  /// Whether any source has a channel linked to a guide channel with stored
  /// programmes on an enabled guide.
  Future<bool> hasAnyGuideData() async {
    final row = await customSelect(
      'SELECT EXISTS (SELECT 1 FROM channel_epg_map m '
      'JOIN epg_sources es ON es.id = m.epg_source_id AND es.enabled = 1 '
      'JOIN programmes p ON p.epg_source_id = m.epg_source_id '
      'AND p.xmltv_id = m.xmltv_id) AS has',
    ).getSingle();
    return row.read<int>('has') != 0;
  }

  /// The channels of every source (committed catalogs only) showing a
  /// stored programme that names one of [keywords] in its title, subtitle
  /// or description ([MatchKeyword.matches]) and overlaps `[from, to)`,
  /// soonest first. Only the cached guide is read: nothing is downloaded.
  ///
  /// Times carry each channel's `tvg-shift`. At most [limit] guide
  /// programmes are kept (the soonest, [MatchSearchResult.truncated] says
  /// when there were more); each may be on several channels.
  Future<MatchSearchResult> matchAirings(
    List<MatchKeyword> keywords, {
    required DateTime from,
    required DateTime to,
    int limit = kMatchesProgrammeLimit,
  }) async {
    if (keywords.isEmpty || !to.isAfter(from) || limit <= 0) {
      return MatchSearchResult.empty;
    }
    final fromSec = from.millisecondsSinceEpoch ~/ 1000;
    final toSec = (to.millisecondsSinceEpoch / 1000).ceil();

    // The guide channels some committed channel is linked to, with the
    // range of shifts of those channels (stored times are unshifted).
    final linked = await customSelect(
      'SELECT m.epg_source_id AS e, m.xmltv_id AS x, '
      'MIN(c.tvg_shift_min) AS lo, MAX(c.tvg_shift_min) AS hi '
      'FROM channel_epg_map m '
      'JOIN epg_sources es ON es.id = m.epg_source_id AND es.enabled = 1 '
      'JOIN channels c ON c.source_id = m.source_id '
      'AND c."key" = m.channel_key '
      'JOIN sources s ON s.id = m.source_id '
      'WHERE c.first_gen <= s.generation '
      'GROUP BY m.epg_source_id, m.xmltv_id '
      'ORDER BY m.epg_source_id, m.xmltv_id',
    ).get();
    if (linked.isEmpty) return MatchSearchResult.empty;
    final idsByGuide = <int, List<String>>{};
    // Seconds its channels show each guide channel later (least, most).
    final shiftsOf = <(int, String), (int, int)>{};
    var minShift = 0;
    var maxShift = 0;
    for (final r in linked) {
      final guide = r.read<int>('e');
      final xmltvId = r.read<String>('x');
      idsByGuide.putIfAbsent(guide, () => []).add(xmltvId);
      final lo = r.read<int>('lo');
      final hi = r.read<int>('hi');
      shiftsOf[(guide, xmltvId)] = (lo * 60, hi * 60);
      if (lo < minShift) minShift = lo;
      if (hi > maxShift) maxShift = hi;
    }
    // A programme shown `shift` minutes later overlaps the window when its
    // stored times overlap the window moved back by that much.
    final storedFrom = fromSec - maxShift * 60;
    final storedTo = toSec - minShift * 60;

    // SQLite drops the rows that cannot match before any text reaches Dart:
    // pure-ASCII text can only match a keyword whose longest word (ASCII,
    // or it could not be in such text at all) is in it, lower-cased.
    // Folding only lower-cases ASCII and turns punctuation into spaces, so
    // a word is in the folded text exactly when it is in the lower-cased
    // one. Text with other characters always goes to the folding.
    final anchors = <String>{
      for (final k in keywords)
        k.norm.split(' ').reduce((a, b) => a.length >= b.length ? a : b),
    }.where((a) => a.codeUnits.every((c) => c < 128)).toList();
    const firstAnchor = 5;
    String mayMatch(String field) => [
      'length(CAST($field AS BLOB)) != length($field)',
      for (var i = 0; i < anchors.length; i++)
        'instr(lower($field), ?${firstAnchor + i}) > 0',
    ].join(' OR ');
    final prefilter = [
      'p.title',
      'p.sub_title',
      'p.description',
    ].map((f) => '(${mayMatch(f)})').join(' OR ');
    final firstId = firstAnchor + anchors.length;

    final hits = <_Hit>[];
    for (final MapEntry(key: guide, value: ids) in idsByGuide.entries) {
      for (final part in chunked(ids, 200)) {
        final rows = await customSelect(
          'SELECT p.xmltv_id, p.start_utc, p.stop_utc, p.title, '
          'p.sub_title, p.description FROM programmes p '
          'WHERE p.epg_source_id = ?1 '
          'AND p.xmltv_id IN (${sqlParams(part.length, firstId)}) '
          'AND p.start_utc < ?2 AND p.start_utc > ?3 AND p.stop_utc > ?4 '
          'AND ($prefilter)',
          variables: [
            Variable.withInt(guide),
            Variable.withInt(storedTo),
            Variable.withInt(storedFrom - _maxProgrammeSpan.inSeconds),
            Variable.withInt(storedFrom),
            for (final a in anchors) Variable.withString(a),
            for (final id in part) Variable.withString(id),
          ],
        ).get();
        for (final r in rows) {
          final xmltvId = r.read<String>('xmltv_id');
          final start = r.read<int>('start_utc');
          final stop = r.read<int>('stop_utc');
          // Over, or not started, on every channel showing it: it must not
          // take a place among the kept programmes.
          final (lo, hi) = shiftsOf[(guide, xmltvId)] ?? (0, 0);
          if (stop + hi <= fromSec || start + lo >= toSec) continue;
          final title = unescapeGuideText(r.read<String>('title'));
          final subRaw = r.readNullable<String>('sub_title');
          final descRaw = r.readNullable<String>('description');
          final sub = subRaw == null ? null : unescapeGuideText(subRaw);
          final desc = descRaw == null ? null : unescapeGuideText(descRaw);
          final foldedTitle = foldForMatches(title);
          var found = [
            for (final k in keywords)
              if (k.matches(foldedTitle)) k.text,
          ];
          final titleMatch = found.isNotEmpty;
          if (!titleMatch) {
            // Each field by itself: a phrase never spans two of them.
            final rest = [
              if (sub != null) foldForMatches(sub),
              if (desc != null) foldForMatches(desc),
            ];
            if (rest.isEmpty) continue;
            found = [
              for (final k in keywords)
                if (rest.any(k.matches)) k.text,
            ];
            if (found.isEmpty) continue;
          }
          hits.add(
            _Hit(
              epgSourceId: guide,
              xmltvId: xmltvId,
              start: start,
              stop: stop,
              title: title,
              subTitle: sub,
              desc: desc,
              keywords: found,
              titleMatch: titleMatch,
            ),
          );
        }
      }
    }
    if (hits.isEmpty) return MatchSearchResult.empty;
    // Soonest first; the same order every time for equal starts.
    hits.sort((a, b) {
      final byStart = a.start.compareTo(b.start);
      if (byStart != 0) return byStart;
      final byGuide = a.epgSourceId.compareTo(b.epgSourceId);
      return byGuide != 0 ? byGuide : a.xmltvId.compareTo(b.xmltvId);
    });
    final truncated = hits.length > limit;
    if (truncated) hits.length = limit;

    // The channels of the winners only, sources in their saved order.
    final channelsOf = <(int, String), List<ChannelRecord>>{};
    final wanted = <int, Set<String>>{};
    for (final hit in hits) {
      wanted.putIfAbsent(hit.epgSourceId, () => {}).add(hit.xmltvId);
    }
    for (final MapEntry(key: guide, value: ids) in wanted.entries) {
      for (final part in chunked(ids.toList())) {
        final rows = await customSelect(
          'SELECT m.xmltv_id AS match_xmltv_id, c.* FROM channel_epg_map m '
          'JOIN channels c ON c.source_id = m.source_id '
          'AND c."key" = m.channel_key '
          'JOIN sources s ON s.id = m.source_id '
          'WHERE m.epg_source_id = ?1 '
          'AND m.xmltv_id IN (${sqlParams(part.length, 2)}) '
          'AND c.first_gen <= s.generation '
          'ORDER BY s.sort_index, s.id, c.num IS NULL, c.num, c.name',
          variables: [
            Variable.withInt(guide),
            for (final id in part) Variable.withString(id),
          ],
        ).get();
        for (final r in rows) {
          channelsOf
              .putIfAbsent((guide, r.read<String>('match_xmltv_id')), () => [])
              .add(channels.map(r.data));
        }
      }
    }

    final airings = <MatchAiring>[];
    for (final hit in hits) {
      final records = channelsOf[(hit.epgSourceId, hit.xmltvId)];
      if (records == null) continue;
      for (final record in records) {
        final shift = record.tvgShiftMin * 60;
        final start = hit.start + shift;
        final stop = hit.stop + shift;
        if (stop <= fromSec || start >= toSec) continue;
        airings.add(
          MatchAiring(
            sourceId: record.sourceId,
            channel: record.toRow(),
            programme: EpgProgramme(
              channelId: hit.xmltvId,
              start: fromEpochSec(start),
              stop: fromEpochSec(stop),
              title: hit.title,
              subTitle: hit.subTitle,
              desc: hit.desc,
            ),
            keywords: hit.keywords,
            titleMatch: hit.titleMatch,
          ),
        );
      }
    }
    airings.sort((a, b) => a.programme.start.compareTo(b.programme.start));
    return MatchSearchResult(airings, truncated: truncated);
  }
}
