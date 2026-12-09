// "Matches": the week's schedule kept on the device, and when it is read
// again from the feed.
//
// The schedule is saved in this device's settings (not the account sync),
// so the page opens at once and still works offline. It is read again when
// the page asks ([FixturesController.refresh]) and it is stale:
// * from an earlier local day (so it moves forward every day),
// * older than [kFixturesMaxAge],
// * or older than [kFixturesLiveMaxAge] while a match is on or about to
//   start (for the scores).
import 'dart:async';

import 'package:flutter/foundation.dart' show immutable;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../core/db/daos/settings_dao.dart';
import '../guide/guide_format.dart' show localDayOf;
import 'fixtures_feed.dart';
import 'fixtures_model.dart';

/// Settings key of the saved schedule.
const kFixturesCacheKey = 'fixtures_schedule_v1';

/// The schedule is read again after this long.
const kFixturesMaxAge = Duration(hours: 3);

/// ...and after this long while a match is on.
const kFixturesLiveMaxAge = Duration(minutes: 2);

/// A saved schedule.
@immutable
class FixturesSnapshot {
  const FixturesSnapshot({required this.fixtures, required this.fetchedAt});

  /// Soonest first.
  final List<Fixture> fixtures;
  final DateTime fetchedAt;

  Map<String, Object?> toJson() => {
    'version': 1,
    'fetchedAt': fetchedAt.toUtc().millisecondsSinceEpoch,
    'fixtures': [for (final f in fixtures) f.toJson()],
  };

  static FixturesSnapshot? fromJson(Object? json) {
    if (json case {
      'version': 1,
      'fetchedAt': final int at,
      'fixtures': final List<Object?> raw,
    }) {
      return FixturesSnapshot(
        fixtures: [for (final f in raw) ?Fixture.fromJson(f)],
        fetchedAt: DateTime.fromMillisecondsSinceEpoch(at, isUtc: true),
      );
    }
    return null;
  }

  /// Whether it should be read again at [now].
  bool isStaleAt(DateTime now) {
    final age = now.difference(fetchedAt);
    if (age.isNegative) return true; // The clock went back.
    if (localDayOf(fetchedAt).start != localDayOf(now).start) return true;
    if (age >= kFixturesMaxAge) return true;
    if (age < kFixturesLiveMaxAge) return false;
    final soon = now.add(const Duration(minutes: 10));
    return fixtures.any(
      (f) =>
          f.state != FixtureState.finished &&
          f.state != FixtureState.off &&
          !f.start.isAfter(soon) &&
          now.isBefore(f.start.add(const Duration(hours: 3))),
    );
  }
}

/// What the page shows.
@immutable
class FixturesState {
  const FixturesState({
    this.snapshot,
    this.loaded = false,
    this.loading = false,
    this.failed = false,
  });

  /// The saved schedule, if any.
  final FixturesSnapshot? snapshot;

  /// The saved schedule has been read (even if there was none).
  final bool loaded;

  /// The feed is being read.
  final bool loading;

  /// The last read of the feed failed (the saved schedule is shown).
  final bool failed;

  FixturesState copyWith({
    FixturesSnapshot? snapshot,
    bool? loaded,
    bool? loading,
    bool? failed,
  }) => FixturesState(
    snapshot: snapshot ?? this.snapshot,
    loaded: loaded ?? this.loaded,
    loading: loading ?? this.loading,
    failed: failed ?? this.failed,
  );
}

/// Reads the feed (tests swap in a fake).
final fixturesFeedProvider = Provider<FixturesFeed>((ref) {
  final feed = FixturesFeed();
  ref.onDispose(feed.close);
  return feed;
});

final fixturesProvider = NotifierProvider<FixturesController, FixturesState>(
  FixturesController.new,
);

/// Keeps the week's schedule: the saved one first, the feed's when stale.
class FixturesController extends Notifier<FixturesState> {
  Future<void>? _init;
  Future<void>? _running;

  SettingsDao get _settings => ref.read(settingsDaoProvider);

  @override
  FixturesState build() {
    _init = _load();
    return const FixturesState();
  }

  Future<void> _load() async {
    FixturesSnapshot? snapshot;
    try {
      snapshot = FixturesSnapshot.fromJson(
        await _settings.getJson(kFixturesCacheKey),
      );
    } catch (e, st) {
      ref
          .read(ringLogProvider)
          .error('Matches: reading the cache failed', e, st);
    }
    if (!ref.mounted) return;
    state = state.copyWith(snapshot: snapshot, loaded: true);
  }

  /// Reads the feed when the schedule is stale (or [force]). One read at a
  /// time; a failure keeps the saved schedule and sets
  /// [FixturesState.failed].
  Future<void> refresh({bool force = false}) async {
    await _init;
    if (!ref.mounted) return;
    final running = _running;
    if (running != null) return running;
    final now = ref.read(clockProvider).now();
    final snapshot = state.snapshot;
    if (!force && snapshot != null && !snapshot.isStaleAt(now)) return;
    final run = _fetch(now);
    _running = run;
    try {
      await run;
    } finally {
      _running = null;
    }
  }

  Future<void> _fetch(DateTime now) async {
    state = state.copyWith(loading: true);
    try {
      final fixtures = await ref
          .read(fixturesFeedProvider)
          .fetchDays(fixturesFeedDays(now));
      if (!ref.mounted) return;
      // Yesterday's matches are gone; late ones that started before
      // midnight and may still be on are kept.
      final keepFrom = localDayOf(now).start.subtract(const Duration(hours: 4));
      final snapshot = FixturesSnapshot(
        fixtures: [
          for (final f in fixtures)
            if (!f.start.isBefore(keepFrom)) f,
        ],
        fetchedAt: ref.read(clockProvider).now(),
      );
      state = state.copyWith(snapshot: snapshot, loading: false, failed: false);
      try {
        await _settings.setJson(kFixturesCacheKey, snapshot.toJson());
      } catch (e, st) {
        ref.read(ringLogProvider).error('Matches: saving failed', e, st);
      }
    } catch (e, st) {
      ref
          .read(ringLogProvider)
          .error('Matches: reading the schedule failed', e, st);
      if (!ref.mounted) return;
      state = state.copyWith(loading: false, failed: true);
    }
  }
}
