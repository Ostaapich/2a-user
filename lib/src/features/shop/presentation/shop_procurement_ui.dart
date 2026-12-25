import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/media/authenticated_media.dart';
import '../../../core/ui/app_layout.dart';
import '../../../core/ui/app_refresh_indicator.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/utils/locale_text.dart';
import '../../profile/presentation/cargo_profile_ui.dart';
import '../../purchase_blanks/presentation/procurement_ui.dart';
import '../domain/purchase_list.dart';

class ShopPurchasePage extends StatelessWidget {
  const ShopPurchasePage({
    super.key,
    required this.title,
    required this.fallback,
    required this.children,
    this.footer,
    this.onRefresh,
  });

  final String title;
  final String fallback;
  final List<Widget> children;
  final Widget? footer;
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) {
    final pad = cargoProfilePagePadding(context);
    final keyboard = MediaQuery.viewInsetsOf(context).bottom > 0;
    final bottom = keyboard
        ? 12.0
        : AppLayout.bottomBarObstruction(context) + 8;
    final list = ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: pad.copyWith(bottom: footer == null ? bottom + 8 : 16),
      children: [
        ProcurementHeader(title, fallback: fallback),
        const SizedBox(height: 17),
        ...children,
      ],
    );
    return Column(
      children: [
        Expanded(
          child: onRefresh == null
              ? list
              : AppRefreshIndicator(onRefresh: onRefresh!, child: list),
        ),
        if (footer != null && !keyboard)
          Padding(
            padding: EdgeInsets.fromLTRB(16, 0, 16, bottom),
            child: footer!,
          ),
      ],
    );
  }
}

class PurchaseHistoryButton extends StatelessWidget {
  const PurchaseHistoryButton({super.key});

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () => context.push('/shop/purchases'),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 40),
        child: Row(
          spacing: 10,
          children: [
            CargoIcon(
              'procurementBlank',
              width: 20,
              height: 20,
              color: design.ink,
            ),
            Expanded(
              child: Text(
                tr(context, ru: 'История заявок', zh: '申请记录'),
                style: design.text(15, FontWeight.w800, lineHeight: 20),
              ),
            ),
            CargoIcon('profileNext', width: 17, height: 17, color: design.ink),
          ],
        ),
      ),
    );
  }
}

String shopPurchaseItemAmount(
  BuildContext context,
  PurchaseItem item, {
  bool unit = false,
}) => procurementAmount(
  context,
  unit ? item.price : item.price * item.quantity,
  symbol: switch (item.currency.toUpperCase()) {
    'CNY' || 'RMB' || '¥' => '¥',
    'USD' => r'$',
    'RUB' => '₽',
    _ => '${item.currency} ',
  },
);

String shopPurchaseTotal(BuildContext context, PurchaseList list) {
  final totals = <String, double>{};
  for (final item in list.items) {
    totals.update(
      item.currency.toUpperCase(),
      (total) => total + item.price * item.quantity,
      ifAbsent: () => item.price * item.quantity,
    );
  }
  if (totals.isEmpty) return '—';
  return totals.entries
      .map(
        (entry) => procurementAmount(
          context,
          entry.value,
          symbol: switch (entry.key) {
            'CNY' || 'RMB' || '¥' => '¥',
            'USD' => r'$',
            'RUB' => '₽',
            _ => '${entry.key} ',
          },
        ),
      )
      .join(' · ');
}

class ShopPurchaseStatus extends StatelessWidget {
  const ShopPurchaseStatus(this.list, {super.key});

  final PurchaseList list;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final (colorCode, zh) = switch (list.status) {
      'draft' => ('new', '草稿'),
      'submitted' => ('shipped', '已提交'),
      'processing' => ('in_assembly', '处理中'),
      'completed' => ('delivered', '已完成'),
      'cancelled' => ('returned', '已取消'),
      _ => ('', '状态待确认'),
    };
    return Text(
      tr(
        context,
        ru: colorCode.isEmpty ? 'Статус уточняется' : list.statusDisplay,
        zh: zh,
      ),
      style: design.text(
        13,
        FontWeight.w700,
        color: design.statusInk(colorCode),
        lineHeight: 17,
      ),
    );
  }
}

class ShopPurchaseSummary extends StatelessWidget {
  const ShopPurchaseSummary(this.list, {super.key, this.onTap});

