// Programme search across the active source's stored TV guide.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../../app/form_factor.dart';
import '../../app/providers.dart';
import '../../core/db/app_db.dart';
import '../../core/db/queries/guide_queries.dart';
import '../../core/text/normalize.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../player/ui/play_request.dart';
import '../../sources/models.dart';
import '../../sources/source_repository.dart';
import '../../theme/tokens.dart';
import '../../tv/focus_watchdog.dart';
import '../../tv/pane_scope.dart';
import '../../tv/tv_focusable.dart';
import '../../tv/tv_text_field.dart';
import '../../widgets/bidi_text.dart';
import '../../widgets/logo_image.dart';
import '../../widgets/section_header.dart';
import '../../widgets/states.dart';
import 'guide_catchup.dart';
import 'guide_format.dart';
import 'guide_reminders.dart';
import 'guide_widgets.dart';
import 'providers.dart';

/// Opens the Guide programme search page for [source].
Future<void> openGuideSearch(
  BuildContext context, {
  required SourceView source,
}) => Navigator.of(context).push<void>(
  MaterialPageRoute<void>(
    settings: const RouteSettings(name: GuideSearchPage.routeName),
    builder: (_) =>
        GuideSearchPage(sourceId: source.id, sourceKind: source.kind),
  ),
);

/// Searches programmes in the TV guide of [sourceId] across title, subtitle
/// and description (case-insensitive with Arabic folding).
///
/// Works on TV (D-pad / [TvTextField] + [PaneScope]), Windows and phones.
/// Selecting an on-air hit plays the channel; selecting an upcoming or earlier
/// hit opens its details (with catch-up playback or reminder toggle).
class GuideSearchPage extends ConsumerStatefulWidget {
  const GuideSearchPage({
    super.key,
    required this.sourceId,
    required this.sourceKind,
  });

  static const routeName = '/guide/search';
  static const debounce = Duration(milliseconds: 250);
  static const resultLimit = 80;

  final int sourceId;
  final SourceKind sourceKind;

  @override
  ConsumerState<GuideSearchPage> createState() => _GuideSearchPageState();
}

class _GuideSearchPageState extends ConsumerState<GuideSearchPage> {
  final _controller = TextEditingController();
  final _fieldNode = FocusNode(debugLabel: 'guide-search-field');
  final _fieldPane = GlobalKey<PaneScopeState>();
  final _resultsPane = GlobalKey<PaneScopeState>();
  Timer? _debounce;
  int _seq = 0;
  bool _searching = false;
  String _query = '';
  List<GuideSearchHit> _hits = const [];
  FocusWatchdogState? _watchdog;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final watchdog = FocusWatchdog.maybeOf(context);
    if (watchdog != _watchdog) {
      _watchdog?.unregister(_fieldNode);
      _watchdog = watchdog?..register(_fieldNode);
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _watchdog?.unregister(_fieldNode);
    _controller.dispose();
    _fieldNode.dispose();
    super.dispose();
  }

  void _onChanged(String text) {
    _debounce?.cancel();
    _debounce = Timer(GuideSearchPage.debounce, () => unawaited(_run(text)));
  }

  void _onSubmitted(String text) {
    _debounce?.cancel();
    unawaited(_run(text));
  }

  Future<void> _run(String text) async {
    final query = text.trim();
    final seq = ++_seq;
    if (normalizeForSearch(query).isEmpty) {
      setState(() {
        _query = '';
        _hits = const [];
        _searching = false;
      });
      return;
    }
    setState(() => _searching = true);
    List<GuideSearchHit> hits;
    try {
      final now = ref.read(clockProvider).now();
      hits = await ref
          .read(databaseProvider)
          .searchProgrammes(
            widget.sourceId,
            query,
            now: now,
            limit: GuideSearchPage.resultLimit,
          );
    } on Object catch (e, st) {
      ref.read(ringLogProvider).error('Guide search failed', e, st);
      hits = const [];
    }
    if (!mounted || seq != _seq) return;
    setState(() {
      _query = query;
      _hits = hits;
      _searching = false;
    });
  }

