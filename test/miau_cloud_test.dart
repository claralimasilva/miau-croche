import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:miau_croche/data/miau_cloud.dart';

MiauCloud authenticated(http.Client client) => MiauCloud(client)
  ..session = {
    'user': {'id': 'user-a', 'email': 'test@example.com'},
    'access_token': 'test-token',
    'local_expiry': DateTime.now()
        .add(const Duration(hours: 1))
        .millisecondsSinceEpoch,
  };

void main() {
  test('fetch is scoped to the logged in user and Miau Croche', () async {
    final client = MockClient((request) async {
      expect(request.method, 'GET');
      expect(request.url.queryParameters['user_id'], 'eq.user-a');
      expect(request.url.queryParameters['app_id'], 'eq.miau-croche');
      expect(request.headers['authorization'], 'Bearer test-token');
      return http.Response(
        jsonEncode([
          {
            'revision': 3,
            'payload': {'format': 'test'},
          },
        ]),
        200,
      );
    });
    final snapshot = await authenticated(client).fetch();
    expect(snapshot?.revision, 3);
  });

  test(
    'deletion uses revision and app filters; stale revision fails',
    () async {
      final client = MockClient((request) async {
        expect(request.method, 'DELETE');
        expect(request.url.queryParameters['user_id'], 'eq.user-a');
        expect(request.url.queryParameters['app_id'], 'eq.miau-croche');
        expect(request.url.queryParameters['revision'], 'eq.2');
        return http.Response('[]', 200);
      });
      await expectLater(
        authenticated(client).delete(2),
        throwsA(isA<CloudFailure>()),
      );
    },
  );
}
