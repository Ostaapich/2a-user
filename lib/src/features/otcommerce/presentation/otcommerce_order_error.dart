import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart';

import '../../../core/utils/error_utils.dart';
import '../../../core/utils/locale_text.dart';

String? otcommerceOrderErrorReason(Object error) {
  final data = error is DioException ? error.response?.data : null;
  return data is Map ? data['reason']?.toString() : null;
}

String otcommerceOrderError(BuildContext context, Object error) {
  return switch (otcommerceOrderErrorReason(error)) {
    'product_stale' => tr(
      context,
      ru: 'Товар недоступен. Проверьте корзину перед оформлением.',
      zh: '商品暂不可用，请检查购物车后再下单。',
    ),
    'quote_expired' || 'quote_required' => tr(
      context,
      ru: 'Срок подтверждения истёк. Повторите проверку заказа.',
      zh: '确认已过期，请重新核对订单。',
    ),
    'quote_changed' ||
    'cart_revision_conflict' ||
    'order_price_unavailable' => tr(
      context,
      ru: 'Товары или сумма изменились. Повторите проверку перед подтверждением.',
      zh: '商品或金额已变更，请重新核对后确认。',
    ),
    'marketplace_unavailable' => tr(
      context,
      ru: 'Магазин или одна из площадок сейчас недоступны. Обновите корзину.',
      zh: '商城或平台暂不可用，请刷新购物车。',
    ),
    'payment_requisites_unavailable' || 'payment_not_configured' => tr(
      context,
      ru: 'Агент ещё не настроил реквизиты для оплаты. Обратитесь в поддержку.',
      zh: '代理尚未设置付款账户，请联系客服。',
    ),
    'store_schema_not_ready' => tr(
      context,
      ru: 'Заказы магазина готовятся к запуску. Попробуйте позже.',
      zh: '商城订单功能正在准备上线，请稍后重试。',
    ),
    'order_cancelled' => tr(context, ru: 'Заказ отменён.', zh: '订单已取消。'),
    'order_review_required' => tr(
      context,
      ru: 'После проверки заказа вы сможете его оплатить.',
      zh: '审核通过后即可支付订单。',
    ),
    _ => ErrorUtils.getErrorInfo(error).getMessage(context),
  };
}
