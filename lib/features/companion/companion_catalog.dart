import 'package:drift/drift.dart';

import '../../core/db/app_db.dart';
import '../../player/ui/play_request.dart';
import '../../sources/models.dart';
import '../../sources/source_repository.dart';
import '../live/channel_source.dart';
import '../live/live_models.dart';
import 'companion_protocol.dart';

/// Only safe display metadata and short-lived opaque handles reach the phone.
/// Even a playlist whose item key is its URL never puts that key on the wire.
class CompanionCatalog {
  CompanionCatalog(this.db, this.sources);
  final AppDatabase db;
  final SourceRepository sources;
  final _handles = <String, PlayRequest>{};
  void clear() => _handles.clear();

  Future<List<Map<String, Object?>>> sourceList() async => [
    for (final source in (await sources.list()).take(100))
      {'id': source.id, 'label': source.name},
  ];

  Future<List<Map<String, Object?>>> lists(int source) async {
    await _requireSource(source);
    return [
      {'id': 'all'},
      {'id': 'fav'},
      {'id': 'recent'},
      for (final list in (await db.channelListsDao.lists(source)).take(500))
        {'id': 'list:${list.id}', 'label': list.name},
      for (final category in (await db.catalogDao.categories(
        source,
        ContentKind.live,
      )).take(500))
        {'id': 'cat:${category.key}', 'label': category.name},
    ];
  }

  Future<Map<String, Object?>> channels(
    int source,
    String listId,
    String query,
    int offset,
  ) async {
    await _requireSource(source);
    final list = LiveList.fromId(listId);
    if (list == null || offset < 0 || offset > 1000000 || query.length > 100) {
      throw const CompanionException('invalid');
    }
    if (list.listId case final id?) {
      if ((await db.channelListsDao.listById(id))?.sourceId != source) {
        throw const CompanionException('invalid');
      }
    }
    final input = channelSourceFor(db, source, list);
    final rows = <ChannelRow>[];
    bool more;
    if (query.trim().isNotEmpty) {
      // Search is deliberately global to the selected subscription.
      final result = await db.catalogDao.search(
        source,
        query,
        kinds: {ContentKind.live},
        limitPerKind: 200,
      );
      rows.addAll(result.channels.skip(offset).take(50));
      more = result.channels.length > offset + 50;
    } else {
      final count = await input.count();
      rows.addAll(
        (await input.page(
          offset,
          50,
        )).map((e) => e.row).whereType<ChannelRow>(),
      );
      more = count > offset + 50;
    }
    // A small LRU-like bound; keep earlier pages usable for a few requests.
    while (_handles.length > 1000) {
      _handles.remove(_handles.keys.first);
    }
    return {
      'channels': [
        for (final row in rows)
          {
            'name': row.name,
            'handle': _remember(
              query.trim().isEmpty
                  ? await input.requestFor(row)
                  : PlayRequest(sourceId: source, item: row.toPlayable()),
            ),
          },
      ],
      'more': more,
    };
  }

  /// Moves one user-created list, only against the exact order the phone saw.
  /// Validation and write share a transaction so a concurrent sync/local edit
  /// cannot be silently overwritten. Categories/virtual lists are not moved.
  Future<List<Map<String, Object?>>> moveList(
    int source,
    int id,
    int direction,
    List<int> expected,
  ) async {
    if ((direction != -1 && direction != 1) ||
        expected.isEmpty ||
        expected.length > 500 ||
        expected.toSet().length != expected.length) {
      throw const CompanionException('invalid');
    }
    await db.transaction(() async {
      await _requireSource(source);
      final current = [
        for (final row in await db.channelListsDao.lists(source)) row.id,
      ];
      if (current.length != expected.length ||
          current.indexed.any((entry) => expected[entry.$1] != entry.$2)) {
        throw const CompanionException('staleOrder');
      }
      final index = current.indexOf(id);
      if (index < 0) throw const CompanionException('invalid');
      final target = index + direction;
      if (target < 0 || target >= current.length) return;
      current[index] = current[target];
      current[target] = id;
      await db.channelListsDao.reorderLists(source, current);
    });
    return lists(source);
  }

  String _remember(PlayRequest request) {
    final handle = companionNonce();
    _handles[handle] = request;
    return handle;
  }

