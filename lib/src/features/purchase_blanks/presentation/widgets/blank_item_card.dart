import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/media/authenticated_media.dart';
import '../../../../core/network/api_config.dart';
import '../../../../core/ui/cargo_design.dart';
import '../../../../core/utils/locale_text.dart';
import '../../../photos/domain/photo_item.dart';
import '../../../photos/presentation/photo_viewer_screen.dart';
import '../../../profile/presentation/cargo_profile_ui.dart';
import '../../data/purchase_blank_model.dart';
import '../procurement_ui.dart';

class BlankItemCard extends StatelessWidget {
  const BlankItemCard({
    super.key,
    required this.item,
    this.isEditable = false,
    this.cancelled = false,
    this.onEdit,
    this.onDelete,
  });

  final PurchaseBlankItem item;
  final bool isEditable;
  final bool cancelled;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    String label(String ru, String zh) => tr(context, ru: ru, zh: zh);
    final link = Uri.tryParse(item.productUrl);
    final canOpenLink =
        link != null &&
        (link.scheme == 'https' || link.scheme == 'http') &&
        link.host.isNotEmpty;
    final subtitle = item.characteristics?.trim();
    return CargoProfileCard(
      hasEdgeCutouts: true,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          child: Row(
            spacing: 10,
            children: [
              _thumbnail(context, item.photoUrls, 0),
              Expanded(
                child: InkWell(
                  onTap: canOpenLink
                      ? () => launchUrl(
                          link,
                          mode: LaunchMode.externalApplication,
                        )
                      : null,
                  borderRadius: BorderRadius.circular(6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 4,
                    children: [
                      Text(
                        item.productName,
                        style: design.text(15, FontWeight.w800, lineHeight: 20),
                      ),
                      Text(
                        subtitle == null || subtitle.isEmpty
                            ? label('Позиция бланка', '表单商品')
                            : subtitle,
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
              ),
              if (isEditable)
                PopupMenuButton<String>(
                  tooltip: label('Действия с товаром', '商品操作'),
                  enabled: onEdit != null || onDelete != null,
                  color: design.surface,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(color: design.border),
                  ),
                  padding: EdgeInsets.zero,
                  iconSize: 19,
                  constraints: const BoxConstraints(minWidth: 152),
                  icon: CargoIcon(
                    'procurementMore',
                    width: 19,
                    height: 19,
                    color: design.ink,
                  ),
                  onSelected: (value) =>
                      value == 'edit' ? onEdit?.call() : onDelete?.call(),
                  itemBuilder: (context) => [
                    PopupMenuItem(
                      value: 'edit',
                      enabled: onEdit != null,
                      child: Text(
                        label('Изменить', '编辑'),
                        style: design.text(14, FontWeight.w700),
                      ),
                    ),
                    PopupMenuItem(
                      value: 'delete',
                      enabled: onDelete != null,
                      child: Text(
                        label('Удалить', '删除'),
                        style: design.text(
                          14,
                          FontWeight.w700,
                          color: cargoProfileDanger(context),
                        ),
                      ),
                    ),
                  ],
                ),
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
            label('Количество', '数量'),
            tr(
              context,
              ru: '${item.quantity} шт.',
              zh: '${item.quantity} 件',
              en: '${item.quantity} pcs',
              be: '${item.quantity} шт.',
            ),
          ),
          (
            cancelled ? label('Цена', '价格') : label('За штуку', '单价'),
            procurementAmount(context, item.unitPrice),
          ),
          if (!cancelled)
            (label('Сумма', '金额'), procurementAmount(context, item.totalPrice)),
        ]),
        if (item.commission != null ||
            item.chinaShippingCostYuan != null ||
            item.itemTotal != null) ...[
          const CargoProfileDivider(),
          ProcurementMetrics([
            if (item.commission != null)
              (
                label('Комиссия', '佣金'),
                procurementAmount(context, item.commission),
              ),
            if (item.chinaShippingCostYuan != null)
              (
                label('Доставка', '运费'),
                procurementAmount(context, item.chinaShippingCostYuan),
              ),
            if (item.itemTotal != null)
              (
                label('Итого', '总计'),
                procurementAmount(context, item.itemTotal),
              ),
          ]),
        ],
        if (item.chinaShippingProofUrls.isNotEmpty) ...[
          const CargoProfileDivider(),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 8,
              children: [
                Text(
                  label('Подтверждение доставки по Китаю', '中国境内运费凭证'),
                  style: design.text(13, FontWeight.w700),
                ),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (
                      var index = 0;
                      index < item.chinaShippingProofUrls.length;
                      index++
                    )
                      _thumbnail(context, item.chinaShippingProofUrls, index),
                  ],
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _thumbnail(BuildContext context, List<String> urls, int index) {
    final design = CargoDesign(context);
    final placeholder = Center(
      child: CargoIcon(
        'procurementPhoto',
        width: 20,
        height: 20,
        color: design.secondary,
      ),
    );
    return SizedBox.square(
      dimension: 52,
      child: Material(
        color: design.inset,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: design.border),
        ),
        child: urls.isEmpty
            ? placeholder
            : InkWell(
                onTap: () {
                  final gallery = [
                    for (final url in urls)
                      PhotoItem(
                        url: ApiConfig.getMediaUrl(url),
                        date: item.updatedAt,
                      ),
                  ];
                  PhotoViewerScreen.openFullscreen(
                    context,
                    item: gallery[index],
                    gallery: gallery,
                    initialIndex: index,
                    title: item.productName,
                  );
                },
                child: Semantics(
                  label: tr(context, ru: 'Открыть фото', zh: '打开图片'),
                  child: AuthenticatedCachedImage(
                    imageUrl: ApiConfig.getMediaUrl(urls[index]),
                    fit: BoxFit.cover,
                    placeholder: (_, _) => placeholder,
                    errorWidget: (_, _, _) => placeholder,
                  ),
                ),
              ),
      ),
    );
  }
}
