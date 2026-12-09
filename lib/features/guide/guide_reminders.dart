// Persisted programme reminders, in-app scheduler and reminder dialogs.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/app.dart';
import '../../app/providers.dart';
import '../../core/db/app_db.dart';
import '../../core/time/clock.dart';
import '../../epg/epg_models.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../player/connection_budget.dart';
import '../../player/multiview/multiview_handoff.dart';
import '../../player/multiview/multiview_tile.dart';
import '../../player/ui/play_request.dart';
import '../../player/ui/player_route.dart';
import '../../sources/models.dart';
import '../../theme/tokens.dart';
import '../../tv/tv_focusable.dart';
import '../../widgets/bidi_text.dart';
import '../../widgets/states.dart';
import 'guide_format.dart';
import 'providers.dart';

/// Settings key holding persisted programme reminders as JSON.
const kGuideRemindersKey = 'guide_reminders';

/// How far before a programme's start its reminder alerts the user.
const kReminderLead = Duration(minutes: 1);

/// Stable identifier of a programme reminder.
String reminderIdFor(int sourceId, String channelKey, DateTime startUtc) =>
    '$sourceId|$channelKey|${startUtc.toUtc().millisecondsSinceEpoch ~/ 1000}';

/// A user reminder for an upcoming guide programme.
@immutable
class GuideReminder {
  GuideReminder({
    required this.sourceId,
    required this.channelKey,
    required this.channelName,
    this.channelNum,
    this.channelLogo,
    required this.programmeTitle,
    required DateTime startUtc,
    required DateTime stopUtc,
  }) : startUtc = startUtc.toUtc(),
       stopUtc = stopUtc.toUtc();

  factory GuideReminder.fromProgramme({
    required int sourceId,
    required ChannelRow channel,
    required EpgProgramme programme,
  }) => GuideReminder(
    sourceId: sourceId,
    channelKey: channel.key,
    channelName: channel.name,
    channelNum: channel.num,
    channelLogo: channel.logo,
    programmeTitle: programme.title,
    startUtc: programme.start,
    stopUtc: programme.stop,
  );

  final int sourceId;
  final String channelKey;
  final String channelName;
  final int? channelNum;
  final String? channelLogo;
  final String programmeTitle;
  final DateTime startUtc;
  final DateTime stopUtc;

  String get id => reminderIdFor(sourceId, channelKey, startUtc);

  /// When the reminder should alert (slightly before programme start).
  DateTime get triggerAt => startUtc.subtract(kReminderLead);

  /// True once the programme has already ended at [now].
  bool isExpiredAt(DateTime now) => !stopUtc.isAfter(now);

  /// True when the reminder should fire now (at or after [triggerAt] and before
  /// the programme finishes).
  bool isDueAt(DateTime now) =>
      !now.isBefore(triggerAt) && stopUtc.isAfter(now);

  /// Synthetic [EpgProgramme] for formatting helpers.
  EpgProgramme toProgramme() => EpgProgramme(
    channelId: channelKey,
    start: startUtc,
    stop: stopUtc,
    title: programmeTitle,
  );

  Map<String, Object?> toJson() => {
    'sourceId': sourceId,
    'channelKey': channelKey,
    'channelName': channelName,
    if (channelNum != null) 'channelNum': channelNum,
    if (channelLogo != null) 'channelLogo': channelLogo,
    'programmeTitle': programmeTitle,
    'startSec': startUtc.millisecondsSinceEpoch ~/ 1000,
    'stopSec': stopUtc.millisecondsSinceEpoch ~/ 1000,
  };

