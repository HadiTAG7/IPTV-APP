import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart';

import '../core/db/app_db.dart';
import '../core/time/clock.dart';
import 'models.dart';
import 'source_repository.dart';

/// What makes two saved sources the same subscription or playlist, or null
/// when a source can never be a duplicate.
///
/// * Xtream: the server (see [normalizeSourceUrlForMatch]) and the exact username.
///   The password is left out: a renewal may have changed it on one copy
///   only, and the copy that is kept keeps its own.
/// * M3U link: the address, query included.
/// * Playlist file: never (two files may differ in content).
String? sourceIdentity(SourceConfig config) => switch (config.kind) {
  SourceKind.xtream => switch (config.username) {
    final user? when user.trim().isNotEmpty =>
      'xtream ${normalizeSourceUrlForMatch(config.url)} $user',
    _ => null,
  },
  SourceKind.m3uUrl => 'm3u ${normalizeSourceUrlForMatch(config.url)}',
  SourceKind.m3uFile => null,
};

/// Saved sources that are the same subscription or playlist: [keep] stays,
/// [others] are merged into it and removed.
class DuplicateSourceGroup {
  const DuplicateSourceGroup({required this.keep, required this.others});

  final SourceRow keep;
  final List<SourceRow> others;

  List<SourceRow> get all => [keep, ...others];
}

/// Groups [sources] (with their full configurations) by [sourceIdentity];
/// groups of one are left out. Each group keeps, in this order of
/// preference, the source whose account is usable (not expired, banned or
/// disabled), the active one ([activeId]), one with a catalog, the most
/// recently imported one, then the first in the list.
List<DuplicateSourceGroup> findDuplicateSources(
  List<(SourceRow, SourceConfig)> sources, {
  int? activeId,
  DateTime? now,
}) {
  final byIdentity = <String, List<SourceRow>>{};
  for (final (row, config) in sources) {
    final identity = sourceIdentity(config);
    if (identity == null) continue;
    (byIdentity[identity] ??= []).add(row);
  }
  final at = now ?? DateTime.now();
  bool usable(SourceRow r) => switch (r.accountStatus) {
    AccountStatus.expired ||
    AccountStatus.banned ||
    AccountStatus.disabled => false,
    AccountStatus.active ||
    AccountStatus.unknown => r.expiresAt == null || r.expiresAt!.isAfter(at),
  };
  int rank(SourceRow a, SourceRow b) {
    int flag(bool Function(SourceRow) f) => (f(a) ? 0 : 1) - (f(b) ? 0 : 1);
    final byFlags = [
      flag(usable),
      flag((r) => r.id == activeId),
      flag((r) => r.hasCatalog),
    ].firstWhere((c) => c != 0, orElse: () => 0);
    if (byFlags != 0) return byFlags;
    final sa = a.lastSyncAt, sb = b.lastSyncAt;
    if (sa != sb) {
      if (sa == null) return 1;
      if (sb == null) return -1;
      return sb.compareTo(sa);
    }
    final bySort = a.sortIndex.compareTo(b.sortIndex);
    return bySort != 0 ? bySort : a.id.compareTo(b.id);
  }

  final groups = <DuplicateSourceGroup>[];
  for (final rows in byIdentity.values) {
    if (rows.length < 2) continue;
    final sorted = [...rows]..sort(rank);
    groups.add(
      DuplicateSourceGroup(keep: sorted.first, others: sorted.sublist(1)),
    );
  }
  return groups;
}

/// What [transferUserData] moved.
class UserDataTransferReport {
  const UserDataTransferReport({
    this.lists = 0,
    this.listEntries = 0,
    this.favorites = 0,
    this.relinked = 0,
    this.unmatched = 0,
  });

  /// Lists created on the target (a list whose name the target already had
  /// was merged into that one instead).
  final int lists;

  /// Channels added to the target's lists.
  final int listEntries;

  /// Favourites added to the target.
  final int favorites;

  /// Live channels moved under the target's key for the same channel (see
  /// `ChannelBackupsDao.resolve`).
  final int relinked;

  /// Live channels moved under their old key because the target's catalog
  /// has no single match for them; shown as unavailable until a later
  /// sync re-links them.
  final int unmatched;

  UserDataTransferReport operator +(UserDataTransferReport o) =>
      UserDataTransferReport(
        lists: lists + o.lists,
        listEntries: listEntries + o.listEntries,
        favorites: favorites + o.favorites,
        relinked: relinked + o.relinked,
        unmatched: unmatched + o.unmatched,
      );

  @override
  String toString() =>
      'UserDataTransferReport(lists: $lists, entries: $listEntries, '
      'favorites: $favorites, relinked: $relinked, unmatched: $unmatched)';
}

