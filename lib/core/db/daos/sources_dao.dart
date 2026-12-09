import 'dart:convert';

import 'package:drift/drift.dart';

import '../../../player/engine/player_engine.dart';
import '../../../sources/models.dart';
import '../../net/redact.dart';
import '../../secure/secret_store.dart';
import '../app_db.dart';

/// Saved sources, their account state and the active-source setting.
///
/// Credentials never land in `sources`: the password and a URL that embeds
/// credentials go to a [SecretStore] (by default the `secrets` table of this
/// database, written in the same transaction), and `sources.url` keeps a
/// masked copy for display. [configFor] puts them back together.
class SourcesDao extends DatabaseAccessor<AppDatabase> {
  SourcesDao(super.attachedDatabase);

  SimpleSelectStatement<$SourcesTable, SourceRecord> get _ordered =>
      select(db.sources)..orderBy([
        (s) => OrderingTerm.asc(s.sortIndex),
        (s) => OrderingTerm.asc(s.id),
      ]);

  /// Adds a source at the end of the list and returns its id. The password
  /// and a credential-bearing URL are saved in [secrets].
  Future<int> create(SourceConfig config, {SecretStore? secrets}) {
    final store = secrets ?? DbSecretStore(db);
    return transaction(() async {
      final max = db.sources.sortIndex.max();
      final last = await (selectOnly(
        db.sources,
      )..addColumns([max])).map((r) => r.read(max)).getSingle();
      final id = await into(db.sources).insert(
        SourcesCompanion.insert(
          name: config.name,
          kind: config.kind,
          url: redact(config.url),
          username: Value(config.username),
          userAgent: Value(config.userAgent),
          referer: Value(config.referer),
          liveFormat: Value(config.liveFormat),
          epgOffsetMin: Value(config.epgOffsetMin),
          sortIndex: Value((last ?? -1) + 1),
        ),
      );
      await _saveUrl(id, config.url, store);
      if (config.password case final password?) {
        await store.write(id, SecretNames.password, password);
      }
      return id;
    });
  }

  /// Writes the editable fields of [config], keeping credentials in
  /// [secrets] as [create] does.
  ///
  /// A null password keeps the saved one. Pass the full URL (from
  /// [configFor]); the masked [SourceRow.url] unchanged keeps the saved URL.
  Future<void> updateConfig(
    int id,
    SourceConfig config, {
    SecretStore? secrets,
  }) {
    final store = secrets ?? DbSecretStore(db);
    return transaction(() async {
      final current = await byId(id);
      if (current == null) return;
      final urlChanged = config.url != current.url;
      if (urlChanged || config.kind != current.kind) {
        await db.settingsDao.remove(_timezoneKey(id));
      }
      await _write(
        id,
        SourcesCompanion(
          name: Value(config.name),
          kind: Value(config.kind),
          url: urlChanged ? Value(redact(config.url)) : const Value.absent(),
          username: Value(config.username),
          userAgent: Value(config.userAgent),
          referer: Value(config.referer),
          liveFormat: Value(config.liveFormat),
          epgOffsetMin: Value(config.epgOffsetMin),
        ),
      );
      if (urlChanged) await _saveUrl(id, config.url, store);
      if (config.password case final password?) {
        await store.write(id, SecretNames.password, password);
      }
    });
  }

  Future<void> _saveUrl(int id, String url, SecretStore store) =>
      urlHasCredentials(url)
      ? store.write(id, SecretNames.url, url)
      : store.delete(id, SecretNames.url);

  /// Deletes the source with its catalog, guide, secrets and user data.
  Future<void> deleteSource(int id, {SecretStore? secrets}) =>
      transaction(() async {
        await (delete(db.sources)..where((s) => s.id.equals(id))).go();
        await (secrets ?? DbSecretStore(db)).deleteAll(id);
        await db.settingsDao.remove(_timezoneKey(id));
        if (await activeSourceId() == id) await setActive(null);
      });

