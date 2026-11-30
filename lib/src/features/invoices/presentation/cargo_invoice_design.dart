import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/ui/cargo_design.dart';
import '../../../core/utils/locale_text.dart';
import '../domain/invoice_item.dart';

String formatCargoInvoiceAmount(num value) => NumberFormat.decimalPatternDigits(
  locale: 'ru',
  decimalDigits: 2,
).format(value);

String cargoInvoiceUsdAmount(num value) =>
    '\$${formatCargoInvoiceAmount(value)}';

String cargoInvoiceListDate(BuildContext context, InvoiceItem item) {
  final date = item.createdAt ?? item.updatedAt;
  return date == null
      ? '—'
      : DateFormat('dd MMM yyyy', isZh(context) ? 'zh' : 'ru').format(date);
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
  final dark = CargoDesign(context).dark;
  return switch (code.toLowerCase()) {
    'unpaid' || 'pending' => (
      tr(context, ru: 'Ожидает оплаты', zh: '等待付款'),
      dark ? const Color(0xFFF9C881) : const Color(0xFF815000),
      dark ? const Color(0xFF42331E) : const Color(0xFFFFF0D1),
    ),
    'processing' => (
      tr(context, ru: 'В обработке', zh: '处理中'),
      dark ? const Color(0xFFA5CCFF) : const Color(0xFF225C98),
      dark ? const Color(0xFF283A4F) : const Color(0xFFE3EFFA),
    ),
    'payment_review' => (
      tr(context, ru: 'На проверке', zh: '审核中'),
      dark ? const Color(0xFFD7B7FF) : const Color(0xFF643C9A),
      dark ? const Color(0xFF392D49) : const Color(0xFFF0E6FB),
    ),
    'paid' => (
      tr(context, ru: 'Оплачен', zh: '已付款'),
      dark ? const Color(0xFF91D2AF) : const Color(0xFF206148),
      dark ? const Color(0xFF1A382B) : const Color(0xFFDEF1E5),
    ),
    'cancelled' => (
      tr(context, ru: 'Отменён', zh: '已取消'),
      dark ? const Color(0xFFFFADA8) : const Color(0xFFA03436),
      dark ? const Color(0xFF482C2B) : const Color(0xFFFBE6E3),
    ),
    _ => (
      fallback ?? code,
      dark
          ? CargoDesign(context).ink
          : fallbackColor ?? CargoDesign(context).secondary,
      CargoDesign(context).muted,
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
    return DecoratedBox(
      decoration: BoxDecoration(
        color: filled ? fill : null,
        borderRadius: BorderRadius.circular(7),
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: filled ? 8 : 0, vertical: 3),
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
      decoration: design.box(radius: 15),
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
              borderRadius: BorderRadius.circular(8),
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
      decoration: design.box(radius: 17),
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
