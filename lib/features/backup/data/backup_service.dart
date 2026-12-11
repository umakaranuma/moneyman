import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../../../models/account.dart';
import '../../../models/budget.dart';
import '../../../models/note.dart';
import '../../../models/reminder.dart';
import '../../../models/todo.dart';
import '../../../models/transaction.dart';
import '../../subscriptions/domain/subscription.dart';

/// Why a chosen file cannot be restored, worded for the user.
class BackupException implements Exception {
  final String message;
  const BackupException(this.message);

  @override
  String toString() => message;
}

/// A backup that has been read and checked, but not yet applied.
class Backup {
  final DateTime createdAt;

  /// Box name to its entries as `[key, value]` pairs.
  final Map<String, List<(Object, Object?)>> boxes;

  /// Attachment file name to its bytes.
  final Map<String, Uint8List> attachments;

  const Backup({
    required this.createdAt,
    required this.boxes,
    required this.attachments,
  });

  int count(String box) => boxes[box]?.length ?? 0;
}

/// Writes every record on the phone into one file and reads it back.
class BackupService {
  BackupService._();

  static const _format = 'finzo-backup';
  static const _version = 1;
  static const attachmentsFolder = 'transaction_images';

  /// Each box in a backup, with the way to check one of its records.
  static final Map<String, void Function(Map<String, dynamic>)?> _boxes = {
    'transactions': Transaction.fromJson,
    'notes': Note.fromJson,
    'todos': Todo.fromJson,
    'reminders': Reminder.fromJson,
    'subscriptions': Subscription.fromJson,
    'accounts': Account.fromJson,
    'budgets': Budget.fromJson,
    'income_categories_full': null,
    'expense_categories_full': null,
    'sms_import': null,
    'settings': null,
  };

  /// Keys that belong to this phone and are neither saved nor overwritten: the
  /// app lock, ad state, notification bookkeeping and SMS reading consent.
  static const _deviceOnly = {
    'settings': {
      'config_passcode_enabled',
      'config_pin',
      'config_biometric_enabled',
      'ad_free_until_epoch_ms',
      'ad_task_count',
      'pending_notification_route',
      'last_handled_notification_launch_signature',
      'last_backup_at',
      'onboarding_done',
    },
    'sms_import': {'auto_read', 'auto_read_senders', 'auto_read_since'},
  };

  static bool _isDeviceOnly(String box, Object? key) =>
      _deviceOnly[box]?.contains(key) ?? false;

  static Future<Uint8List> create({DateTime? now}) async {
    final attachments = <String, String>{};
    final boxes = <String, List<List<Object?>>>{};

    for (final name in _boxes.keys) {
      final box = Hive.box(name);
      boxes[name] = [
        for (final key in box.keys)
          if (!_isDeviceOnly(name, key)) [key, box.get(key)],
      ];
    }

    for (final entry in boxes['transactions']!) {
      for (final path in _imagePaths(entry[1])) {
        final file = File(path);
        if (await file.exists()) {
          attachments[_fileName(path)] = base64Encode(await file.readAsBytes());
        }
      }
    }

    final json = jsonEncode({
      'format': _format,
      'version': _version,
      'createdAt': (now ?? DateTime.now()).toIso8601String(),
      'boxes': boxes,
      'attachments': attachments,
    }, toEncodable: (value) => value is DateTime
        ? value.toIso8601String()
        : throw const BackupException('Some data could not be saved.'));
    return Uint8List.fromList(utf8.encode(json));
  }

  /// Reads and checks a whole file, so that a damaged one changes nothing.
  static Backup read(Uint8List bytes) {
    const notABackup = BackupException('This is not a Finzo backup file.');
    final Object? json;
    try {
      json = jsonDecode(utf8.decode(bytes));
    } on FormatException {
      throw notABackup;
    }
    if (json is! Map || json['format'] != _format) throw notABackup;
    final version = json['version'];
    if (version is! int) throw notABackup;
    if (version > _version) {
      throw const BackupException(
        'This backup was made by a newer Finzo. Update the app first.',
      );
    }

    try {
      final boxes = <String, List<(Object, Object?)>>{};
      final stored = json['boxes'] as Map;
      for (final entry in _boxes.entries) {
        final records = stored[entry.key] as List?;
        if (records == null) continue;
        boxes[entry.key] = [
          for (final pair in records.cast<List>())
            if (!_isDeviceOnly(entry.key, pair[0]))
              (pair[0] as Object, pair[1] as Object?),
        ];
        final check = entry.value;
        if (check != null) {
          for (final (_, value) in boxes[entry.key]!) {
            check(Map<String, dynamic>.from(value as Map));
          }
        }
      }
      if (!boxes.containsKey('transactions')) throw notABackup;
      return Backup(
        createdAt: DateTime.parse(json['createdAt'] as String),
        boxes: boxes,
        attachments: {
          for (final entry in (json['attachments'] as Map? ?? {}).entries)
            _fileName(entry.key as String): base64Decode(entry.value as String),
        },
      );
    } on BackupException {
      rethrow;
    } catch (_) {
      throw const BackupException('This backup file is damaged.');
    }
  }

  /// Replaces the records on the phone with those in [backup]. If writing fails
  /// part way, the previous records are put back.
  ///
  /// Notifications are not touched; the caller reschedules them.
  static Future<void> restore(
    Backup backup, {
    required Directory documents,
  }) async {
    final folder = Directory('${documents.path}/$attachmentsFolder');
    if (backup.attachments.isNotEmpty) await folder.create(recursive: true);
    for (final entry in backup.attachments.entries) {
      await File('${folder.path}/${entry.key}').writeAsBytes(entry.value);
    }

    final previous = {
      for (final name in backup.boxes.keys)
        name: Map<dynamic, dynamic>.from(Hive.box(name).toMap()),
    };
    try {
      for (final entry in backup.boxes.entries) {
        await _replace(entry.key, {
          for (final (key, value) in entry.value)
            key: entry.key == 'transactions'
                ? _relocated(value, folder.path, backup.attachments)
                : value,
        });
      }
    } catch (_) {
      for (final entry in previous.entries) {
        await _replace(entry.key, entry.value);
      }
      rethrow;
    }
  }

  static Future<void> _replace(
    String name,
    Map<dynamic, dynamic> entries,
  ) async {
    final box = Hive.box(name);
    await box.deleteAll([
      for (final key in box.keys)
        if (!_isDeviceOnly(name, key)) key,
    ]);
    await box.putAll({
      for (final entry in entries.entries)
        if (!_isDeviceOnly(name, entry.key)) entry.key: entry.value,
    });
    await box.flush();
  }

  /// Attachment paths differ between phones; point them at the restored files.
  static Object? _relocated(
    Object? record,
    String folder,
    Map<String, Uint8List> attachments,
  ) {
    final paths = _imagePaths(record);
    if (paths.isEmpty) return record;
    return {
      ...(record as Map),
      'imagePaths': [
        for (final path in paths)
          attachments.containsKey(_fileName(path))
              ? '$folder/${_fileName(path)}'
              : path,
      ],
    };
  }

  static List<String> _imagePaths(Object? record) {
    if (record is! Map) return const [];
    final paths = record['imagePaths'];
    if (paths is List) return [for (final path in paths) path.toString()];
    final single = record['imagePath'];
    return single == null ? const [] : [single.toString()];
  }

  /// The last part of a path. A name from a file must not reach other folders.
  static String _fileName(String path) {
    final name = path.split(RegExp(r'[\\/]')).last;
    if (name.isEmpty || name == '.' || name == '..') {
      throw const BackupException('This backup file is damaged.');
    }
    return name;
  }
}