  final PurchaseList list;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final date = procurementDate(
      context,
      list.submittedAt ?? list.createdAt,
      withTime: onTap != null,
    );
    final title = onTap == null
        ? tr(
            context,
            ru: 'От $date',
            en: 'From $date',
            be: 'Ад $date',
            zh: '$date 提交',
          )
        : tr(
            context,
            ru: 'Заявка №${list.id}',
            en: 'Request №${list.id}',
            be: 'Заяўка №${list.id}',
            zh: '申请 №${list.id}',
          );
    return CargoProfileCard(
      radius: 16,
      hasEdgeCutouts: true,
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                child: Row(
                  spacing: 8,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 2,
                        children: [
                          Text(
                            title,
                            style: design.text(
                              18,
                              FontWeight.w800,
                              lineHeight: 23,
                            ),
                          ),
                          if (onTap != null)
                            Text(
                              date,
                              style: design.text(
                                12,
                                FontWeight.w700,
                                color: design.secondary,
                                lineHeight: 16,
                              ),
                            ),
                        ],
                      ),
                    ),
                    ShopPurchaseStatus(list),
                  ],
                ),
              ),
              CargoPerforation(
                background: procurementPageBackground(design),
                height: 10,
                lineInset: 12,
                strokeWidth: 1,
              ),
              ProcurementMetrics([
                (
                  tr(context, ru: 'Товары', zh: '商品'),
                  tr(
                    context,
                    ru: '${list.totalItems} шт.',
                    be: '${list.totalItems} шт.',
                    en: '${list.totalItems} pcs',
                    zh: '${list.totalItems} 件',
                  ),
                ),
                (
                  tr(
                    context,
                    ru: onTap == null ? 'Стоимость товаров' : 'Сумма',
                    zh: '商品金额',
                  ),
                  shopPurchaseTotal(context, list),
                ),
              ]),
            ],
          ),
        ),
      ],
    );
  }
}

class ShopPurchaseItem extends StatelessWidget {
  const ShopPurchaseItem({
    super.key,
    required this.item,
    this.quantityControls,
    this.menu,
    this.onOpen,
  });

  final PurchaseItem item;
  final Widget? quantityControls;
  final Widget? menu;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final subtitle = [
      item.provider,
      item.skuPropertiesDisplay,
    ].where((part) => part.trim().isNotEmpty).join(' · ');
    final placeholder = Center(
      child: CargoIcon(
        'procurementPhoto',
        width: 20,
        height: 20,
        color: design.secondary,
      ),
    );
    final image = item.imageUrl?.trim();
    final thumbnail = SizedBox.square(
      dimension: 52,
      child: Material(
        color: design.inset,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: design.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: image == null || image.isEmpty
            ? placeholder
            : AuthenticatedCachedImage(
                imageUrl: image,
                fit: BoxFit.cover,
                placeholder: (_, _) => placeholder,
                errorWidget: (_, _, _) => placeholder,
              ),
      ),
    );
    return CargoProfileCard(
      hasEdgeCutouts: true,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          child: Row(
            spacing: 10,
            children: [
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: onOpen,
                  child: Row(
                    spacing: 10,
                    children: [
                      thumbnail,
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: 4,
                          children: [
                            Text(
                              item.title,
                              style: design.text(
                                15,
                                FontWeight.w800,
                                lineHeight: 20,
                              ),
                            ),
                            if (subtitle.isNotEmpty)
                              Text(
                                subtitle,
                                style: design.text(
                                  12,
                                  FontWeight.w700,
                                  color: design.secondary,
                                  lineHeight: 17,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (menu != null) menu!,
            ],
          ),
        ),
        CargoPerforation(
          background: procurementPageBackground(design),
          height: 10,
          lineInset: 12,
          strokeWidth: 1,
        ),
        if (quantityControls != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            child: Row(
              spacing: 8,
              children: [
                quantityControls!,
                Expanded(
                  child: Text(
                    shopPurchaseItemAmount(context, item),
                    textAlign: TextAlign.end,
                    style: design.text(17, FontWeight.w800, lineHeight: 22),
                  ),
                ),
              ],
            ),
          )
        else
          ProcurementMetrics([
            (
              tr(context, ru: 'Количество', zh: '数量'),
              tr(
                context,
                ru: '${item.quantity} шт.',
                be: '${item.quantity} шт.',
                en: '${item.quantity} pcs',
                zh: '${item.quantity} 件',
              ),
            ),
            (
              tr(context, ru: 'Цена за шт.', zh: '单价'),
              shopPurchaseItemAmount(context, item, unit: true),
            ),
            (
              tr(context, ru: 'Сумма', zh: '金额'),
              shopPurchaseItemAmount(context, item),
            ),
          ]),
      ],
    );
  }
}
