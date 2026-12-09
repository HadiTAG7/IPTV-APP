import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart' show immutable, listEquals;

import '../../../epg/epg_models.dart';
import '../../../sources/models.dart';
import '../../text/normalize.dart';
import '../app_db.dart';
import '../daos/query_utils.dart';

/// One hit from [GuideQueries.searchProgrammes].
@immutable
class GuideSearchHit {
  const GuideSearchHit({
    required this.channel,
    required this.programme,
    required this.titleMatch,
  });

  final ChannelRow channel;
  final EpgProgramme programme;

  /// True when the query matched the programme title (ranked ahead of
  /// subtitle/description-only matches).
  final bool titleMatch;
}

/// Reads the guide screens need beyond [EpgDao].
extension GuideQueries on AppDatabase {
  /// Whether some channel of [sourceId] is linked to a guide channel with
  /// stored programmes on an enabled guide source.
  Future<bool> hasGuideData(int sourceId) async =>
      _hasGuideData(sourceId).map(_readHas).getSingle();

  /// [hasGuideData], emitted again after every change to the guide tables
  /// (imports, links, guide sources).
  Stream<bool> watchHasGuideData(int sourceId) =>
      _hasGuideData(sourceId).watchSingle().map(_readHas);

  /// Highest Xtream catch-up archive window (days, clamped 0..7) among the
  /// committed channels of [sourceId].
  Stream<int> watchMaxCatchupDays(int sourceId) =>
      customSelect(
            'SELECT COALESCE(MAX(c.catchup_days), 0) AS d FROM channels c '
            'WHERE c.source_id = ?1 '
            "AND c.catchup_mode = 'xc' AND c.catchup_days > 0 "
            'AND c.first_gen <= (SELECT generation FROM sources WHERE id = ?1)',
            variables: [Variable.withInt(sourceId)],
            readsFrom: {channels, sources},
          )
          .watchSingle()
          .map((r) => r.read<int>('d').clamp(0, kMaxCatchupWindowDays))
          .distinct();

