import 'dart:convert';
import 'dart:developer' as developer;
import 'package:flutter/services.dart' show rootBundle;
import '../domain/billing_cycle.dart';

class SubscriptionProvider {
  final String id;
  final String name;
  final String? billingUrl;
  final String guidance;

  /// Date the billing link was last checked by hand; null if never.
  final String? lastVerified;
  final BillingCycleType defaultCycle;

  const SubscriptionProvider({
    required this.id,
    required this.name,
    this.billingUrl,
    required this.guidance,
    this.lastVerified,
    this.defaultCycle = BillingCycleType.monthly,
  });

  factory SubscriptionProvider.fromJson(Map<String, dynamic> json) {
    return SubscriptionProvider(
      id: json['id'] as String,
      name: json['name'] as String,
      billingUrl: json['billingUrl'] as String?,
      guidance: json['guidance'] as String,
      lastVerified: json['lastVerified'] as String?,
      defaultCycle: BillingCycleType.values.firstWhere(
        (c) => c.name == json['defaultCycle'],
        orElse: () => BillingCycleType.monthly,
      ),
    );
  }
}

/// Bundled list of well-known providers.
class ProviderCatalog {
  ProviderCatalog._();

  static const String assetPath = 'assets/subscriptions/providers.json';
  static const String customId = 'custom';

  static List<SubscriptionProvider> _providers = const [];

  static List<SubscriptionProvider> get all => _providers;

  static List<SubscriptionProvider> parse(String source) {
    return (jsonDecode(source) as List)
        .map(
          (e) => SubscriptionProvider.fromJson(Map<String, dynamic>.from(e)),
        )
        .toList();
  }

  static Future<void> load() async {
    try {
      _providers = parse(await rootBundle.loadString(assetPath));
    } catch (e) {
      developer.log('Provider catalog failed to load: $e', name: 'Catalog');
    }
  }

  static SubscriptionProvider? byId(String id) {
    for (final p in _providers) {
      if (p.id == id) return p;
    }
    return null;
  }
}
