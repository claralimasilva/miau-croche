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
const _storageTimeout =
    'O navegador demorou demais para acessar o anexo. Tente novamente.';
const _storageWait = Duration(seconds: 10);

Future<web.IDBDatabase> _open() {
  final completer = Completer<web.IDBDatabase>();
  final request = web.window.indexedDB.open('miau-croche-files', 1);
  final timeout = Timer(_storageWait, () {
    if (!completer.isCompleted) {
      completer.completeError(StateError(_storageTimeout));
    }
  });
  request.onupgradeneeded = ((web.Event _) {
    (request.result as web.IDBDatabase).createObjectStore(_bucket);
  }).toJS;
  request.onsuccess = ((web.Event _) {
    timeout.cancel();
    final db = request.result as web.IDBDatabase;
    if (completer.isCompleted) {
      db.close();
    } else {
      completer.complete(db);
    }
  }).toJS;
  request.onerror = request.onblocked = ((web.Event _) {
    timeout.cancel();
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
      if (!result.isCompleted) result.complete(request.result);
    }).toJS;
    transaction.onabort = ((web.Event _) {
      if (!result.isCompleted) result.completeError(StateError(_storageError));
    }).toJS;
    return await result.future.timeout(
      _storageWait,
      onTimeout: () {
        try {
          transaction.abort();
        } catch (_) {
          // The browser may already have settled the transaction.
        }
        throw StateError(_storageTimeout);
      },
    );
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
  void checkLength(int length) {
    if (maxBytes != null && length > maxBytes) {
      throw const AttachmentTooLarge();
    }
  }

  if (result.isA<JSArrayBuffer>()) {
    final buffer = (result as JSArrayBuffer).toDart;
    checkLength(buffer.lengthInBytes);
    return buffer.asUint8List();
  }

  // Previously persisted attachments are Blobs. Read them as-is; no migration
  // or rewrite is needed, so the original reference remains valid.
  final blob = result as web.Blob;
  checkLength(blob.size);
  final buffer = await blob.arrayBuffer().toDart.timeout(
    _storageWait,
    onTimeout: () => throw StateError(_storageTimeout),
  );
  return buffer.toDart.asUint8List();
}

Future<String> writeAttachment(
  Uint8List bytes,
  String extension, {
  required bool cloud,
  Object? documents,
}) async {
  final reference = '$_prefix${sha256.convert(bytes)}$extension';
  // Some WebKit configurations reject IndexedDB Blob storage. A plain
  // ArrayBuffer is structured-cloneable without a browser filesystem Blob.
  // Copy views so their backing buffer cannot include surrounding bytes.
  final buffer =
      (bytes.offsetInBytes == 0 &&
                  bytes.lengthInBytes == bytes.buffer.lengthInBytes
              ? bytes
              : Uint8List.fromList(bytes))
          .buffer
          .toJS;
  await _access('readwrite', (store) => store.put(buffer, reference.toJS));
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
