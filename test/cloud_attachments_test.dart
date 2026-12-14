import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:miau_croche/data/cloud_attachments.dart';
import 'package:miau_croche/data/miau_cloud.dart';

Map<String, dynamic> payload(List<String> paths) => {
  'data': {
    'projects': [
      <String, dynamic>{'imagePaths': paths},
    ],
    'recipes': [],
  },
};

void main() {
  test('same file is deduplicated and portable', () async {
    final dir = await Directory.systemTemp.createTemp('miau-cloud-test');
    try {
      final images = await Directory(
        '${dir.path}/miau_croche/images',
      ).create(recursive: true);
      final file = await File(
        '${images.path}/photo.jpg',
      ).writeAsBytes([1, 2, 3]);
      final value = await encodeCloudAttachments(
        payload([file.path, file.path]),
        documents: dir,
      );
      final paths = value['data']['projects'].single['imagePaths'] as List;
      expect(paths.first, startsWith('miau-attachment:'));
      expect(paths.first, paths.last);
      expect(value['images'], hasLength(1));
      validateCloudAttachments(value);
      value['images'][paths.first] = 'AAAA';
      expect(
        () => validateCloudAttachments(value),
        throwsA(isA<CloudFailure>()),
      );
    } finally {
      await dir.delete(recursive: true);
    }
  });

  test('untrusted paths are rejected', () {
    expect(
      () => validateCloudAttachments(payload(['../../private.pdf'])),
      throwsA(isA<CloudFailure>()),
    );
  });

  test('web references remain unchanged', () async {
    final value = await encodeCloudAttachments(
      payload(['https://example.com/photo.jpg']),
    );
    expect(value['images'], isEmpty);
    expect(value['data']['projects'].single['imagePaths'], [
      'https://example.com/photo.jpg',
    ]);
  });
}
