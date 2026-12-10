// "Matches": the channels of the user's sources that show a match.
//
// 1. Confirmed: the stored TV guide of every source has a programme on the
//    channel, on air during the match, that names both teams (any of their
//    English or Arabic names); or the channel itself is named after the
//    match (the event channels of many providers: "ESPN+: Malaga vs.
//    Barcelona (2026-12-12)").
// 2. Likely: such a programme names one of the teams in its title.
// 3. Usual broadcaster: channels whose names are those of the families
//    that usually carry the competition in the region (beIN SPORTS, SSC,
//    Thmanyah...), the region's own channels first. The page says these
//    are not confirmed.
// 4. International: the channels that carry the competition elsewhere
//    (LaLiga's and DAZN's in Spain, Premier Sports in the UK...), also not
//    confirmed.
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
enum FixtureChannelKind { confirmed, likely, broadcaster, international }

/// The most channels of the usual broadcasters listed.
const kFixtureBroadcasterLimit = 40;

/// The most channels listed per international broadcaster.
const kFixtureInternationalLimit = 8;

/// The most event channels (named after the match) listed.
const kFixtureEventLimit = 30;

/// Channel-name prefixes ("SA:", "AR |") of the Arab countries: their
/// channels come first among the usual broadcasters.
const _arabPrefixes = {
  'ar', 'arab', 'arabic', 'sa', 'ksa', 'ae', 'uae', 'qa', 'kw', 'bh', 'om', //
  'eg', 'jo', 'lb', 'iq', 'sy', 'ps', 'ye', 'ly', 'sd', 'tn', 'dz', 'ma',
  'mena', 'gulf', 'عربي', 'السعوديه',
};

/// Prefixes of other countries' feeds (beIN France, Turkey, Australia...).
const _foreignPrefixes = {
  'fr', 'tr', 'au', 'us', 'usa', 'ca', 'uk', 'gb', 'ie', 'de', 'at', 'ch', //
  'es', 'it', 'pt', 'nl', 'pl', 'ro', 'gr', 'cy', 'sg', 'ph', 'my', 'id',
  'th', 'hk', 'nz', 'in', 'br', 'mx', 'ar-es', 'cl', 'co', 'pe', 've',
  'tr vip', 'ca en', 'ca fr',
};

/// How far a channel is from the region (0: an Arab country's feed, 1:
/// unknown, 2: another country's feed) by the prefix of its folded name.
int fixtureRegionRank(String nameNorm) {
  final m = RegExp(r'^\s*([^:|]{1,10}?)\s*[:|]').firstMatch(nameNorm);
  if (m == null) return 1;
  final prefix = m[1]!.trim();
  if (_arabPrefixes.contains(prefix)) return 0;
  if (_foreignPrefixes.contains(prefix)) return 2;
  return 1;
}

const _qualityWords = {
  'sd', 'hd', 'fhd', 'uhd', 'hdr', 'lq', 'hq', 'raw', 'hevc', 'h265', 'vip', //
  '4k', '8k', '50fps', '60fps', '1080p', '720p', '2160p', 'backup',
};

/// The channel [nameNorm] names without its region prefix and quality
/// marks ("SA: beIN SP⚽RTS 1 ᴿᴬᵂ" and "8K: beIN SP⚽RTS 1 SD" are both
/// "bein sports 1"): one of each is listed.
String fixtureChannelBase(String nameNorm) {
  final name = nameNorm
      .replaceFirst(RegExp(r'^\s*[^:|]{1,10}?\s*[:|]'), '')
      .replaceAll('⚽', 'o')
      .replaceAll(RegExp('[^a-z0-9\u0600-\u06FF+ ]'), ' ');
  return name
      .split(' ')
      .where((w) => w.isNotEmpty && !_qualityWords.contains(w))
      .join(' ');
}

