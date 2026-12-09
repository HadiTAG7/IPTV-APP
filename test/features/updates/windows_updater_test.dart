// In-app update on Windows: unpacking the verified zip, refusing one that
// does not hold this app, handing over to the script and closing; and the
// release notes shown in the app's language.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:iptv_player/core/log/ring_log.dart';
import 'package:iptv_player/features/updates/release_notes.dart';
import 'package:iptv_player/features/updates/update_installer.dart';
import 'package:iptv_player/features/updates/windows_updater.dart';

void main() {
  late Directory root;
  late Directory install;
  late Directory updates;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('win-update-test');
    install = await Directory('${root.path}/app').create();
    updates = await Directory('${root.path}/updates').create();
    await File('${install.path}/iptv_player.exe').writeAsString('old');
  });
  tearDown(() => root.delete(recursive: true));

  WindowsUpdateApplier applier({
    required List<String> unpacked,
    required List<List<String>> started,
    required List<bool> exited,
    int tarExit = 0,
  }) => WindowsUpdateApplier(
    executablePath: '${install.path}${Platform.pathSeparator}iptv_player.exe',
    processId: 4242,
    log: RingLog(),
    run: (exe, args) async {
      if (exe.endsWith('tar.exe') && tarExit == 0) {
        final into = args[args.indexOf('-C') + 1];
        for (final name in unpacked) {
          final f = File('$into${Platform.pathSeparator}$name');
          await f.parent.create(recursive: true);
          await f.writeAsString('new');
        }
      }
      return ProcessResult(1, exe.endsWith('tar.exe') ? tarExit : 1, '', '');
    },
    startDetached: (exe, args) async => started.add([exe, ...args]),
    exitApp: () => exited.add(true),
  );

  test('a writable app folder can update itself', () async {
    final a = applier(unpacked: [], started: [], exited: []);
    expect(await a.isSupported(), isTrue);
    expect(install.listSync().map((e) => e.path), hasLength(1));
  });

  test('unpacks, hands over to the script and closes the app', () async {
    final zip = File('${updates.path}/iptv-player-windows-x64.zip');
    await zip.writeAsBytes([1, 2, 3]);
    final started = <List<String>>[];
    final exited = <bool>[];
    final a = applier(
      unpacked: ['iptv_player.exe', 'data/app.so'],
      started: started,
      exited: exited,
    );
    final result = await a.apply(zip.path);
    expect(result.status, InstallLaunchStatus.launched);
    expect(exited, [true]);
    final args = started.single;
    expect(args.first, 'powershell.exe');
    expect(args, containsAllInOrder(['-File', '-AppPid', '4242']));
    expect(args[args.indexOf('-Target') + 1], install.path);
    expect(args[args.indexOf('-Exe') + 1], 'iptv_player.exe');
    final script = File(args[args.indexOf('-File') + 1]);
    expect(await script.readAsString(), contains('robocopy'));
    // Nothing is replaced until the app has closed.
    expect(await File('${install.path}/iptv_player.exe').readAsString(), 'old');
  });

  test('a zip without this app is refused and the app stays open', () async {
    final zip = File('${updates.path}/iptv-player-windows-x64.zip');
    await zip.writeAsBytes([1]);
    final started = <List<String>>[];
    final exited = <bool>[];
    final a = applier(
      unpacked: ['other.exe'],
      started: started,
      exited: exited,
    );
    final result = await a.apply(zip.path);
    expect(result.status, InstallLaunchStatus.packageMismatch);
    expect(started, isEmpty);
    expect(exited, isEmpty);
  });

  test('an archive that cannot be unpacked is refused', () async {
    final zip = File('${updates.path}/iptv-player-windows-x64.zip');
    await zip.writeAsBytes([1]);
    final exited = <bool>[];
    final a = applier(
      unpacked: const [],
      started: [],
      exited: exited,
      tarExit: 1,
    );
    expect((await a.apply(zip.path)).status, InstallLaunchStatus.invalidFile);
    expect(
      (await a.apply('${updates.path}/missing.zip')).status,
      InstallLaunchStatus.invalidFile,
    );
    expect(exited, isEmpty);
  });

  group('release notes', () {
    test('marked sections in the app language', () {
      const body = '''
<!-- ar -->
## الجديد
- **المباريات**: جدول الأسبوع
- اعرض على التلفزيون
<!-- /ar -->
<!-- en -->
## What's new
- **Matches**: the week's schedule
<!-- /en -->

**Which file?** `iptv-player-universal.apk`

## What's Changed
* Something by @someone
''';
      expect(
        releaseNotesFor(body, arabic: true),
        'الجديد\n• المباريات: جدول الأسبوع\n• اعرض على التلفزيون',
      );
      expect(
        releaseNotesFor(body, arabic: false),
        "What's new\n• Matches: the week's schedule",
      );
    });

    test('older bodies keep the paragraphs in the app language', () {
      const body =
          '**أي ملف أنزّل؟** نزّل `iptv-player-universal.apk`.\n\n'
          '**Which file?** Not sure: `iptv-player-universal.apk`.\n\n'
          "## What's Changed\n* PR by @x\n\n"
          '**Full Changelog**: https://github.com/a/b/compare/v1...v2';
      expect(
        releaseNotesFor(body, arabic: true),
        'أي ملف أنزّل؟ نزّل iptv-player-universal.apk.',
      );
      expect(
        releaseNotesFor(body, arabic: false),
        'Which file? Not sure: iptv-player-universal.apk.',
      );
    });
  });
}
