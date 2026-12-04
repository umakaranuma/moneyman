// Runs the review session against real (temporary) Hive boxes. The messages
// are invented.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:money_man/features/sms_import/data/sms_import_repository.dart';
import 'package:money_man/features/sms_import/domain/bank_message.dart';
import 'package:money_man/features/sms_import/domain/duplicate_detector.dart';
import 'package:money_man/features/sms_import/domain/import_item.dart';
import 'package:money_man/features/sms_import/domain/sl_bank_message_parser.dart';
import 'package:money_man/features/sms_import/presentation/sms_import_session.dart';
import 'package:money_man/models/transaction.dart';
import 'package:money_man/services/category_service.dart';
import 'package:money_man/services/storage_service.dart';

String purchase(int day, String amount) =>
    'Dear Cardholder, Purchase at CORNER BOOKSHOP KANDY for LKR $amount on '
    '$day/11/26 12:04 PM has been debited from your A/C ending 7710. '
    'Avl Bal LKR 18,204.10. ComBank';

void main() {
  late Directory directory;

  setUpAll(() async {
    directory = await Directory.systemTemp.createTemp('finzo_import_test');
    Hive.init(directory.path);
    await Hive.openBox('transactions');
    await Hive.openBox(StorageService.settingsBoxName);
    await SmsImportRepository.init();
    await CategoryService.init();
  });

  setUp(() async {
    await Hive.box('transactions').clear();
    await Hive.box(SmsImportRepository.boxName).clear();
  });

  tearDownAll(() async {
    await Hive.close();
    await directory.delete(recursive: true);
  });

  SmsImportSession newSession() => SmsImportSession(
    parser: SlBankMessageParser(now: () => DateTime(2026, 12, 4, 18)),
  );

  test('nothing is saved until the user adds it', () async {
    final session = newSession()..addText(purchase(28, '1,200.00'));

    expect(session.ready, hasLength(1));
    expect(StorageService.getAllTransactions(), isEmpty);

    final batch = await session.saveSelected();
    final saved = StorageService.getAllTransactions().single;

    expect(batch.count, 1);
    expect(saved.amount, 1200);
    expect(saved.type, TransactionType.expense);
    expect(saved.date, DateTime(2026, 11, 28, 12, 4));
    expect(saved.note ?? '', isNot(contains('Dear Cardholder')));
    expect(session.items, isEmpty);
  });

  test('an unticked entry is not saved', () async {
    final session = newSession()..addText(purchase(28, '1,200.00'));
    session.select(session.items.single, false);

    expect((await session.saveSelected()).count, 0);
    expect(StorageService.getAllTransactions(), isEmpty);
  });

  test('the message text is kept only when asked for', () async {
    final session = newSession()..addText(purchase(28, '1,200.00'));
    session.items.single.keepOriginal = true;
    await session.saveSelected();

    expect(
      StorageService.getAllTransactions().single.note,
      contains('Dear Cardholder'),
    );
  });

  test('a saved message cannot be added twice', () async {
    final session = newSession()..addText(purchase(28, '1,200.00'));
    await session.saveSelected();

    session.addText(purchase(28, '1,200.00'));
    expect(session.items.single.duplicate.status, DuplicateStatus.imported);
    session.select(session.items.single, true);

    expect(session.ready, isEmpty);
    expect((await session.saveSelected()).count, 0);
    expect(StorageService.getAllTransactions(), hasLength(1));
  });

  test('pasting the same text again before saving lists it once', () {
    final session = newSession()..addText(purchase(28, '1,200.00'));
    final again = session.addText(purchase(28, '1,200.00'));

    expect(again.repeats, 1);
    expect(session.items, hasLength(1));
  });

  test('several entries saved together get their own records', () async {
    final session = newSession()
      ..addText('${purchase(27, '100.00')}\n\n${purchase(28, '200.00')}');
    final batch = await session.saveSelected();

    expect(batch.count, 2);
    expect(StorageService.getAllTransactions(), hasLength(2));
  });

  test('undo removes the records and returns the entries', () async {
    final session = newSession()..addText(purchase(28, '1,200.00'));
    final batch = await session.saveSelected();
    await session.undo(batch);

    expect(StorageService.getAllTransactions(), isEmpty);
    expect(session.ready, hasLength(1));
  });

  test('a deleted record can be imported again', () async {
    final session = newSession()..addText(purchase(28, '1,200.00'));
    final batch = await session.saveSelected();
    await StorageService.deleteTransaction(batch.items.keys.single);

    session.addText(purchase(28, '1,200.00'));

    expect(session.items.single.duplicate.status, DuplicateStatus.none);
    expect(session.ready, hasLength(1));
  });

  test('a category the user chose is suggested next time', () async {
    final session = newSession()..addText(purchase(27, '900.00'));
    final first = session.items.single;
    first.category = 'Education';
    first.categorySource = CategorySource.user;
    session.edited(first);
    await session.saveSelected();

    session.addText(purchase(28, '450.00'));
    expect(session.items.single.category, 'Education');

    await SmsImportRepository.clearMemory();
    session
      ..clear()
      ..addText(purchase(29, '300.00'));
    expect(session.items.single.category, isNot('Education'));
  });

  test('nothing of a one-time code is kept', () {
    final session = newSession()
      ..addText(
        'Your OTP for the transaction of LKR 5,000.00 is 482913. Do not share '
        'it with anyone.',
      );

    expect(session.items, isEmpty);
    expect(session.skipped.single.skipReason, SkipReason.oneTimeCode);
    expect(session.skipped.single.rawText, isEmpty);
  });
}
