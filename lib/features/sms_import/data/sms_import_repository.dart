import 'package:hive_flutter/hive_flutter.dart';

import '../../../models/transaction.dart';
import '../../../services/storage_service.dart';
import '../domain/duplicate_detector.dart';
import '../domain/import_suggester.dart';

/// What bank message import remembers on the device: whether the user has read
/// the explanation, fingerprints of saved and dismissed messages, their usual
/// category and account choices, and their automatic reading settings. No
/// message text is stored here.
class SmsImportRepository {
  static const boxName = 'sms_import';
  static const _introKey = 'intro_accepted_v1';
  static const _savedPrefix = 'saved:';
  static const _categoryPrefix = 'category:';
  static const _accountPrefix = 'account:';
  static const _dismissedPrefix = 'dismissed:';
  static const _autoReadKey = 'auto_read';
  static const _sendersKey = 'auto_read_senders';
  static const _sinceKey = 'auto_read_since';

  /// Settings survive "Forget import memory"; what was learned does not.
  static const _settingKeys = {_introKey, _autoReadKey, _sendersKey, _sinceKey};

  static Future<void> init() => Hive.openBox(boxName);

  static Box get _box => Hive.box(boxName);

  static bool get introAccepted => _box.get(_introKey) == true;

  static Future<void> acceptIntro() => _box.put(_introKey, true);

  /// True only while the transaction saved from that message still exists, so a
  /// deleted one can be imported again.
  static bool wasImported(String key) {
    final id = _box.get('$_savedPrefix$key');
    return id is String && StorageService.getTransaction(id) != null;
  }

  static Future<void> recordImport(ImportKeys keys, String transactionId) =>
      _box.putAll({
        for (final key in keys.all) '$_savedPrefix$key': transactionId,
      });

  static Future<void> forgetImport(ImportKeys keys) =>
      _box.deleteAll([for (final key in keys.all) '$_savedPrefix$key']);

  static LearnedChoices get learned => const _Learned();

  static Future<void> rememberCategory(
    String merchant,
    String category, {
    required bool isIncome,
  }) => _box.put(_categoryKey(merchant, isIncome), category);

  static Future<void> rememberAccount(String accountTail, AccountType type) =>
      _box.put('$_accountPrefix$accountTail', type.name);

  /// A received message the user removed from the list is not offered again.
  static Future<void> dismiss(String inboxKey) =>
      _box.put('$_dismissedPrefix$inboxKey', true);

  static Future<void> restore(String inboxKey) =>
      _box.delete('$_dismissedPrefix$inboxKey');

  static bool wasDismissed(String inboxKey) =>
      _box.containsKey('$_dismissedPrefix$inboxKey');

  static bool get autoReadOn => _box.get(_autoReadKey) == true;

  /// The sender names whose messages may be read.
  static List<String> get senders =>
      (_box.get(_sendersKey) as List?)?.cast<String>() ?? const [];

  /// Messages received before this are never read.
  static DateTime? get readSince {
    final millis = _box.get(_sinceKey) as int?;
    return millis == null ? null : DateTime.fromMillisecondsSinceEpoch(millis);
  }

  static Future<void> turnAutoReadOn({
    required List<String> senders,
    required DateTime since,
  }) => _box.putAll({
    _autoReadKey: true,
    _sendersKey: senders,
    _sinceKey: since.millisecondsSinceEpoch,
  });

  static Future<void> turnAutoReadOff() =>
      _box.deleteAll([_autoReadKey, _sendersKey, _sinceKey]);

  /// Forgets fingerprints and learned choices. Transactions are not touched.
  static Future<void> clearMemory() => _box.deleteAll([
    for (final key in _box.keys)
      if (!_settingKeys.contains(key)) key,
  ]);

  /// Hive keys must be short ASCII.
  static String _categoryKey(String merchant, bool isIncome) {
    final plain = merchant.toLowerCase().replaceAll(RegExp('[^a-z0-9]'), '');
    return '$_categoryPrefix${isIncome ? 'in' : 'ex'}:$plain';
  }
}

class _Learned implements LearnedChoices {
  const _Learned();

  @override
  String? categoryFor(String merchant, {required bool isIncome}) =>
      SmsImportRepository._box.get(
            SmsImportRepository._categoryKey(merchant, isIncome),
          )
          as String?;

  @override
  AccountType? accountFor(String accountTail) {
    final name = SmsImportRepository._box.get(
      '${SmsImportRepository._accountPrefix}$accountTail',
    );
    return AccountType.values.where((t) => t.name == name).firstOrNull;
  }
}
