import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/utils/error_utils.dart';
import '../../auth/data/auth_provider.dart';
import '../../auth/data/client_company.dart';

class MarketplaceCapabilities {
  const MarketplaceCapabilities({
    required this.catalog,
    required this.purchaseList,
    required this.orderHistory,
  });

  final bool catalog;
  final bool purchaseList;
  final bool orderHistory;

  factory MarketplaceCapabilities.fromJson(Map<String, dynamic> json) {
    return MarketplaceCapabilities(
      catalog: json['catalog'] == true,
      purchaseList: json['purchaseList'] == true,
      orderHistory: json['orderHistory'] == true,
    );
  }

  static const unavailable = MarketplaceCapabilities(
    catalog: false,
    purchaseList: false,
    orderHistory: true,
  );
}

class MarketplacePlatformAvailability {
  const MarketplacePlatformAvailability({
    required this.code,
    required this.nameRu,
    required this.nameZh,
    required this.available,
    required this.reason,
    required this.capabilities,
  });

  final String code;
  final String nameRu;
  final String? nameZh;
  final bool available;
  final String? reason;
  final MarketplaceCapabilities capabilities;

  factory MarketplacePlatformAvailability.fromJson(Map<String, dynamic> json) {
    final capabilities = json['capabilities'];
    return MarketplacePlatformAvailability(
      code: json['code']?.toString() ?? '',
      nameRu: json['nameRu']?.toString() ?? '',
      nameZh: json['nameZh']?.toString(),
      available: json['available'] == true,
      reason: json['reason']?.toString(),
      capabilities: capabilities is Map
          ? MarketplaceCapabilities.fromJson(
              Map<String, dynamic>.from(capabilities),
            )
          : MarketplaceCapabilities.unavailable,
    );
  }
}

class MarketplaceAvailability {
  const MarketplaceAvailability({
    required this.available,
    required this.reason,
    required this.platforms,
    this.otcommerceAvailable = false,
    this.otcommerceProviders = const {},
    this.otcommerceReason,
    this.checkError,
  });

  final bool available;
  final String? reason;
  final List<MarketplacePlatformAvailability> platforms;
  final bool otcommerceAvailable;
  final Set<String> otcommerceProviders;
  final String? otcommerceReason;
  final ErrorInfo? checkError;

  factory MarketplaceAvailability.fromJson(Map<String, dynamic> json) {
    final platforms = json['platforms'];
    final catalog = json['otcommerce'];
    final providers = catalog is Map ? catalog['providers'] : null;
    return MarketplaceAvailability(
      available: json['available'] == true,
      reason: json['reason']?.toString(),
      otcommerceAvailable: catalog is Map && catalog['available'] == true,
      otcommerceReason: catalog is Map && catalog['available'] is bool
          ? catalog['reason']?.toString()
          : 'availability_unavailable',
      otcommerceProviders: providers is List
          ? providers
                .whereType<Map>()
                .where((p) => p['available'] == true)
                .map((p) => p['provider'].toString())
                .toSet()
          : const {},
      platforms: platforms is List
          ? platforms
                .whereType<Map>()
                .map(
                  (item) => MarketplacePlatformAvailability.fromJson(
                    Map<String, dynamic>.from(item),
                  ),
                )
                .toList(growable: false)
          : const [],
    );
  }

  static const unavailable = MarketplaceAvailability(
    available: false,
    reason: 'availability_unavailable',
    otcommerceReason: 'availability_unavailable',
    platforms: [],
  );

  MarketplacePlatformAvailability? platform(String code) {
    for (final platform in platforms) {
      if (platform.code == code) return platform;
    }
    return null;
  }

  bool canBrowse(String code) {
    final selected = platform(code);
    return available &&
        selected != null &&
        selected.available &&
        selected.capabilities.catalog;
  }

  bool canUsePurchaseList(String code) {
    final selected = platform(code);
    return available &&
        selected != null &&
        selected.available &&
        selected.capabilities.purchaseList;
  }

  bool get hasBrowsablePlatform =>
      platforms.any((platform) => canBrowse(platform.code));

  List<String> get browsablePlatformCodes => platforms
      .where((platform) => canBrowse(platform.code))
      .map((platform) => platform.code)
      .toList(growable: false);
}

class ShopAvailabilityService {
  const ShopAvailabilityService(this._apiClient);

  final ApiClient _apiClient;

  Future<MarketplaceAvailability> getAvailability() async {
    try {
      final response = await _apiClient.get<Map<String, dynamic>>(
        '/shop/availability',
      );
      final data = response.data;
      if (response.statusCode != 200) {
        throw DioException(
          requestOptions: response.requestOptions,
          type: DioExceptionType.badResponse,
          response: response,
        );
      }
      if (data != null) {
        return MarketplaceAvailability.fromJson(data);
      }
    } on DioException catch (error) {
      debugPrint(
        'Marketplace availability failed: ${error.type.name} ${error.response?.statusCode}',
      );
      return MarketplaceAvailability(
        available: false,
        reason: 'availability_unavailable',
        platforms: const [],
        otcommerceReason: 'availability_unavailable',
        checkError: (error.response?.statusCode ?? 0) >= 500
            ? null
            : ErrorUtils.getErrorInfo(error),
      );
    } catch (error) {
      debugPrint('Invalid marketplace availability: ${error.runtimeType}');
    }
    return MarketplaceAvailability.unavailable;
  }
}

final shopAvailabilityServiceProvider = Provider<ShopAvailabilityService>((
  ref,
) {
  return ShopAvailabilityService(ref.watch(apiClientProvider));
});

final shopAvailabilityRefreshIntervalProvider = Provider<Duration>((ref) {
  return const Duration(seconds: 30);
});

final shopAvailabilityProvider =
    FutureProvider.autoDispose<MarketplaceAvailability>((ref) async {
      // Agent visibility must not leak across accounts with identical client codes.
      final (loggedIn, clientId, _, _) = ref.watch(
        authProvider.select(
          (auth) =>
              (auth.isLoggedIn, auth.clientId, auth.userDomain, auth.agentId),
        ),
      );
      if (!loggedIn || clientId == null) {
        return MarketplaceAvailability.unavailable;
      }

      final service = ref.watch(shopAvailabilityServiceProvider);
      final refreshInterval = ref.read(shopAvailabilityRefreshIntervalProvider);
      Timer? refreshTimer;
      var disposed = false;
      ref.onDispose(() {
        disposed = true;
        refreshTimer?.cancel();
      });

      // На desktop боковое меню живёт постоянно. Периодический revalidation
      // применяет изменение agent settings без повторного входа и без
      // подключения к общему realtime-emitter с большим blast radius.
      // Keep the same in-flight request through shell route transitions.
      final keepAlive = ref.keepAlive();
      final availability = await service.getAvailability();
      if (disposed || !ref.mounted) return availability;

      refreshTimer = Timer(refreshInterval, () {
        keepAlive.close();
        if (ref.mounted) ref.invalidateSelf();
      });

      return availability;
    });

/// This exception controls entry points only, never catalog permissions.
final showCargoShopProvider = Provider.autoDispose<bool>((ref) {
  final availability = ref.watch(shopAvailabilityProvider);
  if (ref.watch(authProvider.select((auth) => auth.is2aAgent))) return true;
  return !availability.isReloading &&
      !availability.hasError &&
      availability.value?.otcommerceAvailable == true;
});
