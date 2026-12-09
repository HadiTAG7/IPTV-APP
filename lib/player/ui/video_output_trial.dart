// "Keep this video output?" trial shown after the viewer switches how
// ExoPlayer draws video (texture view / platform view) from the player.
//
// [VideoOutputTrialTimer] counts down and reverts on its own when nobody
// answers, so a switch that leaves a black screen undoes itself;
// [PlayerVideoOutputTrialCard] is the card the player shows meanwhile.
import 'dart:async';

import 'package:flutter/material.dart';

import '../../l10n/gen/app_localizations.dart';
import '../../theme/tokens.dart';
import 'player_overlays.dart';

/// Default length of a video output trial.
const kVideoOutputTrialDuration = Duration(seconds: 15);

/// Counts a video output trial down once a second and calls [onTimeout]
/// (revert) when it reaches zero.
///
/// [keep] and [revert] end the trial early and call their callbacks once;
/// [cancel] (also run by [dispose]) ends it without calling anything. After
/// the trial ends no callback fires again. Listeners hear every tick.
class VideoOutputTrialTimer extends ChangeNotifier {
  VideoOutputTrialTimer({
    required this.onTimeout,
    this.onKeep,
    this.onRevert,
    this.duration = kVideoOutputTrialDuration,
  }) : assert(duration >= const Duration(seconds: 1)),
       _secondsLeft = duration.inSeconds {
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  /// Called when the countdown runs out; the player reverts the output.
  final VoidCallback onTimeout;

  /// Called by [keep].
  final VoidCallback? onKeep;

  /// Called by [revert]. Falls back to [onTimeout] when null.
  final VoidCallback? onRevert;

  /// Length of the trial, rounded down to whole seconds.
  final Duration duration;

  Timer? _timer;
  int _secondsLeft;
  bool _disposed = false;

  /// Whole seconds until [onTimeout]; 0 once it has fired.
  int get secondsLeft => _secondsLeft;

  /// Whether the countdown is still running.
  bool get active => _timer != null;

  void _tick() {
    if (_timer == null) return;
    _secondsLeft = (_secondsLeft - 1).clamp(0, duration.inSeconds);
    if (_secondsLeft == 0) {
      _stop();
      _notify();
      onTimeout();
      return;
    }
    _notify();
  }

  /// The viewer keeps the new output.
  void keep() {
    if (!active) return;
    _stop();
    _notify();
    onKeep?.call();
  }

  /// The viewer goes back to the previous output.
  void revert() {
    if (!active) return;
    _stop();
    _notify();
    (onRevert ?? onTimeout)();
  }

  /// Stops the countdown without calling any callback.
  void cancel() {
    if (!active) return;
    _stop();
    _notify();
  }

  void _stop() {
    _timer?.cancel();
    _timer = null;
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _stop();
    _disposed = true;
    super.dispose();
  }
}

/// The "Keep this video output?" card: the new view's name, the seconds
/// until it reverts, and Keep (focused through [keepNode]) / Revert buttons.
class PlayerVideoOutputTrialCard extends StatelessWidget {
  const PlayerVideoOutputTrialCard({
    super.key,
    required this.viewLabel,
    required this.secondsLeft,
    required this.keepNode,
    required this.onKeep,
    required this.onRevert,
  });

  /// Display name of the output being tried, e.g. "Platform view".
  final String viewLabel;
  final int secondsLeft;
  final FocusNode keepNode;
  final VoidCallback onKeep;
  final VoidCallback onRevert;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return PlayerPanel(
      key: const ValueKey('player-video-output-trial'),
      maxWidth: 420,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.layers_outlined,
                size: 22,
                color: AppColors.textPrimary,
              ),
              const SizedBox(width: Spacing.sm),
              Expanded(
                child: Text(
                  l10n.playerVideoOutputKeepTitle,
                  style: theme.textTheme.titleMedium,
                ),
              ),
            ],
          ),
          const SizedBox(height: Spacing.xs),
          Semantics(
            liveRegion: true,
            child: Text(
              l10n.playerVideoOutputKeepBody(
                viewLabel,
                secondsLeft < 0 ? 0 : secondsLeft,
              ),
              key: const ValueKey('player-video-output-countdown'),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ),
          const SizedBox(height: Spacing.md),
          Wrap(
            spacing: Spacing.sm,
            runSpacing: Spacing.sm,
            children: [
              PlayerCardButton(
                key: const ValueKey('player-video-output-keep'),
                focusNode: keepNode,
                primary: true,
                icon: Icons.check,
                label: l10n.playerVideoOutputKeep,
                onSelect: onKeep,
              ),
              PlayerCardButton(
                key: const ValueKey('player-video-output-revert'),
                icon: Icons.undo,
                label: l10n.playerVideoOutputRevert,
                onSelect: onRevert,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
