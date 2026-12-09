import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/time/clock.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../theme/tokens.dart';
import 'player_overlays.dart';

/// Preset durations offered in the sleep timer picker, in minutes.
const kSleepTimerMinutes = [15, 30, 45, 60, 90];

/// Controls an in-player sleep timer with a cancellable "Still watching?"
/// countdown before stopping playback.
class SleepTimerController extends ChangeNotifier {
  SleepTimerController({
    required this.onExpired,
    this.clock = const SystemClock(),
    this.warningWindow = const Duration(seconds: 60),
  });

  /// Called once when the timer reaches zero without being cancelled.
  final VoidCallback onExpired;
  final Clock clock;

  /// How long before expiry the "Still watching?" card is shown.
  final Duration warningWindow;

  DateTime? _deadline;
  bool _endOfProgramme = false;
  bool _confirming = false;
  Timer? _tick;
  bool _disposed = false;

  /// Whether a sleep timer is currently active.
  bool get active => _deadline != null;

  /// Whether the timer was set to the current programme's end time.
  bool get isEndOfProgramme => _endOfProgramme;

  /// Whether the final "Still watching?" prompt should be shown.
  bool get confirming => _confirming && _deadline != null;

  /// Time remaining until expiry, or null when inactive.
  Duration? get remaining {
    final deadline = _deadline;
    if (deadline == null) return null;
    final left = deadline.difference(clock.now());
    return left.isNegative ? Duration.zero : left;
  }

  /// Whole seconds remaining during the confirmation prompt (at least 1).
  int get warningSecondsLeft {
    final left = remaining;
    if (left == null) return 0;
    final secs = (left.inMilliseconds / 1000).ceil();
    return secs < 1 ? 1 : secs;
  }

  /// Schedules the timer for [duration] from now.
  void setDuration(Duration duration) {
    if (_disposed || duration <= Duration.zero) return;
    _schedule(clock.now().add(duration), endOfProgramme: false);
  }

  /// Schedules the timer for [minutes] from now.
  void setMinutes(int minutes) => setDuration(Duration(minutes: minutes));

  /// Schedules the timer to fire at [stopTime] (the current programme's end).
  /// Returns false when [stopTime] is already in the past.
  bool setEndOfProgramme(DateTime stopTime) {
    if (_disposed || !stopTime.isAfter(clock.now())) return false;
    _schedule(stopTime, endOfProgramme: true);
    return true;
  }

  void _schedule(DateTime deadline, {required bool endOfProgramme}) {
    _tick?.cancel();
    _deadline = deadline;
    _endOfProgramme = endOfProgramme;
    final left = deadline.difference(clock.now());
    _confirming = left <= warningWindow;
    _tick = Timer.periodic(const Duration(seconds: 1), (_) => _onTick());
    notifyListeners();
  }

  void _onTick() {
    if (_disposed || _deadline == null) return;
    final left = _deadline!.difference(clock.now());
    if (left <= Duration.zero) {
      _tick?.cancel();
      _tick = null;
      _deadline = null;
      _endOfProgramme = false;
      _confirming = false;
      notifyListeners();
      onExpired();
      return;
    }
    if (!_confirming && left <= warningWindow) {
      _confirming = true;
    }
    notifyListeners();
  }

  /// Cancels any active sleep timer or warning prompt.
  void cancel() {
    if (_deadline == null && !_confirming) return;
    _tick?.cancel();
    _tick = null;
    _deadline = null;
    _endOfProgramme = false;
    _confirming = false;
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _tick?.cancel();
    _tick = null;
    super.dispose();
  }
}

/// Formats remaining sleep time as `MM:SS` or `H:MM:SS` (ASCII digits, LTR).
String formatSleepRemaining(Duration d) {
  final totalSeconds = d.isNegative ? 0 : (d.inMilliseconds / 1000).ceil();
  final h = totalSeconds ~/ 3600;
  final m = (totalSeconds % 3600) ~/ 60;
  final s = totalSeconds % 60;
  String two(int v) => v.toString().padLeft(2, '0');
  return h > 0 ? '$h:${two(m)}:${two(s)}' : '${two(m)}:${two(s)}';
}

/// Compact badge showing the active sleep timer countdown in the player.
class PlayerSleepBadge extends StatelessWidget {
  const PlayerSleepBadge({super.key, required this.remaining});

  final Duration remaining;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      key: const ValueKey('player-sleep-badge'),
      padding: const EdgeInsets.symmetric(
        horizontal: Spacing.md,
        vertical: Spacing.xs,
      ),
      decoration: const BoxDecoration(
        color: Color(0xE6151A22),
        borderRadius: BorderRadius.all(Radius.circular(Radii.pill)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.bedtime_outlined, size: 16, color: AppColors.accent),
          const SizedBox(width: Spacing.xs),
          Text(
            formatSleepRemaining(remaining),
            textDirection: TextDirection.ltr,
            style: theme.textTheme.labelMedium?.copyWith(
              color: AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

/// Final countdown card asking whether the viewer is still watching.
class PlayerSleepWarningCard extends StatelessWidget {
  const PlayerSleepWarningCard({
    super.key,
    required this.seconds,
    required this.keepNode,
    required this.onKeepWatching,
    required this.onStopNow,
  });

  final int seconds;
  final FocusNode keepNode;
  final VoidCallback onKeepWatching;
  final VoidCallback onStopNow;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return PlayerPanel(
      key: const ValueKey('player-sleep-warning'),
      padding: const EdgeInsets.all(Spacing.xl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.bedtime_outlined, size: 36, color: AppColors.accent),
          const SizedBox(height: Spacing.md),
          Text(
            l10n.playerSleepStillWatchingTitle,
            textAlign: TextAlign.center,
            style: theme.textTheme.titleLarge,
          ),
          const SizedBox(height: Spacing.xs),
          Text(
            l10n.playerSleepStillWatchingBody(seconds),
            key: const ValueKey('player-sleep-countdown'),
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: Spacing.lg),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: Spacing.sm,
            runSpacing: Spacing.sm,
            children: [
              PlayerCardButton(
                key: const ValueKey('player-sleep-keep'),
                focusNode: keepNode,
                primary: true,
                icon: Icons.play_arrow,
                label: l10n.playerSleepKeepWatching,
                onSelect: onKeepWatching,
              ),
              PlayerCardButton(
                key: const ValueKey('player-sleep-stop'),
                icon: Icons.stop_circle_outlined,
                label: l10n.playerSleepStopNow,
                onSelect: onStopNow,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
