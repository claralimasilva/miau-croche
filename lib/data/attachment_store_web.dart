import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:web/web.dart' as web;

import 'attachment_store.dart';

const _bucket = 'attachments';
const _prefix = 'miau-local:';
final _reference = RegExp(r'^miau-local:[a-f0-9]{64}\.[a-z0-9]{1,8}$');
const _storageError =
    'O navegador não conseguiu acessar o armazenamento de anexos.';

Future<web.IDBDatabase> _open() {
  final completer = Completer<web.IDBDatabase>();
  final request = web.window.indexedDB.open('miau-croche-files', 1);
  request.onupgradeneeded = ((web.Event _) {
    (request.result as web.IDBDatabase).createObjectStore(_bucket);
  }).toJS;
  request.onsuccess = ((web.Event _) {
    final db = request.result as web.IDBDatabase;
    if (completer.isCompleted) {
      db.close();
    } else {
      completer.complete(db);
    }
  }).toJS;
  request.onerror = request.onblocked = ((web.Event _) {
    if (!completer.isCompleted) {
      completer.completeError(StateError(_storageError));
    }
  }).toJS;
  return completer.future;
}

Future<JSAny?> _access(
  String mode,
  web.IDBRequest Function(web.IDBObjectStore) operation,
) async {
  final db = await _open();
  try {
    final result = Completer<JSAny?>();
    final transaction = db.transaction(_bucket.toJS, mode);
    final request = operation(transaction.objectStore(_bucket));
    transaction.oncomplete = ((web.Event _) {
      result.complete(request.result);
    }).toJS;
    transaction.onabort = ((web.Event _) {
      result.completeError(StateError(_storageError));
    }).toJS;
    return await result.future;
  } finally {
    db.close();
  }
}

Future<Uint8List?> readAttachment(
  String reference, {
  Object? documents,
  int? maxBytes,
}) async {
  if (!_reference.hasMatch(reference)) {
    throw const UnmanagedAttachment();
  }
  final result = await _access(
    'readonly',
    (store) => store.get(reference.toJS),
  );
  if (result == null) return null;
  final blob = result as web.Blob;
  if (maxBytes != null && blob.size > maxBytes) {
    throw const AttachmentTooLarge();
  }
  final buffer = await blob.arrayBuffer().toDart;
  return buffer.toDart.asUint8List();
}

Future<String> writeAttachment(
  Uint8List bytes,
  String extension, {
  required bool cloud,
  Object? documents,
}) async {
  final reference = '$_prefix${sha256.convert(bytes)}$extension';
  final blob = web.Blob([bytes.toJS].toJS);
  await _access('readwrite', (store) => store.put(blob, reference.toJS));
  return reference;
}

Future<bool> openAttachment(String reference) async {
  if (isRemoteAttachment(reference)) {
    // noopener intentionally makes window.open return null even on success.
    web.HTMLAnchorElement()
      ..href = reference
      ..target = '_blank'
      ..rel = 'noopener noreferrer'
      ..click();
    return true;
  }
  if (!_reference.hasMatch(reference) || !reference.endsWith('.pdf')) {
    return false;
  }
  final bytes = await readAttachment(reference);
  if (bytes == null) return false;
  // Use a download rather than requesting a popup after asynchronous IDB I/O.
  final url = web.URL.createObjectURL(
    web.Blob([bytes.toJS].toJS, web.BlobPropertyBag(type: 'application/pdf')),
  );
  web.HTMLAnchorElement()
    ..href = url
    ..download = 'receita-miau-croche.pdf'
    ..click();
  Timer(const Duration(seconds: 30), () => web.URL.revokeObjectURL(url));
  return true;
}
