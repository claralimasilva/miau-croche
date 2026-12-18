@TestOn('browser')
library;

import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:miau_croche/data/crochet_repository.dart';
import 'package:miau_croche/data/miau_cloud.dart';
import 'package:miau_croche/domain/models.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

  test(
    'reabre o projeto e a contagem em uma nova instância no Chrome',
    () async {
      final prefs = await SharedPreferences.getInstance();
      addTearDown(() async {
        for (final key in prefs.getKeys().where(
          (key) => key.startsWith('miau_croche.'),
        )) {
          await prefs.remove(key);
        }
      });
      final first = LocalCrochetRepository(preferences: prefs);
      await first.saveProjects([
        CrochetProject(
          id: 'web-example',
          name: 'Cachecol de teste',
          createdAt: DateTime.utc(2026),
        ),
      ]);
      await first.saveCounters(stitches: 16, rows: 3);

      await prefs.reload();
      final reopened = await LocalCrochetRepository(preferences: prefs).load();
      expect(reopened.projects.single.name, 'Cachecol de teste');
      expect(reopened.stitches, 16);
      expect(reopened.rows, 3);
    },
  );

  test('restaura e remove a sessão web sem acessar o Supabase real', () async {
    var requests = 0;
    final client = MockClient((request) async {
      requests++;
      expect(request.method, 'POST');
      expect(request.url.path, '/auth/v1/token');
      return http.Response(
        jsonEncode({
          'user': {'id': 'web-test', 'email': 'web@example.invalid'},
          'access_token': 'mock-access',
          'refresh_token': 'mock-refresh',
          'expires_in': 3600,
        }),
        200,
      );
    });
    final first = MiauCloud(client);
    addTearDown(client.close);
    addTearDown(first.signOut);
    await first.signIn('web@example.invalid', 'not-a-real-password');

    final reopened = MiauCloud(client);
    await reopened.readSession();
    expect(reopened.userId, 'web-test');
    expect((await reopened.headers())['Authorization'], 'Bearer mock-access');
    expect(requests, 1);

    await reopened.signOut();
    final signedOut = MiauCloud(client);
    await signedOut.readSession();
    expect(signedOut.userId, isNull);
  });
}
