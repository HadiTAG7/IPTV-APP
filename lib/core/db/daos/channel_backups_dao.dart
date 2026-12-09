import 'package:drift/drift.dart';

import '../../../sources/models.dart';
import '../app_db.dart';

/// What [ChannelBackupsDao.repair] did.
class ChannelRepairReport {
  const ChannelRepairReport({this.relinked = 0, this.unmatched = 0});

  static const none = ChannelRepairReport();

  /// Favourites and list entries re-linked to the channel that replaced
  /// theirs.
  final int relinked;

  /// Favourites and list entries whose channel is still missing: no backup
  /// name, no channel with it, or more than one (left as they were).
  final int unmatched;

  bool get isEmpty => relinked == 0 && unmatched == 0;

  @override
  bool operator ==(Object other) =>
      other is ChannelRepairReport &&
      other.relinked == relinked &&
      other.unmatched == unmatched;

  @override
  int get hashCode => Object.hash(relinked, unmatched);

  @override
  String toString() =>
      'ChannelRepairReport(relinked: $relinked, unmatched: $unmatched)';
}

/// A saved channel name: what a kept channel was called while it was in the
/// catalog.
class ChannelBackup {
  const ChannelBackup({
    required this.key,
    required this.name,
    required this.nameNorm,
    this.tvgId,
  });

  final String key;
  final String name;
  final String nameNorm;
  final String? tvgId;
}

/// A committed catalog channel a backup can be matched against.
class _Candidate {
  const _Candidate(this.key, this.nameNorm, this.tvgId);

  final String key;
  final String nameNorm;
  final String? tvgId;
}

/// Backup names of the live channels the user keeps (live favourites and
/// channel list entries), and the safe re-linking of entries whose channel
/// left the catalog.
///
/// Channel keys are stable for one subscription, but a renewed account, a
/// new server or a provider reshuffle can give the same channel a new key;
/// the entries then show as unavailable. [snapshot] saves each kept
/// channel's name and guide ID while it is in the catalog, and [repair]
/// (after a sync) re-links an entry only to the one channel that has its
/// guide ID or, failing that, its name. Nothing is ever deleted: an entry
/// with no match, or more than one, stays as it was.
class ChannelBackupsDao extends DatabaseAccessor<AppDatabase> {
  ChannelBackupsDao(super.attachedDatabase);

  /// (source_id, key) of every kept live channel.
  static const _keptSql =
      'SELECT f.source_id AS source_id, f."key" AS "key" FROM favorites f '
      "WHERE f.kind = 'live' "
      'UNION SELECT l.source_id, i."key" FROM channel_list_items i '
      'JOIN channel_lists l ON l.id = i.list_id';

  static const _insertFromCatalog =
      'INSERT OR REPLACE INTO channel_backups '
      '(source_id, "key", name, name_norm, tvg_id, saved_at) '
      'SELECT c.source_id, c."key", c.name, c.name_norm, c.tvg_id, ?1 '
      'FROM channels c JOIN sources s ON s.id = c.source_id '
      'WHERE c.first_gen <= s.generation '
      'AND (c.source_id, c."key") IN ($_keptSql)';

  /// Saves the names of every source's kept channels from the committed
  /// catalog; `?1` is the time. Used by the v2 → v3 migration.
  static const backfillSql = _insertFromCatalog;

  /// Saves (or refreshes) the backup names of [sourceId]'s kept channels
  /// that are in its committed catalog, and drops backups of channels no
  /// longer kept. Run while the catalog still has them: before a sync
  /// replaces it.
  Future<void> snapshot(int sourceId) => transaction(() async {
    await customStatement('$_insertFromCatalog AND c.source_id = ?2', [
      toEpochSec(db.clock.now()),
      sourceId,
    ]);
    await customStatement(
      'DELETE FROM channel_backups WHERE source_id = ?1 '
      'AND "key" NOT IN (SELECT "key" FROM ($_keptSql) WHERE source_id = ?1)',
      [sourceId],
    );
    notifyUpdates({TableUpdate.onTable(db.channelBackups)});
  });

  /// The backup of channel [key] of [sourceId], or null.
  Future<ChannelBackup?> backupOf(int sourceId, String key) async {
    final row =
        await (select(db.channelBackups)
              ..where((b) => b.sourceId.equals(sourceId) & b.key.equals(key)))
            .getSingleOrNull();
    return row == null ? null : _toBackup(row);
  }

  /// Backups of [keys] of [sourceId], by key.
  Future<Map<String, ChannelBackup>> backupsOf(
    int sourceId,
    Iterable<String> keys,
  ) async {
    final result = <String, ChannelBackup>{};
    for (final chunk in _chunks(keys.toSet().toList())) {
      final rows = await (select(
        db.channelBackups,
      )..where((b) => b.sourceId.equals(sourceId) & b.key.isIn(chunk))).get();
      for (final r in rows) {
        result[r.key] = _toBackup(r);
      }
    }
    return result;
  }

