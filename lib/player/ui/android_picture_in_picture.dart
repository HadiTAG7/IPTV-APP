import 'dart:async';

import 'package:flutter/services.dart';

/// The foreground player's claim on the Activity's picture-in-picture mode.
/// A player fading out must never clear a newer player's claim.
class AndroidPictureInPicture {
  AndroidPictureInPicture(void Function(bool active) changed) {
    _owner = this;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'modeChanged' && call.arguments is bool) {
        changed(call.arguments as bool);
      }
    });
  }

  static const _channel = MethodChannel('app/player/pip');
  static AndroidPictureInPicture? _owner;
  bool? _eligible;

  void setEligible(bool eligible) {
    if (_owner != this || _eligible == eligible) return;
    _eligible = eligible;
    unawaited(_call<void>('setEligible', eligible));
  }

  Future<bool> enter() async =>
      _owner == this && _eligible == true && await _call<bool>('enter') == true;

  static Future<T?> _call<T>(String method, [Object? argument]) async {
    try {
      return await _channel.invokeMethod<T>(method, argument);
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  void dispose() {
    if (_owner != this) return;
    setEligible(false);
    _owner = null;
    _channel.setMethodCallHandler(null);
  }
}
