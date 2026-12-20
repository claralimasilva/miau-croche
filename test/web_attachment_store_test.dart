@TestOn('browser')
library;

import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:miau_croche/data/attachment_store.dart';
import 'package:miau_croche/data/backup_service.dart';
import 'package:miau_croche/data/cloud_attachments.dart';
import 'package:miau_croche/data/crochet_repository.dart';
import 'package:miau_croche/domain/models.dart';
import 'package:web/web.dart' as web;

Future<web.IDBDatabase> _openAttachmentDatabase() {
  final done = Completer<web.IDBDatabase>();
  final request = web.window.indexedDB.open('miau-croche-files', 1);
  request.onsuccess = ((web.Event _) {
    done.complete(request.result as web.IDBDatabase);
  }).toJS;
  request.onerror = ((web.Event _) => done.completeError(
    StateError('IDB'),
  )).toJS;
  return done.future.timeout(const Duration(seconds: 3));
}

Future<JSAny?> _rawAttachment(String key, {JSAny? seed}) async {
  final db = await _openAttachmentDatabase();
  try {
    final transaction = db.transaction(
      'attachments'.toJS,
      seed == null ? 'readonly' : 'readwrite',
    );
    final bucket = transaction.objectStore('attachments');
    final request = seed == null
        ? bucket.get(key.toJS)
        : bucket.put(seed, key.toJS);
    final done = Completer<JSAny?>();
    transaction.oncomplete = ((web.Event _) {
      done.complete(request.result);
    }).toJS;
    transaction.onabort = ((web.Event _) {
      done.completeError(StateError('IDB transaction aborted'));
    }).toJS;
    return await done.future.timeout(const Duration(seconds: 3));
  } finally {
    db.close();
  }
}

void main() {
  test('IndexedDB persists photo and PDF across store instances', () async {
    final photo = await const AttachmentStore().write([1, 2, 3], 'foto.PNG');
    final pdf = await const AttachmentStore().write([4, 5, 6], 'receita.pdf');
    expect(photo, matches(r'^miau-local:[a-f0-9]{64}\.png$'));
    expect(pdf, endsWith('.pdf'));
    final reopened = const AttachmentStore();
    expect(await reopened.read(photo), [1, 2, 3]);
    expect(await reopened.read(pdf), [4, 5, 6]);
    expect(await reopened.write([1, 2, 3], 'renamed.png'), photo);
    expect(reopened.read(pdf, maxBytes: 2), throwsA(isA<AttachmentTooLarge>()));
    expect(
      reopened.read('file:///etc/passwd'),
      throwsA(isA<UnmanagedAttachment>()),
    );
  });

  test(
    'new bytes use ArrayBuffer and preserve the exact input slice',
    () async {
      const store = AttachmentStore();
      final backing = Uint8List.fromList([91, 37, 80, 68, 70, 92]);
      final cropped = Uint8List.sublistView(backing, 1, 5);
      final reference = await store.write(cropped, 'receita.pdf');
      expect(reference, 'miau-local:${sha256.convert(cropped)}.pdf');
      final raw = await _rawAttachment(reference);
      expect(raw?.isA<JSArrayBuffer>(), isTrue);
      expect(await store.read(reference), [37, 80, 68, 70]);
      expect(
        store.read(reference, maxBytes: 3),
        throwsA(isA<AttachmentTooLarge>()),
      );
    },
  );

  test('attachments stored as legacy Blob can still be read', () async {
    const store = AttachmentStore();
    final bytes = Uint8List.fromList([37, 80, 68, 70, 7]);
    final reference = await store.write(bytes, 'legacy.pdf');
    await _rawAttachment(reference, seed: web.Blob([bytes.toJS].toJS));
    expect(await store.read(reference), bytes);
    expect(
      store.read(reference, maxBytes: bytes.length - 1),
      throwsA(isA<AttachmentTooLarge>()),
    );
  });

  test('JSON and Conta Miau payloads preserve photo, PDF and link', () async {
    final store = const AttachmentStore();
    final photo = await store.write([1, 2, 3], 'foto.png');
    final pdf = await store.write([37, 80, 68, 70], 'receita.pdf');
    const link = 'https://example.com/manual.png';
    final now = DateTime.utc(2026, 12, 18);
    final data = CrochetAppData(
      projects: [
        CrochetProject(
          id: 'crochet',
          name: 'Crochê',
          createdAt: now,
          imagePaths: [photo, link],
          pdfPath: pdf,
        ),
      ],
    );
    final exported = CrochetBackup(
      data: data,
      createdAt: now,
      images: {
        photo: (await store.read(photo))!,
        pdf: (await store.read(pdf))!,
      },
    );
    final offline = CrochetBackup.decode(exported.encode());
    expect(offline.images[pdf], [37, 80, 68, 70]);
    final payload = jsonDecode(exported.encode()) as Map<String, dynamic>;
    await encodeCloudAttachments(payload);
    expect(payload['images'], hasLength(2));
    final row = payload['data']['projects'].single;
    expect(row['pdfPath'], startsWith('miau-attachment:'));
    expect(row['imagePaths'].last, link);
    final restored = await restoreCloudAttachments(payload);
    final restoredProject = restored.data.projects.single;
    expect(await store.read(restoredProject.pdfPath!), [37, 80, 68, 70]);
    expect(await store.read(restoredProject.imagePaths.first), [1, 2, 3]);
    expect(restoredProject.imagePaths.last, link);
  });
}
