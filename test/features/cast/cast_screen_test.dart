// "Cast to TV": picking a TV, and the remote (status, play/pause, volume,
// stop, retry after a failure). Fake discovery and TVs.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iptv_player/features/cast/cast_controller.dart';
import 'package:iptv_player/features/cast/cast_discovery.dart';
import 'package:iptv_player/features/cast/cast_models.dart';
import 'package:iptv_player/features/cast/cast_screen.dart';
import 'package:iptv_player/features/cast/cast_transport.dart';
import 'package:iptv_player/l10n/gen/app_localizations.dart';

class _FakeDiscovery implements CastDiscovery {
  _FakeDiscovery(this.devices);
  final List<CastDevice> devices;
  var searches = 0;

  @override
  Stream<CastDevice> search({Duration duration = kCastSearchTime}) {
    searches++;
    return Stream.fromIterable(devices);
  }
}

class _FakeTransport extends CastTransport {
  _FakeTransport({this.fail = false});
  final bool fail;
  final calls = <String>[];

  @override
  Future<void> start(CastMedia media) async {
    calls.add('start ${media.title}');
    if (fail) throw const CastException('refused');
    emit(phase: CastPhase.playing, volume: 0.5);
  }

  @override
  Future<void> play() async {
    calls.add('play');
    emit(phase: CastPhase.playing);
  }

  @override
  Future<void> pause() async {
    calls.add('pause');
    emit(phase: CastPhase.paused);
  }

  @override
  Future<void> stop() async {
    calls.add('stop');
    emit(phase: CastPhase.idle);
  }

  @override
  Future<void> setVolume(double level) async {
    calls.add('volume ${level.toStringAsFixed(1)}');
    emit(volume: level);
  }

  @override
  Future<void> close() async {
    calls.add('close');
    await super.close();
  }
}

const _chromecast = CastDevice(
  kind: CastKind.chromecast,
  id: 'c1',
  name: 'Living room',
  host: '192.168.1.40',
  port: 8009,
  model: 'Chromecast',
);
const _samsung = CastDevice(
  kind: CastKind.dlna,
  id: 'uuid:2',
  name: '[TV] Samsung',
  host: '192.168.1.50',
  port: 7676,
);
const _media = CastMedia(
  url: 'http://panel.example/live/1.ts',
  title: 'Sports 1',
  live: true,
);

void main() {
  late _FakeDiscovery discovery;
  late List<_FakeTransport> transports;
  var failNext = false;

  setUp(() {
    discovery = _FakeDiscovery([_chromecast, _samsung]);
    transports = [];
    failNext = false;
  });

  Future<ProviderContainer> pump(
    WidgetTester tester,
    Widget home, {
    Locale locale = const Locale('en'),
  }) async {
    final container = ProviderContainer(
      overrides: [
        castDiscoveryProvider.overrideWithValue(discovery),
        castTransportFactoryProvider.overrideWithValue((device) {
          final t = _FakeTransport(fail: failNext);
          transports.add(t);
          return t;
        }),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          locale: locale,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: home,
        ),
      ),
    );
    return container;
  }

  testWidgets('the picker lists the TVs found and returns the one picked', (
    tester,
  ) async {
    CastDevice? picked;
    await pump(
      tester,
      Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () async => picked = await showCastDevicePicker(context),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('cast-picker')), findsOneWidget);
    expect(find.text('Living room'), findsOneWidget);
    expect(find.text('[TV] Samsung'), findsOneWidget);
    expect(find.textContaining('Smart TV (DLNA)'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('cast-device-1')));
    await tester.pumpAndSettle();
    expect(picked, _samsung);
  });

  testWidgets('no TV: says so in Arabic and searches again', (tester) async {
    discovery = _FakeDiscovery([]);
    await pump(
      tester,
      Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => showCastDevicePicker(context),
            child: const Text('open'),
          ),
        ),
      ),
      locale: const Locale('ar'),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('cast-none')), findsOneWidget);
    expect(find.textContaining('نفس شبكة الواي فاي'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('cast-search-again')));
    await tester.pumpAndSettle();
    expect(discovery.searches, 2);
  });

  testWidgets('the remote plays, pauses, changes volume and stops', (
    tester,
  ) async {
    final container = await pump(tester, const CastRemoteScreen());
    final cast = container.read(castControllerProvider.notifier);
    expect(await cast.start(_chromecast, _media), isTrue);
    await tester.pumpAndSettle();
    expect(find.text('Sports 1'), findsOneWidget);
    expect(find.text('Playing on Living room'), findsOneWidget);
    expect(find.byKey(const ValueKey('cast-volume')), findsOneWidget);

    await tester.ensureVisible(find.byKey(const ValueKey('cast-toggle')));
    await tester.tap(find.byKey(const ValueKey('cast-toggle')));
    await tester.pumpAndSettle();
    expect(find.text('Paused'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const ValueKey('cast-toggle')));
    await tester.tap(find.byKey(const ValueKey('cast-toggle')));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byKey(const ValueKey('cast-volume-up')));
    await tester.tap(find.byKey(const ValueKey('cast-volume-up')));
    await tester.pumpAndSettle();
    expect(container.read(castControllerProvider)?.volume, closeTo(0.6, 1e-9));

    await tester.ensureVisible(find.byKey(const ValueKey('cast-stop')));
    await tester.tap(find.byKey(const ValueKey('cast-stop')));
    await tester.pumpAndSettle();
    expect(transports.single.calls, [
      'start Sports 1',
      'pause',
      'play',
      'volume 0.6',
      'stop',
      'close',
    ]);
    expect(container.read(castControllerProvider), isNull);
    expect(find.byKey(const ValueKey('cast-ended')), findsOneWidget);
  });

  testWidgets('a refused stream shows the failure and retries', (tester) async {
    failNext = true;
    final container = await pump(tester, const CastRemoteScreen());
    final cast = container.read(castControllerProvider.notifier);
    expect(await cast.start(_samsung, _media), isFalse);
    await tester.pumpAndSettle();
    expect(find.text("The TV couldn't play this stream."), findsOneWidget);
    expect(find.byKey(const ValueKey('cast-toggle')), findsNothing);

    failNext = false;
    await tester.ensureVisible(find.byKey(const ValueKey('cast-retry')));
    await tester.tap(find.byKey(const ValueKey('cast-retry')));
    await tester.pumpAndSettle();
    expect(transports, hasLength(2));
    expect(transports.first.calls.last, 'close');
    expect(find.text('Playing on [TV] Samsung'), findsOneWidget);
  });

  testWidgets('casting to another TV stops the first one', (tester) async {
    final container = await pump(tester, const CastRemoteScreen());
    final cast = container.read(castControllerProvider.notifier);
    await cast.start(_chromecast, _media);
    await cast.start(_samsung, _media);
    await tester.pumpAndSettle();
    expect(transports.first.calls, ['start Sports 1', 'stop', 'close']);
    expect(container.read(castControllerProvider)?.device, _samsung);
    unawaited(cast.disconnect());
    await tester.pumpAndSettle();
    expect(transports.last.calls.last, 'close');
    expect(transports.last.calls, isNot(contains('stop')));
  });
}
