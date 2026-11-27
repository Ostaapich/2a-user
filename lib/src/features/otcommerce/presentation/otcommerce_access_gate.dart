import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/locale_text.dart';
import '../../shop/data/shop_availability_provider.dart';
import 'otcommerce_store_widgets.dart';

/// Catalogue availability is independent of supplier export and past order access.
class OtcommerceAccessGate extends ConsumerWidget {
  const OtcommerceAccessGate({
    super.key,
    required this.child,
    this.provider,
    this.showPurchaseListLink = false,
  });
  final Widget child;
  final String? provider;
  final bool showPurchaseListLink;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final availability = ref.watch(shopAvailabilityProvider);
    return availability.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, _) => _unavailable(context, ref),
      data: (value) =>
          value.otcommerceAvailable &&
              (provider == null || value.otcommerceProviders.contains(provider))
          ? child
          : _unavailable(context, ref),
    );
  }

  Widget _unavailable(BuildContext context, WidgetRef ref) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          OtcommerceStoreNotice(
            title: tr(context, ru: 'Магазин недоступен', zh: '商城暂不可用'),
            message: tr(
              context,
              ru: 'Ваш агент пока не включил магазин или площадка временно недоступна.',
              zh: '代理尚未启用商城，或平台暂不可用。',
            ),
            onRetry: () => ref.invalidate(shopAvailabilityProvider),
          ),
          if (showPurchaseListLink) const StorePurchaseListLink(),
          TextButton.icon(
            onPressed: () => context.push('/shop/orders'),
            icon: const Icon(Icons.receipt_long_rounded),
            label: Text(tr(context, ru: 'Мои заказы', zh: '我的订单')),
          ),
        ],
      ),
    ),
  );
}
