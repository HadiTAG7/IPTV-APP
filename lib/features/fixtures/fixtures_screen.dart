// "Matches": the week's football schedule (today and the next six days),
// and from a match, the channels of the user's sources that show it.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../../app/home_shell.dart';
import '../../app/providers.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../player/ui/play_request.dart';
import '../../sources/source_repository.dart';
import '../../theme/tokens.dart';
import '../../tv/pane_scope.dart';
import '../../tv/tv_focusable.dart';
import '../../widgets/bidi_text.dart';
import '../../widgets/logo_image.dart';
import '../../widgets/section_header.dart';
import '../../widgets/states.dart';
import '../guide/guide_format.dart';
import '../guide/guide_reminders.dart';
import '../guide/guide_widgets.dart';
import '../guide/matches_keywords.dart';
import '../guide/matches_page.dart' show openGuideMatches;
import '../guide/providers.dart';
import 'fixtures_channels.dart';
import 'fixtures_feed.dart' show kFixturesDays;
import 'fixtures_model.dart';
import 'fixtures_store.dart';

/// How often the open page looks at the clock (live badges) and whether
/// the schedule went stale (scores while a match is on, the next day).
const kFixturesTick = Duration(minutes: 1);

/// The week's matches ([fixturesProvider]).
///
/// * A header picks the day (today and the next six), the competitions
///   (the main ones, or all), opens "My matches" and reads the schedule
///   again.
/// * Each day lists the user's teams' matches first ([matchesKeywordsProvider]),
///   then every competition's, with the kick-off time, or the score and
///   minute while on.
/// * Choosing a match lists the channels that show it
///   ([FixtureChannelQueries.fixtureChannels]); choosing one plays it, or,
///   for a match found in the guide that has not started, shows the guide
///   programme with "Set reminder" and "Watch channel".
///
/// Works with a remote ([PaneScope], [TvFocusable]), a mouse and touch.
class FixturesScreen extends ConsumerStatefulWidget {
  const FixturesScreen({super.key});

  @override
  ConsumerState<FixturesScreen> createState() => _FixturesScreenState();
}

class _FixturesScreenState extends ConsumerState<FixturesScreen> {
  final _headerPane = GlobalKey<PaneScopeState>();
  final _resultsPane = GlobalKey<PaneScopeState>();
  Timer? _tick;
  late DateTime _now;

  /// 0 = today.
  int _day = 0;
  bool _all = false;

