import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/error_utils.dart';
import '../../../core/utils/locale_text.dart';
import '../../help/presentation/help_ui.dart';
import '../../purchase_blanks/presentation/procurement_ui.dart';
import '../data/purchase_provider.dart';
import 'shop_procurement_ui.dart';

class PurchaseListsScreen extends ConsumerWidget {
  const PurchaseListsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(purchaseListsProvider);
    final entries = state.value?.where((list) => !list.isDraft).toList() ?? [];
    String label(String ru, String zh) => tr(context, ru: ru, zh: zh);
    return ShopPurchasePage(
      title: label('Мои заявки', '我的申请'),
      fallback: '/shop/cart',
      onRefresh: () async {
        try {
          ref.invalidate(purchaseListsProvider);
          await ref.read(purchaseListsProvider.future);
        } catch (_) {
          // The provider exposes the error to the page.
        }
      },
      children: [
        if (entries.isEmpty) ...[
          HelpStateCard(
            icon: 'procurementBlank',
            title: state.hasError
                ? label('Не удалось загрузить заявки', '无法加载申请')
                : state.isLoading
                ? label('Загружаем заявки', '正在加载申请')
                : label('Заявок пока нет', '暂无申请'),
            message: state.hasError
                ? ErrorUtils.getErrorInfo(state.error!).getMessage(context)
                : state.isLoading
                ? null
                : label(
                    'Здесь будут отправленные заявки на выкуп.',
                    '已提交的代购申请将显示在此。',
                  ),
            loading: state.isLoading && !state.hasError,
            onRetry: state.hasError
                ? () => ref.invalidate(purchaseListsProvider)
                : null,
          ),
          if (!state.isLoading && !state.hasError) ...[
            const SizedBox(height: 17),
            OutlinedButton(
              style: procurementOutline(context),
              onPressed: () => context.push('/shop/cart'),
              child: Text(label('К списку выкупа', '返回代购清单')),
            ),
          ],
        ],
        for (final (index, entry) in entries.indexed) ...[
          if (index > 0) const SizedBox(height: 17),
          ShopPurchaseSummary(
            entry,
            onTap: () => context.push('/shop/purchases/${entry.id}'),
          ),
        ],
      ],
    );
  }
}