/// Copies live channel lists and favorites in one transaction. Cross-source
/// transfers use guide IDs and names to match channels. Unresolved entries
/// retain a backup under a separate key and can be repaired on a later sync.
/// When merging copies of the same subscription, catalog keys also identify
/// VOD favorites, watch history, player preferences and hidden categories.
Future<UserDataTransferReport> transferUserData(
  AppDatabase db,
  int from,
  int to, {
  bool sameSubscription = false,
}) {
  if (from == to) throw ArgumentError('A source cannot move into itself');
  final backupsDao = db.channelBackupsDao;
  return db.transaction(() async {
    if (await db.sourcesDao.byId(from) == null ||
        await db.sourcesDao.byId(to) == null) {
      throw StateError('Unknown source');
    }
    await backupsDao.snapshot(from);
    await backupsDao.snapshot(to);

    // Live keys of `from` the user keeps, mapped to `to`'s keys.
    final listsFrom = await db.channelListsDao.lists(from);
    final itemsFrom = <int, List<ChannelListItemRecord>>{
      for (final l in listsFrom)
        l.id:
            await (db.select(db.channelListItems)
                  ..where((i) => i.listId.equals(l.id))
                  ..orderBy([
                    (i) => OrderingTerm.asc(i.position),
                    (i) => OrderingTerm.asc(i.key),
                  ]))
                .get(),
    };
    final favoritesFrom =
        await (db.select(db.favorites)
              ..where((f) => f.sourceId.equals(from))
              ..orderBy([
                (f) => OrderingTerm.asc(f.kind),
                (f) => OrderingTerm.asc(f.position),
                (f) => OrderingTerm.asc(f.key),
              ]))
            .get();
    final liveKeys = {
      for (final items in itemsFrom.values) ...items.map((i) => i.key),
      for (final f in favoritesFrom)
        if (f.kind == ContentKind.live) f.key,
    };
    final backups = await backupsDao.backupsOf(from, liveKeys);
    // Stream IDs belong to a provider. In another catalog the identical ID
    // can play a completely different channel, now or after a future import.
    final present = sameSubscription
        ? await backupsDao.presentKeys(to, liveKeys)
        : <String>{};
    final missing = liveKeys.difference(present);
    final mapped = {
      ...await backupsDao.resolve(to, [
        for (final key in missing) ?backups[key],
      ]),
    };
    final relinked = mapped.entries.where((e) => e.key != e.value).length;
    final unmatched = missing.length - mapped.length;
    final destinationBackups = <ChannelBackup>[];
    for (final key in missing) {
      final targetKey = mapped[key] ??= sameSubscription
          ? key
          : 'unmatched:${sha256.convert(utf8.encode('$from:$key'))}';
      final backup = backups[key];
      if (backup != null) {
        destinationBackups.add(
          ChannelBackup(
            key: targetKey,
            name: backup.name,
            nameNorm: backup.nameNorm,
            tvgId: backup.tvgId,
          ),
        );
      }
    }
    await backupsDao.addBackups(to, destinationBackups);
    String live(String key) => mapped[key] ?? key;

    // Channel lists.
    var lists = 0, entries = 0;
    final listsTo = await db.channelListsDao.lists(to);
    var nextListPosition = listsTo.isEmpty ? 0 : listsTo.last.position + 1;
    final byName = {for (final l in listsTo) l.name.toLowerCase(): l.id};
    for (final list in listsFrom) {
      var target = byName[list.name.toLowerCase()];
      if (target == null) {
        final record = await db.channelListsDao.listById(list.id);
        target = await db
            .into(db.channelLists)
            .insert(
              ChannelListsCompanion.insert(
                sourceId: to,
                name: list.name,
                position: nextListPosition++,
                createdAt: record?.createdAt ?? toEpochSec(db.clock.now()),
              ),
            );
        byName[list.name.toLowerCase()] = target;
        lists++;
      }
      final have = (await db.channelListsDao.channelKeys(target)).toSet();
      var position = have.length;
      for (final item in itemsFrom[list.id]!) {
        final key = live(item.key);
        if (!have.add(key)) continue;
        await db
            .into(db.channelListItems)
            .insert(
              ChannelListItemsCompanion.insert(
                listId: target,
                key: key,
                position: position++,
                addedAt: item.addedAt,
              ),
            );
        entries++;
      }
    }

    // Favourites, per kind, after the target's own.
    var favorites = 0;
    final kinds = sameSubscription ? ContentKind.values : [ContentKind.live];
    for (final kind in kinds) {
      final have = (await db.favoritesDao.favoriteKeys(to, kind)).toSet();
      var position = await _nextFavoritePosition(db, to, kind);
      for (final f in favoritesFrom.where((f) => f.kind == kind)) {
        final key = kind == ContentKind.live ? live(f.key) : f.key;
        if (!have.add(key)) continue;
        await db
            .into(db.favorites)
            .insert(
              FavoritesCompanion.insert(
                sourceId: to,
                kind: kind,
                key: key,
                addedAt: f.addedAt,
                position: position++,
              ),
            );
        favorites++;
      }
    }

    final result = UserDataTransferReport(
      lists: lists,
      listEntries: entries,
      favorites: favorites,
      relinked: relinked,
      unmatched: unmatched,
    );
    if (!sameSubscription) {
      await backupsDao.snapshot(to);
      return result;
    }

    // Watch progress: the newer of two copies wins.
    await db.customStatement(
      'INSERT INTO watch_progress (source_id, kind, "key", series_key, '
      'position_ms, duration_ms, updated_at, finished) '
      'SELECT ?2, kind, "key", series_key, position_ms, duration_ms, '
      'updated_at, finished FROM watch_progress WHERE source_id = ?1 '
      'ON CONFLICT (source_id, kind, "key") DO UPDATE SET '
      'series_key = excluded.series_key, position_ms = excluded.position_ms, '
      'duration_ms = excluded.duration_ms, updated_at = excluded.updated_at, '
      'finished = excluded.finished '
      'WHERE excluded.updated_at > watch_progress.updated_at',
      [from, to],
    );

    // Recent channels and player preferences, under the mapped keys.
    final recents = await (db.select(
      db.recentChannels,
    )..where((r) => r.sourceId.equals(from))).get();
    for (final r in recents) {
      await db.customStatement(
        'INSERT INTO recent_channels (source_id, "key", last_watched_at) '
        'VALUES (?1, ?2, ?3) ON CONFLICT (source_id, "key") DO UPDATE SET '
        'last_watched_at = MAX(last_watched_at, excluded.last_watched_at)',
        [to, live(r.key), r.lastWatchedAt],
      );
    }
    final prefs = await (db.select(
      db.channelPrefs,
    )..where((p) => p.sourceId.equals(from))).get();
    for (final p in prefs) {
      await db
          .into(db.channelPrefs)
          .insert(
            p.copyWith(sourceId: to, channelKey: live(p.channelKey)),
            mode: InsertMode.insertOrIgnore,
          );
    }

    await db.customStatement(
      'UPDATE categories SET hidden = 1 WHERE source_id = ?2 AND '
      '(kind, "key") IN (SELECT kind, "key" FROM categories '
      'WHERE source_id = ?1 AND hidden = 1)',
      [from, to],
    );

    await backupsDao.snapshot(to);
    db.notifyUpdates({
      TableUpdate.onTable(db.channelLists),
      TableUpdate.onTable(db.channelListItems),
      TableUpdate.onTable(db.favorites),
      TableUpdate.onTable(db.watchProgress),
      TableUpdate.onTable(db.recentChannels),
      TableUpdate.onTable(db.categories),
    });
    return result;
  });
}

