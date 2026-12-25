import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/utils/locale_text.dart';
import '../../home/data/current_cny_rate_provider.dart';
import '../data/otcommerce_pricing_api.dart';
import '../domain/otcommerce_pricing.dart';

class OtcommercePricingScope extends ConsumerWidget {
  const OtcommercePricingScope({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final metadata = ref.watch(otcommercePricingProvider).asData?.value;
    final current = ref.watch(currentCnyRateProvider).asData?.value;
    var value = metadata;
    if (metadata == null && current != null) {
      value = OtcommercePricingMetadata(
        policy: const OtcommerceCommissionPolicy(mode: 'flat'),
        rateMicro: otcommerceScaledAmount(
          current.rubPerCny.toStringAsFixed(6),
          6,
        ),
        rateDate: current.date,
      );
    }
    return _PricingValue(
      value: value,
      policyKnown: metadata != null,
      child: child,
    );
  }

  static OtcommercePricingMetadata? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_PricingValue>()?.value;
  static bool contains(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_PricingValue>() != null;
  static bool policyKnown(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<_PricingValue>()
          ?.policyKnown ??
      false;
}

class _PricingValue extends InheritedWidget {
  const _PricingValue({
    required this.value,
    required this.policyKnown,
    required super.child,
  });
  final OtcommercePricingMetadata? value;
  final bool policyKnown;
  @override
  bool updateShouldNotify(_PricingValue oldWidget) =>
      oldWidget.value != value || oldWidget.policyKnown != policyKnown;
}

class OtcommerceCommissionBreakdown extends StatelessWidget {
  const OtcommerceCommissionBreakdown({
    super.key,
    required this.priceCny,
    this.quantity = 1,
    this.compact = false,
    this.captionStyle,
  });
  final double? priceCny;
  final int quantity;
  final bool compact;
  final TextStyle? captionStyle;
  @override
  Widget build(BuildContext context) {
    if (!OtcommercePricingScope.contains(context)) {
      return const SizedBox.shrink();
    }
    final pricing = OtcommercePricingScope.of(context);
    if (pricing == null || !OtcommercePricingScope.policyKnown(context)) {
      return Text(
        tr(context, ru: 'Комиссия уточняется', zh: '服务费待确认'),
        style:
            captionStyle ??
            TextStyle(color: CargoDesign(context).secondary, fontSize: 11),
      );
    }
    final result = pricing.quote(priceCny, quantity: quantity);
    if (result == null) {
      final policy = pricing.policy;
      final rate = (policy.percentBasisPoints / 100).toStringAsFixed(
        policy.percentBasisPoints % 100 == 0 ? 0 : 2,
      );
      final message =
          policy.mode == 'none' ||
              policy.mode == 'flat' && policy.percentBasisPoints == 0
          ? tr(context, ru: 'Без комиссии', zh: '免服务费')
          : policy.mode == 'flat'
          ? tr(
              context,
              ru: 'Комиссия $rate%',
              en: 'Commission $rate%',
              be: 'Камісія $rate%',
              zh: '服务费 $rate%',
            )
          : policy.basis == 'unit_price'
          ? tr(context, ru: 'Комиссия зависит от цены товара', zh: '服务费按商品单价计算')
          : tr(
              context,
              ru: 'Комиссия зависит от суммы корзины',
              zh: '服务费按购物车金额计算',
            );
      return Text(
        message,
        style:
            captionStyle ??
            TextStyle(color: CargoDesign(context).secondary, fontSize: 11),
      );
    }
    final percent = (result.percent / 100).toStringAsFixed(
      result.percent % 100 == 0 ? 0 : 2,
    );
    final label = result.percent == 0
        ? tr(context, ru: 'Без комиссии', zh: '免服务费')
        : tr(
            context,
            ru: 'Комиссия $percent%: +${otcommerceRubles(result.commissionRub)}',
            en: 'Commission $percent%: +${otcommerceRubles(result.commissionRub)}',
            be: 'Камісія $percent%: +${otcommerceRubles(result.commissionRub)}',
            zh: '服务费 $percent%：+${otcommerceRubles(result.commissionRub)}',
          );
    if (compact) {
      return Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontSize: 10, color: CargoDesign(context).secondary),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 13, color: CargoDesign(context).secondary),
        ),
        const SizedBox(height: 6),
        Text(
          tr(
            context,
            ru: 'Итого за $quantity шт.: ${otcommerceRubles(result.totalRub)}',
            en: 'Total for $quantity units: ${otcommerceRubles(result.totalRub)}',
            be: 'Разам за $quantity шт.: ${otcommerceRubles(result.totalRub)}',
            zh: '$quantity 件合计：${otcommerceRubles(result.totalRub)}',
          ),
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
      ],
    );
  }
}
