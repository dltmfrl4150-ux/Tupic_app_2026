import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tupic/core/storage/recoverable_json_list.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'write never replaces a valid backup with an unreadable value',
    () async {
      SharedPreferences.setMockInitialValues({'k': '{bad', 'k_b': '[1]'});
      final prefs = await SharedPreferences.getInstance();
      await writeJsonListWithBackup(
        prefs,
        key: 'k',
        backupKey: 'k_b',
        payload: '[2]',
      );
      expect(prefs.getString('k_b'), '[1]');
      expect(prefs.getString('k'), '[2]');
    },
  );

  test('write rotates a valid previous value into the backup', () async {
    SharedPreferences.setMockInitialValues({'k': '[1]'});
    final prefs = await SharedPreferences.getInstance();
    await writeJsonListWithBackup(
      prefs,
      key: 'k',
      backupKey: 'k_b',
      payload: '[2]',
    );
    expect(prefs.getString('k_b'), '[1]');
  });

  test(
    'missing primary reads as empty without consulting the backup',
    () async {
      SharedPreferences.setMockInitialValues({'k_b': '[1]'});
      final prefs = await SharedPreferences.getInstance();
      final result = await readJsonListWithRecovery(
        prefs,
        key: 'k',
        backupKey: 'k_b',
        logTag: 'test',
      );
      expect(result.items, isEmpty);
      expect(result.restoredFromBackup, isFalse);
      expect(prefs.getString('k'), isNull);
    },
  );

  test('a second corruption gets its own quarantine key', () async {
    SharedPreferences.setMockInitialValues({'k': '{bad1', 'k_b': '[1]'});
    final prefs = await SharedPreferences.getInstance();
    await readJsonListWithRecovery(
      prefs,
      key: 'k',
      backupKey: 'k_b',
      logTag: 't',
    );
    await prefs.setString('k', '{bad2');
    await readJsonListWithRecovery(
      prefs,
      key: 'k',
      backupKey: 'k_b',
      logTag: 't',
    );
    final kept = prefs
        .getKeys()
        .where((key) => key.startsWith('k_corrupt_'))
        .map(prefs.getString)
        .toSet();
    expect(kept, {'{bad1', '{bad2'});
  });
}
