import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/locale_text.dart';
import '../../../core/utils/error_utils.dart';
import '../../../core/ui/app_layout.dart';
import '../../../core/ui/cargo_design.dart';
import '../../shop/data/shop_availability_provider.dart';
import 'otcommerce_store_widgets.dart';
import 'otcommerce_store_design.dart';
import 'otcommerce_product_loading.dart';

/// Catalogue availability is independent of supplier export and past order access.
class OtcommerceAccessGate extends ConsumerWidget {
  const OtcommerceAccessGate({super.key, required this.child, this.provider});
  final Widget child;
  final String? provider;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final availability = ref.watch(shopAvailabilityProvider);
    return availability.when(
      loading: () => _unavailable(context, ref, loading: true),
      error: (error, _) => _unavailable(context, ref, failure: error),
      data: (value) =>
          value.otcommerceAvailable &&
              (provider == null || value.otcommerceProviders.contains(provider))
          ? child
          : _unavailable(context, ref),
    );
  }

  Widget _unavailable(
    BuildContext context,
    WidgetRef ref, {
    Object? failure,
    bool loading = false,
  }) => Align(
    alignment: Alignment.topCenter,
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 80),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (provider != null || !WidePageHeaderScope.isVisible(context)) ...[
            StorePageHeading(
              title: provider == null
                  ? tr(context, ru: 'Магазин', zh: '商城')
                  : tr(context, ru: 'Каталог $provider', zh: '$provider 商品目录'),
              back: provider == null
                  ? null
                  : StoreBackButton(
                      onPressed: () => context.canPop()
                          ? context.pop()
                          : context.go('/shop'),
                    ),
            ),
            const SizedBox(height: 14),
          ],
          if (loading)
            const OtcommerceProductLoading(cards: true)
          else ...[
            OtcommerceStoreNotice(
              tone: failure == null && provider == null
                  ? OtcommerceNoticeTone.neutral
                  : OtcommerceNoticeTone.error,
              title: failure != null || provider != null
                  ? tr(
                      context,
                      ru: 'Не удалось проверить доступность',
                      zh: '无法确认是否可用',
                    )
                  : tr(context, ru: 'Магазин недоступен', zh: '商城暂不可用'),
              message: failure != null
                  ? ErrorUtils.getErrorInfo(failure).getMessage(context)
                  : tr(
                      context,
                      ru: provider != null
                          ? 'Попробуйте открыть товар ещё раз.'
                          : 'Ваш агент пока не включил магазин.',
                      zh: provider != null ? '请尝试重新打开商品。' : '您的代理尚未启用商城。',
                    ),
              actionLabel: tr(context, ru: 'Проверить снова', zh: '重新检查'),
              onRetry: () => ref.invalidate(shopAvailabilityProvider),
            ),
            OutlinedButton.icon(
              style: CargoDesign(context).outline(),
              onPressed: () => context.push('/shop/orders'),
              icon: const Icon(Icons.receipt_long_rounded),
              label: Text(tr(context, ru: 'Мои заказы', zh: '我的订单')),
            ),
          ],
        ],
      ),
    ),
  );
}
