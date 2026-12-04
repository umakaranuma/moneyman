import 'package:flutter/foundation.dart';

import 'sms_import_platform.dart';

/// Holds text shared to Finzo until the import screen takes it. Memory only.
class SharedMessageInbox extends ChangeNotifier {
  SharedMessageInbox._();

  static final instance = SharedMessageInbox._();

  final List<String> _waiting = [];
  int _viewers = 0;
  bool _openRequested = false;

  bool get hasMessages => _waiting.isNotEmpty;

  Future<void> collect() async {
    final texts = await SmsImportPlatform.takeSharedTexts();
    if (texts.isEmpty) return;
    _waiting.addAll(texts);
    notifyListeners();
  }

  /// True once, when messages are waiting and no screen is there to take them.
  bool claimOpen() {
    if (!hasMessages || _viewers > 0 || _openRequested) return false;
    return _openRequested = true;
  }

  void attach(VoidCallback listener) {
    _viewers++;
    _openRequested = false;
    addListener(listener);
  }

  void detach(VoidCallback listener) {
    _viewers--;
    removeListener(listener);
  }

  List<String> take() {
    final texts = List<String>.of(_waiting);
    _waiting.clear();
    return texts;
  }
}
