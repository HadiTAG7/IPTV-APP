import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers.dart';
import '../core/db/daos/settings_dao.dart';

/// Local to this installation: display capabilities differ between devices.
/// Separate keys avoid read-modify-write conflicts with unrelated settings.
class ChannelVideoPreferences {
  ChannelVideoPreferences(this.dao);
  final SettingsDao dao;

  String _key(int source, String channel) =>
      'channel_video:${jsonEncode([source, channel])}';

  Future<ExoViewType?> read(int source, String channel) async {
    final value = await dao.getString(_key(source, channel));
    return switch (value) {
      'platform' => ExoViewType.platform,
      'texture' => ExoViewType.texture,
      _ => null,
    };
  }

  Future<void> save(int source, String channel, ExoViewType? value) =>
      dao.setString(
        _key(source, channel),
        value == ExoViewType.auto ? null : value?.name,
      );
}

final channelVideoPreferencesProvider = Provider<ChannelVideoPreferences>(
  (ref) => ChannelVideoPreferences(ref.watch(settingsDaoProvider)),
);