  /// Searches stored programmes of committed, linked channels of [sourceId]
  /// across title, subtitle and description (case-insensitive with Arabic
  /// letter and diacritic folding). Channel `tvg-shift` is applied to times.
  ///
  /// Ordered: on air now, then upcoming (soonest first), then earlier (most
  /// recent first), prioritizing title matches within each group.
  Future<List<GuideSearchHit>> searchProgrammes(
    int sourceId,
    String query, {
    required DateTime now,
    int limit = 80,
  }) async {
    final norm = normalizeForSearch(query);
    if (norm.isEmpty || limit <= 0) return const [];

    final tokens = norm.split(' ');
    bool matchesAll(String text) => tokens.every(text.contains);

    // In ASCII text a decoded line break or folded whitespace can separate
    // words, but cannot change a character inside a word. Unicode text must
    // still reach the normalizer (e.g. Arabic digits, tatweel or case folds).
    final anchor = tokens.reduce((a, b) => a.length >= b.length ? a : b);
    final useAnchor = anchor.codeUnits.every((c) => c < 128);
    String mayMatch(String field) =>
        '(instr(lower($field), ?3) > 0 OR length(CAST($field AS BLOB)) != length($field))';
    final prefilter = useAnchor
        ? "AND (${['p.title', 'p.sub_title', 'p.description'].map(mayMatch).join(' OR ')})"
        : '';

    // Sort only keys in SQLite. The temporary table's rowids follow the
    // SELECT order, so each text batch seeks directly to the next key.
    // The transaction keeps both the guide and channel metadata consistent.
    return transaction(() async {
      await customStatement(
        '''
        CREATE TEMP TABLE guide_search_keys AS
        SELECT m.channel_key, p.epg_source_id, p.xmltv_id, p.start_utc,
               CASE WHEN p.start_utc > ?2 - c.tvg_shift_min * 60 THEN 1
                    WHEN p.stop_utc > ?2 - c.tvg_shift_min * 60 THEN 0
                    ELSE 2 END AS bucket,
               CASE WHEN p.start_utc > ?2 - c.tvg_shift_min * 60
                      THEN p.start_utc + c.tvg_shift_min * 60
                    WHEN p.stop_utc <= ?2 - c.tvg_shift_min * 60
                      THEN -(p.start_utc + c.tvg_shift_min * 60)
                    ELSE 0 END AS time_rank
        FROM channel_epg_map m
        JOIN epg_sources es ON es.id = m.epg_source_id AND es.enabled = 1
        JOIN channels c ON c.source_id = m.source_id AND c."key" = m.channel_key
        JOIN programmes p ON p.epg_source_id = m.epg_source_id AND p.xmltv_id = m.xmltv_id
        WHERE m.source_id = ?1 AND c.first_gen <= (SELECT generation FROM sources WHERE id = ?1)
        $prefilter
        ORDER BY bucket, time_rank
      ''',
        [
          sourceId,
          now.microsecondsSinceEpoch / Duration.microsecondsPerSecond,
          if (useAnchor) anchor,
        ],
      );

      try {
        const joins = '''
        FROM temp.guide_search_keys k
        CROSS JOIN programmes p ON p.epg_source_id = k.epg_source_id
          AND p.xmltv_id = k.xmltv_id AND p.start_utc = k.start_utc
        CROSS JOIN channels c ON c.source_id = ?1 AND c."key" = k.channel_key
      ''';
        const pageSize = 128;
        final best =
            <
              ({
                int id,
                int bucket,
                int time,
                bool title,
                int? num,
                String name,
              })
            >[];
        var cursor = 0;
        while (true) {
          final rows = await customSelect(
            'SELECT k.rowid AS id, k.bucket, k.time_rank, c.num, c.name, '
            'p.title, p.sub_title, p.description $joins '
            'WHERE k.rowid > ?2 ORDER BY k.rowid LIMIT $pageSize',
            variables: [Variable.withInt(sourceId), Variable.withInt(cursor)],
          ).get();
          // Finish the entire cutoff time group. A later title match can
          // outrank a description match, even across a page boundary.
          final cutoff = best.length == limit ? best.last : null;
          var pastCutoff = false;
          for (final r in rows) {
            final bucket = r.read<int>('bucket');
            final time = r.read<int>('time_rank');
            if (cutoff != null &&
                (bucket != cutoff.bucket || time != cutoff.time)) {
              pastCutoff = true;
              break;
            }
            final titleText = normalizeForSearch(
              unescapeGuideText(r.read<String>('title')),
            );
            final title = matchesAll(titleText);
            if (!title) {
              final sub = r.readNullable<String>('sub_title');
              final desc = r.readNullable<String>('description');
              final combined = [
                titleText,
                if (sub != null) normalizeForSearch(unescapeGuideText(sub)),
                if (desc != null) normalizeForSearch(unescapeGuideText(desc)),
              ].join(' ');
              if (!matchesAll(combined)) continue;
            }
            best.add((
              id: r.read<int>('id'),
              bucket: bucket,
              time: time,
              title: title,
              num: r.readNullable<int>('num'),
              name: r.read<String>('name').toLowerCase(),
            ));
          }
          best.sort((a, b) {
            if (a.bucket != b.bucket) return a.bucket.compareTo(b.bucket);
            if (a.time != b.time) return a.time.compareTo(b.time);
            if (a.title != b.title) return a.title ? -1 : 1;
            if (a.num != b.num) {
              if (a.num == null) return 1;
              if (b.num == null) return -1;
              return a.num!.compareTo(b.num!);
            }
            final byName = a.name.compareTo(b.name);
            return byName != 0 ? byName : a.id.compareTo(b.id);
          });
          if (best.length > limit) best.length = limit;
          if (pastCutoff || rows.length < pageSize) break;
          cursor = rows.last.read<int>('id');
        }

        // Read playback metadata and decode display text only for the winners.
        final byId = <int, GuideSearchHit>{};
        for (final part in chunked(best)) {
          final titleHits = {for (final hit in part) hit.id: hit.title};
          final rows = await customSelect(
            'SELECT k.rowid AS id, c.*, p.* $joins '
            'WHERE k.rowid IN (${sqlParams(part.length, 2)})',
            variables: [
              Variable.withInt(sourceId),
              for (final hit in part) Variable.withInt(hit.id),
            ],
          ).get();
          for (final r in rows) {
            final id = r.read<int>('id');
            final channel = channels.map(r.data).toRow();
            final programme = programmes.map(r.data);
            final shift = channel.tvgShiftMin * 60;
            byId[id] = GuideSearchHit(
              channel: channel,
              programme: programme
                  .copyWith(
                    startUtc: programme.startUtc + shift,
                    stopUtc: programme.stopUtc + shift,
                  )
                  .toProgramme(),
              titleMatch: titleHits[id]!,
            );
          }
        }
        return [for (final hit in best) byId[hit.id]!];
      } finally {
        await customStatement('DROP TABLE IF EXISTS temp.guide_search_keys');
      }
    });
  }

