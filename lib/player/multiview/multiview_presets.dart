import 'package:flutter/foundation.dart';

import '../../core/db/daos/settings_dao.dart';

const kMultiViewPresetsKey = 'multiview_presets';

enum MultiViewLayout {
  two(2),
  four(4);

  const MultiViewLayout(this.count);
  final int count;
  static const columns = 2;
  int get rows => count ~/ columns;
}

@immutable
class MultiViewPresetSlot {
  const MultiViewPresetSlot({
    required this.sourceId,
    required this.channelKey,
    this.channelName,
  });

  final int sourceId;
  final String channelKey;
  final String? channelName;

  Map<String, Object?> toJson() => {
    'sourceId': sourceId,
    'channelKey': channelKey,
    'channelName': ?channelName,
  };

  static MultiViewPresetSlot? fromJson(Object? json) {
    if (json is! Map) return null;
    final id = json['sourceId'];
    final key = json['channelKey'];
    final name = json['channelName'];
    if (id is! int || id <= 0 || key is! String || key.trim().isEmpty) {
      return null;
    }
    return MultiViewPresetSlot(
      sourceId: id,
      channelKey: key,
      channelName: name is String ? name : null,
    );
  }
}

@immutable
class MultiViewPreset {
  MultiViewPreset({
    required this.id,
    required this.name,
    required this.layout,
    required List<MultiViewPresetSlot?> slots,
    required int activeSlot,
    int? audioSlot,
  }) : slots = List.unmodifiable([
         for (var i = 0; i < layout.count; i++)
           i < slots.length ? slots[i] : null,
       ]),
       activeSlot = activeSlot.clamp(0, layout.count - 1),
       audioSlot =
           audioSlot != null &&
               audioSlot >= 0 &&
               audioSlot < layout.count &&
               audioSlot < slots.length &&
               slots[audioSlot] != null
           ? audioSlot
           : null;

  final String id;
  final String name;
  final MultiViewLayout layout;
  final List<MultiViewPresetSlot?> slots;
  final int activeSlot;

  /// The tile the sound was pinned to (whichever tile is selected); null
  /// when the sound follows the selected tile. Only a tile with a channel.
  final int? audioSlot;

  int get channelCount => slots.whereType<MultiViewPresetSlot>().length;

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'layout': layout.name,
    'slots': [for (final slot in slots) slot?.toJson()],
    'activeSlot': activeSlot,
    'audioSlot': ?audioSlot,
  };

  static MultiViewPreset? fromJson(Object? json) {
    if (json is! Map) return null;
    final id = json['id'];
    final name = json['name'];
    if (id is! String ||
        id.trim().isEmpty ||
        name is! String ||
        name.trim().isEmpty) {
      return null;
    }
    final layout = json['layout'] == 'four'
        ? MultiViewLayout.four
        : MultiViewLayout.two;
    final slots = json['slots'];
    final active = json['activeSlot'];
    final audio = json['audioSlot'];
    return MultiViewPreset(
      id: id,
      name: name,
      layout: layout,
      slots: slots is List
          ? slots.take(layout.count).map(MultiViewPresetSlot.fromJson).toList()
          : [],
      activeSlot: active is int ? active : 0,
      audioSlot: audio is int ? audio : null,
    );
  }
}

class MultiViewPresetStore {
  const MultiViewPresetStore(this._settings);
  final SettingsDao _settings;
  static const _limit = 20;

  Future<List<MultiViewPreset>> load() async {
    final json = await _settings.getJson(kMultiViewPresetsKey);
    if (json case {'version': 1, 'presets': final List<Object?> presets}) {
      final seen = <String>{};
      return presets
          .map(MultiViewPreset.fromJson)
          .whereType<MultiViewPreset>()
          .where((preset) => seen.add(preset.id))
          .take(_limit)
          .toList();
    }
    return [];
  }

  Future<List<MultiViewPreset>> save(MultiViewPreset preset) =>
      _settings.transaction(
        () async => _write([
          preset,
          ...(await load()).where((p) => p.id != preset.id).take(_limit - 1),
        ]),
      );

  Future<List<MultiViewPreset>> delete(String id) => _settings.transaction(
    () async => _write([
      for (final preset in await load())
        if (preset.id != id) preset,
    ]),
  );

  Future<List<MultiViewPreset>> _write(List<MultiViewPreset> presets) async {
    await _settings.setJson(kMultiViewPresetsKey, {
      'version': 1,
      'presets': [for (final preset in presets) preset.toJson()],
    });
    return presets;
  }
}
