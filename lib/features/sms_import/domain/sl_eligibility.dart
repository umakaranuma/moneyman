/// Why Finzo treats someone as a Sri Lankan user.
enum SriLankaSignal { simCard, mobileNetwork, phoneRegion, mainCurrency }

/// A main currency the user has chosen in Finzo decides on its own: LKR offers
/// bank message import and any other currency hides it. Until they choose one,
/// it is offered if the SIM was issued in Sri Lanka, the phone is on a network
/// there, or one of the phone's languages is set to that region. None of this
/// needs a permission or leaves the phone.
SriLankaSignal? sriLankaSignal({
  String? simCountry,
  String? networkCountry,
  Iterable<String?> localeCountries = const [],
  String? chosenCurrency,
}) {
  if (chosenCurrency != null && chosenCurrency.isNotEmpty) {
    return chosenCurrency.toLowerCase() == 'lkr'
        ? SriLankaSignal.mainCurrency
        : null;
  }

  bool isLk(String? code) => code?.toUpperCase() == 'LK';

  if (isLk(simCountry)) return SriLankaSignal.simCard;
  if (isLk(networkCountry)) return SriLankaSignal.mobileNetwork;
  if (localeCountries.any(isLk)) return SriLankaSignal.phoneRegion;
  return null;
}