  static GuideReminder? fromJson(Object? json) {
    if (json is! Map) return null;
    final sourceId = json['sourceId'];
    final channelKey = json['channelKey'];
    final channelName = json['channelName'];
    final programmeTitle = json['programmeTitle'];
    final startSec = json['startSec'];
    final stopSec = json['stopSec'];
    if (sourceId is! int ||
        sourceId <= 0 ||
        channelKey is! String ||
        channelKey.isEmpty ||
        channelName is! String ||
        programmeTitle is! String ||
        startSec is! int ||
        stopSec is! int ||
        stopSec <= startSec) {
      return null;
    }
    final numRaw = json['channelNum'];
    final logoRaw = json['channelLogo'];
    return GuideReminder(
      sourceId: sourceId,
      channelKey: channelKey,
      channelName: channelName,
      channelNum: numRaw is int ? numRaw : null,
      channelLogo: logoRaw is String ? logoRaw : null,
      programmeTitle: programmeTitle,
      startUtc: DateTime.fromMillisecondsSinceEpoch(
        startSec * 1000,
        isUtc: true,
      ),
      stopUtc: DateTime.fromMillisecondsSinceEpoch(stopSec * 1000, isUtc: true),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is GuideReminder &&
      other.sourceId == sourceId &&
      other.channelKey == channelKey &&
      other.startUtc == startUtc &&
      other.stopUtc == stopUtc &&
      other.programmeTitle == programmeTitle &&
      other.channelName == channelName;

  @override
  int get hashCode =>
      Object.hash(sourceId, channelKey, startUtc, stopUtc, programmeTitle);
}

/// Persists [GuideReminder]s in the `settings` table as JSON.
class GuideReminderStore {
  const GuideReminderStore(this._settings);

  final SettingsDao _settings;

  static const _limit = 100;

  Future<List<GuideReminder>> load({DateTime? now}) async {
    final json = await _settings.getJson(kGuideRemindersKey);
    if (json case {'version': 1, 'reminders': final List<Object?> raw}) {
      final seen = <String>{};
      final list = <GuideReminder>[];
      for (final entry in raw) {
        final r = GuideReminder.fromJson(entry);
        if (r == null || !seen.add(r.id)) continue;
        if (now != null && r.isExpiredAt(now)) continue;
        list.add(r);
      }
      list.sort((a, b) => a.startUtc.compareTo(b.startUtc));
      return list.take(_limit).toList();
    }
    return const [];
  }

  Future<List<GuideReminder>> save(GuideReminder reminder, {DateTime? now}) =>
      _settings.transaction(() async {
        final current = await load(now: now);
        final next = [
          for (final r in current)
            if (r.id != reminder.id) r,
          if (now == null || !reminder.isExpiredAt(now)) reminder,
        ]..sort((a, b) => a.startUtc.compareTo(b.startUtc));
        return _write(next.take(_limit).toList());
      });

  Future<List<GuideReminder>> remove(String id, {DateTime? now}) =>
      _settings.transaction(() async {
        final current = await load(now: now);
        final next = [
          for (final r in current)
            if (r.id != id) r,
        ];
        return _write(next);
      });

  Future<List<GuideReminder>> prune(DateTime now) =>
      _settings.transaction(() async {
        final current = await load();
        final next = [
          for (final r in current)
            if (!r.isExpiredAt(now)) r,
        ];
        if (next.length == current.length) return current;
        return _write(next);
      });

  Future<List<GuideReminder>> _write(List<GuideReminder> reminders) async {
    await _settings.setJson(kGuideRemindersKey, {
      'version': 1,
      'reminders': [for (final r in reminders) r.toJson()],
    });
    return reminders;
  }
}

/// All active programme reminders across sources, sorted by start time.
final guideRemindersProvider =
    NotifierProvider<GuideRemindersController, List<GuideReminder>>(
      GuideRemindersController.new,
    );

class GuideRemindersController extends Notifier<List<GuideReminder>> {
  bool _loaded = false;
  int _gen = 0;

  GuideReminderStore get _store =>
      GuideReminderStore(ref.read(settingsDaoProvider));

  Clock get _clock => ref.read(clockProvider);

  @override
  List<GuideReminder> build() {
    _loaded = false;
    _gen = 0;
    unawaited(_init());
    return const [];
  }

  Future<void> _init() async {
    final gen = _gen;
    final loaded = await _store.load(now: _clock.now());
    if (!ref.mounted || gen != _gen) return;
    _loaded = true;
    state = List.unmodifiable(loaded);
  }

  /// Ensures initial persisted reminders have loaded (useful for tests).
  Future<void> ready() async {
    if (_loaded) return;
    await _init();
  }

  bool hasReminder(int sourceId, String channelKey, DateTime startUtc) {
    final targetId = reminderIdFor(sourceId, channelKey, startUtc);
    return state.any((r) => r.id == targetId);
  }

  /// Epoch-second start times with reminders for [channelKey] in [sourceId].
  Set<int> remindedStartSeconds(int sourceId, String channelKey) => {
    for (final r in state)
      if (r.sourceId == sourceId && r.channelKey == channelKey)
        r.startUtc.millisecondsSinceEpoch ~/ 1000,
  };

  /// Reminders belonging to [sourceId], sorted by start time.
  List<GuideReminder> forSource(int sourceId) => [
    for (final r in state)
      if (r.sourceId == sourceId) r,
  ];

  /// Adds or removes [reminder]; returns true if added, false if removed.
  Future<bool> toggle(GuideReminder reminder) async {
    final exists = state.any((r) => r.id == reminder.id);
    if (exists) {
      await remove(reminder.id);
      return false;
    }
    await add(reminder);
    return true;
  }

  Future<void> add(GuideReminder reminder) async {
    final gen = ++_gen;
    final now = _clock.now();
    final updated = await _store.save(reminder, now: now);
    if (!ref.mounted || gen != _gen) return;
    _loaded = true;
    state = List.unmodifiable(updated);
  }

  Future<void> remove(String id) async {
    final gen = ++_gen;
    final now = _clock.now();
    final updated = await _store.remove(id, now: now);
    if (!ref.mounted || gen != _gen) return;
    _loaded = true;
    state = List.unmodifiable(updated);
  }

  Future<void> pruneExpired() async {
    final gen = ++_gen;
    final updated = await _store.prune(_clock.now());
    if (!ref.mounted || gen != _gen) return;
    _loaded = true;
    state = List.unmodifiable(updated);
  }
}

/// What the user picked when a reminder fired.
enum GuideReminderDueAction {
  /// Tune to the reminded channel (closing the player that is open).
  watch,

  /// Keep the live channel playing and open the reminded one beside it in
  /// the split screen.
  beside,
}

/// Keeps an in-app timer armed for the next upcoming reminder and prompts the
/// user when it is time to tune in. Kept alive by `IptvApp`.
///
/// Reminders only fire while the app is running: there is no system
/// notification, so a closed app (or a device asleep) stays silent.
///
/// While the fullscreen player shows a live channel on a device that has
/// the split screen (Windows, or an Android TV with enough decoders), the
/// prompt also offers to open the reminded channel beside it
/// ([GuideReminderDueAction.beside]): only when both channels fit their
/// sources' connections ([splitBesideFits]) and the reminder is not for the
/// channel already playing.
final guideReminderSchedulerProvider = Provider<GuideReminderScheduler>((ref) {
  final scheduler = GuideReminderScheduler._(ref);
  ref.onDispose(scheduler._dispose);
  ref.listen<List<GuideReminder>>(
    guideRemindersProvider,
    (_, reminders) => scheduler._schedule(reminders),
    fireImmediately: true,
  );
  return scheduler;
});

class GuideReminderScheduler {
  GuideReminderScheduler._(this._ref);

  final Ref _ref;
  Timer? _timer;
  final _firedIds = <String>{};
  final _queue = <GuideReminder>[];
  bool _showing = false;
  bool _disposed = false;

  void _schedule(List<GuideReminder> reminders) {
    if (_disposed) return;
    _timer?.cancel();
    _timer = null;
    if (reminders.isEmpty) return;

    final now = _ref.read(clockProvider).now();
    DateTime? nextTrigger;
    var hasDue = false;
    var hasExpired = false;

    for (final r in reminders) {
      if (_firedIds.contains(r.id)) continue;
      if (r.isExpiredAt(now)) {
        hasExpired = true;
        continue;
      }
      if (r.isDueAt(now)) {
        hasDue = true;
        break;
      }
      final t = r.triggerAt;
      if (nextTrigger == null || t.isBefore(nextTrigger)) {
        nextTrigger = t;
      }
    }

    if (hasDue) {
      _timer = Timer(Duration.zero, () => unawaited(checkDueNow()));
      return;
    }
    if (hasExpired) {
      unawaited(_ref.read(guideRemindersProvider.notifier).pruneExpired());
    }
    if (nextTrigger == null) return;
    final delay = nextTrigger.difference(now);
    // Cap timer duration so long-running TV boxes stay accurate across sleep.
    const maxStep = Duration(hours: 6);
    _timer = Timer(
      delay > maxStep ? maxStep : (delay.isNegative ? Duration.zero : delay),
      () => unawaited(checkDueNow()),
    );
  }

  /// Checks for due reminders right now, firing any that have reached their
  /// trigger time and re-arming the timer for later ones.
  Future<void> checkDueNow() async {
    if (_disposed) return;
    final now = _ref.read(clockProvider).now();
    final reminders = _ref.read(guideRemindersProvider);
    final due = <GuideReminder>[];
    for (final r in reminders) {
      if (_firedIds.contains(r.id)) continue;
      if (r.isDueAt(now)) {
        _firedIds.add(r.id);
        due.add(r);
      }
    }
    if (due.isNotEmpty) {
      _queue.addAll(due);
      for (final r in due) {
        await _ref.read(guideRemindersProvider.notifier).remove(r.id);
      }
      if (!_disposed) unawaited(_drainQueue());
    }
    if (!_disposed) _schedule(_ref.read(guideRemindersProvider));
  }

  Future<void> _drainQueue() async {
    if (_showing || _disposed) return;
    _showing = true;
    try {
      while (_queue.isNotEmpty && !_disposed) {
        final reminder = _queue.removeAt(0);
        final navState = _ref.read(navigatorKeyProvider).currentState;
        final context = navState?.overlay?.context ?? navState?.context;
        if (context == null || !context.mounted) continue;
        final beside = besideFor(reminder);
        final action = await showGuideReminderDueDialog(
          context,
          reminder: reminder,
          now: _ref.read(clockProvider).now(),
          offerBeside: beside != null,
          currentChannel: beside?.current()?.name,
        );
        if (_disposed) return;
        switch (action) {
          case GuideReminderDueAction.watch:
            await _tuneToReminder(reminder);
          case GuideReminderDueAction.beside:
            await _openBeside(reminder);
          case null:
            break;
        }
      }
    } finally {
      _showing = false;
    }
  }

  /// The player's hand-over to the split screen when [reminder]'s channel
  /// can open beside the live channel it plays now; else null: no player,
  /// not live, a device without the split screen, the same channel, or no
  /// connection free for both.
  PlayerSplitHandoff? besideFor(GuideReminder reminder) {
    if (_disposed) return null;
    final handoff = _ref.read(playerSplitHandoffProvider);
    final current = handoff?.current();
    if (handoff == null || current == null) return null;
    if (current.sourceId == reminder.sourceId &&
        current.key == reminder.channelKey) {
      return null;
    }
    final fits = splitBesideFits(
      _ref.read(connectionBudgetProvider),
      currentSourceId: current.sourceId,
      besideSourceId: reminder.sourceId,
    );
    return fits ? handoff : null;
  }

  /// Opens the reminded channel beside the one playing (the player hands
  /// its channel to the split screen's first tile and keeps the sound
  /// there). Falls back to tuning to it when the player can no longer do
  /// that (it closed, zapped to that channel or lost the connection while
  /// the prompt was open).
  Future<void> _openBeside(GuideReminder reminder) async {
    final row = await _ref
        .read(catalogDaoProvider)
        .channelByKey(reminder.sourceId, reminder.channelKey);
    if (_disposed) return;
    final handoff = besideFor(reminder);
    if (handoff != null) {
      final beside = row == null
          ? MultiViewChannel(
              sourceId: reminder.sourceId,
              item: PlayableRef(
                kind: PlayableKind.live,
                key: reminder.channelKey,
                title: reminder.channelName,
              ),
              name: reminder.channelName,
              logo: reminder.channelLogo,
            )
          : MultiViewChannel.of(reminder.sourceId, row);
      if (await handoff.openBeside(beside) || _disposed) return;
    }
    await _tuneToReminder(reminder);
  }

  Future<void> _tuneToReminder(GuideReminder reminder) async {
    final nav = _ref.read(navigatorKeyProvider).currentState;
    if (nav == null || !nav.mounted) return;
    // If the fullscreen player is already open, pop it so its connection is
    // freed before opening the reminded channel.
    nav.popUntil((route) => route.settings.name != kPlayerRouteName);
    final context = nav.context;
    if (!context.mounted) return;
    final row = await _ref
        .read(catalogDaoProvider)
        .channelByKey(reminder.sourceId, reminder.channelKey);
    if (!context.mounted || _disposed) return;
    final request = PlayRequest(
      sourceId: reminder.sourceId,
      item:
          row?.toPlayable() ??
          PlayableRef(
            kind: PlayableKind.live,
            key: reminder.channelKey,
            title: reminder.channelName,
          ),
      title: row?.name ?? reminder.channelName,
    );
    unawaited(_ref.read(guidePlayerProvider)(context, request));
  }

  void _dispose() {
    _disposed = true;
    _timer?.cancel();
    _timer = null;
    _queue.clear();
  }
}

/// Dialog shown when a scheduled programme reminder fires; returns what the
/// user chose, or null when dismissed. With [offerBeside] a third action
/// opens the channel beside the one playing ([currentChannel], when known).
Future<GuideReminderDueAction?> showGuideReminderDueDialog(
  BuildContext context, {
  required GuideReminder reminder,
  required DateTime now,
  bool offerBeside = false,
  String? currentChannel,
}) {
  return showDialog<GuideReminderDueAction>(
    context: context,
    builder: (context) {
      final l10n = AppLocalizations.of(context);
      final theme = Theme.of(context).textTheme;
      final locale = Localizations.localeOf(context).toLanguageTag();
      final format = guideTimeFormat(context);
      final number = reminder.channelNum;
      return AlertDialog(
        key: const ValueKey('guide-reminder-due'),
        title: Row(
          children: [
            const Icon(Icons.notifications_active, color: AppColors.accent),
            const SizedBox(width: Spacing.sm),
            Expanded(child: Text(l10n.guideReminderDueTitle)),
          ],
        ),
        content: SizedBox(
          width: 400,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              BidiText(
                reminder.programmeTitle,
                maxLines: 3,
                style: theme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: Spacing.xs),
              BidiText(
                number == null
                    ? reminder.channelName
                    : '$number  ${reminder.channelName}',
                style: theme.labelMedium,
              ),
              const SizedBox(height: Spacing.xs),
              Text(
                guideProgrammeTimes(
                  l10n,
                  locale,
                  format,
                  reminder.toProgramme(),
                  now,
                ),
                style: theme.bodySmall,
              ),
              if (offerBeside) ...[
                const SizedBox(height: Spacing.md),
                Text(
                  currentChannel == null || currentChannel.isEmpty
                      ? l10n.multiviewPinBesideNote
                      : l10n.multiviewPinBesideNoteChannel(currentChannel),
                  key: const ValueKey('guide-reminder-due-beside-note'),
                  style: theme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            key: const ValueKey('guide-reminder-due-dismiss'),
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n.guideReminderDismiss),
          ),
          if (offerBeside)
            OutlinedButton.icon(
              key: const ValueKey('guide-reminder-due-beside'),
              onPressed: () =>
                  Navigator.of(context).pop(GuideReminderDueAction.beside),
              icon: const Icon(Icons.vertical_split),
              label: Text(l10n.multiviewPinBeside),
            ),
          FilledButton.icon(
            key: const ValueKey('guide-reminder-due-watch'),
            autofocus: true,
            onPressed: () =>
                Navigator.of(context).pop(GuideReminderDueAction.watch),
            icon: const Icon(Icons.play_arrow),
            label: Text(l10n.guideWatchChannel),
          ),
        ],
      );
    },
  );
}

/// Dialog listing all active reminders for [sourceId] with options to watch
/// the channel or remove each reminder.
Future<void> showGuideRemindersDialog(
  BuildContext context, {
  required int sourceId,
}) => showDialog<void>(
  context: context,
  builder: (_) => _GuideRemindersDialog(sourceId: sourceId),
);

class _GuideRemindersDialog extends ConsumerWidget {
  const _GuideRemindersDialog({required this.sourceId});

  final int sourceId;

  Future<void> _watch(
    BuildContext context,
    WidgetRef ref,
    GuideReminder reminder,
  ) async {
    final navigator = Navigator.of(context);
    final player = ref.read(guidePlayerProvider);
    final row = await ref
        .read(catalogDaoProvider)
        .channelByKey(reminder.sourceId, reminder.channelKey);
    if (!navigator.mounted) return;
    navigator.pop();
    final request = PlayRequest(
      sourceId: reminder.sourceId,
      item:
          row?.toPlayable() ??
          PlayableRef(
            kind: PlayableKind.live,
            key: reminder.channelKey,
            title: reminder.channelName,
          ),
      title: row?.name ?? reminder.channelName,
    );
    unawaited(player(navigator.context, request));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final format = guideTimeFormat(context);
    final now = ref.read(clockProvider).now();
    final reminders = [
      for (final r in ref.watch(guideRemindersProvider))
        if (r.sourceId == sourceId && !r.isExpiredAt(now)) r,
    ];

    return AlertDialog(
      key: const ValueKey('guide-reminders-dialog'),
      title: Text(l10n.guideReminders),
      contentPadding: const EdgeInsets.symmetric(vertical: Spacing.md),
      content: SizedBox(
        width: 440,
        height: reminders.isEmpty
            ? 140
            : (reminders.length * 68.0).clamp(68.0, 360.0),
        child: reminders.isEmpty
            ? Padding(
                padding: const EdgeInsets.symmetric(horizontal: Spacing.lg),
                child: EmptyView(
                  icon: Icons.notifications_none,
                  message: l10n.guideRemindersEmpty,
                ),
              )
            : ListView.builder(
                itemCount: reminders.length,
                itemBuilder: (context, i) {
                  final r = reminders[i];
                  final timeText = guideProgrammeTimes(
                    l10n,
                    locale,
                    format,
                    r.toProgramme(),
                    now,
                  );
                  return Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: Spacing.md,
                      vertical: Spacing.xxs,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: TvFocusable(
                            key: ValueKey('guide-reminder-item-$i'),
                            autofocus: i == 0,
                            focusScale: 1.02,
                            semanticLabel: r.programmeTitle,
                            onSelect: () => unawaited(_watch(context, ref, r)),
                            child: Container(
                              padding: const EdgeInsetsDirectional.symmetric(
                                horizontal: Spacing.md,
                                vertical: Spacing.xs,
                              ),
                              decoration: const BoxDecoration(
                                color: AppColors.surfaceHigh,
                                borderRadius: Radii.mdAll,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  BidiText(
                                    r.programmeTitle,
                                    style: theme.textTheme.titleSmall,
                                  ),
                                  const SizedBox(height: Spacing.xxs),
                                  Text(
                                    '\u2068${r.channelName}\u2069 · $timeText',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: Spacing.xs),
                        TvFocusable(
                          key: ValueKey('guide-reminder-remove-$i'),
                          focusScale: 1.05,
                          semanticLabel: l10n.guideRemoveReminder,
                          onSelect: () => unawaited(
                            ref
                                .read(guideRemindersProvider.notifier)
                                .remove(r.id),
                          ),
                          child: Tooltip(
                            message: l10n.guideRemoveReminder,
                            child: Container(
                              width: 40,
                              height: 40,
                              decoration: const BoxDecoration(
                                color: AppColors.surfaceHigh,
                                borderRadius: Radii.mdAll,
                              ),
                              child: const Icon(
                                Icons.delete_outline,
                                size: 20,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
      ),
      actions: [
        FilledButton(
          key: const ValueKey('guide-reminders-close'),
          autofocus: reminders.isEmpty,
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.commonClose),
        ),
      ],
    );
  }
}
