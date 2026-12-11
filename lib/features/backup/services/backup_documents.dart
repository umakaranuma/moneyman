import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../../services/app_lock.dart';

/// The system's "save as" and "open" screens. Android only; no storage
/// permission is needed because the user picks the file.
class BackupDocuments {
  BackupDocuments._();

  static const _channel = MethodChannel('finzo/documents');

  static bool get isSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// Returns false when the user backs out.
  static Future<bool> save(String fileName, Uint8List bytes) async {
    final saved = await _picking(
      () => _channel.invokeMethod<bool>('save', {
        'fileName': fileName,
        'bytes': bytes,
      }),
    );
    return saved ?? false;
  }

  /// Returns null when the user backs out.
  static Future<Uint8List?> open() =>
      _picking(() => _channel.invokeMethod<Uint8List>('open'));

  static Future<T?> _picking<T>(Future<T?> Function() call) async {
    AppLock.expectReturnFromPicker();
    try {
      return await call();
    } catch (_) {
      AppLock.forgetPicker();
      rethrow;
    }
  }
}
