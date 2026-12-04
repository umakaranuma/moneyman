import 'package:flutter/widgets.dart';

import '../../../services/storage_service.dart';
import '../domain/sl_eligibility.dart';
import 'sms_import_platform.dart';

/// Whether this user is offered bank message import. See [sriLankaSignal].
class SmsImportAccess extends ChangeNotifier {
  SmsImportAccess._();

  static final instance = SmsImportAccess._();

  String? _simCountry;
  String? _networkCountry;
  bool _watching = false;

  SriLankaSignal? get signal => sriLankaSignal(
    simCountry: _simCountry,
    networkCountry: _networkCountry,
    localeCountries: WidgetsBinding.instance.platformDispatcher.locales.map(
      (locale) => locale.countryCode,
    ),
    chosenCurrency: StorageService.getDefaultCurrencyCode(),
  );

  bool get isAvailable => signal != null;

  Future<void> init() async {
    if (!_watching) {
      _watching = true;
      StorageService.defaultCurrencyListenable().addListener(refresh);
    }
    await refresh();
  }

  Future<void> refresh() async {
    final countries = await SmsImportPlatform.telephonyCountries();
    _simCountry = countries.sim;
    _networkCountry = countries.network;
    await SmsImportPlatform.setShareTargetEnabled(isAvailable);
    notifyListeners();
  }
}
