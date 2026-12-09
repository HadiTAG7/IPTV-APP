// "My matches": today's and the coming days' programmes that name the
// user's saved teams and competitions, from the stored guide of every
// source.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../../app/form_factor.dart';
import '../../app/providers.dart';
import '../../epg/epg_providers.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../player/ui/play_request.dart';
import '../../sources/source_repository.dart';
import '../../theme/tokens.dart';
import '../../tv/pane_scope.dart';
import '../../tv/tv_focusable.dart';
import '../../tv/tv_text_field.dart';
import '../../widgets/bidi_text.dart';
import '../../widgets/logo_image.dart';
import '../../widgets/section_header.dart';
import '../../widgets/states.dart';
import 'guide_format.dart';
import 'guide_reminders.dart';
import 'guide_widgets.dart';
import 'matches_keywords.dart';
import 'matches_search.dart';
import 'providers.dart';

/// Opens the "My matches" page.
Future<void> openGuideMatches(BuildContext context) =>
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: GuideMatchesPage.routeName),
        builder: (_) => const GuideMatchesPage(),
      ),
    );

/// The matches of the user's teams and competitions ([matchesKeywordsProvider])
/// found in the stored TV guide of every source, not only the active one
/// ([MatchesQueries.matchAirings]).
///
/// * A header picks the days (today with the late night after it, tomorrow,
///   the next 7 days), edits the saved names and reads the guide again.
/// * The list shows what is on now, then each day's matches. The same event
///   on several channels is one row ([groupMatchAirings]); choosing it asks
///   which channel. A match on air plays; an upcoming one opens its details
///   with "Set reminder" and "Watch channel", exactly as in the guide.
///   Reminders only alert while the app is open, and the page says so.
/// * Without saved names it asks for some; without any guide data it says
///   how to get it; with neither match it says so.
///
/// Works with a remote ([PaneScope], [TvFocusable]), a mouse and touch.
class GuideMatchesPage extends ConsumerStatefulWidget {
  const GuideMatchesPage({super.key});

  static const routeName = '/guide/matches';

  /// How often "now" moves on (what is on air, the minutes left).
  static const tick = Duration(seconds: 30);

  @override
  ConsumerState<GuideMatchesPage> createState() => _GuideMatchesPageState();
}

