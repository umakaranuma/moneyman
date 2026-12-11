import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:money_man/features/backup/data/backup_service.dart';

const boxes = [
  'transactions',
  'notes',
  'todos',
  'reminders',
  'subscriptions',
  'accounts',
  'budgets',
  'income_categories_full',
  'expense_categories_full',
  'sms_import',
  'settings',
];

Map<String, dynamic> transaction(String id, List<String> images) => {
  'id': id,
  'title': 'Lunch',
  'amount': 450.0,
  'type': 'expense',
  'date': '2026-03-10T12:00:00.000',
  'accountType': 'cash',
  'imagePaths': images,
};

void main() {
  late Directory directory;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('finzo_backup');
    Hive.init(directory.path);
    for (final name in boxes) {
      await Hive.openBox(name);
    }
  });

  tearDown(() async {
    await Hive.close();
    await directory.delete(recursive: true);
  });

  test('restores records and attachments, keeping the app lock', () async {
    final receipt = File('${directory.path}/receipt.jpg');
    await receipt.writeAsBytes([1, 2, 3]);
    await Hive.box('transactions').put(
      't1',
      transaction('t1', [receipt.path]),
    );
    await Hive.box('settings').putAll({
      'default_currency': 'usd',
      'config_pin': '1111',
    });

    final bytes = await BackupService.create(now: DateTime(2026, 3, 10));
    expect(utf8.decode(bytes), isNot(contains('1111')));

    // The phone changes after the backup is made.
    await receipt.delete();
    await Hive.box('transactions').clear();
    await Hive.box('transactions').put('t2', transaction('t2', const []));
    await Hive.box('settings').putAll({
      'default_currency': 'lkr',
      'config_pin': '2222',
    });

    final backup = BackupService.read(bytes);
    expect(backup.count('transactions'), 1);
    final documents = Directory('${directory.path}/other_phone');
    await BackupService.restore(backup, documents: documents);

    final restored = Hive.box('transactions');
    expect(restored.keys, ['t1']);
    final path = (restored.get('t1') as Map)['imagePaths'].single as String;
    expect(path, startsWith(documents.path));
    expect(await File(path).readAsBytes(), [1, 2, 3]);
    expect(Hive.box('settings').get('default_currency'), 'usd');
    expect(Hive.box('settings').get('config_pin'), '2222');
  });

  test('refuses files that are not usable backups', () {
    Uint8List file(Object json) =>
        Uint8List.fromList(utf8.encode(jsonEncode(json)));
    Matcher refused = throwsA(isA<BackupException>());

    expect(() => BackupService.read(Uint8List.fromList([0, 255])), refused);
    expect(() => BackupService.read(file({'hello': 1})), refused);
    expect(
      () => BackupService.read(
        file({'format': 'finzo-backup', 'version': 99}),
      ),
      refused,
    );
    expect(
      () => BackupService.read(
        file({
          'format': 'finzo-backup',
          'version': 1,
          'createdAt': '2026-03-10T00:00:00.000',
          'boxes': {
            'transactions': [
              ['t1', {'id': 't1'}],
            ],
          },
        }),
      ),
      refused,
    );
  });

  test('a name in the file cannot point outside the folder', () {
    final bytes = Uint8List.fromList(
      utf8.encode(
        jsonEncode({
          'format': 'finzo-backup',
          'version': 1,
          'createdAt': '2026-03-10T00:00:00.000',
          'boxes': {'transactions': []},
          'attachments': {'../../evil.txt': 'aGk=', '..': 'aGk='},
        }),
      ),
    );
    expect(() => BackupService.read(bytes), throwsA(isA<BackupException>()));
  });
}
