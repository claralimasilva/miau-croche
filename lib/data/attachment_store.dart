import 'dart:typed_data';

import 'package:path/path.dart' as p;

import 'attachment_store_native.dart'
    if (dart.library.js_interop) 'attachment_store_web.dart'
    as platform;

/// Local references are opaque to the models. Only backed-up bytes travel
/// between devices; each device resolves references using its own storage.
class AttachmentStore {
  const AttachmentStore({this.documents});

  // Overrides the application documents root in native tests.
  final Object? documents;

  Future<Uint8List?> read(String reference, {int? maxBytes}) => platform
      .readAttachment(reference, documents: documents, maxBytes: maxBytes);

  Future<String> write(
    List<int> bytes,
    String fileName, {
    bool cloud = false,
  }) => platform.writeAttachment(
    bytes is Uint8List ? bytes : Uint8List.fromList(bytes),
    safeAttachmentExtension(fileName),
    cloud: cloud,
    documents: documents,
  );

  Future<bool> openReference(String reference) =>
      platform.openAttachment(reference);
}

bool isRemoteAttachment(String value) {
  final uri = Uri.tryParse(value);
  return uri != null &&
      (uri.scheme == 'http' || uri.scheme == 'https') &&
      uri.host.isNotEmpty;
}

String safeAttachmentExtension(String value) {
  final extension = p.extension(value).toLowerCase();
  return RegExp(r'^\.[a-z0-9]{1,8}$').hasMatch(extension) ? extension : '.bin';
}

class UnmanagedAttachment implements Exception {
  const UnmanagedAttachment();
}

class AttachmentTooLarge implements Exception {
  const AttachmentTooLarge();
}