  @override
  void initState() {
    super.initState();
    _now = ref.read(clockProvider).now();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(ref.read(fixturesProvider.notifier).refresh());
    });
    _tick = Timer.periodic(kFixturesTick, (_) {
      if (!mounted) return;
      setState(() => _now = ref.read(clockProvider).now());
      unawaited(ref.read(fixturesProvider.notifier).refresh());
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  void _refresh() =>
      unawaited(ref.read(fixturesProvider.notifier).refresh(force: true));

  void _setDay(int day) {
    if (day == _day) return;
    setState(() => _day = day);
  }

  /// The local day [_day] days after today.
  ({DateTime start, DateTime end}) _window(int day) =>
      localDayOf(_now, offset: day);

  /// The matches shown for [day]: those starting that local day; today
  /// also keeps the ones still on that started before it.
  List<Fixture> _fixturesOf(List<Fixture> all, int day) {
    final w = _window(day);
    return [
      for (final f in all)
        if ((!f.start.isBefore(w.start) && f.start.isBefore(w.end)) ||
            (day == 0 && f.start.isBefore(w.start) && f.isOnAt(_now)))
          f,
    ];
  }

  bool _isFavorite(Fixture f, List<MatchKeyword> keywords) {
    if (keywords.isEmpty) return false;
    final names = [
      ...f.home.guideNames,
      ...f.away.guideNames,
      f.competitionName(true),
      f.competitionName(false),
    ].map(foldForMatches).toList();
    return keywords.any((k) => names.any(k.matches));
  }

  // -------------------------------------------------------------------------
  // Channels.

  Future<void> _openFixture(Fixture fixture) async {
    final arabic = _isArabic(context);
    final picked = await showDialog<FixtureChannel>(
      context: context,
      builder: (_) => _FixtureChannelsDialog(fixture: fixture, arabic: arabic),
    );
    if (picked == null || !mounted) return;
    final now = ref.read(clockProvider).now();
    final programme = picked.programme;
    final startsSoon = !fixture.start.isAfter(
      now.add(const Duration(minutes: 15)),
    );
    if (programme == null || startsSoon || programme.isOnAt(now)) {
      _play(picked);
      return;
    }
    final reminders = ref.read(guideRemindersProvider.notifier);
    final upcoming = programme.start.isAfter(now);
    unawaited(
      showGuideProgrammeInfo(
        context,
        channel: picked.channel,
        programme: programme,
        now: now,
        timeFormat: guideTimeFormat(context),
        onWatch: () => _play(picked),
        hasReminder: upcoming
            ? reminders.hasReminder(
                picked.sourceId,
                picked.channel.key,
                programme.start,
              )
            : null,
        onToggleReminder: upcoming
            ? () => reminders.toggle(
                GuideReminder.fromProgramme(
                  sourceId: picked.sourceId,
                  channel: picked.channel,
                  programme: programme,
                ),
              )
            : null,
      ),
    );
  }

  void _play(FixtureChannel c) {
    if (!mounted) return;
    final request = PlayRequest(
      sourceId: c.sourceId,
      item: c.channel.toPlayable(),
      title: c.channel.name,
    );
    unawaited(ref.read(guidePlayerProvider)(context, request));
  }

  // -------------------------------------------------------------------------
  // Build.

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final state = ref.watch(fixturesProvider);
    final keywords = ref.watch(matchesKeywordsProvider) ?? const [];
    final inShell = HomeBackScope.maybeOf(context) != null;
    // Pushed pages have an app bar; in a shell tab the page names itself.
    final title = inShell && isLargeLayout(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PaneScope(
          key: _headerPane,
          debugLabel: 'fixtures-header',
          // In a shell tab the rail keeps focus until the user moves in.
          autofocus: !inShell,
          onExitDown: () => _resultsPane.currentState?.requestFocus(),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              Spacing.md,
              Spacing.md,
              Spacing.md,
              Spacing.sm,
            ),
            child: title
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        l10n.fixturesTitle,
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      const SizedBox(height: Spacing.sm),
                      _header(l10n, state),
                    ],
                  )
                : _header(l10n, state),
          ),
        ),
        SizedBox(
          height: 2,
          child: state.loading
              ? const LinearProgressIndicator(minHeight: 2)
              : null,
        ),
        Expanded(
          child: PaneScope(
            key: _resultsPane,
            debugLabel: 'fixtures-results',
            onExitUp: () => _headerPane.currentState?.requestFocus(),
            child: _results(l10n, state, keywords),
          ),
        ),
      ],
    );
  }

  Widget _header(AppLocalizations l10n, FixturesState state) {
    final locale = Localizations.localeOf(context).toLanguageTag();
    final dayFormat = DateFormat('EEE d', locale);
    final theme = Theme.of(context).textTheme;
    final fetchedAt = state.snapshot?.fetchedAt;
    return Wrap(
      spacing: Spacing.sm,
      runSpacing: Spacing.sm,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (var i = 0; i < kFixturesDays; i++)
          _Chip(
            key: ValueKey('fixtures-day-$i'),
            label: switch (i) {
              0 => l10n.guideToday,
              1 => l10n.guideTomorrow,
              _ => dayFormat.format(_window(i).start.toLocal()),
            },
            selected: i == _day,
            onSelect: () => _setDay(i),
          ),
        const SizedBox(width: Spacing.sm),
        _Chip(
          key: const ValueKey('fixtures-top'),
          label: l10n.fixturesTopCompetitions,
          selected: !_all,
          onSelect: () => setState(() => _all = false),
        ),
        _Chip(
          key: const ValueKey('fixtures-all'),
          label: l10n.fixturesAllCompetitions,
          selected: _all,
          onSelect: () => setState(() => _all = true),
        ),
        GuideHeaderButton(
          key: const ValueKey('fixtures-my-teams'),
          icon: Icons.groups_outlined,
          label: l10n.matchesTitle,
          onSelect: () => unawaited(openGuideMatches(context)),
        ),
        GuideHeaderButton(
          key: const ValueKey('fixtures-refresh'),
          icon: Icons.refresh,
          label: l10n.fixturesRefresh,
          busy: state.loading,
          onSelect: _refresh,
        ),
        if (fetchedAt != null)
          Text(
            l10n.fixturesUpdated(
              guideTimeFormat(context).format(fetchedAt.toLocal()),
            ),
            key: const ValueKey('fixtures-updated'),
            style: theme.bodySmall?.copyWith(color: AppColors.textSecondary),
          ),
      ],
    );
  }

  Widget _results(
    AppLocalizations l10n,
    FixturesState state,
    List<MatchKeyword> keywords,
  ) {
    final snapshot = state.snapshot;
    if (snapshot == null) {
      if (state.failed) {
        return ErrorView(
          key: const ValueKey('fixtures-failed'),
          message: l10n.fixturesFailedEmpty,
          autofocusRetry: false,
          onRetry: _refresh,
        );
      }
      return LoadingView(message: l10n.fixturesLoading);
    }

    final arabic = _isArabic(context);
    final format = guideTimeFormat(context);
    final theme = Theme.of(context).textTheme;
    final ofDay = _fixturesOf(snapshot.fixtures, _day);
    final favorites = [
      for (final f in ofDay)
        if (_isFavorite(f, keywords)) f,
    ];
    final favoriteIds = {for (final f in favorites) f.id};
    final shown = [
      for (final f in ofDay)
        if (!favoriteIds.contains(f.id) && (_all || f.featured)) f,
    ];

    final note = theme.bodySmall?.copyWith(color: AppColors.textSecondary);
    final children = <Widget>[
      if (state.failed)
        Padding(
          padding: const EdgeInsets.only(top: Spacing.sm),
          child: Text(
            l10n.fixturesFailed,
            key: const ValueKey('fixtures-stale'),
            style: note?.copyWith(color: AppColors.warning),
          ),
        ),
    ];
    var index = 0;
    Widget row(Fixture f) => _FixtureRow(
      key: ValueKey('fixtures-row-${index++}'),
      fixture: f,
      now: _now,
      format: format,
      arabic: arabic,
      onSelect: () => unawaited(_openFixture(f)),
    );

    if (favorites.isNotEmpty) {
      children
        ..add(
          SectionHeader(
            l10n.fixturesFavoriteSection,
            trailing: Text('${favorites.length}'),
          ),
        )
        ..addAll(favorites.map(row));
    }

    // On now, first.
    final onNow = [
      for (final f in shown)
        if (f.isOnAt(_now)) f,
    ];
    if (onNow.isNotEmpty) {
      children
        ..add(SectionHeader(l10n.guideNow, trailing: Text('${onNow.length}')))
        ..addAll(onNow.map(row));
    }

    // Then by competition: the known ones in their order, then the others
    // by name; inside, by kick-off.
    final groups = <String, List<Fixture>>{};
    for (final f in shown) {
      if (f.isOnAt(_now)) continue;
      final key = f.competition != null
          ? 'k${f.competition!.rank.toString().padLeft(4, '0')}'
          : 'z${f.leagueName.toLowerCase()}';
      groups.putIfAbsent(key, () => []).add(f);
    }
    final keys = groups.keys.toList()..sort();
    for (final key in keys) {
      final list = groups[key]!;
      final name = list.first.competitionName(arabic);
      children
        ..add(
          SectionHeader(
            name.isEmpty ? l10n.fixturesOtherCompetitions : name,
            trailing: Text('${list.length}'),
          ),
        )
        ..addAll(list.map(row));
    }

    if (favorites.isEmpty && shown.isEmpty) {
      final hidden = ofDay.length;
      return EmptyView(
        key: const ValueKey('fixtures-empty'),
        icon: Icons.event_busy_outlined,
        message: !_all && hidden > 0
            ? l10n.fixturesEmptyDayTop
            : l10n.fixturesEmptyDay,
        action: !_all && hidden > 0
            ? FilledButton.icon(
                key: const ValueKey('fixtures-show-all'),
                onPressed: () => setState(() => _all = true),
                icon: const Icon(Icons.public),
                label: Text(l10n.fixturesAllCompetitions),
              )
            : null,
      );
    }

    children.addAll([
      const SizedBox(height: Spacing.md),
      Text(
        l10n.fixturesSourceNote,
        key: const ValueKey('fixtures-note'),
        style: note,
      ),
      const SizedBox(height: Spacing.lg),
    ]);
    return ListView(
      key: ValueKey('fixtures-list-$_day-$_all'),
      padding: const EdgeInsets.symmetric(horizontal: Spacing.md),
      children: children,
    );
  }
}

