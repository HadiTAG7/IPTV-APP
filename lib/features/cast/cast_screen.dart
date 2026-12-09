// "Cast to TV": picking a TV on the network, and the remote that runs the
// cast from this device.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/gen/app_localizations.dart';
import '../../player/ui/player_route.dart';
import '../../theme/tokens.dart';
import 'cast_controller.dart';
import 'cast_models.dart';

/// Searches the network and returns the TV picked (null: cancelled).
Future<CastDevice?> showCastDevicePicker(BuildContext context) =>
    showDialog<CastDevice>(
      context: context,
      builder: (_) => const _CastPickerDialog(),
    );

class _CastPickerDialog extends ConsumerStatefulWidget {
  const _CastPickerDialog();

  @override
  ConsumerState<_CastPickerDialog> createState() => _CastPickerDialogState();
}

class _CastPickerDialogState extends ConsumerState<_CastPickerDialog> {
  final _devices = <CastDevice>[];
  StreamSubscription<CastDevice>? _search;
  var _searching = false;

  @override
  void initState() {
    super.initState();
    _start();
  }

  void _start() {
    unawaited(_search?.cancel());
    setState(() {
      _devices.clear();
      _searching = true;
    });
    _search = ref
        .read(castDiscoveryProvider)
        .search()
        .listen(
          (d) {
            if (mounted) setState(() => _devices.add(d));
          },
          onError: (_) {},
          onDone: () {
            if (mounted) setState(() => _searching = false);
          },
        );
  }

  @override
  void dispose() {
    unawaited(_search?.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final casting = ref.watch(castControllerProvider);
    return AlertDialog(
      key: const ValueKey('cast-picker'),
      title: Text(l10n.castTitle),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (casting != null)
              Padding(
                padding: const EdgeInsets.only(bottom: Spacing.sm),
                child: Text(
                  l10n.castNowOn(casting.device.name),
                  style: theme.textTheme.bodySmall,
                ),
              ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final (i, d) in _devices.indexed)
                    ListTile(
                      key: ValueKey('cast-device-$i'),
                      autofocus: i == 0,
                      leading: Icon(
                        d.kind == CastKind.chromecast ? Icons.cast : Icons.tv,
                      ),
                      title: Text(d.name),
                      subtitle: Text(
                        [
                          d.kind == CastKind.chromecast
                              ? l10n.castKindChromecast
                              : l10n.castKindDlna,
                          if (d.model case final m? when m != d.name) m,
                        ].join(' · '),
                      ),
                      onTap: () => Navigator.of(context).pop(d),
                    ),
                ],
              ),
            ),
            if (_searching)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: Spacing.sm),
                child: Row(
                  key: const ValueKey('cast-searching'),
                  children: [
                    const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    const SizedBox(width: Spacing.sm),
                    Expanded(child: Text(l10n.castSearching)),
                  ],
                ),
              )
            else if (_devices.isEmpty)
              Text(key: const ValueKey('cast-none'), l10n.castNoDevices),
          ],
        ),
      ),
      actions: [
        if (!_searching)
          TextButton(
            key: const ValueKey('cast-search-again'),
            autofocus: _devices.isEmpty,
            onPressed: _start,
            child: Text(l10n.castSearchAgain),
          ),
        TextButton(
          key: const ValueKey('cast-cancel'),
          onPressed: () => Navigator.of(context).pop(),
          child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
        ),
      ],
    );
  }
}

/// The remote: what the TV is doing, and its buttons.
class CastRemoteScreen extends ConsumerWidget {
  const CastRemoteScreen({super.key});

