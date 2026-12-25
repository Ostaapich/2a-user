import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/locale_text.dart';
import '../../../core/utils/error_utils.dart';
import '../../../core/ui/app_layout.dart';
import '../../../core/ui/app_skeleton.dart';
import '../../../core/ui/cargo_design.dart';
import '../../shop/data/shop_availability_provider.dart';
import '../data/otcommerce_markets.dart';
import '../domain/otcommerce_store.dart';
import 'otcommerce_product_page.dart';
import 'otcommerce_seller_screen.dart';
import 'otcommerce_shop_screen.dart';
import 'otcommerce_store_widgets.dart';
import 'otcommerce_store_design.dart';
import 'otcommerce_product_loading.dart';

/// Catalogue availability is independent of supplier export and past order access.
class OtcommerceAccessGate extends ConsumerWidget {
  const OtcommerceAccessGate({super.key, required this.child, this.provider});
  final Widget child;
  final String? provider;

  bool get _postDelivery => switch (child) {
    OtcommerceShopScreen(:final postDelivery) ||
    OtcommerceSellerScreen(:final postDelivery) ||
    OtcommerceProductPage(:final postDelivery) => postDelivery,
    _ => false,
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final availability = ref.watch(shopAvailabilityProvider);
    return availability.when(
      loading: () {
        final page = child;
        final shop = page is OtcommerceShopScreen ? page : null;
        return StorePageSkeleton(
          postDelivery: _postDelivery,
          product: page is OtcommerceProductPage,
          seller: page is OtcommerceSellerScreen,
          cart: shop?.section == OtcommerceStoreTab.cart,
          favorites: shop?.section == OtcommerceStoreTab.favorites,
        );
      },
      error: (error, _) =>
          _unavailable(context, ref, failure: ErrorUtils.getErrorInfo(error)),
      data: (value) =>
          value.markets.isNotEmpty &&
              (provider == null ||
                  value.markets.any((market) => market.code == provider))
          ? child
          : _unavailable(
              context,
              ref,
              failure: value.checkError,
              reason: value.otcommerceReason,
            ),
    );
  }

  Widget _unavailable(
    BuildContext context,
    WidgetRef ref, {
    ErrorInfo? failure,
    String? reason,
  }) {
    final checkFailed = failure != null || reason == 'availability_unavailable';
    return Align(
      alignment: Alignment.topCenter,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          16,
          0,
          16,
          storeNavigationInset(context) + 12,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (provider != null ||
                !WidePageHeaderScope.isVisible(context)) ...[
              StorePageHeading(
                title: provider == null
                    ? tr(context, ru: 'Магазин', zh: '商城')
                    : tr(
                        context,
                        ru: 'Каталог $provider',
                        be: 'Каталог $provider',
                        en: 'Catalogue $provider',
                        zh: '$provider 商品目录',
                      ),
                back: provider == null
                    ? null
                    : StoreBackButton(
                        onPressed: () => context.canPop()
                            ? context.pop()
                            : context.go(
                                _postDelivery ? '/shop?delivery=post' : '/shop',
                              ),
                      ),
              ),
              const SizedBox(height: 14),
            ],
            OtcommerceStoreNotice(
              tone: !checkFailed && provider == null
                  ? OtcommerceNoticeTone.neutral
                  : OtcommerceNoticeTone.error,
              title: checkFailed || (provider != null && reason == null)
                  ? tr(
                      context,
                      ru: 'Не удалось проверить доступность',
                      zh: '无法确认是否可用',
                    )
                  : tr(context, ru: 'Магазин недоступен', zh: '商城暂不可用'),
              message:
                  failure?.getMessage(context) ??
                  switch (reason) {
                    'agent_marketplaces_disabled' ||
                    'agent_platform_disabled' => tr(
                      context,
                      ru: 'Ваш агент пока не включил магазин.',
                      zh: '您的代理尚未启用商城。',
                    ),
                    'client_inactive' => tr(
                      context,
                      ru: 'Магазин недоступен для неактивного аккаунта.',
                      zh: '未激活的账户无法使用商城。',
                    ),
                    _ => tr(
                      context,
                      ru: provider == null
                          ? 'Попробуйте открыть магазин чуть позже.'
                          : 'Попробуйте открыть товар ещё раз.',
                      zh: provider == null ? '请稍后重新打开商城。' : '请尝试重新打开商品。',
                    ),
                  },
              actionLabel: tr(context, ru: 'Проверить снова', zh: '重新检查'),
              onRetry: () => ref.invalidate(shopAvailabilityProvider),
            ),
            OutlinedButton.icon(
              style: CargoDesign(context).outline(),
              onPressed: () => context.push(
                _postDelivery ? '/shop/orders?delivery=post' : '/shop/orders',
              ),
              icon: const Icon(Icons.receipt_long_rounded),
              label: Text(tr(context, ru: 'Мои заказы', zh: '我的订单')),
            ),
          ],
        ),
      ),
    );
  }
}

/// Availability can resolve before the page starts its own data request.
class StorePageSkeleton extends StatelessWidget {
  const StorePageSkeleton({
    super.key,
    this.postDelivery = false,
    this.product = false,
    this.seller = false,
    this.cart = false,
    this.favorites = false,
  });

  final bool postDelivery, product, seller, cart, favorites;

  @override
  Widget build(BuildContext context) {
    final home = !product && !cart && !favorites && !seller;
    final title = product
        ? tr(context, ru: 'Товар магазина', zh: '商城商品')
        : seller
        ? tr(context, ru: 'Магазин продавца', zh: '卖家店铺')
        : cart
        ? tr(context, ru: 'Корзина', zh: '购物车')
        : favorites
        ? tr(context, ru: 'Избранное', zh: '收藏')
        : tr(context, ru: 'Магазин', zh: '商城');
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: CustomScrollView(
        physics: const NeverScrollableScrollPhysics(),
        slivers: [
          if (product || seller || !WidePageHeaderScope.isVisible(context))
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: StorePageHeading(
                  title: title,
                  back: home
                      ? null
                      : StoreBackButton(
                          onPressed: () => context.canPop()
                              ? context.pop()
                              : context.go(
                                  postDelivery
                                      ? '/shop?delivery=post'
                                      : '/shop',
                                ),
                        ),
                ),
              ),
            ),
          if (home)
            const SliverToBoxAdapter(
              child: ExcludeSemantics(
                child: Column(
                  children: [
                    AppSkeleton(kind: SkeletonKind.bar, height: 44),
                    SizedBox(height: 10),
                    AppSkeleton(kind: SkeletonKind.bar, height: 42),
                    SizedBox(height: 16),
                  ],
                ),
              ),
            ),
          if (product)
            const SliverToBoxAdapter(child: StoreProductDetailSkeleton())
          else if (cart)
            const SliverToBoxAdapter(
              child: Column(
                children: [
                  AppSkeleton(count: 2),
                  SizedBox(height: 12),
                  AppSkeleton(kind: SkeletonKind.detail),
                ],
              ),
            )
          else
            SliverLayoutBuilder(
              builder: (context, constraints) => storeProductSliver(
                context,
                constraints.crossAxisExtent,
                loading: true,
              ),
            ),
        ],
      ),
    );
  }
}