/// [nameNorm] as broadcaster names are matched: a ball for the "o" of
/// "SP⚽RTS" (a common way providers write beIN SPORTS) is an "o".
const _matchedName = "replace(replace(c.name_norm, '⚽', 'o'), '⚾', 'o')";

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

    for (final c in await eventChannels(fixture)) {
      add(c);
    }

    final broadcasters = fixture.competition?.broadcasters ?? const [];
    if (includeBroadcasters && broadcasters.isNotEmpty) {
      for (final c in await broadcasterChannels(broadcasters)) {
        add(c);
      }
    }
    final international = fixture.competition?.international ?? const [];
    if (includeBroadcasters && international.isNotEmpty) {
      for (final b in international) {
        for (final c in await broadcasterChannels(
          [b],
          limit: kFixtureInternationalLimit,
          kind: FixtureChannelKind.international,
        )) {
          add(c);
        }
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
        if (a.kind == FixtureChannelKind.broadcaster) {
          final byRegion = fixtureRegionRank(normalizeForSearch(a.channel.name))
              .compareTo(fixtureRegionRank(normalizeForSearch(b.channel.name)));
          if (byRegion != 0) return byRegion;
        }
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
  /// one of [broadcasters], at most [limit]: the Arab countries' feeds
  /// first, then the sources' saved order.
  Future<List<FixtureChannel>> broadcasterChannels(
    List<FixtureBroadcaster> broadcasters, {
    int limit = kFixtureBroadcasterLimit,
    FixtureChannelKind kind = FixtureChannelKind.broadcaster,
  }) async {
    List<String> fold(List<String> words) => [
      for (final word in words)
        if (normalizeForSearch(word).isNotEmpty) normalizeForSearch(word),
    ];
    final variables = <Variable<Object>>[];
    String like(String word) {
      variables.add(Variable.withString('%${escapeLike(word)}%'));
      return "$_matchedName LIKE ?${variables.length} ESCAPE '\\'";
    }

    final ors = <String>[];
    for (final b in broadcasters) {
      final nots = [for (final w in fold(b.exclude)) 'NOT ${like(w)}'];
      for (final pattern in b.patterns) {
        final words = fold(pattern);
        if (words.isEmpty) continue;
        ors.add('(${[for (final w in words) like(w), ...nots].join(' AND ')})');
      }
    }
    if (ors.isEmpty || limit <= 0) return const [];
    // All are read (up to a bound) so the region's own come first.
    variables.add(Variable.withInt(2000));
    final rows = await customSelect(
      'SELECT c.* FROM channels c '
      'JOIN sources s ON s.id = c.source_id '
      'WHERE c.first_gen <= s.generation AND c.is_radio = 0 '
      'AND (${ors.join(' OR ')}) '
      'ORDER BY s.sort_index, s.id, c.num IS NULL, c.num, c.name_norm '
      'LIMIT ?${variables.length}',
      variables: variables,
    ).get();
    final found = [for (final r in rows) channels.map(r.data)];
    if (kind == FixtureChannelKind.broadcaster) {
      // Stable: the saved order stays inside each region.
      final order = {for (final (i, c) in found.indexed) c: i};
      found.sort((a, b) {
        final byRegion = fixtureRegionRank(a.nameNorm)
            .compareTo(fixtureRegionRank(b.nameNorm));
        return byRegion != 0 ? byRegion : order[a]!.compareTo(order[b]!);
      });
    }
    final seen = <String>{};
    final out = <FixtureChannel>[];
    for (final record in found) {
      // Section titles some providers list as channels ("##### beIN #####").
      if (record.name.trimLeft().startsWith('#')) continue;
      // The same feed under several prefixes is listed once; another
      // country's feed of the same name is its own channel.
      final foreign = fixtureRegionRank(record.nameNorm) == 2;
      final prefix = foreign ? record.nameNorm.split(RegExp('[:|]')).first : '';
      if (!seen.add('$prefix|${fixtureChannelBase(record.nameNorm)}')) {
        continue;
      }
      out.add(
        FixtureChannel(
          sourceId: record.sourceId,
          channel: record.toRow(),
          kind: kind,
        ),
      );
      if (out.length >= limit) break;
    }
    return out;
  }

  /// The channels named after [fixture] (both teams in the name): the
  /// event channels providers open for one match.
  Future<List<FixtureChannel>> eventChannels(Fixture fixture) async {
    List<String> names(FixtureTeam team) => {
      for (final n in team.guideNames)
        if (normalizeForSearch(n).replaceAll(' ', '').length >= 4)
          normalizeForSearch(n),
    }.toList();
    final home = names(fixture.home);
    final away = names(fixture.away);
    if (home.isEmpty || away.isEmpty) return const [];
    final variables = <Variable<Object>>[];
    String anyOf(List<String> words) {
      final parts = <String>[];
      for (final w in words) {
        variables.add(Variable.withString('%${escapeLike(w)}%'));
        parts.add("c.name_norm LIKE ?${variables.length} ESCAPE '\\'");
      }
      return '(${parts.join(' OR ')})';
    }

    final where = '${anyOf(home)} AND ${anyOf(away)}';
    variables.add(Variable.withInt(kFixtureEventLimit));
    final rows = await customSelect(
      'SELECT c.* FROM channels c '
      'JOIN sources s ON s.id = c.source_id '
      'WHERE c.first_gen <= s.generation AND c.is_radio = 0 '
      'AND $where '
      'ORDER BY s.sort_index, s.id, c.num IS NULL, c.num, c.name_norm '
      'LIMIT ?${variables.length}',
      variables: variables,
    ).get();
    return [
      for (final r in rows)
        () {
          final record = channels.map(r.data);
          return FixtureChannel(
            sourceId: record.sourceId,
            channel: record.toRow(),
            kind: FixtureChannelKind.confirmed,
          );
        }(),
    ];
  }
}
