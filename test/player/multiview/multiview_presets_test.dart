import 'package:flutter/gestures.dart' show kDoubleTapTimeout;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iptv_player/l10n/gen/app_localizations.dart';
import 'package:iptv_player/player/connection_budget.dart';
import 'package:iptv_player/player/multiview/multiview_presets.dart';

import '../../player_ui/support/multiview_harness.dart';
import '../../player_ui/support/player_harness.dart';
import '../../unit/db/db_test_utils.dart';

MultiViewPreset _preset(String id, {String? name}) => MultiViewPreset(
  id: id,
  name: name ?? id,
  layout: MultiViewLayout.two,
  slots: [],
  activeSlot: 0,
);

void main() {
  test('malformed entries keep grid positions and active stays in bounds', () {
    final json = {
      'id': 'abc',
      'name': 'Sports',
      'layout': 'four',
      'activeSlot': 8,
      'slots': [
        {'sourceId': 2, 'channelKey': 'a', 'channelName': 'A'},
        {'sourceId': false, 'channelKey': 'invalid'},
        {'sourceId': 3, 'channelKey': ' b ', 'channelName': 2},
      ],
    };
    final preset = MultiViewPreset.fromJson(json)!;
    expect(preset.activeSlot, 3);
    expect(preset.slots.map((s) => s?.channelKey), ['a', null, ' b ', null]);
    expect(preset.slots[2]!.channelName, isNull);
    expect(preset.channelCount, 2);
    expect(
      MultiViewPreset.fromJson(preset.toJson())!.toJson(),
      preset.toJson(),
    );
    final shorter = MultiViewPreset.fromJson({
      ...json,
      'layout': 'invalid',
      'activeSlot': -9,
    })!;
    expect(shorter.slots, hasLength(2));
    expect(shorter.activeSlot, 0);
    expect(() => shorter.slots.clear(), throwsUnsupportedError);
    expect(MultiViewPreset.fromJson({'id': ''}), isNull);
  });

  test(
    'store serializes edits, updates by ID and keeps 20 most recent',
    () async {
      final db = openTestDb();
      addTearDown(db.close);
      final store = MultiViewPresetStore(db.settingsDao);
      await db.settingsDao.setJson(kMultiViewPresetsKey, {
        'version': 1,
        'presets': [false, {}, _preset('older').toJson()],
      });
      expect((await store.load()).single.id, 'older');
      for (var i = 0; i < 20; i++) {
        await store.save(_preset('p$i'));
      }
      await Future.wait([
        store.save(_preset('new')),
        MultiViewPresetStore(db.settingsDao).save(_preset('other')),
      ]);
      final updated = await store.save(_preset('p5', name: 'Renamed'));
      expect(updated, hasLength(20));
      expect(updated.first.name, 'Renamed');
      final ids = updated.map((p) => p.id).toSet();
      expect(ids, containsAll(['new', 'other', 'p5']));
      expect(ids, hasLength(20));
      expect(ids, isNot(contains('p0')));
      expect((await store.delete('p5')).length, 19);
      expect((await store.load()).any((p) => p.id == 'p5'), isFalse);
    },
  );

  testWidgets('save, reopen and delete a layout through the split screen', (
    tester,
  ) async {
    final rig = PlayerRig()..autoPlay();
    final free = await seedFree(rig);
    await pumpSplitApp(tester, rig);
    final l10n = await AppLocalizations.delegate.load(en);
    await openSplit(tester, freeRequest(free, 'f1'));
    await press(tester, LogicalKeyboardKey.keyL);
    await addChannel(tester, 3, 'Free 2');
    await mouseAt(tester, const Offset(800, 50));
    await click(tester, find.byTooltip(l10n.multiviewSaveLayout));
    await tester.enterText(find.byType(TextField), '  Evening  ');
    await tester.pump(kDoubleTapTimeout);
    await click(tester, find.text(l10n.commonSave));
    final saved = (await MultiViewPresetStore(
      rig.db.settingsDao,
    ).load()).single;
    expect(saved.name, 'Evening');
    expect(saved.activeSlot, 3);
    expect(saved.slots.map((s) => s?.channelKey), ['f1', null, null, 'f2']);
    await press(tester, LogicalKeyboardKey.keyL);
    await press(tester, LogicalKeyboardKey.enter);
    await press(tester, LogicalKeyboardKey.keyO);
    await tester.pump(kDoubleTapTimeout);
    expect(find.text('Evening'), findsOneWidget);
    await press(tester, LogicalKeyboardKey.enter);
    await settleSplit(tester);
    expect(isActive(3), isTrue);
    expect(inSlot(0, find.text('Free 1')), findsOneWidget);
    expect(inSlot(3, find.text('Free 2')), findsOneWidget);
    expect(engineFor(rig, freeUrl('f2')).muted, isFalse);
    await press(tester, LogicalKeyboardKey.keyO);
    await tester.pump(kDoubleTapTimeout);
    await click(tester, find.byTooltip(l10n.multiviewDeleteLayout));
    expect(find.text(l10n.multiviewNoSavedLayouts), findsOneWidget);
    expect(await MultiViewPresetStore(rig.db.settingsDao).load(), isEmpty);
    await disposeRig(tester, rig);
  });

  testWidgets('an empty grid explains why it cannot be saved', (tester) async {
    final rig = PlayerRig()..autoPlay();
    final free = await seedFree(rig);
    await pumpSplitApp(tester, rig);
    final l10n = await AppLocalizations.delegate.load(en);
    await openSplit(tester, freeRequest(free, 'f1'));
    await press(tester, LogicalKeyboardKey.delete);
    await press(tester, LogicalKeyboardKey.keyS);
    expect(find.text(l10n.multiviewLayoutEmpty), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    expect(await MultiViewPresetStore(rig.db.settingsDao).load(), isEmpty);
    await disposeRig(tester, rig);
  });

  testWidgets(
    'restore reserves the audible slot first and leaves a missing channel replaceable',
    (tester) async {
      final rig = PlayerRig()..autoPlay();
      final xtream = await seedXtream(rig);
      final store = MultiViewPresetStore(rig.db.settingsDao);
      MultiViewPresetSlot channel(String key) =>
          MultiViewPresetSlot(sourceId: xtream, channelKey: key);
      await store.save(
        MultiViewPreset(
          id: 'sports',
          name: 'Sports',
          layout: MultiViewLayout.four,
          slots: [channel('501'), channel('gone'), null, channel('502')],
          activeSlot: 3,
        ),
      );
      await pumpSplitApp(tester, rig);
      final l10n = await AppLocalizations.delegate.load(en);
      await openSplit(tester, xtreamRequest(xtream, '501'));
      await press(tester, LogicalKeyboardKey.keyO);
      await tester.pump(kDoubleTapTimeout);
      await click(tester, find.text('Sports'));
      await settleSplit(tester);
      expect(find.text(l10n.multiviewInUseTile('Panel', 4)), findsOneWidget);
      await click(tester, find.text(l10n.commonOk));
      expect(find.text(l10n.multiviewLayoutMissingChannels(1)), findsOneWidget);
      expect(
        inSlot(1, find.byKey(const ValueKey('multiview-add'))),
        findsOneWidget,
      );
      expect(isActive(3), isTrue);
      expect(containerOf(tester).read(multiViewTilesProvider), {3: xtream});
      await disposeRig(tester, rig);
    },
  );
}