  /// Keys of the favourite channels of [sourceId] that are in its
  /// committed catalog, in favourite order (favourites of vanished channels
  /// are left out); emitted again when the list changes.
  Stream<List<String>> watchAvailableFavoriteChannelKeys(int sourceId) =>
      customSelect(
            'SELECT f."key" AS k FROM favorites f '
            'JOIN channels c ON c.source_id = f.source_id AND c."key" = f."key" '
            'WHERE f.source_id = ?1 AND f.kind = ?2 '
            'AND c.first_gen <= (SELECT generation FROM sources WHERE id = ?1) '
            'ORDER BY f.position, f."key"',
            variables: [
              Variable.withInt(sourceId),
              Variable.withString(ContentKind.live.name),
            ],
            readsFrom: {favorites, channels, sources},
          )
          .watch()
          .map((rows) => [for (final r in rows) r.read<String>('k')])
          .distinct(listEquals);

  /// User channel lists of [sourceId] in list order, counting only channels
  /// currently present in the committed catalog (vanished channels excluded).
  Stream<List<ChannelListRow>> watchAvailableChannelLists(int sourceId) =>
      customSelect(
        'SELECT l.id AS id, l.source_id AS source_id, l.name AS name, '
        'l.position AS position, COUNT(c."key") AS n '
        'FROM channel_lists l '
        'LEFT JOIN channel_list_items i ON i.list_id = l.id '
        'LEFT JOIN channels c ON c.source_id = l.source_id '
        'AND c."key" = i."key" '
        'AND c.first_gen <= (SELECT generation FROM sources WHERE id = ?1) '
        'WHERE l.source_id = ?1 '
        'GROUP BY l.id ORDER BY l.position, l.id',
        variables: [Variable.withInt(sourceId)],
        readsFrom: {channelLists, channelListItems, channels, sources},
      ).watch().map(
        (rows) => [
          for (final r in rows)
            ChannelListRow(
              id: r.read<int>('id'),
              sourceId: r.read<int>('source_id'),
              name: r.read<String>('name'),
              position: r.read<int>('position'),
              count: r.read<int>('n'),
            ),
        ],
      );

  /// Keys of the channels in user list [listId] of [sourceId] that are in its
  /// committed catalog, in list order (vanished channels are left out);
  /// emitted again when the list or catalog changes.
  Stream<List<String>> watchAvailableListChannelKeys(
    int sourceId,
    int listId,
  ) =>
      customSelect(
            'SELECT i."key" AS k FROM channel_list_items i '
            'JOIN channels c ON c.source_id = ?1 AND c."key" = i."key" '
            'WHERE i.list_id = ?2 '
            'AND c.first_gen <= (SELECT generation FROM sources WHERE id = ?1) '
            'ORDER BY i.position, i."key"',
            variables: [Variable.withInt(sourceId), Variable.withInt(listId)],
            readsFrom: {channelListItems, channels, sources},
          )
          .watch()
          .map((rows) => [for (final r in rows) r.read<String>('k')])
          .distinct(listEquals);

  Selectable<QueryRow> _hasGuideData(int sourceId) => customSelect(
    'SELECT EXISTS (SELECT 1 FROM channel_epg_map m '
    'JOIN epg_sources es ON es.id = m.epg_source_id AND es.enabled = 1 '
    'JOIN programmes p ON p.epg_source_id = m.epg_source_id '
    'AND p.xmltv_id = m.xmltv_id '
    'WHERE m.source_id = ?1) AS has',
    variables: [Variable.withInt(sourceId)],
    readsFrom: {channelEpgMap, epgSources, programmes},
  );
}

bool _readHas(QueryRow row) => row.read<int>('has') != 0;
