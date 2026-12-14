import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'backup_service.dart';
import 'miau_cloud.dart';

const cloudPayloadLimit = 4 * 1024 * 1024;
const _prefix = 'miau-attachment:';
final _name = RegExp(r'^[a-f0-9]{64}\.[a-z0-9]{1,8}$');

bool _isUrl(String value) {
  final uri = Uri.tryParse(value);
  return uri != null &&
      (uri.scheme == 'http' || uri.scheme == 'https') &&
      uri.host.isNotEmpty;
}

Iterable<Map> _records(Map<String, dynamic> payload) sync* {
  final data = payload['data'] as Map;
  for (final group in ['projects', 'recipes']) {
    for (final row in data[group] as List) {
      yield row as Map;
    }
  }
}

Future<void> _remap(
  Map<String, dynamic> payload,
  Future<String> Function(String) convert,
) async {
  for (final row in _records(payload)) {
    row['imagePaths'] = [
      for (final path in (row['imagePaths'] as List? ?? []).cast<String>())
        await convert(path),
    ];
    if (row['pdfPath'] is String) {
      row['pdfPath'] = await convert(row['pdfPath'] as String);
    }
  }
}

Future<Map<String, dynamic>> encodeCloudAttachments(
  Map<String, dynamic> payload, {
  Directory? documents,
}) async {
  final files = <String, String>{};
  var total = 0;
  await _remap(payload, (path) async {
    if (_isUrl(path)) return path;
    final file = File(path);
    if (!await file.exists()) {
      throw const CloudFailure('Um anexo local não foi encontrado.');
    }
    final root = documents ?? await getApplicationDocumentsDirectory();
    final rootPath = await root.resolveSymbolicLinks();
    final resolved = await file.resolveSymbolicLinks();
    final relative = p.relative(resolved, from: rootPath);
    final managed =
        p.isWithin(p.join(rootPath, 'miau_croche', 'images'), resolved) ||
        p.isWithin(p.join(rootPath, 'miau_croche', 'cloud'), resolved) ||
        (p.dirname(relative) == '.' &&
            RegExp(r'^receita-[0-9]+\.pdf$').hasMatch(relative));
    if (!managed) {
      throw const CloudFailure(
        'Anexo externo ao app. Adicione-o novamente pela galeria ou seletor de PDF.',
      );
    }
    if (await file.length() > cloudPayloadLimit) {
      throw const CloudFailure('Anexo muito grande para o backup na nuvem.');
    }
    final bytes = await file.readAsBytes();
    final extension = p.extension(path).toLowerCase();
    final safeExtension = RegExp(r'^\.[a-z0-9]{1,8}$').hasMatch(extension)
        ? extension
        : '.bin';
    final key = '$_prefix${sha256.convert(bytes)}$safeExtension';
    if (!files.containsKey(key)) {
      final encoded = base64Encode(bytes);
      total += encoded.length;
      if (total > cloudPayloadLimit) {
        throw const CloudFailure('Anexos excedem o limite do backup na nuvem.');
      }
      files[key] = encoded;
    }
    return key;
  });
  payload['images'] = files;
  validateCloudAttachments(payload);
  return payload;
}

void validateCloudAttachments(Map<String, dynamic> payload) {
  if (utf8.encode(jsonEncode(payload)).length > cloudPayloadLimit) {
    throw const CloudFailure('Backup excede 4 MB. Exporte uma cópia offline.');
  }
  final files = payload['images'] as Map? ?? {};
  for (final row in _records(payload)) {
    final refs = <String>[
      ...((row['imagePaths'] as List? ?? []).cast<String>()),
      if (row['pdfPath'] is String) row['pdfPath'] as String,
    ];
    for (final ref in refs) {
      if (_isUrl(ref)) continue;
      if (!ref.startsWith(_prefix)) {
        throw const CloudFailure('Referência de anexo não compatível.');
      }
      final name = ref.substring(_prefix.length);
      if (!_name.hasMatch(name) || files[ref] is! String) {
        throw const CloudFailure('Anexo ausente ou inválido no backup.');
      }
      final bytes = base64Decode(files[ref] as String);
      if (sha256.convert(bytes).toString() != name.split('.').first) {
        throw const CloudFailure('Anexo corrompido no backup.');
      }
    }
  }
}

Future<CrochetBackup> restoreCloudAttachments(
  Map<String, dynamic> payload,
) async {
  validateCloudAttachments(payload);
  final copy = jsonDecode(jsonEncode(payload)) as Map<String, dynamic>;
  final files = copy['images'] as Map? ?? {};
  if (files.isNotEmpty) {
    final documents = await getApplicationDocumentsDirectory();
    final directory = Directory(p.join(documents.path, 'miau_croche', 'cloud'));
    await directory.create(recursive: true);
    await _remap(copy, (ref) async {
      if (_isUrl(ref)) return ref;
      final name = ref.substring(_prefix.length);
      final file = File(p.join(directory.path, name));
      final bytes = base64Decode(files[ref] as String);
      await file.writeAsBytes(bytes, flush: true);
      return file.path;
    });
  }
  copy['images'] = <String, dynamic>{};
  return CrochetBackup.decode(jsonEncode(copy));
}
