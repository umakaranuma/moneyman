// Automatic reading against a pretend inbox and real (temporary) Hive boxes.
// The messages and sender names are invented.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:money_man/features/sms_import/data/sms_import_repository.dart';
import 'package:money_man/features/sms_import/domain/sl_bank_message_parser.dart';
import 'package:money_man/features/sms_import/domain/sms_senders.dart';
import 'package:money_man/features/sms_import/presentation/sms_import_session.dart';
import 'package:money_man/features/sms_import/services/sms_auto_read.dart';
import 'package:money_man/services/category_service.dart';
import 'package:money_man/services/storage_service.dart';

final today = DateTime(2026, 12, 4, 18);

class FakeInbox extends SmsInboxSource {
  var allowed = true;
  var broken = false;
  final messages = <InboxSms>[];
  var reads = 0;
  DateTime? askedSince;

  @override
  Future<bool> hasPermission() async => allowed;

  @override
  Future<List<SmsSender>> senders(DateTime since) async => const [
    SmsSender('SHOPNEWS', 40),
    SmsSender('ComBank', 3),
    SmsSender('BOC', 9),
  ];

  @override
  Future<List<InboxSms>> read(List<String> senders, DateTime since) async {
    if (broken) throw StateError('inbox');
    reads++;
    askedSince = since;
    return messages
        .where(
          (m) => senders.contains(m.sender) && !m.receivedAt.isBefore(since),
        )
        .toList();
  }
}

InboxSms sms(String body, {String sender = 'ComBank', DateTime? at}) =>
    InboxSms(
      sender: sender,
      body: body,
      receivedAt: at ?? DateTime(2026, 12, 3, 9, 15),
    );

const purchase =
    'Purchase at CORNER SHOP KANDY for LKR 1,200.00 on 03/12/26 has been '
    'debited from your A/C ending 7710. Avl Bal LKR 18,204.10';

/// Names no date, bank, balance or reference.
const bare = 'LKR 450.00 debited from your A/C ending 7710';

void main() {
  late Directory directory;
  late FakeInbox inbox;
  late SmsImportSession session;
  var eligible = true;

  setUpAll(() async {
    directory = await Directory.systemTemp.createTemp('finzo_auto_read_test');
    Hive.init(directory.path);
    await Hive.openBox('transactions');
    await Hive.openBox(StorageService.settingsBoxName);
    await SmsImportRepository.init();
    await CategoryService.init();
  });

  setUp(() async {
    await Hive.box('transactions').clear();
    await Hive.box(SmsImportRepository.boxName).clear();
    inbox = FakeInbox();
    session = SmsImportSession(parser: SlBankMessageParser(now: () => today));
    eligible = true;
  });

  tearDownAll(() async {
    await Hive.close();
    await directory.delete(recursive: true);
  });

  SmsAutoRead reader({bool supported = true}) => SmsAutoRead(
    source: inbox,
    session: session,
    isSupported: supported,
    isEligible: () => eligible,
    now: () => today,
  );

  Future<int> turnOn(SmsAutoRead auto) =>
      auto.turnOn(['ComBank'], const Duration(days: 30));

  test('nothing is read until the user turns it on', () async {
    inbox.messages.add(sms(purchase));

    expect(await reader().check(), 0);
    expect(inbox.reads, 0);
  });

  test('a build without the SMS setting never reads', () async {
    inbox.messages.add(sms(purchase));

    expect(await turnOn(reader(supported: false)), 0);
    expect(inbox.reads, 0);
  });

  test('a user who is not offered the feature is not read', () async {
    inbox.messages.add(sms(purchase));
    final auto = reader();
    eligible = false;

    expect(await turnOn(auto), 0);
    expect(inbox.reads, 0);
  });

  test('lists new alerts from chosen senders without saving them', () async {
    inbox.messages
      ..add(sms(purchase))
      ..add(sms(purchase, sender: 'SHOPNEWS'));

    expect(await turnOn(reader()), 1);
    expect(session.items.single.title, 'Corner Shop Kandy');
    expect(session.items.single.message.bank, 'Commercial Bank');
    expect(StorageService.getAllTransactions(), isEmpty);
  });

  test('codes and offers are left out without a mention', () async {
    inbox.messages
      ..add(sms('Your OTP is 482913. Do not share it.'))
      ..add(sms('Enjoy up to 25% off with your card this weekend!'));

    expect(await turnOn(reader()), 0);
    expect(session.isEmpty, isTrue);
  });

  test('uses the arrival time when the alert has no date', () async {
    inbox.messages.add(sms(bare, at: DateTime(2026, 11, 28, 20, 5)));
    await turnOn(reader());

    expect(session.items.single.date, DateTime(2026, 11, 28, 20, 5));
    expect(session.items.single.warnings, isEmpty);
    expect(session.ready, hasLength(1));
  });

  test('two payments worded alike are both listed', () async {
    inbox.messages
      ..add(sms(bare, at: DateTime(2026, 12, 1, 8)))
      ..add(sms(bare, at: DateTime(2026, 12, 2, 8)));

    expect(await turnOn(reader()), 2);
  });

  test('checking again lists nothing twice', () async {
    inbox.messages.add(sms(purchase));
    final auto = reader();
    await turnOn(auto);

    expect(await auto.check(), 0);
    expect(session.items, hasLength(1));
  });

  test('a saved message is not offered again', () async {
    inbox.messages.add(sms(purchase));
    final auto = reader();
    await turnOn(auto);
    await session.saveSelected();

    expect(await auto.check(), 0);
    expect(StorageService.getAllTransactions(), hasLength(1));
  });

  test('a message already pasted and saved is not offered', () async {
    session.addText(purchase);
    await session.saveSelected();
    inbox.messages.add(sms(purchase));

    expect(await turnOn(reader()), 0);
  });

  test('a removed message stays removed', () async {
    inbox.messages.add(sms(purchase));
    final auto = reader();
    await turnOn(auto);
    await session.remove(session.items.single);

    expect(await auto.check(), 0);
  });

  test('turning it off drops what was read but keeps pasted entries', () async {
    session.addText(bare);
    inbox.messages.add(sms(purchase));
    final auto = reader();
    await turnOn(auto);

    await auto.turnOff();

    expect(auto.isOn, isFalse);
    expect(session.items.single.message.rawText, bare);
    expect(SmsImportRepository.senders, isEmpty);
  });

  test('forgetting import memory keeps the settings', () async {
    final auto = reader();
    await turnOn(auto);
    await SmsImportRepository.clearMemory();

    expect(auto.isOn, isTrue);
    expect(SmsImportRepository.senders, ['ComBank']);
  });

  test('never looks back more than three months', () async {
    final auto = reader();
    await auto.turnOn(['ComBank'], const Duration(days: 400));

    expect(inbox.askedSince, today.subtract(SmsAutoRead.maxAge));
  });

  test('says when access was taken away', () async {
    inbox.allowed = false;
    final auto = reader();
    await turnOn(auto);

    expect(auto.problem, SmsReadProblem.permissionOff);
    expect(inbox.reads, 0);
  });

  test('says when the inbox cannot be read', () async {
    inbox.broken = true;
    final auto = reader();

    expect(await turnOn(auto), 0);
    expect(auto.problem, SmsReadProblem.failed);
    expect(auto.isReading, isFalse);
  });

  test('known banks are listed first', () async {
    final found = await reader().findSenders();

    expect(found.map((s) => s.address), ['BOC', 'ComBank', 'SHOPNEWS']);
    expect(bankForSender('COM-BANK'), 'Commercial Bank');
    expect(bankForSender('SHOPNEWS'), isNull);
  });
}
