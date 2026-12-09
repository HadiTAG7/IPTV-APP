import 'package:flutter_test/flutter_test.dart';
import 'package:iptv_player/app/settings.dart';
import 'package:iptv_player/player/channel_video_preferences.dart';

import '../unit/db/db_test_utils.dart';

void main() {
  test(
    'per-channel output persists independently and resets to default',
    () async {
      final db = openTestDb();
      addTearDown(db.close);
      final prefs = ChannelVideoPreferences(db.settingsDao);
      await prefs.save(1, 'a|b', ExoViewType.platform);
      await prefs.save(2, 'a|b', ExoViewType.texture);
      final reopened = ChannelVideoPreferences(db.settingsDao);
      expect(await reopened.read(1, 'a|b'), ExoViewType.platform);
      expect(await reopened.read(2, 'a|b'), ExoViewType.texture);
      expect(await reopened.read(1, 'other'), isNull);
      await reopened.save(1, 'a|b', null);
      expect(await reopened.read(1, 'a|b'), isNull);
      expect(await reopened.read(2, 'a|b'), ExoViewType.texture);
      expect(await db.settingsDao.getJson(kAppSettingsKey), isNull);
    },
  );
}
