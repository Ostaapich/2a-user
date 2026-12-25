import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/ui/app_skeleton.dart';
import '../../../core/utils/locale_text.dart';
import '../../invoices/data/invoices_provider.dart';
import '../../invoices/domain/invoice_item.dart';
import '../data/post_api.dart';
import 'post_design.dart';
import 'post_widgets.dart';

String postRub(BuildContext context, Object? amount) {
  final value = double.tryParse(amount?.toString() ?? '');
  if (value == null || !value.isFinite) return '—';
  final format = NumberFormat('#,##0.##', AppCopy.languageOf(context));
  return '${format.format(value)} ₽';
}

String postInvoiceRoute(PostRecord row) => Uri(
  path: '/post/invoices',
  queryParameters: {
    'invoiceId': row['invoiceId'].toString(),
    'clientCode': row['clientCode'].toString(),
  },
).toString();

class PostPaymentRequest extends StatelessWidget {
  const PostPaymentRequest({
    super.key,
    required this.number,
    this.rub,
    this.usd,
    this.status,
  });
  final String number;
  final double? rub, usd;
  final String? status;
  @override
  Widget build(BuildContext context) {
    final d = PostDesign(context);
    final paid = status == 'paid';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
          decoration: d.card(color: d.inset, shadow: false),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const PostStateBadge('2A Post'),
              const SizedBox(height: 9),
              Text(
                tr(
                  context,
                  ru: 'Счёт № $number',
                  en: 'Invoice № $number',
                  be: 'Рахунак № $number',
                  zh: '账单号 $number',
                ),
                style: d.text(15, FontWeight.w600),
              ),
              const SizedBox(height: 5),
              if ((rub ?? 0) > 0 || usd != null)
                Text(
                  (rub ?? 0) > 0
                      ? postRub(context, rub)
                      : '${usd!.toStringAsFixed(2)} USD',
                  style: d.text(19, FontWeight.w800),
                ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        PostCard(
          child: Text(
            paid
                ? tr(context, ru: 'Счёт оплачен.', zh: '账单已支付。')
                : tr(
                    context,
                    ru: 'Запрос на оплату отправлен менеджеру.',
                    zh: '付款请求已发送给客服。',
                  ),
            style: d.text(14, FontWeight.w700),
          ),
        ),
        if (!paid)
          Padding(
            padding: const EdgeInsets.only(top: 16, bottom: 12),
            child: Text(
              tr(
                context,
                ru: 'Менеджер подскажет, как оплатить счёт.',
                zh: '客服将协助您完成付款。',
              ),
              style: d.text(13, FontWeight.w600, color: d.secondary),
            ),
          ),
      ],
    );
  }
}

// A POST link may only show the shipment invoice for the selected client.
// Reuse the standard invoice controls, without opening the Cargo directory.
class PostInvoiceContent extends ConsumerWidget {
  const PostInvoiceContent({
    super.key,
    required this.invoiceId,
    required this.activeCode,
    required this.builder,
  });
  final String? invoiceId;
  final String activeCode;
  final Widget Function(InvoiceItem) builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final config = ref.watch(postOverviewProvider);
    final data = config.value;
    final id = invoiceId;
    final loading = Padding(
      padding: PostDesign(context).wide
          ? EdgeInsets.zero
          : const EdgeInsets.symmetric(horizontal: 16),
      child: const Align(
        alignment: Alignment.topLeft,
        child: AppSkeleton(kind: SkeletonKind.payment, post: true),
      ),
    );
    if (config.isLoading && !config.hasValue) {
      return loading;
    }
    if (data?['setupRequired'] == true) {
      return PostSetupNotice(
        onRefresh: () => ref.invalidate(postOverviewProvider),
      );
    }
    final authorized = postEnabled(data) || data?['hasHistory'] == true;
    if (authorized && id != null && (int.tryParse(id) ?? 0) > 0) {
      final invoice = ref.watch(invoiceByIdProvider(id));
      final item = invoice.value;
      if (item != null &&
          item.isPost &&
          item.id == id &&
          item.clientCode?.toUpperCase() == activeCode.toUpperCase()) {
        return builder(item);
      }
      if (invoice.isLoading) {
        return loading;
      }
    }
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          tr(
            context,
            ru: 'Счёт отправки недоступен. Проверьте код клиента или обновите данные.',
            zh: '无法获取包裹账单，请核对客户编号或刷新。',
          ),
        ),
        TextButton(
          onPressed: () {
            ref.invalidate(postOverviewProvider);
            if (id != null) ref.invalidate(invoiceByIdProvider(id));
          },
          child: Text(tr(context, ru: 'Обновить', zh: '刷新')),
        ),
      ],
    );
  }
}
