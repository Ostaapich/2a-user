import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/ui/cargo_design.dart';
import '../../../core/utils/locale_text.dart';
import '../../assemblies/domain/box.dart';
import '../domain/invoice_item.dart';

String formatCargoInvoiceAmount(num value) => NumberFormat.decimalPatternDigits(
  locale: 'ru',
  decimalDigits: 2,
).format(value);

String cargoInvoiceUsdAmount(num value) =>
    '\$${formatCargoInvoiceAmount(value)}';

DateFormat cargoInvoiceDateFormat(BuildContext context) => isZh(context)
    ? DateFormat('yyyy年M月d日', 'zh')
    : DateFormat('dd MMM yyyy', AppCopy.languageOf(context));

String cargoInvoiceMarket(BuildContext context, String market) =>
    switch (market.trim()) {
      '19公里' || 'Южные ворота' => tr(context, ru: 'Южные ворота', zh: '19公里'),
      '柳布利诺' || 'Люблино' => tr(context, ru: 'Люблино', zh: '柳布利诺'),
      _ => market,
    };

String cargoInvoiceKg(BuildContext context) => tr(context, ru: 'кг', zh: '公斤');

String cargoInvoiceCubicMeter(BuildContext context) =>
    tr(context, ru: 'м³', zh: '立方米');

String cargoInvoiceWeight(BuildContext context, double weight) =>
    '${formatCargoInvoiceAmount(weight)} ${cargoInvoiceKg(context)}';

String cargoInvoiceVolume(BuildContext context, double volume) {
  final amount = NumberFormat.decimalPatternDigits(
    locale: 'ru',
    decimalDigits: 3,
  ).format(volume);
  return '$amount ${cargoInvoiceCubicMeter(context)}';
}

String cargoInvoiceDensity(BuildContext context, double density) =>
    '${formatCargoInvoiceAmount(density)} ${cargoInvoiceKg(context)}/${cargoInvoiceCubicMeter(context)}';

String cargoInvoiceDimensions(BuildContext context, Box box) {
  final sides = [
    box.height,
    box.width,
    box.length,
  ].map((v) => v.toStringAsFixed(0)).join(' × ');
  return '$sides ${tr(context, ru: 'см', zh: '厘米')}';
}

String cargoInvoiceSurchargeName(
  BuildContext context,
  InvoiceTariffPackagingSurcharge row,
) {
  if (!isZh(context)) return row.displayName();
  final name = row.packagingNameZh?.trim();
  if (name != null && name.isNotEmpty) return name;
  return row.packagingNameRu?.trim().isNotEmpty == true
      ? row.displayName()
      : tr(context, ru: 'Упаковка', zh: '包装');
}

String cargoInvoiceListDate(BuildContext context, InvoiceItem item) {
  final date = item.createdAt ?? item.updatedAt;
  return date == null ? '—' : cargoInvoiceDateFormat(context).format(date);
}

(String, Color, Color) cargoInvoiceListStatus(
  BuildContext context,
  InvoiceItem item,
) {
  if (item.paymentSummary?.isPartial == true) {
    final (_, ink, fill) = cargoInvoiceStatus(context, 'unpaid');
    return (tr(context, ru: 'Частично оплачено', zh: '部分付款'), ink, fill);
  }
  return cargoInvoiceStatus(
    context,
    item.status,
    fallback: item.statusName,
    fallbackColor: parseCargoInvoiceStatusColor(item.statusColor),
  );
}

Color? parseCargoInvoiceStatusColor(String? value) {
  if (value == null || value.isEmpty) return null;
  final hex = value.replaceAll('#', '');
  final color = int.tryParse(hex.length == 6 ? 'FF$hex' : hex, radix: 16);
  return color == null ? null : Color(color);
}

Color cargoInvoiceInset(BuildContext context) {
  final design = CargoDesign(context);
  return design.palette?.inset ??
      (design.dark ? const Color(0xFF2D2A25) : design.inset);
}

