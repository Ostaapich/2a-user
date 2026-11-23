import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/domain/otcommerce_pricing.dart';

OtcommercePricingMetadata metadata(
  Map<String, dynamic> policy, {
  String? rate = '12.340000',
}) => OtcommercePricingMetadata.fromJson({
  'policy': {'version': 1, ...policy},
  'rate': rate == null ? null : {'date': '2026-11-20', 'cnyRub': rate},
});
void main() {
  test('canonical rate conversion and flat 5 percent keep integer money', () {
    final value = metadata({
      'mode': 'flat',
      'percent': '5.00',
    }).quote(100, quantity: 2)!;
    expect(value.baseRub, BigInt.from(246800));
    expect(value.commissionRub, BigInt.from(12340));
    expect(value.totalRub, BigInt.from(259140));
    expect(otcommerceRubles(value.totalRub), '2\u00a0591,40 ₽');
  });
  test(
    'none and explicit zero both produce zero fee without fallback five',
    () {
      for (final policy in [
        {'mode': 'none'},
        {'mode': 'flat', 'percent': '0.00'},
      ]) {
        final value = metadata(policy).quote(100)!;
        expect(value.commissionRub, BigInt.zero);
        expect(value.totalRub, value.baseRub);
      }
    },
  );
  test('unit price threshold includes exact boundary and ignores quantity', () {
    final price = metadata({
      'mode': 'tiered',
      'basis': 'unit_price',
      'tiers': [
        {'minRub': '0.00', 'percent': '5.00'},
        {'minRub': '1000.00', 'percent': '3.00'},
        {'minRub': '5000.00', 'percent': '0.00'},
      ],
    }, rate: '12.500000');
    expect(price.quote(79.99)!.percent, 500);
    final boundary = price.quote(80, quantity: 10)!;
    expect(boundary.percent, 300);
    expect(boundary.baseRub, BigInt.from(1000000));
    expect(boundary.commissionRub, BigInt.from(30000));
    expect(price.quote(400)!.commissionRub, BigInt.zero);
  });
  test('order tiers require whole basket amount and use it for each line', () {
    final price = metadata({
      'mode': 'tiered',
      'basis': 'order_subtotal',
      'tiers': [
        {'minRub': '0.00', 'percent': '5.00'},
        {'minRub': '300.00', 'percent': '0.00'},
      ],
    }, rate: '10.000000');
    expect(price.quote(10), isNull);
    expect(price.quote(10, orderSubtotalRub: BigInt.from(29999))!.percent, 500);
    expect(
      price.quote(10, orderSubtotalRub: BigInt.from(30000))!.commissionRub,
      BigInt.zero,
    );
    expect(
      price.quote(20, orderSubtotalRub: BigInt.from(30000))!.commissionRub,
      BigInt.zero,
    );
  });
  test('line conversion rounds after quantity, half-up to kopeck', () {
    final value = metadata({
      'mode': 'flat',
      'percent': '10.00',
    }, rate: '1.500000').quote(.01, quantity: 3)!;
    expect(value.baseRub, BigInt.from(5));
    expect(value.commissionRub, BigInt.one);
    expect(value.totalRub, BigInt.from(6));
  });
  test('missing rate and unknown SKU price never become zero rubles', () {
    expect(
      metadata({'mode': 'flat', 'percent': '5.00'}, rate: null).quote(100),
      isNull,
    );
    expect(metadata({'mode': 'flat', 'percent': '5.00'}).quote(null), isNull);
  });
  test(
    'malformed policy, unordered thresholds and excess precision rejected',
    () {
      expect(
        () => OtcommerceCommissionPolicy.fromJson({'mode': 'none'}),
        throwsFormatException,
      );
      expect(
        () => metadata({'mode': 'flat', 'percent': '100.01'}),
        throwsFormatException,
      );
      expect(
        () => metadata({'mode': 'flat', 'percent': '0.001'}),
        throwsFormatException,
      );
      expect(
        () => metadata({
          'mode': 'tiered',
          'basis': 'unit_price',
          'tiers': [
            {'minRub': '10.00', 'percent': '5.00'},
          ],
        }),
        throwsFormatException,
      );
      expect(
        () => metadata({
          'mode': 'tiered',
          'basis': 'order_subtotal',
          'tiers': [
            {'minRub': '0.00', 'percent': '5.00'},
            {'minRub': '0.00', 'percent': '3.00'},
          ],
        }),
        throwsFormatException,
      );
    },
  );
}
