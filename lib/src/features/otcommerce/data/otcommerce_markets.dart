import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shop/data/shop_availability_provider.dart';
import '../domain/otcommerce_product.dart';

/// Preserve display order and never surface unrecognised provider codes.
extension OtcommerceMarkets on MarketplaceAvailability {
  List<OtcommerceMarketplace> get markets => otcommerceAvailable
      ? [
          for (final market in OtcommerceMarketplace.values)
            if (otcommerceProviders.contains(market.code)) market,
        ]
      : const [];
}

final otcommerceMarketsProvider =
    Provider.autoDispose<List<OtcommerceMarketplace>>((ref) {
      final access = ref.watch(shopAvailabilityProvider);
      // A periodic refresh can reuse the current account's last answer.
      // A reload after an identity change cannot.
      if (access.isReloading || access.hasError) return const [];
      return access.value?.markets ?? const [];
    });
