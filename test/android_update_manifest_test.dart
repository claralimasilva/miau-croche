import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:miau_croche/services/android_update_manifest.dart';
import 'package:miau_croche/services/app_updater.dart';
import 'package:shared_preferences/shared_preferences.dart';

const hash = 'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad';

String manifest(String tag, {String app = 'miau-croche', String? apkUrl}) {
  final apk =
      'https://github.com/claralimasilva/miau-croche/releases/download/$tag/miau-croche.apk';
  return jsonEncode({
    'schema': 1,
    'app': app,
    'tag': tag,
    'apkUrl': apkUrl ?? apk,
    'checksumUrl': '$apk.sha256',
    'sha256': hash,
    'notes': 'Atualização',
  });
}

// The published JSON is UTF-8 even when the release asset has no charset.
http.Response manifestResponse(String payload) =>
    http.Response.bytes(utf8.encode(payload), 200);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late DateTime now;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    now = DateTime.utc(2026, 1, 1);
  });

  test(
    'accepts stable manifests and rejects foreign app, URL and prerelease',
    () {
      expect(parseAndroidManifest(manifest('v1.10.0')).version, '1.10.0');
      expect(
        () => parseAndroidManifest(manifest('v1.0.0-beta')),
        throwsFormatException,
      );
      expect(
        () => parseAndroidManifest(manifest('v1.0.0', app: 'miau-treino')),
        throwsFormatException,
      );
      expect(
        () => parseAndroidManifest(
          manifest('v1.0.0', apkUrl: 'https://example.com/a.apk'),
        ),
        throwsFormatException,
      );
      expect(
        () =>
            parseAndroidManifest(manifest('v1.0.0').replaceFirst(hash, 'bad')),
        throwsFormatException,
      );
    },
  );

  test(
    'selects numeric latest, coalesces requests and persists cache for five minutes',
    () async {
      var calls = 0;
      final client = MockClient((request) async {
        calls++;
        return manifestResponse(
          manifest(
            request.url.host.endsWith('github.io') ? 'v1.9.0' : 'v1.10.0',
          ),
        );
      });
      final source = AndroidManifestSource(client: client, clock: () => now);
      final pair = await Future.wait([source.latest(), source.latest()]);
      expect(pair.map((item) => item.version), everyElement('1.10.0'));
      expect(pair.map((item) => item.notes), everyElement('Atualização'));
      expect(calls, 2);
      now = now.add(const Duration(minutes: 4, seconds: 59));
      expect(
        (await AndroidManifestSource(
          client: client,
          clock: () => now,
        ).latest()).version,
        '1.10.0',
      );
      expect(calls, 2);
      now = now.add(const Duration(seconds: 1));
      await source.latest();
      expect(calls, 4);
    },
  );

  test(
    'falls back when Pages fails and reports failure when both fail',
    () async {
      final source = AndroidManifestSource(
        client: MockClient((request) async {
          if (request.url.host.endsWith('github.io')) {
            throw const SocketException('offline');
          }
          return manifestResponse(manifest('v1.2.0'));
        }),
        clock: () => now,
      );
      expect((await source.latest()).version, '1.2.0');
      now = now.add(const Duration(minutes: 5));
      final offline = AndroidManifestSource(
        client: MockClient((_) async {
          throw const SocketException('offline');
        }),
        clock: () => now,
      );
      await expectLater(offline.latest(), throwsA(isA<HttpException>()));
    },
  );

  test(
    'persists rate-limit cooldown independently of the other source',
    () async {
      var pagesCalls = 0;
      var assetCalls = 0;
      final client = MockClient((request) async {
        if (request.url.host.endsWith('github.io')) {
          pagesCalls++;
          return http.Response('', 429, headers: {'retry-after': '900'});
        }
        assetCalls++;
        return manifestResponse(manifest('v1.2.0'));
      });
      await AndroidManifestSource(client: client, clock: () => now).latest();
      now = now.add(const Duration(minutes: 5));
      await AndroidManifestSource(client: client, clock: () => now).latest();
      expect(pagesCalls, 1);
      expect(assetCalls, 2);
      now = now.add(const Duration(minutes: 10));
      await AndroidManifestSource(client: client, clock: () => now).latest();
      expect(pagesCalls, 2);
      expect(assetCalls, 3);
    },
  );

  test('403/429 on both endpoints does not cause immediate retries', () async {
    var calls = 0;
    final client = MockClient((_) async {
      calls++;
      return http.Response(
        '',
        403,
        headers: {
          'x-ratelimit-reset':
              (now.add(const Duration(minutes: 10)).millisecondsSinceEpoch ~/
                      1000)
                  .toString(),
        },
      );
    });
    await expectLater(
      AndroidManifestSource(client: client, clock: () => now).latest(),
      throwsA(isA<HttpException>()),
    );
    now = now.add(const Duration(minutes: 1));
    await expectLater(
      AndroidManifestSource(client: client, clock: () => now).latest(),
      throwsA(isA<HttpException>()),
    );
    expect(calls, 2);
    expect(
      updateRetryAt(now, {
        'retry-after': HttpDate.format(now.add(const Duration(minutes: 3))),
      }),
      now.add(const Duration(minutes: 3)),
    );
  });

  test('download integrity rejects a modified APK', () async {
    final dir = await Directory.systemTemp.createTemp('miau-update-test');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/test.apk');
    await file.writeAsString('abc');
    await verifyDownloadedApk(file, hash);
    await file.writeAsString('corrupted');
    await expectLater(verifyDownloadedApk(file, hash), throwsFormatException);
  });
}
