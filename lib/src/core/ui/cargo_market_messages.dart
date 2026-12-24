import 'package:flutter/widgets.dart';

import '../utils/locale_text.dart';

const cargoPackagingErrors = {
  'MARKET_PACKAGING_UNAVAILABLE',
  'UNLOADING_RULE_CONFLICT',
};

const cargoMarketErrors = {
  ...cargoPackagingErrors,
  'CARGO_MARKET_REQUIRED',
  'CARGO_MARKET_CONFLICT',
  'ARRIVAL_MARKET_REQUIRED',
  'ARRIVAL_MARKET_UNAVAILABLE',
  'ARRIVAL_MARKET_INVALID',
  'CARRIER_UNAVAILABLE',
};

String? cargoMarketMessage(
  BuildContext context,
  String? code,
) => switch (code) {
  'MARKET_PACKAGING_UNAVAILABLE' => tr(
    context,
    ru: 'Эта упаковка недоступна для выбранного рынка. Выберите другую упаковку или рынок.',
    zh: '所选市场不支持此包装，请更换包装或到货市场。',
  ),
  'UNLOADING_RULE_CONFLICT' => tr(
    context,
    ru: 'Для выбранных упаковок разные условия разгрузки. Измените набор упаковок.',
    zh: '所选包装的卸货条件不同，请调整包装组合。',
  ),
  'CARGO_MARKET_REQUIRED' || 'ARRIVAL_MARKET_REQUIRED' => tr(
    context,
    ru: 'Для этого тарифа нужен рынок прибытия.',
    zh: '此运价需要选择到货市场。',
  ),
  'CARGO_MARKET_CONFLICT' => tr(
    context,
    ru: 'Рынок не соответствует тарифу. Проверьте тариф и место прибытия.',
    zh: '市场与运价不匹配，请核对运价和到货市场。',
  ),
  'ARRIVAL_MARKET_INVALID' || 'ARRIVAL_MARKET_UNAVAILABLE' => tr(
    context,
    ru: 'Выбранный рынок больше недоступен. Проверьте место прибытия.',
    zh: '所选市场已不可用，请核对到货市场。',
  ),
  'CARRIER_UNAVAILABLE' => tr(
    context,
    ru: 'Перевозчик недоступен. Проверьте тариф.',
    zh: '承运商不可用，请检查运价。',
  ),
  _ => null,
};