  Future<SourceRow?> byId(int id) async => (await (select(
    db.sources,
  )..where((s) => s.id.equals(id))).getSingleOrNull())?.toRow();

  Future<List<SourceRow>> all() async => [
    for (final r in await _ordered.get()) r.toRow(),
  ];

  Stream<List<SourceRow>> watchAll() =>
      _ordered.watch().map((rows) => [for (final r in rows) r.toRow()]);

  /// Sets `sortIndex` from the order of [ids].
  Future<void> reorder(List<int> ids) => batch((b) {
    for (final (i, id) in ids.indexed) {
      b.update(
        db.sources,
        SourcesCompanion(sortIndex: Value(i)),
        where: (s) => s.id.equals(id),
      );
    }
  });

  /// Stores the active source in the `activeSourceId` setting; null clears.
  Future<void> setActive(int? id) async {
    if (id != null && await byId(id) == null) {
      throw StateError('Unknown source $id');
    }
    await db.settingsDao.setInt(SettingKeys.activeSourceId, id);
  }

  Future<int?> activeSourceId() =>
      db.settingsDao.getInt(SettingKeys.activeSourceId);

  Stream<int?> watchActiveSourceId() =>
      db.settingsDao.watchInt(SettingKeys.activeSourceId);

  /// The active source, falling back to the first one.
  Future<SourceRow?> activeSource() async {
    final id = await activeSourceId();
    final active = id == null ? null : await byId(id);
    if (active != null) return active;
    final first = await (_ordered..limit(1)).getSingleOrNull();
    return first?.toRow();
  }

  /// Committed catalog generation (0 = never synced).
  Future<int> generationOf(int id) => db.catalogDao.committedGeneration(id);

  static String _timezoneKey(int id) => 'xtream.serverTimezone.$id';

  Future<String?> panelTimezone(int id) =>
      db.settingsDao.getString(_timezoneKey(id));

  /// A missing name in a successful login means UTC. An absent setting
  /// identifies an older source whose panel clock has yet to be checked.
  Future<void> savePanelTimezone(int id, String panelUrl, String? name) =>
      transaction(() async {
        final row = await byId(id);
        if (row?.kind != SourceKind.xtream || row?.url != redact(panelUrl)) {
          return;
        }
        await db.settingsDao.setString(_timezoneKey(id), name ?? 'UTC');
      });

  /// Stores what `SourceAdapter.verify` reported.
  Future<void> updateAccount(int id, AccountInfo info) => _write(
    id,
    SourcesCompanion(
      accountStatus: Value(info.status),
      expiresAt: Value(
        info.expiresAt == null ? null : toEpochSec(info.expiresAt!),
      ),
      maxConnections: Value(info.maxConnections),
      allowedFormatsJson: Value(jsonEncode(info.allowedFormats)),
    ),
  );

  /// Per-source engine overrides; null means "use the policy default".
  Future<void> setEngines(
    int id, {
    required EngineKind? live,
    required EngineKind? vod,
  }) => _write(
    id,
    SourcesCompanion(engineLive: Value(live), engineVod: Value(vod)),
  );

  Future<void> markSynced(int id, [DateTime? at]) => _write(
    id,
    SourcesCompanion(lastSyncAt: Value(toEpochSec(at ?? db.clock.now()))),
  );

  Future<void> markEpgFetched(int id, [DateTime? at]) => _write(
    id,
    SourcesCompanion(lastEpgAt: Value(toEpochSec(at ?? db.clock.now()))),
  );

  /// Full adapter configuration: the password and the unmasked URL come
  /// from [secrets] (default: this database).
  Future<SourceConfig?> configFor(int id, [SecretStore? secrets]) async {
    final store = secrets ?? DbSecretStore(db);
    final row = await byId(id);
    if (row == null) return null;
    return row.toConfig(
      password: await store.read(id, SecretNames.password),
      url: await store.read(id, SecretNames.url),
    );
  }

  Future<void> _write(int id, SourcesCompanion values) =>
      (update(db.sources)..where((s) => s.id.equals(id))).write(values);
}