  static Route<void> route() => MaterialPageRoute<void>(
    builder: (_) => const CastRemoteScreen(),
    settings: const RouteSettings(name: 'cast-remote'),
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final status = ref.watch(castControllerProvider);
    final cast = ref.read(castControllerProvider.notifier);
    return Scaffold(
      key: const ValueKey('cast-remote'),
      appBar: AppBar(title: Text(l10n.castTitle)),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: ListView(
              padding: const EdgeInsets.all(Spacing.lg),
              shrinkWrap: true,
              children: status == null
                  ? [
                      Text(
                        key: const ValueKey('cast-ended'),
                        l10n.castEnded,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.titleMedium,
                      ),
                    ]
                  : _controls(context, l10n, theme, status, cast),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _controls(
    BuildContext context,
    AppLocalizations l10n,
    ThemeData theme,
    CastStatus status,
    CastController cast,
  ) {
    final failed = status.phase == CastPhase.failed;
    final paused = status.phase == CastPhase.paused;
    final busy =
        status.phase == CastPhase.connecting ||
        status.phase == CastPhase.buffering;
    final phaseText = switch (status.phase) {
      CastPhase.connecting => l10n.castConnecting(status.device.name),
      CastPhase.buffering => l10n.castLoading,
      CastPhase.playing => l10n.castPlayingOn(status.device.name),
      CastPhase.paused => l10n.castPaused,
      CastPhase.idle => l10n.castIdle,
      CastPhase.failed => l10n.castFailed,
    };
    return [
      Icon(
        status.device.kind == CastKind.chromecast
            ? Icons.cast_connected
            : Icons.tv,
        size: 72,
        color: failed ? theme.colorScheme.error : theme.colorScheme.primary,
      ),
      const SizedBox(height: Spacing.md),
      Text(
        status.media.title,
        textAlign: TextAlign.center,
        style: theme.textTheme.titleLarge,
      ),
      const SizedBox(height: Spacing.xs),
      Text(
        status.device.name,
        textAlign: TextAlign.center,
        style: theme.textTheme.bodyMedium,
      ),
      const SizedBox(height: Spacing.md),
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (busy) ...[
            const SizedBox.square(
              dimension: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            const SizedBox(width: Spacing.sm),
          ],
          Flexible(
            child: Text(
              key: const ValueKey('cast-status'),
              phaseText,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium?.copyWith(
                color: failed ? theme.colorScheme.error : null,
              ),
            ),
          ),
        ],
      ),
      if (failed) ...[
        const SizedBox(height: Spacing.sm),
        Text(
          l10n.castFailedHint,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: Spacing.md),
        FilledButton.icon(
          key: const ValueKey('cast-retry'),
          autofocus: true,
          onPressed: () => unawaited(
            cast.start(status.device, status.media, resume: cast.resumeRequest),
          ),
          icon: const Icon(Icons.refresh),
          label: Text(l10n.castRetry),
        ),
      ] else ...[
        const SizedBox(height: Spacing.lg),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            IconButton.filledTonal(
              key: const ValueKey('cast-volume-down'),
              tooltip: l10n.castVolumeDown,
              iconSize: 32,
              onPressed: () => unawaited(cast.changeVolume(-kCastVolumeStep)),
              icon: const Icon(Icons.volume_down),
            ),
            const SizedBox(width: Spacing.lg),
            IconButton.filled(
              key: const ValueKey('cast-toggle'),
              autofocus: true,
              tooltip: paused ? l10n.castResume : l10n.castPause,
              iconSize: 48,
              onPressed: busy ? null : () => unawaited(cast.togglePlay()),
              icon: Icon(paused ? Icons.play_arrow : Icons.pause),
            ),
            const SizedBox(width: Spacing.lg),
            IconButton.filledTonal(
              key: const ValueKey('cast-volume-up'),
              tooltip: l10n.castVolumeUp,
              iconSize: 32,
              onPressed: () => unawaited(cast.changeVolume(kCastVolumeStep)),
              icon: const Icon(Icons.volume_up),
            ),
          ],
        ),
        if (status.volume case final v?) ...[
          const SizedBox(height: Spacing.md),
          LinearProgressIndicator(
            key: const ValueKey('cast-volume'),
            value: v.clamp(0.0, 1.0),
          ),
        ],
      ],
      const SizedBox(height: Spacing.lg),
      FilledButton.tonalIcon(
        key: const ValueKey('cast-stop'),
        onPressed: () async {
          final navigator = Navigator.of(context);
          await cast.stop();
          if (navigator.mounted && navigator.canPop()) navigator.pop();
        },
        icon: const Icon(Icons.stop),
        label: Text(l10n.castStop),
      ),
      if (cast.resumeRequest != null) ...[
        const SizedBox(height: Spacing.sm),
        OutlinedButton.icon(
          key: const ValueKey('cast-play-here'),
          onPressed: () async {
            final request = cast.resumeRequest;
            final navigator = Navigator.of(context);
            await cast.stop();
            if (!navigator.mounted) return;
            if (navigator.canPop()) navigator.pop();
            if (request != null && navigator.mounted) {
              unawaited(openPlayer(navigator.context, request));
            }
          },
          icon: const Icon(Icons.phone_android),
          label: Text(l10n.castPlayHere),
        ),
      ],
      const SizedBox(height: Spacing.md),
      Text(
        l10n.castLeaveNote,
        textAlign: TextAlign.center,
        style: theme.textTheme.bodySmall,
      ),
    ];
  }
}