(String, Color, Color) cargoInvoiceStatus(
  BuildContext context,
  String code, {
  String? fallback,
  Color? fallbackColor,
}) {
  final design = CargoDesign(context);
  final dark = design.dark;
  Color tone(int light, int night, int bubbleLight, int bubbleNight) => Color(
    design.bubble ? (dark ? bubbleNight : bubbleLight) : (dark ? night : light),
  );
  return switch (code.toLowerCase()) {
    'unpaid' || 'pending' => (
      tr(context, ru: 'Ожидает оплаты', zh: '等待付款'),
      tone(0xFF815000, 0xFFF9C881, 0xFF714300, 0xFFFFDA92),
      tone(0xFFFFF0D1, 0xFF42331E, 0xFFFBE2AF, 0xFF473416),
    ),
    'processing' => (
      tr(context, ru: 'В обработке', zh: '处理中'),
      tone(0xFF225C98, 0xFFA5CCFF, 0xFF174974, 0xFFA9D5FF),
      tone(0xFFE3EFFA, 0xFF283A4F, 0xFFD7E9FF, 0xFF233E5E),
    ),
    'payment_review' => (
      tr(context, ru: 'На проверке', zh: '审核中'),
      tone(0xFF643C9A, 0xFFD7B7FF, 0xFF563488, 0xFFDCC2FF),
      tone(0xFFF0E6FB, 0xFF392D49, 0xFFE5D9FA, 0xFF413358),
    ),
    'paid' => (
      tr(context, ru: 'Оплачен', zh: '已付款'),
      tone(0xFF206148, 0xFF91D2AF, 0xFF155A37, 0xFFA5E8BD),
      tone(0xFFDEF1E5, 0xFF1A382B, 0xFFCFECDC, 0xFF234632),
    ),
    'cancelled' => (
      tr(context, ru: 'Отменён', zh: '已取消'),
      tone(0xFFA03436, 0xFFFFADA8, 0xFF852D39, 0xFFFFADB5),
      tone(0xFFFBE6E3, 0xFF482C2B, 0xFFF8D7DA, 0xFF4B2C34),
    ),
    _ => (
      localizedStatusName(context, fallback ?? code),
      dark ? design.ink : fallbackColor ?? design.secondary,
      design.muted,
    ),
  };
}

class CargoInvoiceStatus extends StatelessWidget {
  const CargoInvoiceStatus(this.status, {super.key, this.filled = false});
  final (String, Color, Color) status;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final (title, ink, fill) = status;
    final design = CargoDesign(context);
    final showFill = filled || design.bubble;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: showFill ? fill : null,
        borderRadius: design.corners(7, 8),
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: showFill ? 8 : 0,
          vertical: 3,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 6,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(color: ink, shape: BoxShape.circle),
              child: const SizedBox.square(dimension: 6),
            ),
            Flexible(
              child: Text(
                title,
                style: design.text(
                  13,
                  FontWeight.w800,
                  color: ink,
                  lineHeight: 18,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class InvoiceListMessage extends StatelessWidget {
  const InvoiceListMessage({
    super.key,
    required this.title,
    required this.message,
    required this.icon,
    this.actionLabel,
    this.onAction,
    this.error = false,
  });

  final String title;
  final String message;
  final IconData icon;
  final String? actionLabel;
  final VoidCallback? onAction;
  final bool error;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return Container(
      decoration: design.box(radius: 15, raised: true),
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 11,
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: error
                  ? cargoInvoiceStatus(context, 'cancelled').$3
                  : design.muted,
              borderRadius: design.corners(8, 16),
            ),
            child: Icon(
              icon,
              size: 18,
              color: error
                  ? cargoInvoiceStatus(context, 'cancelled').$2
                  : design.ink,
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 4,
              children: [
                Text(
                  title,
                  style: design.text(16, FontWeight.w800, lineHeight: 21),
                ),
                Text(
                  message,
                  style: design.text(
                    13,
                    FontWeight.w600,
                    color: design.secondary,
                    lineHeight: 18,
                  ),
                ),
                if (onAction != null && actionLabel != null)
                  TextFieldTapRegion(
                    child: OutlinedButton(
                      style: design.outline(radius: 12, height: 40),
                      onPressed: onAction,
                      child: Text(actionLabel!),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class InvoiceListPlaceholder extends StatelessWidget {
  const InvoiceListPlaceholder({super.key});

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    Widget bar(double width, double height, {bool inset = false}) => Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: inset ? design.inset : design.muted,
        borderRadius: BorderRadius.circular(4),
      ),
    );
    return Container(
      decoration: design.box(radius: 17, raised: true),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: SizedBox(
              height: 49,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [bar(90, 13), bar(102, 11)],
              ),
            ),
          ),
          CargoPerforation(background: design.background, height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: SizedBox(
              height: 56,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [bar(76, 10, inset: true), bar(91, 18)],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