class _GuideMatchesPageState extends ConsumerState<GuideMatchesPage> {
  final _headerPane = GlobalKey<PaneScopeState>();
  final _resultsPane = GlobalKey<PaneScopeState>();
  MatchesRange _range = MatchesRange.today;
  int _seq = 0;
  bool _loading = false;
  bool _failed = false;
  bool _truncated = false;
  bool? _hasGuide;
  List<MatchEvent>? _events;
  late DateTime _now;
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _now = ref.read(clockProvider).now();
    _tick = Timer.periodic(GuideMatchesPage.tick, (_) {
      if (mounted) setState(() => _now = ref.read(clockProvider).now());
    });
    // Not while the route is being built.
    unawaited(Future<void>.microtask(_load));
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  /// Reads the guide for the saved names and the picked days. A newer call
  /// drops one still reading.
  Future<void> _load() async {
    if (!mounted) return;
    final keywords = ref.read(matchesKeywordsProvider);
    final seq = ++_seq;
    // Not read yet: called again once they are.
    if (keywords == null) return;
    if (keywords.isEmpty) {
      setState(() {
        _events = const [];
        _loading = false;
        _failed = false;
        _truncated = false;
      });
      return;
    }
    setState(() => _loading = true);
    final now = ref.read(clockProvider).now();
    final window = matchesWindow(_range, now);
    final db = ref.read(databaseProvider);
    try {
      final hasGuide = await db.hasAnyGuideData();
      final found = hasGuide
          ? await db.matchAirings(keywords, from: window.from, to: window.to)
          : MatchSearchResult.empty;
      if (!mounted || seq != _seq) return;
      final active = ref.read(activeSourceIdProvider);
      final sources = ref.read(sourcesProvider).value ?? const <SourceView>[];
      final events = groupMatchAirings(
        found.airings,
        // The source on screen first, then the others in their saved order.
        sourceOrder: [
          ?active,
          for (final s in sources)
            if (s.id != active) s.id,
        ],
      );
      setState(() {
        _hasGuide = hasGuide;
        _events = events;
        _truncated = found.truncated;
        _loading = false;
        _failed = false;
        _now = now;
      });
    } on Object catch (e, st) {
      ref.read(ringLogProvider).error('My matches: search failed', e, st);
      if (!mounted || seq != _seq) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  void _setRange(MatchesRange range) {
    if (range == _range) return;
    setState(() {
      _range = range;
      _events = null;
    });
    unawaited(_load());
  }

  Future<void> _editKeywords() => showMatchesKeywordsDialog(context);

  void _play(MatchAiring airing) {
    if (!mounted) return;
    final request = PlayRequest(
      sourceId: airing.sourceId,
      item: airing.channel.toPlayable(),
      title: airing.channel.name,
    );
    unawaited(ref.read(guidePlayerProvider)(context, request));
  }

  /// A match on air plays; an upcoming one shows its details (reminder,
  /// "Watch channel").
  void _selectAiring(MatchAiring airing, DateFormat format) {
    final now = ref.read(clockProvider).now();
    if (airing.programme.isOnAt(now)) {
      _play(airing);
    } else {
      _showInfo(airing, format, now);
    }
  }

  void _showInfo(MatchAiring airing, DateFormat format, DateTime now) {
    final upcoming = airing.programme.start.isAfter(now);
    final reminders = ref.read(guideRemindersProvider.notifier);
    unawaited(
      showGuideProgrammeInfo(
        context,
        channel: airing.channel,
        programme: airing.programme,
        now: now,
        timeFormat: format,
        onWatch: () => _play(airing),
        hasReminder: upcoming
            ? reminders.hasReminder(
                airing.sourceId,
                airing.channel.key,
                airing.programme.start,
              )
            : null,
        onToggleReminder: upcoming
            ? () => reminders.toggle(
                GuideReminder.fromProgramme(
                  sourceId: airing.sourceId,
                  channel: airing.channel,
                  programme: airing.programme,
                ),
              )
            : null,
      ),
    );
  }

  /// One channel: straight to it (or, with [details], to its details).
  /// Several: asks which one first.
  Future<void> _selectEvent(
    MatchEvent event,
    DateFormat format, {
    bool details = false,
  }) async {
    var airing = event.airings.first;
    if (event.airings.length > 1) {
      final picked = await showDialog<MatchAiring>(
        context: context,
        builder: (_) => _MatchAiringsDialog(
          event: event,
          now: ref.read(clockProvider).now(),
          sourceNames: _sourceNames(),
        ),
      );
      if (picked == null || !mounted) return;
      airing = picked;
    }
    if (details) {
      _showInfo(airing, format, ref.read(clockProvider).now());
    } else {
      _selectAiring(airing, format);
    }
  }

  /// Source names by id, when there is more than one source to tell apart.
  Map<int, String> _sourceNames() {
    final sources = ref.read(sourcesProvider).value ?? const <SourceView>[];
    if (sources.length < 2) return const {};
    return {for (final s in sources) s.id: s.name};
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tv = FormFactorScope.isTv(context);
    final keywords = ref.watch(matchesKeywordsProvider);
    final activeId = ref.watch(activeSourceIdProvider);
    // Other sources' names appear in the rows.
    ref.watch(sourcesProvider);
    ref.listen(matchesKeywordsProvider, (previous, next) {
      if (next != null) unawaited(_load());
    });
    if (activeId != null) {
      // New guide data: read it again.
      ref.listen<GuideRefreshStatus>(guideRefreshProvider(activeId), (
        previous,
        next,
      ) {
        if (next is GuideRefreshDone && previous is! GuideRefreshDone) {
          unawaited(_load());
        }
      });
    }

    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PaneScope(
          key: _headerPane,
          debugLabel: 'matches-header',
          autofocus: true,
          onExitDown: () => _resultsPane.currentState?.requestFocus(),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              Spacing.md,
              Spacing.md,
              Spacing.md,
              Spacing.sm,
            ),
            child: _header(l10n, keywords),
          ),
        ),
        SizedBox(
          height: 2,
          child: _loading ? const LinearProgressIndicator(minHeight: 2) : null,
        ),
        Expanded(
          child: PaneScope(
            key: _resultsPane,
            debugLabel: 'matches-results',
            onExitUp: () => _headerPane.currentState?.requestFocus(),
            child: _results(l10n, keywords, activeId),
          ),
        ),
      ],
    );

    final scaffold = Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: !tv,
        titleSpacing: tv ? TvLayout.overscanHorizontal : null,
        title: Text(l10n.matchesTitle),
      ),
      body: SafeArea(
        top: false,
        child: Padding(
          padding: tv
              ? const EdgeInsets.symmetric(
                  horizontal: TvLayout.overscanHorizontal,
                )
              : EdgeInsets.zero,
          child: body,
        ),
      ),
    );
    if (!tv) return scaffold;
    return ColoredBox(
      color: AppColors.background,
      child: Padding(
        padding: const EdgeInsets.only(
          top: TvLayout.overscanVertical,
          bottom: TvLayout.overscanVertical,
        ),
        child: scaffold,
      ),
    );
  }

  Widget _header(AppLocalizations l10n, List<MatchKeyword>? keywords) {
    final count = keywords?.length ?? 0;
    return Wrap(
      spacing: Spacing.sm,
      runSpacing: Spacing.sm,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (final (range, label) in [
          (MatchesRange.today, l10n.guideToday),
          (MatchesRange.tomorrow, l10n.guideTomorrow),
          (MatchesRange.week, l10n.matchesRangeWeek),
        ])
          _RangeChip(
            key: ValueKey('matches-range-${range.name}'),
            label: label,
            selected: range == _range,
            onSelect: () => _setRange(range),
          ),
        GuideHeaderButton(
          key: const ValueKey('matches-edit'),
          icon: Icons.groups_outlined,
          label: count == 0
              ? l10n.matchesEditKeywords
              : l10n.matchesEditKeywordsCount(count),
          onSelect: () => unawaited(_editKeywords()),
        ),
        GuideHeaderButton(
          key: const ValueKey('matches-reload'),
          icon: Icons.refresh,
          label: l10n.matchesReload,
          busy: _loading,
          onSelect: () => unawaited(_load()),
        ),
      ],
    );
  }

  Widget _results(
    AppLocalizations l10n,
    List<MatchKeyword>? keywords,
    int? activeId,
  ) {
    if (keywords == null) return const LoadingView();
    if (keywords.isEmpty) {
      return EmptyView(
        key: const ValueKey('matches-no-keywords'),
        icon: Icons.sports_soccer,
        message: l10n.matchesEmptyKeywords,
        action: FilledButton.icon(
          key: const ValueKey('matches-empty-add'),
          onPressed: () => unawaited(_editKeywords()),
          icon: const Icon(Icons.add),
          label: Text(l10n.matchesEditKeywords),
        ),
      );
    }
    if (_failed) {
      return ErrorView(
        message: l10n.matchesSearchFailed,
        autofocusRetry: false,
        onRetry: () => unawaited(_load()),
      );
    }
    final events = _events;
    if (events == null) return const LoadingView();
    if (_hasGuide == false) {
      final running =
          activeId != null &&
          ref.watch(guideRefreshProvider(activeId)).isRunning;
      return EmptyView(
        key: const ValueKey('matches-no-guide'),
        icon: Icons.view_timeline_outlined,
        message: l10n.matchesNoGuide,
        action: activeId == null
            ? null
            : FilledButton.icon(
                key: const ValueKey('matches-refresh-guide'),
                // Stays enabled while running so it keeps focus.
                onPressed: running
                    ? () {}
                    : () => ref
                          .read(guideRefreshProvider(activeId).notifier)
                          .refresh(force: true),
                icon: running
                    ? const SizedBox.square(
                        dimension: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.onAccent,
                        ),
                      )
                    : const Icon(Icons.refresh),
                label: Text(running ? l10n.guideUpdating : l10n.guideRefresh),
              ),
      );
    }
    final now = _now;
    // What ended since the guide was read is gone.
    final shown = [
      for (final e in events)
        if (e.stop.isAfter(now)) e,
    ];
    if (shown.isEmpty) {
      return EmptyView(
        key: const ValueKey('matches-no-results'),
        icon: Icons.event_busy_outlined,
        message: l10n.matchesEmptyResults,
      );
    }

    final format = guideTimeFormat(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final theme = Theme.of(context).textTheme;
    final sourceNames = _sourceNames();
    final remindedIds = {
      for (final r in ref.watch(guideRemindersProvider)) r.id,
    };
    final onAir = [
      for (final e in shown)
        if (e.isOnAt(now)) e,
    ];
    final upcoming = [
      for (final e in shown)
        if (!e.isOnAt(now) && e.start.isAfter(now)) e,
    ];

    var index = 0;
    Widget row(MatchEvent event) {
      final i = index++;
      return _MatchRow(
        key: ValueKey('matches-event-$i'),
        event: event,
        now: now,
        format: format,
        sourceNames: sourceNames,
        reminded: event.airings.any(
          (a) => remindedIds.contains(
            reminderIdFor(a.sourceId, a.channel.key, a.programme.start),
          ),
        ),
        onSelect: () => unawaited(_selectEvent(event, format)),
        onMenu: () => unawaited(_selectEvent(event, format, details: true)),
      );
    }

    final children = <Widget>[
      if (onAir.isNotEmpty) ...[
        SectionHeader(l10n.guideNow, trailing: Text('${onAir.length}')),
        for (final e in onAir) row(e),
      ],
    ];
    String? day;
    for (final e in upcoming) {
      final label = guideDayLabel(l10n, locale, e.start, now);
      if (label != day) {
        day = label;
        final count = upcoming
            .where((o) => guideDayLabel(l10n, locale, o.start, now) == label)
            .length;
        children.add(SectionHeader(label, trailing: Text('$count')));
      }
      children.add(row(e));
    }
    final note = theme.bodySmall?.copyWith(color: AppColors.textSecondary);
    children.addAll([
      const SizedBox(height: Spacing.md),
      if (_truncated)
        Text(
          l10n.matchesTruncated,
          key: const ValueKey('matches-truncated'),
          style: note,
        ),
      Text(
        l10n.matchesReminderNote,
        key: const ValueKey('matches-reminder-note'),
        style: note,
      ),
      const SizedBox(height: Spacing.lg),
    ]);

    return ListView(
      key: ValueKey('matches-results-${_range.name}'),
      padding: const EdgeInsets.symmetric(horizontal: Spacing.md),
      children: children,
    );
  }
}

