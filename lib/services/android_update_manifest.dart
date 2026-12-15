import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

const androidManifestSources = [
  'https://claralimasilva.github.io/miau-croche/version.json',
  'https://github.com/claralimasilva/miau-croche/releases/latest/download/version.json',
];
const _releaseRoot =
    'https://github.com/claralimasilva/miau-croche/releases/download/';
const _cacheKey = 'android_update_manifest_v1';
const _cacheDuration = Duration(minutes: 5);

class ReleaseUpdate {
  const ReleaseUpdate({
    required this.version,
    required this.versionCode,
    required this.notes,
    required this.apkUrl,
    required this.checksumUrl,
    required this.sha256,
  });

  final String version;
  final int versionCode;
  final String notes;
  final Uri apkUrl;
  final Uri checksumUrl;
  final String sha256;
}

int compareVersions(String left, String right) {
  List<int> parts(String value) => value
      .split('+')
      .first
      .split('-')
      .first
      .split('.')
      .map((part) => int.tryParse(part) ?? 0)
      .toList();
  final a = parts(left);
  final b = parts(right);
  for (var i = 0; i < (a.length > b.length ? a.length : b.length); i++) {
    final av = i < a.length ? a[i] : 0;
    final bv = i < b.length ? b[i] : 0;
    if (av != bv) return av.compareTo(bv);
  }
  return 0;
}

bool isSha256(String value) => RegExp(r'^[a-f0-9]{64}$').hasMatch(value);

ReleaseUpdate parseAndroidManifest(String payload) {
  if (payload.length > 200000) {
    throw const FormatException('Manifesto de atualização muito grande.');
  }
  final json = jsonDecode(payload);
  if (json is! Map<String, dynamic> ||
      json['schema'] != 1 ||
      json['app'] != 'miau-croche' ||
      json['available'] == false) {
    throw const FormatException('Manifesto de atualização inválido.');
  }
  final tag = json['tag'];
  final hash = json['sha256'];
  final code = json['versionCode'] ?? 0;
  if (tag is! String ||
      !RegExp(r'^v[0-9]{1,9}\.[0-9]{1,9}\.[0-9]{1,9}$').hasMatch(tag) ||
      hash is! String ||
      !isSha256(hash) ||
      code is! int ||
      code < 0 ||
      code > 2147483647) {
    throw const FormatException('Versão ou checksum inválido.');
  }
  final apk = '$_releaseRoot$tag/miau-croche.apk';
  final notes = json['notes'];
  if (json['apkUrl'] != apk ||
      json['checksumUrl'] != '$apk.sha256' ||
      notes is! String ||
      notes.length > 16000) {
    throw const FormatException('Metadados da atualização inválidos.');
  }
  return ReleaseUpdate(
    version: tag.substring(1),
    versionCode: code,
    notes: notes.trim(),
    apkUrl: Uri.parse(apk),
    checksumUrl: Uri.parse('$apk.sha256'),
    sha256: hash,
  );
}

DateTime updateRetryAt(DateTime now, Map<String, String> headers) {
  var retry = now.add(const Duration(minutes: 1));
  void extend(DateTime candidate) {
    if (candidate.isAfter(retry)) retry = candidate;
  }

  final after = headers['retry-after'];
  if (after != null) {
    final seconds = int.tryParse(after);
    if (seconds != null && seconds >= 0 && seconds <= 31536000) {
      extend(now.add(Duration(seconds: seconds)));
    } else {
      try {
        extend(HttpDate.parse(after));
      } on FormatException {
        // A malformed header does not eliminate the minimum cooldown.
      } on HttpException {
        // Ditto.
      }
    }
  }
  final reset = int.tryParse(headers['x-ratelimit-reset'] ?? '');
  if (reset != null && reset >= 0 && reset <= 253402300799) {
    extend(DateTime.fromMillisecondsSinceEpoch(reset * 1000, isUtc: true));
  }
  return retry;
}

class AndroidManifestSource {
  AndroidManifestSource({
    http.Client? client,
    DateTime Function()? clock,
    Future<SharedPreferences> Function()? preferences,
  }) : _client = client,
       _clock = clock ?? DateTime.now,
       _preferences = preferences ?? SharedPreferences.getInstance;

  final http.Client? _client;
  final DateTime Function() _clock;
  final Future<SharedPreferences> Function() _preferences;
  Future<ReleaseUpdate>? _pending;

  Future<ReleaseUpdate> latest() async {
    final pending = _pending;
    if (pending != null) return pending;
    final future = _load();
    _pending = future;
    try {
      return await future;
    } finally {
      _pending = null;
    }
  }

  Future<ReleaseUpdate> _load() async {
    final prefs = await _preferences();
    final now = _clock();
    final nowMs = now.millisecondsSinceEpoch;
    final cached = prefs.getString(_cacheKey);
    if (cached != null) {
      try {
        final entry = jsonDecode(cached) as Map<String, dynamic>;
        final checkedAt = entry['checkedAt'] as int;
        if (nowMs >= checkedAt &&
            nowMs - checkedAt < _cacheDuration.inMilliseconds) {
          return parseAndroidManifest(entry['payload'] as String);
        }
      } catch (_) {
        // Invalid cache is ignored, not treated as an up-to-date result.
      }
    }

    var limited = false;
    Future<String?> fetch(int index) async {
      final retryKey = '${_cacheKey}_retry_$index';
      if ((prefs.getInt(retryKey) ?? 0) > nowMs) {
        limited = true;
        return null;
      }
      try {
        final uri = Uri.parse(androidManifestSources[index]);
        const headers = {
          'Cache-Control': 'no-cache',
          'Accept': 'application/json',
        };
        final response =
            await (_client?.get(uri, headers: headers) ??
                    http.get(uri, headers: headers))
                .timeout(const Duration(seconds: 15));
        if (response.statusCode == 403 || response.statusCode == 429) {
          limited = true;
          await prefs.setInt(
            retryKey,
            updateRetryAt(_clock(), response.headers).millisecondsSinceEpoch,
          );
          return null;
        }
        if (response.statusCode != 200 || response.bodyBytes.length > 200000) {
          return null;
        }
        final payload = utf8.decode(response.bodyBytes);
        parseAndroidManifest(payload);
        await prefs.remove(retryKey);
        return payload;
      } catch (_) {
        return null;
      }
    }

    // Read both static sources: Pages may lag behind the release asset.
    final payloads = await Future.wait([
      for (var i = 0; i < androidManifestSources.length; i++) fetch(i),
    ]);
    ReleaseUpdate? best;
    String? bestPayload;
    for (final payload in payloads.whereType<String>()) {
      final update = parseAndroidManifest(payload);
      if (best == null ||
          compareVersions(update.version, best.version) > 0 ||
          (compareVersions(update.version, best.version) == 0 &&
              update.versionCode > best.versionCode)) {
        best = update;
        bestPayload = payload;
      }
    }
    if (best == null) {
      throw HttpException(
        limited
            ? 'Serviço de atualização temporariamente limitado. Tente mais tarde.'
            : 'Não foi possível consultar a versão publicada. Verifique a conexão e tente novamente.',
      );
    }
    await prefs.setString(
      _cacheKey,
      jsonEncode({
        'checkedAt': _clock().millisecondsSinceEpoch,
        'payload': bestPayload,
      }),
    );
    return best;
  }
}
