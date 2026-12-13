import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/locale_text.dart';
import '../../../core/utils/error_utils.dart';
import '../../../core/ui/app_layout.dart';
import '../../../core/ui/app_skeleton.dart';
import '../../../core/ui/cargo_design.dart';
import '../../post/presentation/post_design.dart';
import '../../shop/data/shop_availability_provider.dart';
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
                          : context.go(
                              _postDelivery ? '/post?tab=shop' : '/shop',
                            ),
                    ),
            ),
            const SizedBox(height: 14),
          ],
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
    final wide = postDelivery && PostDesign(context).wide;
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
      padding: EdgeInsets.symmetric(horizontal: wide ? 0 : 16),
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
                                  postDelivery ? '/post?tab=shop' : '/shop',
                                ),
                        ),
                ),
              ),
            ),
          if (home)
            SliverToBoxAdapter(
              child: ExcludeSemantics(
                child: Column(
                  children: [
                    AppSkeleton(
                      kind: SkeletonKind.bar,
                      post: postDelivery,
                      height: 44,
                    ),
                    const SizedBox(height: 10),
                    AppSkeleton(
                      kind: SkeletonKind.bar,
                      post: postDelivery,
                      height: 42,
                    ),
                    const SizedBox(height: 16),
                  ],
                ),
              ),
            ),
          if (product)
            SliverToBoxAdapter(
              child: StoreProductDetailSkeleton(postDelivery: postDelivery),
            )
          else if (cart)
            SliverToBoxAdapter(
              child: Column(
                children: [
                  AppSkeleton(post: postDelivery, count: 2),
                  const SizedBox(height: 12),
                  AppSkeleton(post: postDelivery, kind: SkeletonKind.detail),
                ],
              ),
            )
          else
            SliverLayoutBuilder(
              builder: (context, constraints) => storeProductSliver(
                context,
                constraints.crossAxisExtent,
                postDelivery: postDelivery,
                loading: true,
              ),
            ),
        ],
      ),
    );
  }
}
