import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/ui/app_bottom_navigation.dart';
import '../../../core/ui/app_keyboard_dismiss.dart';
import '../../../core/ui/app_layout.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/utils/locale_text.dart';
import '../../post/presentation/post_design.dart';
import '../../post/presentation/post_widgets.dart';
import '../domain/otcommerce_product.dart';
import 'otcommerce_post_delivery.dart';

/// Space to clear the floating menu at the end of a scrollable. Scaffold
/// consumes the IME inset, so read visibility above it, as in the Cargo shell.
double storeNavigationInset(BuildContext context) {
  if (AppLayout.useSideNavigation(context) ||
      AppKeyboardDismissRegion.isKeyboardVisibleOf(context)) {
    return 0;
  }
  return MediaQuery.paddingOf(context).bottom +
      BubbleBottomNavItem.height +
      AppLayout.bottomBarBottomMarginFor(context);
}

class StoreMarketplaceSelector extends StatelessWidget {
  const StoreMarketplaceSelector({
    super.key,
    required this.selected,
    required this.onSelect,
    required this.keyPrefix,
    this.includeAll = true,
    this.markets = OtcommerceMarketplace.values,
  });

  final OtcommerceMarketplace? selected;
  final ValueChanged<OtcommerceMarketplace?> onSelect;
  final String keyPrefix;
  final bool includeAll;
  final List<OtcommerceMarketplace> markets;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return Material(
      color: design.muted,
      borderRadius: design.corners(14, 22),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Row(
          children: [
            for (final entry in [if (includeAll) null, ...markets])
              Expanded(
                child: Semantics(
                  selected: entry == selected,
                  button: true,
                  child: InkWell(
                    key: ValueKey('$keyPrefix-${entry?.name ?? 'all'}'),
                    onTap: () => onSelect(entry),
                    borderRadius: design.corners(9, 18),
                    child: Ink(
                      decoration: entry == selected
                          ? design.box(radius: 9, bubbleRadius: 18)
                          : null,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 33),
                        child: Center(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 2),
                            child: Text(
                              entry?.label ?? tr(context, ru: 'Все', zh: '全部'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: design.text(
                                13,
                                FontWeight.w800,
                                color: entry == selected
                                    ? design.ink
                                    : design.secondary,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class StorePageHeading extends StatelessWidget {
  const StorePageHeading({
    super.key,
    required this.title,
    this.back,
    this.action,
  });

  final String title;
  final Widget? back, action;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return Row(
      children: [
        if (back case final button?) ...[button, const SizedBox(width: 8)],
        Expanded(
          child: Semantics(
            header: true,
            child: Text(title, style: design.text(28, FontWeight.w800)),
          ),
        ),
        if (action case final button?) ...[const SizedBox(width: 8), button],
      ],
    );
  }
}

class StoreOrdersButton extends StatelessWidget {
  const StoreOrdersButton({
    super.key,
    this.postDelivery = false,
    this.compact = false,
  });
  final bool postDelivery;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final label = tr(context, ru: 'Заказы', zh: '订单');
    void open() => context.push(
      postDelivery ? '/shop/orders?delivery=post' : '/shop/orders',
    );
    final icon = CargoIcon(
      'storeOrders',
      width: compact ? 20 : 14,
      height: compact ? 17 : 12,
      color: design.ink,
    );
    if (compact) {
      return IconButton.outlined(
        tooltip: label,
        style: IconButton.styleFrom(
          backgroundColor: design.surface,
          side: BorderSide(color: design.border),
          shape: RoundedRectangleBorder(borderRadius: design.corners(10, 22)),
        ),
        onPressed: open,
        icon: icon,
      );
    }
    return OutlinedButton.icon(
      style: design.outline(radius: 13),
      onPressed: open,
      icon: icon,
      label: Text(label),
    );
  }
}

class StoreBackButton extends StatelessWidget {
  const StoreBackButton({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return IconButton.outlined(
      tooltip: tr(context, ru: 'Назад', zh: '返回'),
      style: IconButton.styleFrom(
        backgroundColor: design.surface,
        foregroundColor: design.ink,
        side: BorderSide(color: design.border),
        shape: RoundedRectangleBorder(borderRadius: design.corners(12, 22)),
        minimumSize: const Size.square(44),
      ),
      onPressed: onPressed,
      icon: const Icon(Icons.chevron_left_rounded, size: 26),
    );
  }
}

class StoreTicket extends StatelessWidget {
  const StoreTicket({
    super.key,
    required this.top,
    required this.bottom,
    this.onTap,
    this.color,
    this.dividerBackground,
  });

  final Widget top, bottom;
  final VoidCallback? onTap;
  final Color? color, dividerBackground;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final ticket = Material(
      color: color ?? design.surface,
      borderOnForeground: design.bubble,
      shape: RoundedRectangleBorder(
        borderRadius: design.corners(15, 24),
        side: BorderSide(color: design.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            top,
            CargoPerforation(
              background: dividerBackground ?? design.background,
              height: 10,
              lineInset: 11,
            ),
            bottom,
          ],
        ),
      ),
    );
    return design.withCardShadow(ticket);
  }
}

class PostStoreHeading extends StatelessWidget {
  const PostStoreHeading({
    super.key,
    required this.title,
    required this.subtitle,
    this.onBack,
    this.heading,
  });

  final String title, subtitle;
  final Widget? heading;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final d = PostDesign(context);
    if (d.wide) return PostWideTitle(title, subtitle: subtitle, onBack: onBack);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 5,
      children: [
        Row(
          crossAxisAlignment: heading == null
              ? CrossAxisAlignment.center
              : CrossAxisAlignment.start,
          spacing: 10,
          children: [
            if (onBack != null)
              Tooltip(
                message: tr(context, ru: 'Назад', zh: '返回'),
                child: InkWell(
                  onTap: onBack,
                  borderRadius: BorderRadius.circular(d.controlRadius),
                  child: Container(
                    width: 35,
                    height: 40,
                    alignment: Alignment.center,
                    decoration: d.card(radius: d.controlRadius, shadow: false),
                    child: PostIcon('back', color: d.secondary, size: 18),
                  ),
                ),
              ),
            Expanded(
              child: Semantics(
                header: true,
                child:
                    heading ??
                    Text(
                      title,
                      style: d.text(31, FontWeight.w800, height: 40 / 31),
                    ),
              ),
            ),
          ],
        ),
        Text(
          subtitle,
          style: d.text(
            14,
            FontWeight.w500,
            color: d.secondary,
            height: 18 / 14,
          ),
        ),
      ],
    );
  }
}

class PostStoreTabs<T> extends StatelessWidget {
  const PostStoreTabs({
    super.key,
    required this.options,
    required this.selected,
    required this.onSelect,
    required this.keyFor,
  });
  final Map<T, String> options;
  final T selected;
  final ValueChanged<T> onSelect;
  final Key Function(T) keyFor;

  @override
  Widget build(BuildContext context) {
    final d = PostDesign(context);
    final wide = d.wide;
    Widget tab(MapEntry<T, String> option) => SizedBox(
      width: wide ? 78 : null,
      child: Semantics(
        selected: option.key == selected,
        child: OutlinedButton(
          key: keyFor(option.key),
          style: OutlinedButton.styleFrom(
            minimumSize: Size(0, wide ? 34 : 42),
            padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 6),
            visualDensity: VisualDensity.standard,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            backgroundColor: option.key == selected ? d.mint : d.surface,
            foregroundColor: option.key == selected
                ? d.deep
                : wide
                ? d.ink
                : d.secondary,
            side: BorderSide(color: option.key == selected ? d.mint : d.border),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(
                wide
                    ? d.bubble
                          ? 17
                          : 7
                    : d.bubble
                    ? 18
                    : 8,
              ),
            ),
            textStyle: d.text(13, FontWeight.w800),
          ),
          onPressed: () => onSelect(option.key),
          child: FittedBox(fit: BoxFit.scaleDown, child: Text(option.value)),
        ),
      ),
    );
    if (wide) {
      return Wrap(
        spacing: 10,
        runSpacing: 8,
        children: options.entries.map(tab).toList(),
      );
    }
    return Row(
      spacing: 5,
      children: [
        for (final option in options.entries) Expanded(child: tab(option)),
      ],
    );
  }
}

String postStoreYuan(BuildContext context, double? price) {
  if (price == null) return tr(context, ru: 'Цена уточняется', zh: '价格待确认');
  final value = price.toStringAsFixed(2);
  return '¥${const {'en', 'zh'}.contains(AppCopy.languageOf(context)) ? value : value.replaceFirst('.', ',')}';
}

String postStoreItemCount(BuildContext context, int count) {
  final language = AppCopy.languageOf(context);
  if (language == 'zh') return '$count 件商品';
  if (language == 'en') return count == 1 ? '1 item' : '$count items';
  final be = language == 'be';
  final ending = switch (count % 100) {
    >= 11 && <= 14 => be ? 'тавараў' : 'товаров',
    _ => switch (count % 10) {
      1 => be ? 'тавар' : 'товар',
      >= 2 && <= 4 => be ? 'тавары' : 'товара',
      _ => be ? 'тавараў' : 'товаров',
    },
  };
  return '$count $ending';
}

class PostStoreWideHeading extends StatelessWidget {
  const PostStoreWideHeading(
    this.title, {
    super.key,
    required this.onBack,
    this.subtitle,
    this.backLabel,
    this.actions,
  });
  final String title;
  final String? subtitle, backLabel;
  final VoidCallback onBack;
  final Widget? actions;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      PostWideTitle(title, subtitle: subtitle),
      SizedBox(height: subtitle == null ? 31 : 24),
      Row(
        spacing: 12,
        children: [
          PostWideButton(
            backLabel ?? tr(context, ru: 'К каталогу', zh: '返回商品列表'),
            width: 182,
            outlined: true,
            onPressed: onBack,
          ),
          if (actions != null)
            Expanded(
              child: Align(alignment: Alignment.centerRight, child: actions),
            ),
        ],
      ),
    ],
  );
}

class PostStoreDelivery extends ConsumerWidget {
  const PostStoreDelivery({super.key, this.address, this.trailing})
    : _preview = false;
  const PostStoreDelivery.preview({super.key, this.address})
    : _preview = true,
      trailing = null;
  final bool _preview;
  final Widget? trailing;
  final String? address;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Existing orders keep their original delivery terms after a settings change.
    final unavailable = _preview && !ref.watch(otcommercePostDeliveryProvider);
    final d = PostDesign(context);
    final wide = d.wide;
    return Container(
      constraints: BoxConstraints(minHeight: wide ? 78 : 86),
      padding: wide
          ? const EdgeInsets.fromLTRB(16, 15, 14, 7)
          : const EdgeInsets.fromLTRB(13, 12, 13, 10),
      decoration: !wide
          ? d.card(color: d.inset, radius: d.bubble ? 24 : 14, shadow: false)
          : BoxDecoration(
              color: unavailable ? d.inset : d.success,
              borderRadius: BorderRadius.circular(d.bubble ? 20 : 10),
            ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 10,
        children: [
          Padding(
            padding: EdgeInsets.only(top: wide ? 2 : 4),
            child: PostIcon('box', size: wide ? 21 : 20),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: wide ? 5 : 7,
              children: [
                Text(
                  unavailable
                      ? tr(
                          context,
                          ru: 'Доставка Post пока недоступна',
                          zh: 'Post 配送暂不可用',
                        )
                      : tr(
                          context,
                          ru: 'Доставка через 2A Post',
                          zh: '通过 2A Post 配送',
                        ),
                  style: wide
                      ? d.text(16, FontWeight.w800)
                      : d.text(14, FontWeight.w700, height: 17 / 14),
                ),
                Text(
                  unavailable
                      ? tr(
                          context,
                          ru: 'Сохраните товары в корзине или выберите Карго при оформлении.',
                          zh: '您可以将商品保留在购物车中，或在结算时选择货运配送。',
                        )
                      : address ??
                            tr(
                              context,
                              ru: 'После выкупа товар поступит на склад 2A Post в Китае.',
                              zh: '采购后商品将送至 2A Post 中国仓库。',
                            ),
                  style: wide
                      ? d.text(13, FontWeight.w500, color: d.secondary)
                      : d.text(
                          12,
                          FontWeight.w700,
                          color: d.secondary,
                          height: 16 / 12,
                        ),
                ),
              ],
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}
