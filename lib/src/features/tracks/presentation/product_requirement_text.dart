import 'package:flutter/widgets.dart';
import '../../../core/utils/locale_text.dart';
import '../domain/tariff_product_rules.dart';

String productRequirementText(BuildContext context, TariffProductRules rules) {
  final fields = [
    if (rules.nameQuantity)
      tr(context, ru: 'название и количество', zh: '名称和数量'),
    if (rules.photo) tr(context, ru: 'фото', zh: '照片'),
    if (rules.price) tr(context, ru: 'цену за штуку в юанях', zh: '人民币单价'),
  ].join(isZh(context) ? '、' : ', ');
  final text = tr(
    context,
    ru: 'Для каждого товара укажите $fields.',
    en: 'For each item, specify $fields.',
    be: 'Для кожнага тавару пакажыце $fields.',
    zh: '每件商品需提供$fields。',
  );
  if (!rules.any) return '';
  if (!rules.allowDescription) return text;
  return [
    text,
    tr(
      context,
      ru: 'Вместо этого можно указать общий список товаров.',
      zh: '也可填写整单商品清单代替逐件填写。',
    ),
  ].join(' ');
}
