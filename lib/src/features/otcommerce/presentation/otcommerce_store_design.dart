import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/ui/cargo_design.dart';
import '../../../core/utils/locale_text.dart';
import '../domain/otcommerce_product.dart';

class StoreMarketplaceSelector extends StatelessWidget {
  const StoreMarketplaceSelector({
    super.key,
    required this.selected,
    required this.onSelect,
    required this.keyPrefix,
    this.includeAll = true,
  });

  final OtcommerceMarketplace? selected;
  final ValueChanged<OtcommerceMarketplace?> onSelect;
  final String keyPrefix;
  final bool includeAll;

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
            for (final entry in [
              if (includeAll) null,
              ...OtcommerceMarketplace.values,
            ])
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
  const StoreOrdersButton({super.key});

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    style: CargoDesign(context).outline(radius: 13),
    onPressed: () => context.push('/shop/orders'),
    icon: CargoIcon(
      'storeOrders',
      width: 14,
      height: 12,
      color: CargoDesign(context).ink,
    ),
    label: Text(tr(context, ru: 'Заказы', zh: '订单')),
  );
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