/// One of the header's day choices.
class _RangeChip extends StatelessWidget {
  const _RangeChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onSelect,
  });

  final String label;
  final bool selected;
  final VoidCallback onSelect;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return TvFocusable(
      focusScale: 1.04,
      semanticLabel: label,
      onSelect: onSelect,
      child: Semantics(
        selected: selected,
        child: Container(
          height: 32,
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: Spacing.md,
          ),
          decoration: BoxDecoration(
            color: selected ? AppColors.accent : AppColors.surfaceHigh,
            borderRadius: Radii.mdAll,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: theme.labelLarge?.copyWith(
                  color: selected ? AppColors.onAccent : AppColors.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// `101  Sports One`, with ` · Source` when [sourceNames] knows the source.
String _channelLabel(MatchAiring airing, Map<int, String> sourceNames) {
  final channel = airing.channel;
  final name = channel.num == null
      ? channel.name
      : '${channel.num}  ${channel.name}';
  final source = sourceNames[airing.sourceId];
  return source == null
      ? '\u2068$name\u2069'
      : '\u2068$name\u2069 · \u2068$source\u2069';
}

/// A match in the list: its title, where and when it is on, the names it
/// was found for, and whether it is on air or has a reminder.
class _MatchRow extends StatelessWidget {
  const _MatchRow({
    super.key,
    required this.event,
    required this.now,
    required this.format,
    required this.sourceNames,
    required this.reminded,
    required this.onSelect,
    required this.onMenu,
  });

  final MatchEvent event;
  final DateTime now;
  final DateFormat format;
  final Map<int, String> sourceNames;
  final bool reminded;
  final VoidCallback onSelect;
  final VoidCallback onMenu;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final onAir = event.isOnAt(now);
    // The channel shown: one that is on air when the event is.
    final airing = onAir
        ? event.airings.firstWhere((a) => a.programme.isOnAt(now))
        : event.airings.first;
    final programme = airing.programme;
    final timeLine = guideProgrammeTimes(l10n, locale, format, programme, now);
    final channels = event.airings.length;
    final where = channels == 1
        ? _channelLabel(airing, sourceNames)
        : '${_channelLabel(airing, const {})} · '
              '${l10n.matchesChannelsCount(channels)}';
    final names = event.keywords.join(' · ');

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Spacing.xxs),
      child: TvFocusable(
        focusScale: 1.02,
        semanticLabel: '${programme.title}, ${airing.channel.name}',
        onSelect: onSelect,
        onMenu: onMenu,
        child: Container(
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: Spacing.md,
            vertical: Spacing.sm,
          ),
          decoration: BoxDecoration(
            color: onAir ? AppColors.surfaceHigh : AppColors.surface,
            borderRadius: Radii.mdAll,
            border: onAir
                ? const BorderDirectional(
                    start: BorderSide(color: AppColors.accent, width: 3),
                  )
                : null,
          ),
          child: Row(
            children: [
              LogoImage(
                url: airing.channel.logo,
                name: airing.channel.name,
                size: 36,
              ),
              const SizedBox(width: Spacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    BidiText(programme.title, style: theme.titleSmall),
                    const SizedBox(height: Spacing.xxs),
                    Text(
                      '$where  ·  $timeLine',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.bodySmall,
                    ),
                    const SizedBox(height: Spacing.xxs),
                    BidiText(
                      names,
                      style: theme.labelSmall?.copyWith(
                        color: AppColors.accent,
                      ),
                    ),
                  ],
                ),
              ),
              if (onAir)
                const Padding(
                  padding: EdgeInsetsDirectional.only(start: Spacing.sm),
                  child: Icon(
                    Icons.play_circle_outline,
                    size: 22,
                    color: AppColors.accent,
                  ),
                )
              else if (reminded)
                Padding(
                  padding: const EdgeInsetsDirectional.only(start: Spacing.sm),
                  child: Tooltip(
                    message: l10n.guideReminderBadge,
                    child: const Icon(
                      Icons.notifications_active,
                      size: 20,
                      color: AppColors.accent,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Asks which channel of [event] to use; returns the airing, or null.
class _MatchAiringsDialog extends StatelessWidget {
  const _MatchAiringsDialog({
    required this.event,
    required this.now,
    required this.sourceNames,
  });

  final MatchEvent event;
  final DateTime now;
  final Map<int, String> sourceNames;

  static const _extent = 52.0;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    final airings = event.airings;
    return AlertDialog(
      key: const ValueKey('matches-airings'),
      title: BidiText(event.programme.title, maxLines: 2),
      contentPadding: const EdgeInsets.symmetric(vertical: Spacing.md),
      content: SizedBox(
        width: 440,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Spacing.lg),
              child: Text(l10n.matchesChooseChannel, style: theme.bodySmall),
            ),
            const SizedBox(height: Spacing.sm),
            SizedBox(
              height: (airings.length * _extent).clamp(_extent, 5 * _extent),
              child: ListView.builder(
                itemExtent: _extent,
                itemCount: airings.length,
                itemBuilder: (context, i) {
                  final airing = airings[i];
                  final onAir = airing.programme.isOnAt(now);
                  return Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: Spacing.md,
                      vertical: Spacing.xxs,
                    ),
                    child: TvFocusable(
                      key: ValueKey('matches-airing-$i'),
                      autofocus: i == 0,
                      focusScale: 1.02,
                      semanticLabel: airing.channel.name,
                      onSelect: () => Navigator.of(context).pop(airing),
                      child: Container(
                        padding: const EdgeInsetsDirectional.symmetric(
                          horizontal: Spacing.md,
                        ),
                        decoration: const BoxDecoration(
                          color: AppColors.surfaceHigh,
                          borderRadius: Radii.mdAll,
                        ),
                        child: Row(
                          children: [
                            LogoImage(
                              url: airing.channel.logo,
                              name: airing.channel.name,
                              size: 28,
                            ),
                            const SizedBox(width: Spacing.md),
                            Expanded(
                              child: Text(
                                _channelLabel(airing, sourceNames),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.titleSmall,
                              ),
                            ),
                            if (onAir)
                              const Icon(
                                Icons.play_circle_outline,
                                size: 20,
                                color: AppColors.accent,
                              ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          key: const ValueKey('matches-airings-close'),
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.commonClose),
        ),
      ],
    );
  }
}

/// Shows the saved teams and competitions: add one, remove one. Says where
/// they are kept (this device only) and how they are matched.
Future<void> showMatchesKeywordsDialog(BuildContext context) =>
    showDialog<void>(
      context: context,
      builder: (_) => const _MatchesKeywordsDialog(),
    );

class _MatchesKeywordsDialog extends ConsumerStatefulWidget {
  const _MatchesKeywordsDialog();

  static const _extent = 48.0;

  @override
  ConsumerState<_MatchesKeywordsDialog> createState() =>
      _MatchesKeywordsDialogState();
}

class _MatchesKeywordsDialogState
    extends ConsumerState<_MatchesKeywordsDialog> {
  final _controller = TextEditingController();
  final _fieldNode = FocusNode(debugLabel: 'matches-keyword-field');
  String? _error;
  bool _adding = false;

  @override
  void dispose() {
    _controller.dispose();
    _fieldNode.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    if (_adding) return;
    final l10n = AppLocalizations.of(context);
    setState(() => _adding = true);
    final MatchKeywordAdd result;
    try {
      result = await ref
          .read(matchesKeywordsProvider.notifier)
          .add(_controller.text);
    } finally {
      if (mounted) setState(() => _adding = false);
    }
    if (!mounted) return;
    setState(() {
      _error = switch (result) {
        MatchKeywordAdd.added => null,
        MatchKeywordAdd.invalid => l10n.matchesKeywordInvalid,
        MatchKeywordAdd.duplicate => l10n.matchesKeywordDuplicate,
        MatchKeywordAdd.full => l10n.matchesKeywordFull(kMatchesKeywordLimit),
      };
    });
    if (result == MatchKeywordAdd.added) {
      _controller.clear();
      // Ready for the next name.
      _fieldNode.requestFocus();
    }
  }

  @override
  Widget build(BuildContext context) {
    const extent = _MatchesKeywordsDialog._extent;
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    final keywords =
        ref.watch(matchesKeywordsProvider) ?? const <MatchKeyword>[];
    // A TV screen is short: fewer rows before the list scrolls.
    final rows = MediaQuery.sizeOf(context).height < 600 ? 3 : 5;
    return AlertDialog(
      key: const ValueKey('matches-keywords'),
      scrollable: true,
      title: Text(l10n.matchesEditKeywords),
      content: SizedBox(
        width: 460,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TvTextField(
                    key: const ValueKey('matches-keyword-field'),
                    controller: _controller,
                    focusNode: _fieldNode,
                    autofocus: true,
                    textInputAction: TextInputAction.done,
                    decoration: InputDecoration(
                      labelText: l10n.matchesKeywordHint,
                      helperText: l10n.matchesKeywordExample,
                      helperMaxLines: 2,
                      errorText: _error,
                      errorMaxLines: 2,
                    ),
                    onChanged: (_) {
                      if (_error != null) setState(() => _error = null);
                    },
                    onSubmitted: (_) => unawaited(_add()),
                  ),
                ),
                const SizedBox(width: Spacing.sm),
                Padding(
                  padding: const EdgeInsets.only(top: Spacing.sm),
                  child: FilledButton(
                    key: const ValueKey('matches-keyword-add'),
                    onPressed: _adding ? null : () => unawaited(_add()),
                    child: Text(l10n.commonAdd),
                  ),
                ),
              ],
            ),
            const SizedBox(height: Spacing.md),
            if (keywords.isEmpty)
              Text(
                l10n.matchesKeywordsEmpty,
                key: const ValueKey('matches-keywords-empty'),
                style: theme.bodyMedium,
              )
            else
              SizedBox(
                height: (keywords.length * extent).clamp(extent, rows * extent),
                child: ListView.builder(
                  itemExtent: extent,
                  itemCount: keywords.length,
                  itemBuilder: (context, i) {
                    final keyword = keywords[i];
                    return Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: Spacing.xxs,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Container(
                              height: double.infinity,
                              alignment: AlignmentDirectional.centerStart,
                              padding: const EdgeInsetsDirectional.symmetric(
                                horizontal: Spacing.md,
                              ),
                              decoration: const BoxDecoration(
                                color: AppColors.surfaceHigh,
                                borderRadius: Radii.mdAll,
                              ),
                              child: BidiText(
                                keyword.text,
                                key: ValueKey('matches-keyword-$i'),
                                style: theme.titleSmall,
                              ),
                            ),
                          ),
                          const SizedBox(width: Spacing.xs),
                          TvFocusable(
                            key: ValueKey('matches-keyword-remove-$i'),
                            focusScale: 1.05,
                            semanticLabel: l10n.matchesKeywordRemove(
                              keyword.text,
                            ),
                            onSelect: () => unawaited(
                              ref
                                  .read(matchesKeywordsProvider.notifier)
                                  .remove(keyword),
                            ),
                            child: Tooltip(
                              message: l10n.matchesKeywordRemove(keyword.text),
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
            const SizedBox(height: Spacing.md),
            Text(
              l10n.matchesLocalNote,
              key: const ValueKey('matches-local-note'),
              style: theme.bodySmall?.copyWith(color: AppColors.textSecondary),
            ),
          ],
        ),
      ),
      actions: [
        FilledButton(
          key: const ValueKey('matches-keywords-close'),
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.commonClose),
        ),
      ],
    );
  }
}