  /// Saves [backups] for [sourceId], keeping a backup it already has (its
  /// own catalog knows better). Used when kept channels move to another
  /// source.
  Future<void> addBackups(int sourceId, Iterable<ChannelBackup> backups) =>
      batch((b) {
        final now = toEpochSec(db.clock.now());
        for (final backup in backups) {
          b.insert(
            db.channelBackups,
            ChannelBackupsCompanion.insert(
              sourceId: sourceId,
              key: backup.key,
              name: backup.name,
              nameNorm: backup.nameNorm,
              tvgId: Value(backup.tvgId),
              savedAt: now,
            ),
            mode: InsertMode.insertOrIgnore,
          );
        }
      });

  /// Every backup, by source and key: what account sync sends along with
  /// the kept entries.
  Future<Map<int, Map<String, ChannelBackup>>> all() async {
    final result = <int, Map<String, ChannelBackup>>{};
    for (final r in await select(db.channelBackups).get()) {
      (result[r.sourceId] ??= {})[r.key] = _toBackup(r);
    }
    return result;
  }

  /// Saves [backups] for [sourceId], replacing those it has: received with
  /// an entry from the account, they stay as the account holds them until
  /// [snapshot] finds the channel in the catalog here.
  Future<void> putBackups(int sourceId, Iterable<ChannelBackup> backups) =>
      batch((b) {
        final now = toEpochSec(db.clock.now());
        for (final backup in backups) {
          b.insert(
            db.channelBackups,
            ChannelBackupsCompanion.insert(
              sourceId: sourceId,
              key: backup.key,
              name: backup.name,
              nameNorm: backup.nameNorm,
              tvgId: Value(backup.tvgId),
              savedAt: now,
            ),
            mode: InsertMode.insertOrReplace,
          );
        }
      });

  /// Keys among [keys] that are in [sourceId]'s committed catalog.
  Future<Set<String>> presentKeys(int sourceId, Iterable<String> keys) async {
    final found = <String>{};
    for (final chunk in _chunks(keys.toSet().toList())) {
      final rows = await customSelect(
        'SELECT c."key" AS k FROM channels c '
        'JOIN sources s ON s.id = c.source_id '
        'WHERE c.source_id = ?1 AND c.first_gen <= s.generation '
        'AND c."key" IN (${_marks(chunk.length, from: 2)})',
        variables: [
          Variable.withInt(sourceId),
          for (final k in chunk) Variable.withString(k),
        ],
        readsFrom: {db.channels, db.sources},
      ).get();
      found.addAll(rows.map((r) => r.read<String>('k')));
    }
    return found;
  }

  /// The one committed channel of [sourceId] each backup stands for, by
  /// backup key; backups with no such channel, or more than one, are left
  /// out.
  ///
  /// A non-empty guide ID decides first (narrowed by name when several
  /// channels share it); without a guide ID match, the normalised name must
  /// match exactly one channel. Two backups that would land on the same
  /// channel are both left out: which one it replaced is not known.
  Future<Map<String, String>> resolve(
    int sourceId,
    Iterable<ChannelBackup> backups,
  ) async {
    final list = backups.toList();
    if (list.isEmpty) return const {};
    final tvgIds = {for (final b in list) ?_tvg(b.tvgId)};
    final names = {for (final b in list) b.nameNorm};
    final byTvg = <String, List<_Candidate>>{};
    final byName = <String, List<_Candidate>>{};
    final seen = <String>{};
    void add(_Candidate c) {
      if (!seen.add(c.key)) return;
      if (_tvg(c.tvgId) case final id?) (byTvg[id] ??= []).add(c);
      (byName[c.nameNorm] ??= []).add(c);
    }

    Future<void> load(String column, Set<String> values) async {
      for (final chunk in _chunks(values.toList())) {
        final rows = await customSelect(
          'SELECT c."key" AS k, c.name_norm AS n, c.tvg_id AS t '
          'FROM channels c JOIN sources s ON s.id = c.source_id '
          'WHERE c.source_id = ?1 AND c.first_gen <= s.generation '
          'AND c.$column IN (${_marks(chunk.length, from: 2)})',
          variables: [
            Variable.withInt(sourceId),
            for (final v in chunk) Variable.withString(v),
          ],
          readsFrom: {db.channels, db.sources},
        ).get();
        for (final r in rows) {
          add(
            _Candidate(
              r.read<String>('k'),
              r.read<String>('n'),
              r.readNullable<String>('t'),
            ),
          );
        }
      }
    }

    await load('tvg_id', tvgIds);
    await load('name_norm', names);

    final picked = <String, String>{};
    for (final b in list) {
      final tvg = _tvg(b.tvgId);
      final sameTvg = tvg == null ? const <_Candidate>[] : byTvg[tvg] ?? [];
      final List<_Candidate> matches;
      if (sameTvg.isNotEmpty) {
        matches = sameTvg.length == 1
            ? sameTvg
            : [
                for (final c in sameTvg)
                  if (c.nameNorm == b.nameNorm) c,
              ];
      } else {
        matches = byName[b.nameNorm] ?? const [];
      }
      if (matches.length == 1) {
        picked[b.key] = matches.single.key;
      }
    }
    // Two missing channels landing on one: ambiguous, keep both as they are.
    final counts = <String, int>{};
    for (final target in picked.values) {
      counts[target] = (counts[target] ?? 0) + 1;
    }
    picked.removeWhere((_, target) => counts[target]! > 1);
    return picked;
  }