  void _playLive(ChannelRow channel) {
    if (!mounted) return;
    final request = PlayRequest(
      sourceId: widget.sourceId,
      item: channel.toPlayable(),
      title: channel.name,
    );
    unawaited(ref.read(guidePlayerProvider)(context, request));
  }

  void _playCatchup(GuideSearchHit hit) {
    if (!mounted) return;
    final request = guideCatchupPlayRequest(
      sourceId: widget.sourceId,
      channel: hit.channel,
      programme: hit.programme,
    );
    unawaited(ref.read(guidePlayerProvider)(context, request));
  }

  void _selectHit(GuideSearchHit hit, DateFormat format) {
    final now = ref.read(clockProvider).now();
    if (hit.programme.isOnAt(now)) {
      _playLive(hit.channel);
      return;
    }
    _showHitInfo(hit, format, now);
  }

  void _showHitInfo(GuideSearchHit hit, DateFormat format, DateTime now) {
    final status = catchupStatusOf(
      sourceKind: widget.sourceKind,
      channel: hit.channel,
      programme: hit.programme,
      now: now,
    );
    final upcoming = hit.programme.start.isAfter(now);
    final reminders = ref.read(guideRemindersProvider.notifier);
    final hasReminder = upcoming
        ? reminders.hasReminder(
            widget.sourceId,
            hit.channel.key,
            hit.programme.start,
          )
        : null;
    unawaited(
      showGuideProgrammeInfo(
        context,
        channel: hit.channel,
        programme: hit.programme,
        now: now,
        timeFormat: format,
        onWatch: () => _playLive(hit.channel),
        catchupStatus: status,
        catchupDays: hit.channel.catchupDays,
        onWatchCatchup: status == CatchupStatus.available
            ? () => _playCatchup(hit)
            : null,
        hasReminder: hasReminder,
        onToggleReminder: upcoming
            ? () => reminders.toggle(
                GuideReminder.fromProgramme(
                  sourceId: widget.sourceId,
                  channel: hit.channel,
                  programme: hit.programme,
                ),
              )
            : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tv = FormFactorScope.isTv(context);
    final format = guideTimeFormat(context);
    final now = ref.read(clockProvider).now();
    final reminders = ref.watch(guideRemindersProvider);
    final remindedIds = {for (final r in reminders) r.id};

    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PaneScope(
          key: _fieldPane,
          debugLabel: 'guide-search-field',
          onExitDown: () => _resultsPane.currentState?.requestFocus(),
          child: Padding(
            padding: const EdgeInsets.all(Spacing.md),
            child: TvTextField(
              key: const ValueKey('guide-search-field'),
              controller: _controller,
              focusNode: _fieldNode,
              autofocus: true,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                labelText: l10n.guideSearch,
                hintText: l10n.guideSearchHint,
                prefixIcon: const Icon(Icons.search),
              ),
              onChanged: _onChanged,
              onSubmitted: _onSubmitted,
            ),
          ),
        ),
        SizedBox(
          height: 2,
          child: _searching
              ? const LinearProgressIndicator(minHeight: 2)
              : null,
        ),
        Expanded(
          child: PaneScope(
            key: _resultsPane,
            debugLabel: 'guide-search-results',
            onExitUp: () => _fieldNode.requestFocus(),
            child: _buildResults(l10n, format, now, remindedIds),
          ),
        ),
      ],
    );

    final scaffold = Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: !tv,
        titleSpacing: tv ? TvLayout.overscanHorizontal : null,
        title: Text(l10n.guideSearch),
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