Future<int> _nextFavoritePosition(
  AppDatabase db,
  int sourceId,
  ContentKind kind,
) async {
  final max = db.favorites.position.max();
  final last =
      await (db.selectOnly(db.favorites)
            ..addColumns([max])
            ..where(
              db.favorites.sourceId.equals(sourceId) &
                  db.favorites.kind.equalsValue(kind),
            ))
          .map((r) => r.read(max))
          .getSingle();
  return (last ?? -1) + 1;
}

/// Finds and merges duplicate sources, and moves the user's lists from an
/// old subscription to a renewed one.
class SourceConsolidator {
  SourceConsolidator(this._db, this._repo, {this._clock = const SystemClock()});

  final AppDatabase _db;
  final SourceRepository _repo;
  final Clock _clock;

  /// The saved sources that are the same subscription or playlist (see
  /// [findDuplicateSources]).
  Future<List<DuplicateSourceGroup>> findDuplicates() async {
    final rows = await _repo.list();
    final configs = <(SourceRow, SourceConfig)>[];
    for (final row in rows) {
      try {
        configs.add((row, await _repo.configFor(row.id)));
      } on StateError {
        // Deleted meanwhile.
      }
    }
    return findDuplicateSources(
      configs,
      activeId: await _db.sourcesDao.activeSourceId(),
      now: _clock.now(),
    );
  }

  /// Moves the lists, favourites and history of every other source of
  /// [group] into its kept source, makes the kept one active when one of
  /// the others was, then deletes the others.
  ///
  /// The group is checked again first: a source that is gone, or no longer
  /// the same subscription, is left alone. Each source is deleted only
  /// after its data was copied, so a failure never loses anything.
  Future<UserDataTransferReport> merge(DuplicateSourceGroup group) async {
    final keep = group.keep.id;
    final keepConfig = await _repo.configFor(keep);
    final identity = sourceIdentity(keepConfig);
    if (identity == null) return const UserDataTransferReport();
    var report = const UserDataTransferReport();
    for (final other in group.others) {
      if (other.id == keep) continue;
      await _repo.deleteIf(other.id, () async {
        if (await _repo.byId(keep) == null ||
            sourceIdentity(await _repo.configFor(keep)) != identity ||
            sourceIdentity(await _repo.configFor(other.id)) != identity) {
          return false;
        }
        report += await transferUserData(
          _db,
          other.id,
          keep,
          sameSubscription: true,
        );
        if (await _db.sourcesDao.activeSourceId() == other.id) {
          await _db.sourcesDao.setActive(keep);
        }
        return true;
      });
    }
    return report;
  }

  /// Copies the channel lists and live favourites of [from] (an expired or
  /// replaced subscription) to [to]. [from] is left as it was, for the
  /// user to delete when they no longer need it.
  Future<UserDataTransferReport> moveUserData(int from, int to) =>
      transferUserData(_db, from, to);
}
