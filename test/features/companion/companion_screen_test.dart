import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iptv_player/core/db/app_db.dart';
import 'package:iptv_player/core/secure/secret_store.dart';
import 'package:iptv_player/features/companion/companion_catalog.dart';
import 'package:iptv_player/features/companion/companion_protocol.dart';
import 'package:iptv_player/features/companion/companion_screen.dart';
import 'package:iptv_player/features/companion/companion_service.dart';
import 'package:iptv_player/l10n/gen/app_localizations.dart';
import 'package:iptv_player/sources/source_repository.dart';

import '../../unit/db/db_test_utils.dart';

void main() {
  late AppDatabase db;
  late CompanionService service;
  String? uid;
  setUp(() {
    db = openTestDb();
    uid = 'account-a';
    service = CompanionService(
      catalog: CompanionCatalog(
        db,
        SourceRepository(db, InMemorySecretStore()),
      ),
      accountId: () => uid,
      proof: (_) async => 'fake-proof',
      context: () => null,
      fits: (_) => true,
      open: (_) async {},
    );
  });
  tearDown(() async {
    service.dispose();
    await db.close();
  });
  Widget app({Locale locale = const Locale('en')}) => ProviderScope(
    overrides: [companionServiceProvider.overrideWithValue(service)],
    child: MaterialApp(
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const Scaffold(body: CompanionScreen()),
    ),
  );

  testWidgets('starts opt-in and explains network/account limits', (
    tester,
  ) async {
    await tester.pumpWidget(app());
    expect(service.server.running, isFalse);
    expect(find.text('Enable phone remote'), findsOneWidget);
    expect(find.textContaining('LAN only:'), findsOneWidget);
    expect(find.textContaining('local HTTP is not encrypted'), findsOneWidget);
    expect(find.text('Add receiver'), findsOneWidget);
  });

  testWidgets(
    'manual receiver pairing works without a scanner and never displays token in device row',
    (tester) async {
      await tester.pumpWidget(app());
      await tester.ensureVisible(find.text('Add receiver'));
      await tester.tap(find.text('Add receiver'));
      await tester.pumpAndSettle();
      final token = companionNonce();
      await tester.enterText(
        find.byType(TextField),
        'http://192.168.1.25:4567/#$token',
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Add receiver'));
      await tester.pumpAndSettle();
      expect(service.peers, hasLength(1));
      expect(find.text('192.168.1.25:4567'), findsOneWidget);
      expect(find.textContaining(token), findsNothing);
    },
  );

  testWidgets(
    'Arabic screen and account/lifecycle changes revoke remembered peers',
    (tester) async {
      await tester.pumpWidget(app(locale: const Locale('ar')));
      expect(find.text('ريموت الجوال'), findsOneWidget);
      service.addPeer('http://192.168.1.25:4567/#${companionNonce()}');
      uid = null;
      service.accountChanged();
      await tester.pump();
      expect(service.peers, isEmpty);
      uid = 'account-b';
      service.accountChanged();
      service.addPeer('http://192.168.1.25:4567/#${companionNonce()}');
      service.didChangeAppLifecycleState(AppLifecycleState.paused);
      await tester.pump();
      expect(service.peers, isEmpty);
      expect(service.server.running, isFalse);
    },
  );
}
