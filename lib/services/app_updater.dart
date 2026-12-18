import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:open_filex/open_filex.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:flutter/services.dart';

import 'android_update_manifest.dart';
import 'platform_support.dart';
export 'android_update_manifest.dart' show ReleaseUpdate, compareVersions;

const miauSigningCertificateSha256 =
    'D1:36:CF:CA:4F:7E:55:F9:78:9B:9D:FD:B2:A0:6F:18:62:2A:D9:B2:56:08:96:6D:93:97:06:2A:B0:A9:D3:2C';

String sha256Hex(List<int> bytes) => sha256.convert(bytes).toString();

Future<void> verifyDownloadedApk(File file, String expectedHash) async {
  if (!isSha256(expectedHash) ||
      (await sha256.bind(file.openRead()).first).toString() != expectedHash) {
    throw const FormatException(
      'O SHA-256 do APK não corresponde ao publicado.',
    );
  }
}

class AppUpdater {
  static const _channel = MethodChannel('com.clara.miaucroche/app');
  static final _sharedSource = AndroidManifestSource();

  Future<ReleaseUpdate?> checkForUpdate() async {
    if (!supportsAndroidServices) return null;
    final release = await _sharedSource.latest();
    final info = await PackageInfo.fromPlatform();
    final comparison = compareVersions(release.version, info.version);
    final installedCode = int.tryParse(info.buildNumber) ?? 0;
    if (comparison < 0 ||
        (release.versionCode > 0 && release.versionCode <= installedCode) ||
        (comparison == 0 && release.versionCode == 0)) {
      return null;
    }
    return release;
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
    if (!supportsAndroidServices) {
      throw UnsupportedError('Atualizações por APK exigem Android.');
    }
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

    if (expectedHash != release.sha256) {
      throw const FormatException(
        'O checksum do APK não corresponde ao manifesto de atualização.',
      );
    }

    final client = http.Client();
    var keepFile = false;
    try {
      final request = http.Request('GET', release.apkUrl);
      final response = await client
          .send(request)
          .timeout(const Duration(seconds: 60));
      if (response.statusCode != 200) {
        throw HttpException(
          'Falha ao baixar o APK (HTTP ${response.statusCode}).',
        );
      }
      final total = response.contentLength ?? 0;
      var received = 0;
      final sink = apkFile.openWrite();
      try {
        await for (final chunk in response.stream.timeout(
          const Duration(seconds: 60),
        )) {
          sink.add(chunk);
          received += chunk.length;
          if (total > 0) {
            onProgress?.call((received / total).clamp(0.0, 1.0).toDouble());
          }
        }
        await sink.flush();
      } finally {
        await sink.close();
      }
      await verifyDownloadedApk(apkFile, expectedHash);

      final verification = await _channel.invokeMapMethod<String, dynamic>(
        'verifyApk',
        {
          'path': apkFile.path,
          'expectedCertificate': miauSigningCertificateSha256,
        },
      );
      if (verification == null || verification['valid'] != true) {
        throw const FormatException(
          'O APK foi rejeitado: certificado de assinatura diferente ou versão inválida.',
        );
      }
      final installedCode = int.tryParse(info.buildNumber) ?? 0;
      final downloadedCode = verification['versionCode'] as int? ?? 0;
      if (downloadedCode <= installedCode ||
          (release.versionCode > 0 && downloadedCode != release.versionCode)) {
        throw const FormatException(
          'A versão do APK não corresponde à atualização esperada.',
        );
      }
      onProgress?.call(1);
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
      keepFile = true;
    } finally {
      client.close();
      if (!keepFile && await apkFile.exists()) {
        await apkFile.delete();
      }
    }
  }
}
