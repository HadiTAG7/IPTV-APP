// "Cast to TV": the one cast in progress, shared by the remote screen and
// the player's cast button.
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../player/ui/play_request.dart';
import 'cast_discovery.dart';
import 'cast_models.dart';
import 'cast_transport.dart';
import 'chromecast_client.dart';
import 'dlna_client.dart';

/// Finds the TVs on the network.
final castDiscoveryProvider = Provider<CastDiscovery>(
  (ref) => NetworkCastDiscovery(),
);

typedef CastTransportFactory = CastTransport Function(CastDevice device);

/// Talks to one TV in its protocol.
final castTransportFactoryProvider = Provider<CastTransportFactory>(
  (ref) =>
      (device) => switch (device.kind) {
        CastKind.chromecast => ChromecastTransport(device),
        CastKind.dlna => DlnaTransport(device),
      },
);

/// The cast in progress (null: none).
final castControllerProvider = NotifierProvider<CastController, CastStatus?>(
  CastController.new,
);

/// Volume steps of the remote's buttons.
const kCastVolumeStep = 0.1;

class CastController extends Notifier<CastStatus?> {
  CastTransport? _transport;
  StreamSubscription<CastUpdate>? _updates;
  var _seq = 0;

  /// What plays here again ("Play on this device"): the request the
  /// player had when the cast began, at the position it had reached.
  PlayRequest? resumeRequest;

  @override
  CastStatus? build() {
    ref.onDispose(() => unawaited(_release(stopTv: false)));
    return null;
  }

  /// Sends [media] to [device], replacing any cast in progress; false when
  /// the TV refused it (the state then says why).
  Future<bool> start(
    CastDevice device,
    CastMedia media, {
    PlayRequest? resume,
  }) async {
    final previous = state;
    // A different TV stops; the same one just loads the new stream.
    await _release(stopTv: previous != null && previous.device != device);
    if (!ref.mounted) return false;
    final seq = ++_seq;
    final transport = ref.read(castTransportFactoryProvider)(device);
    _transport = transport;
    resumeRequest = resume;
    state = CastStatus(device: device, media: media);
    _updates = transport.updates.listen((u) {
      if (seq != _seq || !ref.mounted) return;
      final current = state;
      if (current == null) return;
      state = current.copyWith(
        phase: u.phase,
        volume: u.volume,
        error: u.error,
      );
    });
    try {
      await transport.start(media);
      if (seq != _seq || !ref.mounted) return false;
      final current = state;
      if (current != null && current.phase == CastPhase.connecting) {
        state = current.copyWith(phase: CastPhase.buffering);
      }
      return true;
    } on Object catch (e) {
      if (seq != _seq || !ref.mounted) return false;
      final current = state;
      if (current != null) {
        state = current.copyWith(
          phase: CastPhase.failed,
          error: e is CastException ? e.message : 'connection failed',
        );
      }
      return false;
    }
  }

  Future<void> togglePlay() async {
    final current = state;
    final transport = _transport;
    if (current == null || transport == null) return;
    try {
      if (current.phase == CastPhase.paused) {
        await transport.play();
      } else {
        await transport.pause();
      }
    } on Object catch (e) {
      _failed(e);
    }
  }

  /// Raises (positive) or lowers the TV's volume by [delta].
  Future<void> changeVolume(double delta) async {
    final current = state;
    final transport = _transport;
    if (current == null || transport == null) return;
    final level = ((current.volume ?? 0.5) + delta).clamp(0.0, 1.0);
    state = current.copyWith(volume: level);
    try {
      await transport.setVolume(level);
    } on Object catch (e) {
      _failed(e);
    }
  }

  /// Stops the stream on the TV and ends the cast.
  Future<void> stop() async {
    ++_seq;
    await _release(stopTv: true);
    if (ref.mounted) state = null;
  }

  /// Ends the cast here and leaves the TV playing.
  Future<void> disconnect() async {
    ++_seq;
    await _release(stopTv: false);
    if (ref.mounted) state = null;
  }

  void _failed(Object e) {
    if (!ref.mounted) return;
    final current = state;
    if (current == null) return;
    state = current.copyWith(
      phase: CastPhase.failed,
      error: e is CastException ? e.message : 'connection failed',
    );
  }

  Future<void> _release({required bool stopTv}) async {
    final transport = _transport;
    final updates = _updates;
    _transport = null;
    _updates = null;
    // Not awaited: the TV's updates just stop mattering.
    unawaited(updates?.cancel());
    if (transport == null) return;
    if (stopTv) {
      try {
        await transport.stop().timeout(const Duration(seconds: 5));
      } on Object {
        // The TV is gone already.
      }
    }
    try {
      await transport.close();
    } on Object {
      // Closing is best effort.
    }
  }
}