bool _isArabic(BuildContext context) =>
    Localizations.localeOf(context).languageCode == 'ar';

/// A choice in the header.
class _Chip extends StatelessWidget {
  const _Chip({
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

/// A match: kick-off time (or the minute and score), the two teams and
/// their logos.
class _FixtureRow extends StatelessWidget {
  const _FixtureRow({
    super.key,
    required this.fixture,
    required this.now,
    required this.format,
    required this.arabic,
    required this.onSelect,
  });

  final Fixture fixture;
  final DateTime now;
  final DateFormat format;
  final bool arabic;
  final VoidCallback onSelect;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    final f = fixture;
    final live = f.isOnAt(now);
    final home = f.home.display(arabic);
    final away = f.away.display(arabic);
    final time = format.format(f.start.toLocal());
    final status = switch (f.state) {
      _ when live => f.clock ?? l10n.fixturesLive,
      FixtureState.finished => l10n.fixturesFinished,
      FixtureState.off => l10n.fixturesOff,
      _ => time,
    };
    final middle = f.hasScore ? '${f.homeScore} - ${f.awayScore}' : '×';
    final teamStyle = theme.titleSmall;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Spacing.xxs),
      child: TvFocusable(
        focusScale: 1.02,
        semanticLabel: '$home - $away, $status',
        onSelect: onSelect,
        child: Container(
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: Spacing.md,
            vertical: Spacing.sm,
          ),
          decoration: BoxDecoration(
            color: live ? AppColors.surfaceHigh : AppColors.surface,
            borderRadius: Radii.mdAll,
            border: live
                ? const BorderDirectional(
                    start: BorderSide(color: AppColors.accent, width: 3),
                  )
                : null,
          ),
          child: Row(
            children: [
              SizedBox(
                width: 64,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      status,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.labelLarge?.copyWith(
                        color: live ? AppColors.accent : null,
                        fontWeight: live ? FontWeight.bold : null,
                      ),
                    ),
                    if (f.state != FixtureState.scheduled || live)
                      Text(
                        time,
                        style: theme.labelSmall?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: Spacing.sm),
              Expanded(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Flexible(
                      child: BidiText(
                        home,
                        maxLines: 1,
                        textAlign: TextAlign.end,
                        style: teamStyle,
                      ),
                    ),
                    const SizedBox(width: Spacing.sm),
                    LogoImage(url: f.home.logo, name: f.home.name, size: 28),
                  ],
                ),
              ),
              Container(
                constraints: const BoxConstraints(minWidth: 56),
                padding: const EdgeInsets.symmetric(horizontal: Spacing.sm),
                alignment: Alignment.center,
                child: Text(
                  middle,
                  // Scores read left to right like the teams' order.
                  textDirection: TextDirection.ltr,
                  style: theme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: live ? AppColors.accent : null,
                  ),
                ),
              ),
              Expanded(
                child: Row(
                  children: [
                    LogoImage(url: f.away.logo, name: f.away.name, size: 28),
                    const SizedBox(width: Spacing.sm),
                    Flexible(
                      child: BidiText(away, maxLines: 1, style: teamStyle),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: Spacing.sm),
              Icon(
                live ? Icons.play_circle_outline : Icons.live_tv_outlined,
                size: 20,
                color: live ? AppColors.accent : AppColors.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The channels of a match; returns the one chosen.
class _FixtureChannelsDialog extends ConsumerStatefulWidget {
  const _FixtureChannelsDialog({required this.fixture, required this.arabic});

  final Fixture fixture;
  final bool arabic;

  @override
  ConsumerState<_FixtureChannelsDialog> createState() =>
      _FixtureChannelsDialogState();
}

class _FixtureChannelsDialogState
    extends ConsumerState<_FixtureChannelsDialog> {
  List<FixtureChannel>? _channels;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    try {
      final active = ref.read(activeSourceIdProvider);
      final sources = ref.read(sourcesProvider).value ?? const <SourceView>[];
      final order = [
        ?active,
        for (final s in sources)
          if (s.id != active) s.id,
      ];
      final channels = await ref
          .read(databaseProvider)
          .fixtureChannels(widget.fixture, sourceOrder: order);
      if (mounted) setState(() => _channels = channels);
    } catch (e, st) {
      ref
          .read(ringLogProvider)
          .error('Matches: finding channels failed', e, st);
      if (mounted) setState(() => _failed = true);
    }
  }

  /// Source names by id, when there is more than one source.
  Map<int, String> _sourceNames() {
    final sources = ref.read(sourcesProvider).value ?? const <SourceView>[];
    if (sources.length < 2) return const {};
    return {for (final s in sources) s.id: s.name};
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    final f = widget.fixture;
    final title =
        '${f.home.display(widget.arabic)} × ${f.away.display(widget.arabic)}';
    final format = guideTimeFormat(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final now = ref.read(clockProvider).now();
    final when =
        '${f.competitionName(widget.arabic)} · '
        '${guideDayLabel(l10n, locale, f.start, now)} '
        '${format.format(f.start.toLocal())}';

    final channels = _channels;
    Widget body;
    if (_failed) {
      body = Text(l10n.fixturesChannelsFailed, style: theme.bodyMedium);
    } else if (channels == null) {
      body = Row(
        children: [
          const SizedBox.square(
            dimension: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          const SizedBox(width: Spacing.md),
          Expanded(child: Text(l10n.fixturesChannelsSearching)),
        ],
      );
    } else if (channels.isEmpty) {
      body = Text(
        l10n.fixturesChannelsNone,
        key: const ValueKey('fixtures-channels-none'),
        style: theme.bodyMedium,
      );
    } else {
      final names = _sourceNames();
      final items = <Widget>[];
      FixtureChannelKind? kind;
      var i = 0;
      for (final c in channels) {
        if (c.kind != kind) {
          kind = c.kind;
          items.add(
            Padding(
              padding: const EdgeInsets.only(
                top: Spacing.sm,
                bottom: Spacing.xxs,
              ),
              child: Text(
                switch (c.kind) {
                  FixtureChannelKind.confirmed =>
                    l10n.fixturesChannelsConfirmed,
                  FixtureChannelKind.likely => l10n.fixturesChannelsLikely,
                  FixtureChannelKind.broadcaster =>
                    l10n.fixturesChannelsBroadcaster,
                  FixtureChannelKind.international =>
                    l10n.fixturesChannelsInternational,
                },
                style: theme.labelMedium?.copyWith(
                  color:
                      c.kind == FixtureChannelKind.broadcaster ||
                          c.kind == FixtureChannelKind.international
                      ? AppColors.textSecondary
                      : AppColors.accent,
                ),
              ),
            ),
          );
        }
        final index = i++;
        final source = names[c.sourceId];
        final label = c.channel.num == null
            ? c.channel.name
            : '${c.channel.num}  ${c.channel.name}';
        items.add(
          Padding(
            padding: const EdgeInsets.symmetric(vertical: Spacing.xxs),
            child: TvFocusable(
              key: ValueKey('fixtures-channel-$index'),
              autofocus: index == 0,
              focusScale: 1.02,
              semanticLabel: c.channel.name,
              onSelect: () => Navigator.of(context).pop(c),
              child: Container(
                height: 48,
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
                      url: c.channel.logo,
                      name: c.channel.name,
                      size: 28,
                    ),
                    const SizedBox(width: Spacing.md),
                    Expanded(
                      child: Text(
                        source == null
                            ? '\u2068$label\u2069'
                            : '\u2068$label\u2069 · \u2068$source\u2069',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.titleSmall,
                      ),
                    ),
                    const Icon(
                      Icons.play_circle_outline,
                      size: 20,
                      color: AppColors.accent,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }
      body = ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 320),
        child: ListView(shrinkWrap: true, children: items),
      );
    }

    return AlertDialog(
      key: const ValueKey('fixtures-channels'),
      title: BidiText(title, maxLines: 2),
      content: SizedBox(
        width: 460,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            BidiText(when, style: theme.bodySmall),
            const SizedBox(height: Spacing.sm),
            body,
          ],
        ),
      ),
      actions: [
        TextButton(
          key: const ValueKey('fixtures-channels-close'),
          autofocus: channels != null && channels.isEmpty,
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.commonClose),
        ),
      ],
    );
  }
}
