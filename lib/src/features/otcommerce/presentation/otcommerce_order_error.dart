import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart';

import '../../../core/utils/error_utils.dart';
import '../data/otcommerce_cart_mutations.dart';
import '../data/otcommerce_store_api.dart';
import '../../../core/utils/locale_text.dart';

String? otcommerceOrderErrorReason(Object error) {
  final data = error is DioException ? error.response?.data : null;
  return data is Map ? data['reason']?.toString() : null;
}

String otcommerceOrderError(BuildContext context, Object error) {
  if (error is OtcommerceCartRefreshFailed) {
    return error.unknownWrite
        ? tr(
            context,
            ru: 'Не удалось подтвердить изменение. Обновите корзину и проверьте товары.',
            zh: '无法确认更改。请刷新购物车并检查商品。',
          )
        : tr(
            context,
            ru: 'Изменение сохранено. Обновите корзину, чтобы увидеть его.',
            zh: '更改已保存。请刷新购物车查看。',
          );
  }
  if (error is OtcommerceFavoriteUnconfirmed) {
    return tr(
      context,
      ru: 'Не удалось подтвердить изменение. Обновите избранное.',
      zh: '无法确认更改。请刷新收藏夹。',
    );
  }
  return switch (otcommerceOrderErrorReason(error)) {
    'product_incomplete' || 'variants_unavailable' => tr(
      context,
      ru: 'Площадка ещё обновляет товар. Откройте карточку чуть позже.',
      zh: '平台正在更新商品信息，请稍后重新打开商品详情。',
    ),
    'item_not_for_sale' => tr(
      context,
      ru: 'Продажа этого товара приостановлена. Выберите другой товар.',
      zh: '该商品已暂停销售，请选择其他商品。',
    ),
    'insufficient_stock' => tr(
      context,
      ru: 'Не хватает товара в наличии. Уменьшите количество.',
      zh: '库存不足，请减少数量。',
    ),
    'configuration_required' || 'configuration_not_found' => tr(
      context,
      ru: 'Выберите доступный вариант в карточке товара.',
      zh: '请在商品详情中选择可用规格。',
    ),
    'below_minimum_quantity' || 'invalid_quantity_step' => tr(
      context,
      ru: 'Проверьте минимальное количество и шаг заказа в карточке товара.',
      zh: '请检查商品的起订量和订购数量增幅。',
    ),
    'cart_line_not_found' => tr(
      context,
      ru: 'Товар уже удалён. Обновите корзину.',
      zh: '商品已移除，请刷新购物车。',
    ),
    'product_stale' => tr(
      context,
      ru: 'Товар недоступен. Выберите другой товар.',
      zh: '商品暂不可用，请选择其他商品。',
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
    'payment_changed' ||
    'payment_not_pending' ||
    'payment_in_progress' ||
    'order_not_payable' => tr(
      context,
      ru: 'Оплата изменилась. Обновите заказ и проверьте статус перед переводом.',
      zh: '付款状态已变更。请刷新订单并在转账前核对状态。',
    ),
    'receipt_type_unsupported' ||
    'receipt_file_required' ||
    'receipt_too_large' => tr(
      context,
      ru: 'Выберите изображение или PDF размером до 15 МБ.',
      zh: '请选择不超过 15 MB 的图片或 PDF 文件。',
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
