import 'package:drift/drift.dart';

import '../core/db/app_db.dart';
import '../core/text/normalize.dart';

/// A suggestion, never an automatic assertion that two feeds are identical.
class ChannelAlternative {
  const ChannelAlternative({
    required this.sourceId,
    required this.sourceName,
    required this.key,
    required this.name,
  });
  final int sourceId;
  final String sourceName;
  final String key;
  final String name;
}

final _quality = RegExp(
  r'(?<![a-z0-9])(uhd|fhd|hd|sd|hevc|h265|h264|4k|8k|1080p?|720p?|576p?|480p?|50fps|60fps|backup|vip)(?![a-z0-9])',
);
final _punctuation = RegExp(r'[^a-z0-9\u0600-\u06ff]+');

/// Unlike guide matching, keeps bracketed numbers and language/country tags.
/// "Sports (2) HD" must never silently become "Sports 1".
String alternativeChannelName(String name) =>
    normalizeForSearch(name)
        .replaceAll(_quality, ' ')
        .replaceAll(_punctuation, ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();

bool isChannelAlternative({
  required String originalName,
  required String candidateName,
  String? originalGuideId,
  String? candidateGuideId,
}) {
  final a = alternativeChannelName(originalName);
  final b = alternativeChannelName(candidateName);
  if (a.isEmpty || b.isEmpty) return false;
  String numbers(String value) =>
      RegExp(r'\d+').allMatches(value).map((m) => m.group(0)).join('|');
  if (numbers(a) != numbers(b)) return false;
  final guide = originalGuideId?.trim();
  return a == b ||
      (guide != null && guide.isNotEmpty && guide == candidateGuideId?.trim());
}

/// Reads only committed catalogue metadata in bounded pages. Never exposes URLs.
Future<List<ChannelAlternative>> findChannelAlternatives(
  AppDatabase db, {
  required int sourceId,
  required ChannelRow channel,
  int limit = 50,
}) async {
  if (limit <= 0) return [];
  final found = <ChannelAlternative>[];
  var offset = 0;
  const pageSize = 500;
  while (found.length < limit) {
    final rows = await db
        .customSelect(
          'SELECT c.source_id AS sid, s.name AS source_name, c."key" AS k, '
          'c.name AS n, c.tvg_id AS guide FROM channels c '
          'JOIN sources s ON s.id = c.source_id '
          'WHERE c.first_gen <= s.generation '
          'ORDER BY CASE WHEN c.source_id = ?1 THEN 0 ELSE 1 END, '
          's.sort_index, c.source_id, c."key" LIMIT ?2 OFFSET ?3',
          variables: [
            Variable.withInt(sourceId),
            Variable.withInt(pageSize),
            Variable.withInt(offset),
          ],
          readsFrom: {db.channels, db.sources},
        )
        .get();
    for (final row in rows) {
      final id = row.read<int>('sid');
      final key = row.read<String>('k');
      if (id == sourceId && key == channel.key) continue;
      final name = row.read<String>('n');
      if (!isChannelAlternative(
        originalName: channel.name,
        candidateName: name,
        originalGuideId: channel.tvgId,
        candidateGuideId: row.readNullable<String>('guide'),
      )) {
        continue;
      }
      found.add(
        ChannelAlternative(
          sourceId: id,
          sourceName: row.read<String>('source_name'),
          key: key,
          name: name,
        ),
      );
      if (found.length == limit) break;
    }
    if (rows.length < pageSize) break;
    offset += pageSize;
  }
  return found;
}
