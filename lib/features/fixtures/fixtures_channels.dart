// "Matches": the channels of the user's sources that show a match.
//
// 1. Confirmed: the stored TV guide of every source has a programme on the
//    channel, on air during the match, that names both teams (any of their
//    English or Arabic names).
// 2. Likely: such a programme names one of the teams in its title.
// 3. Usual broadcaster: channels whose names are those of the families
//    that usually carry the competition in the region (beIN SPORTS, SSC,
//    Thmanyah...). The page says these are not confirmed.
import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart' show immutable;

import '../../core/db/app_db.dart';
import '../../core/db/daos/query_utils.dart';
import '../../core/text/normalize.dart';
import '../../epg/epg_models.dart';
import '../guide/matches_keywords.dart';
import '../guide/matches_search.dart';
import 'fixtures_catalog.dart';
import 'fixtures_model.dart';

/// How a channel was found for a match.
enum FixtureChannelKind { confirmed, likely, broadcaster }

/// The most channels of the usual broadcasters listed.
const kFixtureBroadcasterLimit = 40;

/// A channel for a match.
@immutable
class FixtureChannel {
  const FixtureChannel({
    required this.sourceId,
    required this.channel,
    required this.kind,
    this.programme,
  });

  final int sourceId;
  final ChannelRow channel;
  final FixtureChannelKind kind;

  /// The guide programme that named the match (confirmed and likely only).
  final EpgProgramme? programme;
}

/// The keywords looked for in the guide for [team]: each of its names
/// that is long enough to say something.
List<MatchKeyword> fixtureTeamKeywords(FixtureTeam team) {
  final out = <MatchKeyword>[];
  final seen = <String>{};
  for (final name in team.guideNames) {
    final k = MatchKeyword.tryParse(name);
    if (k == null) continue;
    // "OM", "BVB", "PSG" are fine; two letters of Arabic are not.
    if (k.norm.replaceAll(' ', '').length < 3) continue;
    if (seen.add(k.norm)) out.add(k);
  }
  return out;
}

/// The channels of a match.
extension FixtureChannelQueries on AppDatabase {
  /// The channels of every source (committed catalogs) for [fixture]:
  /// confirmed first, then likely, then the usual broadcasters'; inside
  /// each, the sources in [sourceOrder] first, then by number and name.
  Future<List<FixtureChannel>> fixtureChannels(
    Fixture fixture, {
    List<int> sourceOrder = const [],
    bool includeBroadcasters = true,
  }) async {
    final homeKeys = fixtureTeamKeywords(fixture.home);
    final awayKeys = fixtureTeamKeywords(fixture.away);
    final homeTexts = {for (final k in homeKeys) k.text};
    final awayTexts = {for (final k in awayKeys) k.text};

    final found = <(int, String), FixtureChannel>{};
    void add(FixtureChannel c) {
      final key = (c.sourceId, c.channel.key);
      final known = found[key];
      if (known == null || c.kind.index < known.kind.index) found[key] = c;
    }

    if (homeKeys.isNotEmpty || awayKeys.isNotEmpty) {
      // On air late in the first half (40 to 50 minutes after kick-off):
      // the match itself, not the studio before it or a replay later.
      final result = await matchAirings(
        [...homeKeys, ...awayKeys],
        from: fixture.start.add(const Duration(minutes: 40)),
        to: fixture.start.add(const Duration(minutes: 50)),
      );
      for (final a in result.airings) {
        final hasHome = a.keywords.any(homeTexts.contains);
        final hasAway = a.keywords.any(awayTexts.contains);
        final p = a.programme;
        // A long block ("Sports all day") naming a team is no evidence.
        final plausible =
            p.stop.difference(p.start) <= const Duration(hours: 4) &&
            p.start.isAfter(fixture.start.subtract(const Duration(hours: 2)));
        if (!plausible) continue;
        final FixtureChannelKind kind;
        if (hasHome && hasAway) {
          kind = FixtureChannelKind.confirmed;
        } else if (a.titleMatch) {
          kind = FixtureChannelKind.likely;
        } else {
          continue;
        }
        add(
          FixtureChannel(
            sourceId: a.sourceId,
            channel: a.channel,
            kind: kind,
            programme: p,
          ),
        );
      }
    }

    final broadcasters = fixture.competition?.broadcasters ?? const [];
    if (includeBroadcasters && broadcasters.isNotEmpty) {
      for (final c in await broadcasterChannels(broadcasters)) {
        add(c);
      }
    }

    int rank(int sourceId) {
      final i = sourceOrder.indexOf(sourceId);
      return i < 0 ? sourceOrder.length : i;
    }

    final out = found.values.toList()
      ..sort((a, b) {
        final byKind = a.kind.index.compareTo(b.kind.index);
        if (byKind != 0) return byKind;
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
        return a.channel.name.toLowerCase().compareTo(
          b.channel.name.toLowerCase(),
        );
      });
    return out;
  }

  /// The live channels (not radio) of every source whose names belong to
  /// one of [broadcasters], at most [limit], in the sources' saved order.
  Future<List<FixtureChannel>> broadcasterChannels(
    List<FixtureBroadcaster> broadcasters, {
    int limit = kFixtureBroadcasterLimit,
  }) async {
    final groups = <List<String>>[
      for (final b in broadcasters)
        for (final pattern in b.patterns)
          [
            for (final word in pattern)
              if (normalizeForSearch(word).isNotEmpty) normalizeForSearch(word),
          ],
    ].where((g) => g.isNotEmpty).toList();
    if (groups.isEmpty || limit <= 0) return const [];
    final variables = <Variable<Object>>[Variable.withInt(limit)];
    final ors = <String>[];
    for (final group in groups) {
      final ands = <String>[];
      for (final word in group) {
        variables.add(Variable.withString('%${escapeLike(word)}%'));
        ands.add("c.name_norm LIKE ?${variables.length} ESCAPE '\\'");
      }
      ors.add('(${ands.join(' AND ')})');
    }
    final rows = await customSelect(
      'SELECT c.* FROM channels c '
      'JOIN sources s ON s.id = c.source_id '
      'WHERE c.first_gen <= s.generation AND c.is_radio = 0 '
      'AND (${ors.join(' OR ')}) '
      'ORDER BY s.sort_index, s.id, c.num IS NULL, c.num, c.name_norm '
      'LIMIT ?1',
      variables: variables,
    ).get();
    return [
      for (final r in rows)
        () {
          final record = channels.map(r.data);
          return FixtureChannel(
            sourceId: record.sourceId,
            channel: record.toRow(),
            kind: FixtureChannelKind.broadcaster,
          );
        }(),
    ];
  }
}
