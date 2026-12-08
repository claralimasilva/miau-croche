import 'package:flutter_test/flutter_test.dart';
import 'package:miau_croche/services/app_updater.dart';

void main() {
  group('compareVersions', () {
    test('detects newer, older and equal versions', () {
      expect(compareVersions('1.2.1', '1.2.0'), greaterThan(0));
      expect(compareVersions('1.1.9', '1.2.0'), lessThan(0));
      expect(compareVersions('1.2.0+12', '1.2.0+8'), 0);
    });

    test('compares versions with different number of segments', () {
      expect(compareVersions('1.2.0', '1.2'), 0);
      expect(compareVersions('2.0', '1.99.99'), greaterThan(0));
    });
  });

  test('calculates SHA-256 for known content', () {
    expect(
      sha256Hex('abc'.codeUnits),
      'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad',
    );
  });
}