  /// Re-links [sourceId]'s favourites and list entries whose channel left
  /// the committed catalog to the channel that replaced it (see [resolve]),
  /// keeping their positions and dates. The channel's player preferences
  /// and recent-watch entry move along when the new channel has none.
  ///
  /// An entry is left as it was when its channel has no backup name, no
  /// single match, or the list (or the favourites) already holds the
  /// match. Does nothing while the source has no live channels at all (a
  /// failed or blank sync).
  Future<ChannelRepairReport> repair(int sourceId) => transaction(() async {
    final missingItems = await customSelect(
      'SELECT i.list_id AS list_id, i."key" AS k FROM channel_list_items i '
      'JOIN channel_lists l ON l.id = i.list_id '
      'WHERE l.source_id = ?1 AND NOT EXISTS (SELECT 1 FROM channels c '
      'JOIN sources s ON s.id = c.source_id WHERE c.source_id = ?1 '
      'AND c."key" = i."key" AND c.first_gen <= s.generation)',
      variables: [Variable.withInt(sourceId)],
      readsFrom: {db.channelListItems, db.channelLists, db.channels},
    ).get();
    final missingFavorites = await customSelect(
      'SELECT f."key" AS k FROM favorites f '
      "WHERE f.source_id = ?1 AND f.kind = 'live' AND NOT EXISTS ("
      'SELECT 1 FROM channels c JOIN sources s ON s.id = c.source_id '
      'WHERE c.source_id = ?1 AND c."key" = f."key" '
      'AND c.first_gen <= s.generation)',
      variables: [Variable.withInt(sourceId)],
      readsFrom: {db.favorites, db.channels},
    ).get();
    final total = missingItems.length + missingFavorites.length;
    if (total == 0) return ChannelRepairReport.none;
    if (await db.catalogDao.totalCount(sourceId, ContentKind.live) == 0) {
      return ChannelRepairReport(unmatched: total);
    }

    final missingKeys = {
      for (final r in missingItems) r.read<String>('k'),
      for (final r in missingFavorites) r.read<String>('k'),
    };
    final backups = await backupsOf(sourceId, missingKeys);
    final targets = await resolve(sourceId, backups.values);
    if (targets.isEmpty) return ChannelRepairReport(unmatched: total);

    var relinked = 0;
    final moved = <String, String>{};
    for (final r in missingItems) {
      final listId = r.read<int>('list_id');
      final key = r.read<String>('k');
      final target = targets[key];
      if (target == null) continue;
      final n = await customUpdate(
        'UPDATE OR IGNORE channel_list_items SET "key" = ?3 '
        'WHERE list_id = ?1 AND "key" = ?2',
        variables: [
          Variable.withInt(listId),
          Variable.withString(key),
          Variable.withString(target),
        ],
        updates: {db.channelListItems},
      );
      if (n > 0) moved[key] = target;
      relinked += n;
    }
    for (final r in missingFavorites) {
      final key = r.read<String>('k');
      final target = targets[key];
      if (target == null) continue;
      final n = await customUpdate(
        'UPDATE OR IGNORE favorites SET "key" = ?3 WHERE source_id = ?1 '
        "AND kind = 'live' AND \"key\" = ?2",
        variables: [
          Variable.withInt(sourceId),
          Variable.withString(key),
          Variable.withString(target),
        ],
        updates: {db.favorites},
      );
      if (n > 0) moved[key] = target;
      relinked += n;
    }
    for (final MapEntry(key: from, value: to) in moved.entries) {
      for (final (table, column) in [
        ('channel_prefs', 'channel_key'),
        ('recent_channels', '"key"'),
      ]) {
        await customUpdate(
          'UPDATE OR IGNORE $table SET $column = ?3 '
          'WHERE source_id = ?1 AND $column = ?2',
          variables: [
            Variable.withInt(sourceId),
            Variable.withString(from),
            Variable.withString(to),
          ],
          updates: {
            table == 'channel_prefs' ? db.channelPrefs : db.recentChannels,
          },
        );
      }
    }
    if (moved.isNotEmpty) await snapshot(sourceId);
    return ChannelRepairReport(relinked: relinked, unmatched: total - relinked);
  });

  static ChannelBackup _toBackup(ChannelBackupRecord r) => ChannelBackup(
    key: r.key,
    name: r.name,
    nameNorm: r.nameNorm,
    tvgId: r.tvgId,
  );

  static String? _tvg(String? id) {
    final t = id?.trim();
    return t == null || t.isEmpty ? null : t;
  }

  static String _marks(int n, {required int from}) =>
      [for (var i = 0; i < n; i++) '?${from + i}'].join(', ');

  static Iterable<List<T>> _chunks<T>(List<T> items, [int size = 500]) sync* {
    for (var i = 0; i < items.length; i += size) {
      yield items.sublist(i, i + size > items.length ? items.length : i + size);
    }
  }
}
