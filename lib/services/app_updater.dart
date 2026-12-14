import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:open_filex/open_filex.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:flutter/services.dart';

const miauSigningCertificateSha256 =
    'D1:36:CF:CA:4F:7E:55:F9:78:9B:9D:FD:B2:A0:6F:18:62:2A:D9:B2:56:08:96:6D:93:97:06:2A:B0:A9:D3:2C';

class ReleaseUpdate {
  const ReleaseUpdate({
    required this.version,
    required this.versionCode,
    required this.notes,
    required this.apkUrl,
    required this.checksumUrl,
  });

  final String version;
  final int versionCode;
  final String notes;
  final Uri apkUrl;
  final Uri checksumUrl;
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

String sha256Hex(List<int> bytes) => sha256.convert(bytes).toString();

class AppUpdater {
  static const _channel = MethodChannel('com.clara.miaucroche/app');
  static const _releaseApi =
      'https://api.github.com/repos/claralimasilva/miau-croche/releases/latest';

  Future<ReleaseUpdate?> checkForUpdate() async {
    final response = await http
        .get(
          Uri.parse(_releaseApi),
          headers: const {'Accept': 'application/vnd.github+json'},
        )
        .timeout(const Duration(seconds: 15));
    if (response.statusCode == 404) return null;
    if (response.statusCode != 200) {
      throw HttpException('GitHub respondeu com HTTP ${response.statusCode}.');
    }
    final json = jsonDecode(response.body) as Map<String, dynamic>;
    if (json['draft'] == true || json['prerelease'] == true) return null;
    final tag = (json['tag_name'] as String? ?? '').replaceFirst(
      RegExp(r'^v'),
      '',
    );
    final info = await PackageInfo.fromPlatform();
    if (tag.isEmpty || compareVersions(tag, info.version) <= 0) return null;

    final assets = (json['assets'] as List<dynamic>? ?? [])
        .whereType<Map<String, dynamic>>()
        .toList();
    final apk = assets
        .where(
          (item) =>
              (item['name'] as String? ?? '').toLowerCase().endsWith('.apk'),
        )
        .firstOrNull;
    final checksum = assets
        .where(
          (item) =>
              (item['name'] as String? ?? '').toLowerCase().endsWith('.sha256'),
        )
        .firstOrNull;
    if (apk == null || checksum == null) return null;
    final apkUrl = Uri.tryParse(apk['browser_download_url'] as String? ?? '');
    final checksumUrl = Uri.tryParse(
      checksum['browser_download_url'] as String? ?? '',
    );
    if (apkUrl == null || checksumUrl == null) return null;
    return ReleaseUpdate(
      version: tag,
      versionCode:
          int.tryParse((json['name'] as String? ?? '').split('+').last) ?? 0,
      notes: (json['body'] as String? ?? '').trim(),
      apkUrl: apkUrl,
      checksumUrl: checksumUrl,
    );
  }

  Future<ReleaseUpdate?> checkSilently() async {
    try {
      return await checkForUpdate();
    } catch (_) {
      // A checagem automática nunca interrompe o uso do aplicativo.
      return null;
    }
  }

  Future<void> downloadAndInstall(
    ReleaseUpdate release, {
    void Function(double progress)? onProgress,
  }) async {
    final info = await PackageInfo.fromPlatform();
    final directory = await getApplicationDocumentsDirectory();
    final apkFile = File(
      '${directory.path}/miau-croche-${release.version}.apk',
    );
    final checksumResponse = await http
        .get(release.checksumUrl)
        .timeout(const Duration(seconds: 30));
    if (checksumResponse.statusCode != 200) {
      throw const HttpException(
        'Não foi possível obter o checksum da atualização.',
      );
    }
    final expectedHash = checksumResponse.body
        .trim()
        .split(RegExp(r'\s+'))
        .first
        .toLowerCase();
    if (!RegExp(r'^[a-f0-9]{64}$').hasMatch(expectedHash)) {
      throw const FormatException('Arquivo de checksum inválido.');
    }

    final request = http.Request('GET', release.apkUrl);
    final response = await http.Client()
        .send(request)
        .timeout(const Duration(seconds: 60));
    if (response.statusCode != 200) {
      throw HttpException(
        'Falha ao baixar o APK (HTTP ${response.statusCode}).',
      );
    }
    final total = response.contentLength ?? 0;
    final bytes = <int>[];
    var received = 0;
    await for (final chunk in response.stream) {
      bytes.addAll(chunk);
      received += chunk.length;
      if (total > 0) onProgress?.call(received / total);
    }
    if (sha256Hex(bytes) != expectedHash) {
      throw const FormatException(
        'O SHA-256 do APK não corresponde ao publicado.',
      );
    }
    await apkFile.writeAsBytes(bytes, flush: true);

    final verification = await _channel.invokeMapMethod<String, dynamic>(
      'verifyApk',
      {
        'path': apkFile.path,
        'expectedCertificate': miauSigningCertificateSha256,
      },
    );
    if (verification == null || verification['valid'] != true) {
      await apkFile.delete();
      throw const FormatException(
        'O APK foi rejeitado: certificado de assinatura diferente ou versão inválida.',
      );
    }
    final installedCode = int.tryParse(info.buildNumber) ?? 0;
    final downloadedCode = verification['versionCode'] as int? ?? 0;
    if (downloadedCode <= installedCode) {
      await apkFile.delete();
      throw const FormatException(
        'A versão do APK não é superior à instalada.',
      );
    }
    final result = await OpenFilex.open(
      apkFile.path,
      type: 'application/vnd.android.package-archive',
    );
    if (result.type != ResultType.done) {
      throw PlatformException(
        code: 'INSTALLER_OPEN_FAILED',
        message: result.message,
      );
    }
  }
}
