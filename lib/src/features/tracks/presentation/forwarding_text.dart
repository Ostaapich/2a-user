import 'package:flutter/widgets.dart';

import '../../../core/utils/locale_text.dart';
import '../domain/forwarding_policy.dart';

String forwardingText(BuildContext context, ForwardingPolicy policy) {
  if (!policy.available) {
    return tr(
      context,
      ru: 'Доставка по тарифу недоступна. Обновите тарифы или выберите другой.',
      zh: '当前运价暂时无法配送，请刷新运价或选择其他运价。',
    );
  }
  final pickup = tr(context, ru: 'Самовывоз', zh: '自提');
  if (!policy.transport) return pickup;
  final destination = policy.warehouseAddress == null
      ? tr(context, ru: 'Доставка до адреса', zh: '配送到门')
      : tr(context, ru: 'Доставка до склада', zh: '配送到仓库');
  final companies = [
    ...policy.companies,
    if (policy.allowCustom) tr(context, ru: 'своя ТК', zh: '其他物流公司'),
  ];
  return [
    if (policy.pickup) pickup,
    destination,
    companies.join(', '),
    if (policy.warehouseAddress case final address?) address,
  ].join(' · ');
}
