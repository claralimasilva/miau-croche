import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'attachment_store.dart';

Future<Directory> _root(Object? documents) async =>
    (documents as Directory?) ?? await getApplicationDocumentsDirectory();

Future<File?> _managedFile(String reference, Object? documents) async {
  final file = File(reference);
  if (!await file.exists()) return null;
  final root = await (await _root(documents)).resolveSymbolicLinks();
  final resolved = await file.resolveSymbolicLinks();
  final relative = p.relative(resolved, from: root);
  final managed =
      p.isWithin(p.join(root, 'miau_croche', 'images'), resolved) ||
      p.isWithin(p.join(root, 'miau_croche', 'cloud'), resolved) ||
      (p.dirname(relative) == '.' &&
          RegExp(r'^receita-[0-9]+\.pdf$').hasMatch(relative));
  if (!managed) throw const UnmanagedAttachment();
  return File(resolved);
}

Future<Uint8List?> readAttachment(
  String reference, {
  Object? documents,
  int? maxBytes,
}) async {
  final file = await _managedFile(reference, documents);
  if (file == null) return null;
  if (maxBytes != null && await file.length() > maxBytes) {
    throw const AttachmentTooLarge();
  }
  return file.readAsBytes();
}

Future<String> writeAttachment(
  Uint8List bytes,
  String extension, {
  required bool cloud,
  Object? documents,
}) async {
  final root = await _root(documents);
  final directory = Directory(
    p.join(root.path, 'miau_croche', cloud ? 'cloud' : 'images'),
  );
  await directory.create(recursive: true);
  final file = File(
    p.join(directory.path, '${sha256.convert(bytes)}$extension'),
  );
  if (await file.exists()) return file.path;
  final staging = await directory.createTemp('.stage-');
  try {
    final stagedFile = await File(
      p.join(staging.path, 'attachment'),
    ).writeAsBytes(bytes, flush: true);
    await stagedFile.rename(file.path);
  } finally {
    await staging.delete(recursive: true);
  }
  return file.path;
}

Future<bool> openAttachment(String reference) async {
  final file = await _managedFile(reference, null);
  return file != null &&
      (await OpenFilex.open(file.path, type: 'application/pdf')).type ==
          ResultType.done;
}
