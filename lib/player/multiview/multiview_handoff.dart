// How something outside the fullscreen player (a programme reminder) sends
// the player's live channel to the split screen with another one beside it.
//
// The player screen owns the hand-over (it stops its stream, counts it
// against its source until the first tile holds it, closes its route and
// opens the split screen); it offers it here while it can.
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../connection_budget.dart';
import 'multiview_tile.dart';

/// What the fullscreen player offers while it shows a live channel that can
/// go to the split screen (a desktop window, or an Android TV with enough
/// decoders).
@immutable
class PlayerSplitHandoff {
  const PlayerSplitHandoff({required this.current, required this.openBeside});

  /// The live channel the player would hand to the split screen's first
  /// tile now; null when it cannot (not live, not a capable device, or
  /// already closing).
  final MultiViewChannel? Function() current;

  /// Hands that channel over and opens the split screen with it in the
  /// first tile and the given channel in the second one, the sound pinned
  /// to the first. False when nothing opened (the player keeps playing or
  /// is already closing).
  final Future<bool> Function(MultiViewChannel beside) openBeside;
}

/// The fullscreen player's [PlayerSplitHandoff], or null when no player is
/// open. The player screen registers itself while it is on screen.
final playerSplitHandoffProvider =
    NotifierProvider<PlayerSplitHandoffRegistry, PlayerSplitHandoff?>(
      PlayerSplitHandoffRegistry.new,
      name: 'playerSplitHandoffProvider',
    );

class PlayerSplitHandoffRegistry extends Notifier<PlayerSplitHandoff?> {
  /// Who registered it; a closing player never removes the next one's.
  Object? _owner;

  @override
  PlayerSplitHandoff? build() => null;

  /// [owner] (a player screen) offers [handoff], instead of any earlier
  /// owner. Ignored once the app is shutting down.
  void register(Object owner, PlayerSplitHandoff handoff) {
    if (!ref.mounted) return;
    _owner = owner;
    state = handoff;
  }

  /// [owner] is closing: its offer goes, unless another player took over
  /// since (then this does nothing).
  void unregister(Object owner) {
    if (!ref.mounted || !identical(_owner, owner)) return;
    _owner = null;
    state = null;
  }
}

/// Whether a channel of [besideSourceId] can play in a tile next to the
/// player's channel of [currentSourceId] once that one moved to a tile too:
/// both need a connection of their source, next to what the other tiles and
/// separate windows of [budget] use. The player's own connection and streams
/// still stopping are not counted (the player's becomes the first tile's);
/// unknown limits always fit.
bool splitBesideFits(
  ConnectionBudget budget, {
  required int currentSourceId,
  required int besideSourceId,
}) {
  final others = budget.without(player: true, stopping: true);
  if (currentSourceId == besideSourceId) {
    return others.fits(currentSourceId, count: 2);
  }
  return others.fits(currentSourceId) && others.fits(besideSourceId);
}