  PlayRequest requestFor(String handle) =>
      _handles[handle] ?? (throw const CompanionException('expired'));
  Future<void> _requireSource(int id) async {
    if (await sources.byId(id) == null) {
      throw const CompanionException('missingSource');
    }
  }

  Future<Map<String, String>> _sourceIds() async {
    final value = await db.settingsDao.getJson('account_sync_ids_v1');
    if (value is! Map) throw const CompanionException('syncRequired');
    return Map<String, String>.from(value);
  }

  Future<CompanionHandoff> describe(
    PlayRequest request,
    Duration position,
  ) async {
    if (request.isCatchup) throw const CompanionException('catchupUnsupported');
    final source = (await _sourceIds())['source:${request.sourceId}'];
    if (source == null) throw const CompanionException('syncRequired');
    String? series = request.seriesKey;
    if (request.kind == PlayableKind.episode && series == null) {
      series = (await db.catalogDao.episodeByKey(
        request.sourceId,
        request.item.key,
      ))?.seriesKey;
    }
    return CompanionHandoff.fromJson({
      'source': source,
      'item': companionItemId(request.item.key),
      'kind': request.kind.name,
      'positionMs': request.isLive ? 0 : position.inMilliseconds,
      if (series != null) 'series': companionItemId(series),
    });
  }

  Future<PlayRequest> resolve(CompanionHandoff handoff) async {
    final ids = await _sourceIds();
    final matches = ids.entries
        .where((e) => e.key.startsWith('source:') && e.value == handoff.source)
        .toList();
    if (matches.length != 1) throw const CompanionException('missingSource');
    final source = int.parse(matches.single.key.substring(7));
    await _requireSource(source);
    final table = switch (handoff.kind) {
      'live' => 'channels',
      'movie' => 'movies',
      _ => 'episodes',
    };
    final key = await _findKey(source, table, handoff.item);
    PlayableRef? item;
    String? series;
    if (key != null) {
      switch (handoff.kind) {
        case 'live':
          item = (await db.catalogDao.channelByKey(source, key))?.toPlayable();
        case 'movie':
          item = (await db.catalogDao.movieByKey(source, key))?.toPlayable();
        case 'episode':
          final row = await db.catalogDao.episodeByKey(source, key);
          item = row?.toPlayable();
          series = row?.seriesKey;
      }
    }
    // Xtream loads episode catalogs lazily. Find the local series by identity
    // and fetch its details with this device's own source adapter.
    if (item == null && handoff.kind == 'episode' && handoff.series != null) {
      series = await _findKey(source, 'series', handoff.series!);
      if (series != null) {
        final adapter = await sources.adapterForSource(source);
        try {
          final detail = await adapter.seriesDetail(series);
          for (final episode in detail.episodes) {
            if (companionItemId(episode.key) == handoff.item) {
              item = PlayableRef(
                kind: PlayableKind.episode,
                key: episode.key,
                url: episode.url,
                ext: episode.ext,
                headers: episode.headers,
                title: episode.title,
              );
              break;
            }
          }
        } finally {
          adapter.close();
        }
      }
    }
    if (item == null) throw const CompanionException('missingItem');
    // Verify resolution now without opening a stream or exporting its URL.
    final adapter = await sources.adapterForSource(source);
    try {
      adapter.resolve(
        item,
        startAt: Duration(milliseconds: handoff.positionMs),
      );
    } finally {
      adapter.close();
    }
    return PlayRequest(
      sourceId: source,
      item: item,
      seriesKey: series,
      startAt: handoff.kind == 'live'
          ? null
          : Duration(milliseconds: handoff.positionMs),
    );
  }

  Future<String?> _findKey(int source, String table, String digest) async {
    // Table is chosen above, never from the wire. Fetch only keys, in bounded
    // pages; never load the entire catalog/credential-bearing rows into memory.
    for (var offset = 0; offset < 1000000; offset += 500) {
      final rows = await db
          .customSelect(
            'SELECT "key" FROM $table WHERE source_id = ? AND (first_gen IS NULL OR first_gen <= '
            '(SELECT generation FROM sources WHERE id = ?)) ORDER BY "key" LIMIT 500 OFFSET ?',
            variables: [
              Variable.withInt(source),
              Variable.withInt(source),
              Variable.withInt(offset),
            ],
          )
          .get();
      for (final row in rows) {
        final key = row.read<String>('key');
        if (companionItemId(key) == digest) return key;
      }
      if (rows.length < 500) break;
    }
    return null;
  }
}
