import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/ui/app_skeleton.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/utils/error_utils.dart';
import '../../../core/utils/locale_text.dart';
import '../../help/presentation/help_ui.dart';
import '../../profile/presentation/cargo_profile_ui.dart';
import '../../purchase_blanks/presentation/procurement_ui.dart';
import '../data/purchase_provider.dart';
import '../domain/purchase_list.dart';
import 'shop_procurement_ui.dart';

class PurchaseListDetailScreen extends ConsumerWidget {
  const PurchaseListDetailScreen({super.key, required this.listId});
  final int listId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = purchaseListDetailProvider(listId);
    final state = ref.watch(provider);
    final list = state.value;
    final design = CargoDesign(context);
    String label(String ru, String zh) => tr(context, ru: ru, zh: zh);
    final notes = [
      if (list?.note case final note? when note.trim().isNotEmpty)
        (label('Ваш комментарий', '您的备注'), note),
      if (list?.managerNote case final note? when note.trim().isNotEmpty)
        (label('Комментарий менеджера', '客服备注'), note),
    ];
    return ShopPurchasePage(
      title: list == null
          ? label('Заявка на выкуп', '代购申请')
          : tr(
              context,
              ru: 'Заявка №${list.id}',
              en: 'Request №${list.id}',
              be: 'Заяўка №${list.id}',
              zh: '申请 №${list.id}',
            ),
      fallback: '/shop/purchases',
      onRefresh: () async {
        try {
          ref.invalidate(provider);
          await ref.read(provider.future);
        } catch (_) {
          // The provider exposes the error to the page.
        }
      },
      children: [
        if (list == null && state.isLoading && !state.hasError) ...[
          AppSkeleton(
            label: label('Загружаем заявку', '正在加载申请'),
            kind: SkeletonKind.detail,
          ),
          const SizedBox(height: 12),
          const AppSkeleton(count: 2),
        ] else if (list == null) ...[
          HelpStateCard(
            icon: 'procurementBlank',
            title: state.hasError
                ? label('Не удалось загрузить заявку', '无法加载申请')
                : label('Заявка не найдена', '未找到申请'),
            message: state.hasError
                ? ErrorUtils.getErrorInfo(state.error!).getMessage(context)
                : label(
                    'Откройте историю и выберите другую заявку.',
                    '请打开申请记录并选择其他申请。',
                  ),
            onRetry: state.hasError ? () => ref.invalidate(provider) : null,
          ),
          if (!state.hasError) ...[
            const SizedBox(height: 17),
            OutlinedButton(
              style: procurementOutline(context),
              onPressed: () => context.push('/shop/purchases'),
              child: Text(label('К заявкам', '查看申请')),
            ),
          ],
        ] else ...[
          ShopPurchaseSummary(list),
          const SizedBox(height: 17),
          Text(
            label('Товары', '商品'),
            style: design.text(19, FontWeight.w800, lineHeight: 24),
          ),
          for (final item in list.items) ...[
            const SizedBox(height: 17),
            ShopPurchaseItem(
              item: item,
              onOpen: item.externalItemId.isEmpty
                  ? null
                  : () => context.push(
                      Uri(
                        path: '/shop/item/${item.externalItemId}',
                        queryParameters: {'provider': item.provider},
                      ).toString(),
                    ),
            ),
          ],
          if (notes.isNotEmpty) ...[
            const SizedBox(height: 17),
            CargoProfileCard(
              children: [
                for (final (index, entry) in notes.indexed) ...[
                  if (index > 0)
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 12),
                      child: CargoProfileDivider(),
                    ),
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 9,
                      children: [
                        Text(
                          entry.$1,
                          style: design.text(
                            15,
                            FontWeight.w700,
                            lineHeight: 20,
                          ),
                        ),
                        Text(
                          entry.$2,
                          style: design.text(
                            14,
                            FontWeight.w600,
                            color: design.secondary,
                            lineHeight: 19,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ],
          if (list.marketplaceOrder case final order?) ...[
            const SizedBox(height: 17),
            _MarketplaceOrderCard(
              order: order,
              onRefresh: () => ref.invalidate(provider),
            ),
          ],
        ],
      ],
    );
  }
}

class _MarketplaceOrderCard extends StatelessWidget {
  const _MarketplaceOrderCard({required this.order, required this.onRefresh});

  final MarketplaceOrderSummary order;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    String label(String ru, String zh) => tr(context, ru: ru, zh: zh);
    final orders = order.groups.expand((group) => group.externalOrders);
    final platform = order.platform.toUpperCase();
    return CargoProfileCard(
      children: [
        CargoProfileRow(
          title: label('Доставка', '配送'),
          subtitle: '$platform · ${_orderStatus(context, order)}',
          icon: 'procurementDelivery',
          trailing: IconButton(
            onPressed: onRefresh,
            tooltip: label('Обновить', '刷新'),
            color: design.ink,
            icon: const Icon(Icons.refresh, size: 20),
          ),
        ),
        const CargoProfileDivider(),
        ProcurementMetrics([
          (
            label('Товары и доставка', '商品及运费'),
            procurementAmount(context, order.payableCny),
          ),
          (
            label('Доставка по Китаю', '中国境内运费'),
            procurementAmount(context, order.freightCny),
          ),
        ]),
        for (final external in orders) ...[
          const CargoProfileDivider(),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
              '$platform №${external.externalOrderId}',
              style: design.text(15, FontWeight.w800),
            ),
          ),
          for (final shipment in external.shipments)
            CargoProfileRow(
              title: shipment.companyName.isEmpty
                  ? label('Трек по Китаю', '中国境内运单')
                  : shipment.companyName,
              subtitle: shipment.trackingNumber,
              icon: 'procurementDelivery',
              onTap: shipment.trackingNumber.isEmpty
                  ? null
                  : () => context.push(
                      Uri(
                        path: '/tracks',
                        queryParameters: {
                          'trackCode': shipment.trackingNumber,
                          'view': 'singles',
                        },
                      ).toString(),
                    ),
            ),
        ],
      ],
    );
  }

  String _orderStatus(BuildContext context, MarketplaceOrderSummary order) =>
      tr(
        context,
        ru: order.statusDisplay,
        zh: switch (order.status) {
          'previewed' => '已报价',
          'creating' => '正在创建',
          'awaiting_payment' => '待付款',
          'paid' => '已付款',
          'partially_shipped' => '部分已发货',
          'shipped' => '已发货',
          'completed' => '已完成',
          'cancelled' => '已取消',
          'failed' => '创建失败',
          _ => '待核实',
        },
      );
}
