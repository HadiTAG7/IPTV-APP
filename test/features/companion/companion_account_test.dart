import 'package:flutter_test/flutter_test.dart';
import 'package:iptv_player/account/account_controller.dart';
import 'package:iptv_player/account/firebase_api.dart';
import 'package:iptv_player/core/db/app_db.dart';

import '../../account/account_sync_test.dart' show Cloud, FakeApi, MemoryVault;
import '../../unit/db/db_test_utils.dart';
import 'companion_fake_cloud.dart';

void main() {
  late AppDatabase dbA;
  late AppDatabase dbB;
  late AccountController a;
  late AccountController b;
  late Cloud cloud;
  late CompanionFakeCloud privateCloud;
  setUp(() async {
    dbA = openTestDb();
    dbB = openTestDb();
    cloud = Cloud();
    a = AccountController(db: dbA, api: FakeApi(cloud), vault: MemoryVault());
    b = AccountController(db: dbB, api: FakeApi(cloud), vault: MemoryVault());
    privateCloud = CompanionFakeCloud()
      ..attach(a.api)
      ..attach(b.api);
    await a.start();
    await b.start();
    await a.authenticate('owner@example.invalid', 'fake-password');
    await b.authenticate('owner@example.invalid', 'fake-password');
  });
  tearDown(() async {
    a.dispose();
    b.dispose();
    await dbA.close();
    await dbB.close();
  });

  test('concurrent initial keys converge with cloud preconditions and proof is message-bound', () async {
    final proofs = await Future.wait([
      a.companionProof('nonce-A:request-A'),
      b.companionProof('nonce-A:request-A'),
    ]);
    expect(proofs.first, proofs.last);
    expect(proofs.first, matches(RegExp(r'^[a-f0-9]{64}$')));
    expect(await a.companionProof('nonce-B:request-A'), isNot(proofs.first));
    expect(await a.companionProof('nonce-A:request-B'), isNot(proofs.first));
    expect(privateCloud.documents, hasLength(1));
  });

  test('key stays out of local records and baseline after sync; signout revokes proof', () async {
    await a.companionProof('message');
    await a.sync(force: true);
    await b.sync(force: true);
    expect(
      (await a.local.export()).keys.any(
        (k) => k.startsWith('companion_pairing_private_v1:'),
      ),
      isFalse,
    );
    expect(
      (await b.local.export()).keys.any(
        (k) => k.startsWith('companion_pairing_private_v1:'),
      ),
      isFalse,
    );
    final baseline = await dbA.settingsDao.getJson(
      'account_sync_baseline_v1:owner',
    );
    expect(
      (baseline as Map).keys.any(
        (k) => k.toString().startsWith('companion_pairing_private_v1:'),
      ),
      isFalse,
    );
    expect(privateCloud.documents, hasLength(1));
    await a.signOut();
    expect(a.companionAccountId, isNull);
    await expectLater(
      a.companionProof('message'),
      throwsA(isA<AccountException>()),
    );
  });

  test(
    'account identity is public but different account cannot reuse old key',
    () async {
      final first = await a.companionProof('same-message');
      await a.signOut();
      await a.switchAccount('other@example.invalid', 'fake-password');
      expect(a.companionAccountId, 'other');
      expect(await a.companionProof('same-message'), isNot(first));
    },
  );
}
