// "Cast to TV": what the remote needs from a TV, whatever its protocol.
import 'dart:async';

import 'package:flutter/foundation.dart' show immutable;

import 'cast_models.dart';

/// A failure talking to a TV; [message] never holds a stream URL.
class CastException implements Exception {
  const CastException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// A change the TV reported.
@immutable
class CastUpdate {
  const CastUpdate({this.phase, this.volume, this.error});

  final CastPhase? phase;
  final double? volume;
  final String? error;
}

/// One TV playing one stream.
abstract class CastTransport {
  final _updates = StreamController<CastUpdate>.broadcast();

  /// What the TV reports while it plays.
  Stream<CastUpdate> get updates => _updates.stream;

  void emit({CastPhase? phase, double? volume, String? error}) {
    if (_updates.isClosed) return;
    _updates.add(CastUpdate(phase: phase, volume: volume, error: error));
  }

  /// Connects and starts [media]; throws [CastException] when the TV
  /// refuses it.
  Future<void> start(CastMedia media);
  Future<void> play();
  Future<void> pause();

  /// Stops the stream on the TV.
  Future<void> stop();

  /// 0..1.
  Future<void> setVolume(double level);

  /// Lets the TV go (it keeps playing unless [stop] was called).
  Future<void> close() async {
    if (!_updates.isClosed) unawaited(_updates.close());
  }
}
