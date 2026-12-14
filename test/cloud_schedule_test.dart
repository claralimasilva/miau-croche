import 'package:flutter_test/flutter_test.dart';
import 'package:miau_croche/data/automatic_cloud_backup.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final now = DateTime.utc(2026, 12, 14);
  test('manual mode never schedules network backup', () {
    expect(cloudBackupDue(0, null, now), isFalse);
  });
  test('weekly backup only becomes due after seven days', () {
    final last = now.subtract(const Duration(days: 7)).millisecondsSinceEpoch;
    expect(cloudBackupDue(7, last, now), isTrue);
    expect(cloudBackupDue(7, last + 1, now), isFalse);
    expect(cloudBackupDue(14, last, now), isFalse);
    expect(cloudBackupDue(30, last, now), isFalse);
  });
  test('default manual and legacy automatic migrates to weekly', () async {
    SharedPreferences.setMockInitialValues({cloudAutoKey('old'): true});
    final prefs = await SharedPreferences.getInstance();
    expect(cloudInterval(prefs, 'new'), 0);
    expect(cloudInterval(prefs, 'old'), 7);
    await prefs.setInt(cloudIntervalKey('old'), 0);
    expect(cloudInterval(prefs, 'old'), 0);
  });
}
