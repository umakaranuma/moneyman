import 'package:flutter/foundation.dart';
import 'package:permission_handler/permission_handler.dart';

import '../data/sms_import_repository.dart';
import '../domain/import_item.dart';
import '../domain/import_month.dart';
import '../domain/sms_senders.dart';
import '../presentation/sms_import_session.dart';
import 'sms_import_access.dart';
import 'sms_import_platform.dart';

/// True in builds that may read SMS: debug builds, and release builds made with
/// `--dart-define=FINZO_SMS=true`. `FINZO_SMS=false` turns it off in debug.
/// android/app/build.gradle.kts declares the SMS permission by the same rule.
const bool kSmsReadingBuild = bool.fromEnvironment(
  'FINZO_SMS',
  defaultValue: kDebugMode,
);

enum SmsPermissionResult { granted, denied, blocked }

enum SmsReadProblem { permissionOff, failed }

/// The phone's side of automatic reading. Replaced in tests.
class SmsInboxSource {
  const SmsInboxSource();

  Future<bool> hasPermission() => Permission.sms.isGranted;

  Future<SmsPermissionResult> requestPermission() async {
    final status = await Permission.sms.request();
    if (status.isGranted) return SmsPermissionResult.granted;
    return status.isPermanentlyDenied
        ? SmsPermissionResult.blocked
        : SmsPermissionResult.denied;
  }

  Future<List<SmsSender>> senders(DateTime since) =>
      SmsImportPlatform.smsSenders(since);

  Future<List<InboxSms>> read(
    List<String> senders,
    DateTime since, {
    DateTime? until,
  }) => SmsImportPlatform.readSms(senders, since, until: until);
}

/// Reads alerts from the senders the user chose into the review list: recent
/// ones when Finzo is opened, and an older month when the user opens it. It
/// never runs in the background and never saves a transaction by itself.
class SmsAutoRead extends ChangeNotifier {
  /// The furthest back the check on opening Finzo goes.
  static const maxAge = Duration(days: 90);

  /// How many months, counting this one, the user can open.
  static const historyMonths = 12;

  final SmsInboxSource source;
  final SmsImportSession? _session;
  final bool isSupported;
  final bool Function()? _isEligible;
  final DateTime Function() now;

  SmsAutoRead({
    this.source = const SmsInboxSource(),
    SmsImportSession? session,
    this.isSupported = kSmsReadingBuild,
    bool Function()? isEligible,
    this.now = DateTime.now,
  }) : _session = session,
       _isEligible = isEligible;

  static final instance = SmsAutoRead();

  Future<int>? _running;
  SmsReadProblem? _problem;

  SmsImportSession get session => _session ?? SmsImportSession.instance;

  bool get _eligible =>
      _isEligible?.call() ?? SmsImportAccess.instance.isAvailable;

  /// The user has turned automatic reading on, and this build and user allow it.
  bool get isOn => isSupported && _eligible && SmsImportRepository.autoReadOn;

  bool get isReading => _running != null;

  /// Why the last check read nothing, if something stopped it.
  SmsReadProblem? get problem => _problem;

  /// The oldest month whose messages may be read.
  DateTime get earliestMonth => shiftMonth(monthOf(now()), 1 - historyMonths);

  /// Company senders seen in the months that can be opened, known banks and
  /// wallets first.
  Future<List<SmsSender>> findSenders() async {
    final found = [...await source.senders(earliestMonth)];
    return found..sort((a, b) {
      final known = (a.bank == null ? 1 : 0) - (b.bank == null ? 1 : 0);
      return known != 0 ? known : b.count - a.count;
    });
  }

  /// Turns reading on for [senders], going back [history], and reads once.
  /// Call only after the user has agreed and Android has granted access.
  Future<int> turnOn(List<String> senders, Duration history) async {
    // Entries from senders that are no longer chosen must not linger.
    session.removeInbox();
    await SmsImportRepository.turnAutoReadOn(
      senders: senders,
      since: now().subtract(history),
    );
    _problem = null;
    notifyListeners();
    return check();
  }

  Future<void> turnOff() async {
    await SmsImportRepository.turnAutoReadOff();
    session.removeInbox();
    _problem = null;
    notifyListeners();
  }

  /// Looks for new alerts and returns how many were added to the review list.
  Future<int> check() {
    final running = _running;
    if (running != null) return running;
    if (!isOn) return Future.value(0);
    final started = _check();
    _running = started;
    notifyListeners();
    return started.whenComplete(() {
      _running = null;
      notifyListeners();
    });
  }

  /// Reads one month the user opened. New alerts join the review list; the
  /// result is the ones from that month that the user removed earlier.
  Future<List<ImportItem>> readMonth(DateTime month) async {
    final from = monthOf(month);
    if (!isOn || from.isBefore(earliestMonth)) return const [];
    try {
      if (!await source.hasPermission()) {
        _problem = SmsReadProblem.permissionOff;
        notifyListeners();
        return const [];
      }
      final messages = await source.read(
        SmsImportRepository.senders,
        from,
        // An alert about the last days of a month can arrive after it ends.
        until: shiftMonth(from, 1).add(const Duration(days: 3)),
      );
      if (!isOn) return const [];
      _problem = null;
      session.addInbox(messages);
      notifyListeners();
      return [
        for (final item in session.removedAmong(messages))
          if (isInMonth(item.date, from)) item,
      ];
    } catch (_) {
      _problem = SmsReadProblem.failed;
      notifyListeners();
      return const [];
    }
  }

  Future<int> _check() async {
    try {
      if (!await source.hasPermission()) {
        _problem = SmsReadProblem.permissionOff;
        return 0;
      }
      final oldest = now().subtract(maxAge);
      var since = SmsImportRepository.readSince ?? oldest;
      if (since.isBefore(oldest)) since = oldest;
      final messages = await source.read(SmsImportRepository.senders, since);
      // It may have been turned off while the inbox was being read.
      if (!isOn) return 0;
      _problem = null;
      return session.addInbox(messages);
    } catch (_) {
      // Nothing about the failure is logged: it could quote a message.
      _problem = SmsReadProblem.failed;
      return 0;
    }
  }
}