  Widget _buildResults(
    AppLocalizations l10n,
    DateFormat format,
    DateTime now,
    Set<String> remindedIds,
  ) {
    if (_query.isEmpty) {
      return EmptyView(message: l10n.guideSearchHint, icon: Icons.search);
    }
    if (_hits.isEmpty) {
      return EmptyView(
        message: l10n.guideSearchEmpty(_query),
        icon: Icons.search_off,
      );
    }
    final onAir = <GuideSearchHit>[];
    final upcoming = <GuideSearchHit>[];
    final past = <GuideSearchHit>[];
    for (final h in _hits) {
      if (h.programme.isOnAt(now)) {
        onAir.add(h);
      } else if (h.programme.start.isAfter(now)) {
        upcoming.add(h);
      } else {
        past.add(h);
      }
    }

    var rowIndex = 0;
    Widget buildRow(GuideSearchHit hit) {
      final i = rowIndex++;
      final status = catchupStatusOf(
        sourceKind: widget.sourceKind,
        channel: hit.channel,
        programme: hit.programme,
        now: now,
      );
      final reminded = remindedIds.contains(
        reminderIdFor(widget.sourceId, hit.channel.key, hit.programme.start),
      );
      return _GuideSearchRow(
        key: ValueKey('guide-search-hit-$i'),
        hit: hit,
        now: now,
        format: format,
        canCatchup: status == CatchupStatus.available,
        reminded: reminded,
        onSelect: () => _selectHit(hit, format),
        onMenu: () => _showHitInfo(hit, format, now),
      );
    }

    return ListView(
      key: ValueKey('guide-search-results-$_query'),
      padding: const EdgeInsets.symmetric(horizontal: Spacing.md),
      children: [
        if (onAir.isNotEmpty) ...[
          SectionHeader(l10n.guideNow, trailing: Text('${onAir.length}')),
          for (final h in onAir) buildRow(h),
        ],
        if (upcoming.isNotEmpty) ...[
          SectionHeader(
            l10n.guideSearchUpcoming,
            trailing: Text('${upcoming.length}'),
          ),
          for (final h in upcoming) buildRow(h),
        ],
        if (past.isNotEmpty) ...[
          SectionHeader(l10n.guideSearchPast, trailing: Text('${past.length}')),
          for (final h in past) buildRow(h),
        ],
        const SizedBox(height: Spacing.lg),
      ],
    );
  }
}

class _GuideSearchRow extends StatelessWidget {
  const _GuideSearchRow({
    super.key,
    required this.hit,
    required this.now,
    required this.format,
    required this.canCatchup,
    required this.reminded,
    required this.onSelect,
    required this.onMenu,
  });

  final GuideSearchHit hit;
  final DateTime now;
  final DateFormat format;
  final bool canCatchup;
  final bool reminded;
  final VoidCallback onSelect;
  final VoidCallback onMenu;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final onAir = hit.programme.isOnAt(now);
    final timeLine = guideProgrammeTimes(
      l10n,
      locale,
      format,
      hit.programme,
      now,
    );
    final channelLabel = hit.channel.num == null
        ? hit.channel.name
        : '${hit.channel.num}  ${hit.channel.name}';

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Spacing.xxs),
      child: TvFocusable(
        focusScale: 1.02,
        semanticLabel: '${hit.programme.title}, ${hit.channel.name}',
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
                url: hit.channel.logo,
                name: hit.channel.name,
                size: 36,
              ),
              const SizedBox(width: Spacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    BidiText(hit.programme.title, style: theme.titleSmall),
                    const SizedBox(height: Spacing.xxs),
                    Text(
                      '\u2068$channelLabel\u2069  ·  $timeLine',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.bodySmall,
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
              else if (canCatchup)
                Padding(
                  padding: const EdgeInsetsDirectional.only(start: Spacing.sm),
                  child: Tooltip(
                    message: l10n.guideCatchup,
                    child: const Icon(
                      Icons.replay,
                      size: 20,
                      color: AppColors.accent,
                    ),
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
