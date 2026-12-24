import 'package:flutter/widgets.dart';
import '../../../core/utils/locale_text.dart';
import '../domain/otcommerce_product.dart';

String shopMarketLabels(
  BuildContext context,
  List<OtcommerceMarketplace> markets, {
  bool banner = false,
}) {
  if (markets.isEmpty) return tr(context, ru: 'Каталог товаров', zh: '商品目录');
  final zh = isZh(context);
  return markets
      .map(
        (market) => switch (market) {
          OtcommerceMarketplace.alibaba1688 => '1688',
          OtcommerceMarketplace.taobao =>
            zh
                ? '淘宝'
                : banner
                ? 'Таобао'
                : 'Taobao',
          OtcommerceMarketplace.poizon =>
            zh
                ? '得物'
                : banner
                ? 'Пойзон'
                : 'Poizon',
        },
      )
      .join(banner ? (zh ? '、' : ', ') : ' · ');
}
