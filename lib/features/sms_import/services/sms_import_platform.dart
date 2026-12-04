import 'package:flutter/services.dart';

import '../domain/sms_senders.dart';

/// The Android side: SIM and network country (no permission needed), text shared
/// to Finzo from another app and, in builds that allow it, the SMS inbox.
/// Elsewhere the first two do nothing.
class SmsImportPlatform {
  static const channel = MethodChannel('finzo/sms_import');

  static Future<({String? sim, String? network})> telephonyCountries() async {
    final result = await _call<Map<Object?, Object?>>('telephonyCountries');
    return (
      sim: result?['sim'] as String?,
      network: result?['network'] as String?,
    );
  }

  /// Hands over, once, whatever was shared since the last call.
  static Future<List<String>> takeSharedTexts() async {
    final result = await _call<List<Object?>>('takeSharedTexts');
    return result?.whereType<String>().toList() ?? const [];
  }

  /// Shows or hides Finzo in other apps' share menus.
  static Future<void> setShareTargetEnabled(bool enabled) =>
      _call<void>('setShareTargetEnabled', enabled);

  /// Company sender names with messages since [since], without any message
  /// text. Needs the SMS permission.
  static Future<List<SmsSender>> smsSenders(DateTime since) async {
    final rows = await channel.invokeListMethod<Map<Object?, Object?>>(
      'smsSenders',
      {'since': since.millisecondsSinceEpoch},
    );
    return [
      for (final row in rows ?? const <Map<Object?, Object?>>[])
        SmsSender(row['address'] as String, row['count'] as int),
    ];
  }

  /// Messages from [senders] only, newest first. Needs the SMS permission.
  static Future<List<InboxSms>> readSms(
    List<String> senders,
    DateTime since, {
    DateTime? until,
  }) async {
    final rows = await channel
        .invokeListMethod<Map<Object?, Object?>>('readSms', {
          'senders': senders,
          'since': since.millisecondsSinceEpoch,
          'until': ?until?.millisecondsSinceEpoch,
        });
    return [
      for (final row in rows ?? const <Map<Object?, Object?>>[])
        InboxSms(
          sender: row['address'] as String,
          body: row['body'] as String,
          receivedAt: DateTime.fromMillisecondsSinceEpoch(row['date'] as int),
        ),
    ];
  }

  static Future<T?> _call<T>(String method, [Object? arguments]) async {
    try {
      return await channel.invokeMethod<T>(method, arguments);
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }
}
