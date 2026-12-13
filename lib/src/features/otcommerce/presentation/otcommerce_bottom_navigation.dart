import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/ui/app_colors.dart';
import '../../../core/ui/app_interface_style.dart';
import '../../../core/ui/app_layout.dart';
import '../../../core/ui/app_bottom_navigation.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/utils/locale_text.dart';
import '../data/otcommerce_store_api.dart';
import '../data/otcommerce_store_navigation.dart';
import '../domain/otcommerce_store.dart';

/// The store uses the ordinary application's bottom-menu surfaces and buttons.
class OtcommerceBottomNavigation extends ConsumerWidget {
  const OtcommerceBottomNavigation({
    super.key,
    this.cargo = false,
    this.inHeader = false,
  });

  final bool cargo;
  final bool inHeader;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tab = ref.watch(otcommerceStoreTabProvider);
    final favoriteCount = ref.watch(
      otcommerceFavoritesProvider.select(
        (saved) => saved.isLoading && !saved.isRefreshing
            ? 0
            : saved.asData?.value.length ?? 0,
      ),
    );
    final cart = ref.watch(otcommerceCartProvider);
    final cartCount = cart.isLoading
        ? 0
        : cart.asData?.value.fold<int>(0, (sum, item) => sum + item.quantity) ??
              0;
    final path = GoRouterState.of(context).uri.path;
    final selected = switch (path) {
      '/shop/support' => 4,
      '/shop/favorites' => 2,
      '/shop/basket' || '/shop/cart' => 3,
      _
          when path.startsWith('/shop/orders') ||
              path.startsWith('/shop/purchases') =>
        3,
      _ => tab == OtcommerceStoreTab.catalog ? 1 : 0,
    };
    final items = [
      (
        icon: CupertinoIcons.house,
        activeIcon: CupertinoIcons.house_fill,
        label: tr(context, ru: 'Магазин', zh: '商城'),
        visible: tr(context, ru: 'Магазин', zh: '商城'),
        count: 0,
      ),
      (
        icon: CupertinoIcons.square_grid_2x2,
        activeIcon: CupertinoIcons.square_grid_2x2_fill,
        label: tr(context, ru: 'Каталог', zh: '分类'),
        visible: tr(context, ru: 'Каталог', zh: '分类'),
        count: 0,
      ),
      (
        icon: CupertinoIcons.heart,
        activeIcon: CupertinoIcons.heart_fill,
        label: tr(context, ru: 'Избранное', zh: '收藏'),
        visible: tr(context, ru: 'Избранное', zh: '收藏'),
        count: favoriteCount,
      ),
      (
        icon: CupertinoIcons.cart,
        activeIcon: CupertinoIcons.cart_fill,
        label: tr(context, ru: 'Корзина', zh: '购物车'),
        visible: tr(context, ru: 'Корзина', zh: '购物车'),
        count: cartCount,
      ),
      (
        icon: CupertinoIcons.chat_bubble_text,
        activeIcon: CupertinoIcons.chat_bubble_text_fill,
        label: tr(context, ru: 'Чат поддержки', zh: '客服聊天'),
        visible: tr(context, ru: 'Помощь', zh: '客服'),
        count: 0,
      ),
      (
        icon: Icons.local_shipping_outlined,
        activeIcon: Icons.local_shipping_rounded,
        label: tr(context, ru: 'Карго', zh: '货运'),
        visible: tr(context, ru: 'Карго', zh: '货运'),
        count: 0,
      ),
    ];
    void open(int index) {
      HapticFeedback.lightImpact();
      if (index == 0) {
        ref
            .read(otcommerceStoreTabProvider.notifier)
            .select(OtcommerceStoreTab.home);
        if (path != '/shop') context.go('/shop');
      } else if (index == 5) {
        context.go('/');
      } else if (index == 1) {
        final catalogRequests = ref.read(
          otcommerceCatalogOpenRequestProvider.notifier,
        );
        if (GoRouterState.of(context).uri.path != '/shop') {
          context.go('/shop');
        }
        // Navigating from another shop page first reveals the root owner.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          catalogRequests.open();
        });
      } else {
        final target = switch (index) {
          2 => '/shop/favorites',
          3 => '/shop/basket',
          _ => '/shop/support',
        };
        if (path != target) context.push(target);
      }
    }

    final design = CargoDesign(context);
    final bubble = AppInterfaceStyle.isBubble(context);
    const assets = [
      'Home',
      'Catalog',
      'Favorites',
      'Basket',
      'Support',
      'Cargo',
    ];
    if (inHeader) {
      return Row(
        key: const ValueKey('store-bottom-navigation'),
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final index in [1, 2, 3, 4])
            IconButton(
              key: ValueKey('store-nav-$index'),
              tooltip: items[index].count > 0
                  ? '${items[index].label}, ${items[index].count}'
                  : items[index].label,
              isSelected: selected == index,
              onPressed: () => open(index),
              style: selected == index || bubble
                  ? IconButton.styleFrom(
                      backgroundColor: selected == index
                          ? design.accent
                          : design.inset,
                      shape: RoundedRectangleBorder(
                        borderRadius: design.corners(10, 22),
                      ),
                    )
                  : null,
              icon: Badge(
                isLabelVisible: items[index].count > 0,
                offset: selected == index ? const Offset(11, -14) : null,
                backgroundColor: selected == index ? design.ink : design.accent,
                textColor: selected == index ? design.surface : design.onAccent,
                label: Text(
                  items[index].count > 99 ? '99+' : '${items[index].count}',
                ),
                child: CargoIcon(
                  'procurement${assets[index]}',
                  width: 20,
                  height: 20,
                  color: selected == index ? design.onAccent : design.ink,
                ),
              ),
            ),
        ],
      );
    }
    if (cargo || bubble) {
      Widget? countBadge(int count) {
        if (count <= 0) return null;
        return DecoratedBox(
          decoration: BoxDecoration(
            color: design.accent,
            border: Border.all(color: design.surface),
            borderRadius: BorderRadius.circular(9),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              count > 99 ? '99+' : '$count',
              style: design.text(9, FontWeight.w800, color: design.onAccent),
            ),
          ),
        );
      }

      return Material(
        key: const ValueKey('store-bottom-navigation'),
        type: bubble ? MaterialType.transparency : MaterialType.canvas,
        color: bubble ? null : design.surface,
        shape: bubble
            ? null
            : RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
                side: BorderSide(color: design.border),
              ),
        clipBehavior: bubble ? Clip.none : Clip.antiAlias,
        child: SizedBox(
          height: 62,
          child: Padding(
            padding: bubble
                ? EdgeInsets.zero
                : const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
            child: Row(
              children: [
                for (final (index, item) in items.indexed)
                  Expanded(
                    child: Semantics(
                      key: ValueKey('store-nav-$index'),
                      label: item.count > 0
                          ? '${item.label}, ${item.count}'
                          : item.label,
                      selected: selected == index,
                      button: true,
                      child: InkWell(
                        onTap: () => open(index),
                        borderRadius: bubble ? BorderRadius.circular(22) : null,
                        child: ExcludeSemantics(
                          child: bubble
                              ? BubbleBottomNavItem(
                                  selected: selected == index,
                                  label: item.visible,
                                  labelSize: index == 2 ? 9 : 10,
                                  badge: countBadge(item.count),
                                  icon: CargoIcon(
                                    'procurement${assets[index]}',
                                    width: 20,
                                    height: 20,
                                    color: selected == index
                                        ? design.onAccent
                                        : design.secondary,
                                  ),
                                )
                              : Column(
                                  mainAxisSize: MainAxisSize.min,
                                  spacing: 2,
                                  children: [
                                    Stack(
                                      clipBehavior: Clip.none,
                                      children: [
                                        Container(
                                          width: 36,
                                          height: 34,
                                          alignment: Alignment.center,
                                          decoration: BoxDecoration(
                                            color: selected == index
                                                ? design.accent
                                                : null,
                                            borderRadius: BorderRadius.circular(
                                              10,
                                            ),
                                          ),
                                          child: CargoIcon(
                                            'procurement${assets[index]}',
                                            width: 20,
                                            height: 20,
                                            color: selected == index
                                                ? design.onAccent
                                                : design.ink,
                                          ),
                                        ),
                                        if (countBadge(item.count)
                                            case final badge?)
                                          Positioned(
                                            right: -6,
                                            top: -2,
                                            child: badge,
                                          ),
                                      ],
                                    ),
                                    SizedBox(
                                      height: 14,
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 2,
                                        ),
                                        child: FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: Text(
                                            item.visible,
                                            style: design.text(
                                              index == 2 ? 9 : 10,
                                              selected == index
                                                  ? FontWeight.w800
                                                  : FontWeight.w700,
                                              color: selected == index
                                                  ? design.ink
                                                  : design.secondary,
                                              lineHeight: 14,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    }
    return AppBottomNavSurface(
      key: const ValueKey('store-bottom-navigation'),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: 8 * AppLayout.compactScale(context),
          vertical: 9 * AppLayout.compactScale(context),
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final scale = AppLayout.compactScale(context);
            final size =
                ((constraints.maxWidth - 4 * scale * (items.length - 1)) /
                        items.length)
                    .clamp(44.0, (50 * scale).clamp(44.0, 50.0));
            return Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (var index = 0; index < items.length; index++)
                  OtcommerceStoreNavButton(
                    key: ValueKey('store-nav-$index'),
                    icon: selected == index
                        ? items[index].activeIcon
                        : items[index].icon,
                    label: items[index].label,
                    visibleLabel: items[index].visible,
                    isSelected: selected == index,
                    count: items[index].count,
                    size: size,
                    onTap: () => open(index),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class OtcommerceStoreNavButton extends StatelessWidget {
  const OtcommerceStoreNavButton({
    super.key,
    required this.icon,
    required this.label,
    required this.visibleLabel,
    required this.isSelected,
    required this.count,
    required this.onTap,
    this.size = 50,
  });
  final IconData icon;
  final String label, visibleLabel;
  final bool isSelected;
  final int count;
  final double size;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        AppBottomNavButton(
          icon: icon,
          label: label,
          visibleLabel: visibleLabel,
          fitLabel: true,
          isSelected: isSelected,
          size: size,
          onTap: onTap,
        ),
        if (count > 0)
          Positioned(
            right: -4,
            top: -4,
            child: IgnorePointer(
              child: ExcludeSemantics(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 1,
                  ),
                  constraints: const BoxConstraints(
                    minWidth: 16,
                    minHeight: 16,
                  ),
                  decoration: BoxDecoration(
                    color: context.brandPrimary,
                    borderRadius: BorderRadius.circular(99),
                    border: Border.all(color: Colors.white),
                  ),
                  child: Text(
                    count > 99 ? '99+' : '$count',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
