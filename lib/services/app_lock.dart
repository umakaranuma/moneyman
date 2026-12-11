/// Lets the app open the system file picker without asking for the passcode on
/// the way back, which would throw away the screen that was waiting for it.
class AppLock {
  AppLock._();

  static const _longestVisit = Duration(minutes: 2);
  static DateTime? _leftForPicker;

  static void expectReturnFromPicker() => _leftForPicker = DateTime.now();

  static void forgetPicker() => _leftForPicker = null;

  /// True once, for a prompt return from the picker.
  static bool consumePickerReturn() {
    final left = _leftForPicker;
    _leftForPicker = null;
    return left != null && DateTime.now().difference(left) < _longestVisit;
  }
}
