import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:iptv_player/account/firebase_api.dart';
import 'package:iptv_player/account/sync_model.dart';

import 'companion_fake_cloud.dart';

AccountSession session(String uid) => AccountSession(
  uid: uid,
  email: '$uid@example.invalid',
  idToken: 'synthetic-token',
  refreshToken: 'synthetic-refresh',
  expiresAt: DateTime.now().add(const Duration(hours: 1)),
);

void main() {
  late CompanionFakeCloud cloud;
  late FirebaseAccountApi api;
  setUp(() {
    cloud = CompanionFakeCloud();
    api = FirebaseAccountApi(projectId: 'synthetic', apiKey: 'synthetic');
    cloud.attach(api);
  });
  tearDown(() => api.dio.close(force: true));

  test(
    'concurrent first proofs converge through create-only precondition',
    () async {
      final proofs = await Future.wait([
        api.companionProof(session('owner'), 'same'),
        api.companionProof(session('owner'), 'same'),
      ]);
      expect(proofs.first, proofs.last);
      expect(cloud.documents, hasLength(1));
      expect(
        cloud.conditions.every((q) => q['currentDocument.exists'] == false),
        isTrue,
      );
      expect(
        await api.companionProof(session('owner'), 'changed-request'),
        isNot(proofs.first),
      );
    },
  );

  test('unchanged legacy generic read skips private JSON and sync roundtrip preserves it', () async {
    final proof = await api.companionProof(session('owner'), 'same');
    final path = cloud.documents.keys.single;
    final envelope = jsonEncode(cloud.documents[path]);
    final remote = await api.read(session('owner'));
    expect(remote.data, isEmpty);
    expect(remote.deletedKeys, {'companion_pairing_private_v1:owner'});
    final pending = initialSyncChanges(remote.data, remote.deletedKeys, {
      'prefs': {'type': 'preferences', 'locale': 'en'},
    });
    await api.write(session('owner'), remote, pending);
    expect(jsonEncode(cloud.documents[path]), envelope);
    expect(await api.companionProof(session('owner'), 'same'), proof);
    expect(
      (await api.read(session('owner'))).data.keys,
      isNot(contains('companion_pairing_private_v1:owner')),
    );
  });

  test(
    'a cleared private tombstone is repaired with updateTime precondition',
    () async {
      final before = await api.companionProof(session('owner'), 'same');
      final path = cloud.documents.keys.single;
      final doc = cloud.documents[path]!;
      (doc['fields'] as Map)['json'] = {'stringValue': 'null'};
      final version = doc['updateTime'];
      final after = await api.companionProof(session('owner'), 'same');
      expect(after, isNot(before));
      expect(cloud.conditions.last, {'currentDocument.updateTime': version});
      expect((await api.read(session('owner'))).data, isEmpty);
    },
  );

  test(
    'copied old-account tombstone cannot replace a new account key',
    () async {
      final old = await api.companionProof(session('owner'), 'same');
      final ownerPath = cloud.documents.keys.single;
      cloud.documents[ownerPath.replaceFirst(
        '/users/owner/',
        '/users/other/',
      )] = jsonDecode(
        jsonEncode(cloud.documents[ownerPath]),
      ) as Map<String, dynamic>;
      final other = await api.companionProof(session('other'), 'same');
      expect(other, isNot(old));
      expect(cloud.documents, hasLength(3));
      expect(await api.companionProof(session('owner'), 'same'), old);
    },
  );
}
