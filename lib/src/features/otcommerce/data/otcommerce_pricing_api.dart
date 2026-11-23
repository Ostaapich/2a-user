import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';
import '../domain/otcommerce_pricing.dart';
import '../../home/data/current_cny_rate_provider.dart';
import 'otcommerce_store_api.dart';

final otcommercePricingProvider =
    FutureProvider.autoDispose<OtcommercePricingMetadata>((ref) async {
      ref.watch(otcommerceIdentityProvider);
      ref.watch(
        currentCnyRateProvider.select(
          (value) =>
              (value.asData?.value?.date, value.asData?.value?.rubPerCny),
        ),
      );
      final timer = Timer(
        const Duration(minutes: 1),
        () => ref.invalidateSelf(),
      );
      ref.onDispose(timer.cancel);
      final response = await ref
          .watch(apiClientProvider)
          .get('/shop/otcommerce/pricing');
      return OtcommercePricingMetadata.fromJson(
        response.data as Map<String, dynamic>,
      );
    });
