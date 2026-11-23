import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/domain/otcommerce_product.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/domain/otcommerce_store.dart';

OtcommerceSku sku(String id, String color, String size) =>
    OtcommerceSku.fromJson({
      'id': id,
      'priceCny': 30,
      'quantity': 0,
      'options': [
        {'propertyId': 'c', 'valueId': color, 'name': 'Цвет', 'value': color},
        {'propertyId': 's', 'valueId': size, 'name': 'Размер', 'value': size},
      ],
    });
void main() {
  test(
    'partial and impossible selection never silently select first configuration',
    () {
      final list = [sku('one', 'red', 'S'), sku('two', 'blue', 'M')];
      expect(resolveOtcommerceSku(list, {'c': 'red'}), isNull);
      expect(resolveOtcommerceSku(list, {'c': 'red', 's': 'M'}), isNull);
      expect(resolveOtcommerceSku(list, {'c': 'blue', 's': 'M'})?.id, 'two');
    },
  );
  test('configuration labels and zero stock remain distinct from unknown', () {
    final value = sku('opaque-hash', 'red', 'S');
    expect(value.options.first.propertyId, 'c');
    expect(value.optionLabels.first, 'Цвет: red');
    expect(value.quantity, 0);
    final unknown = OtcommerceSku.fromJson({'id': 'unknown', 'quantity': null});
    expect(unknown.quantity, isNull);
  });
  test(
    'single opaque SKU without configurable options resolves unambiguously',
    () {
      const sku = OtcommerceSku(
        id: 'only',
        priceCny: 12,
        quantity: null,
        optionLabels: [],
      );
      expect(resolveOtcommerceSku([sku], {})?.id, 'only');
      expect(resolveOtcommerceSku([sku, sku], {}), isNull);
      expect(resolveOtcommerceSku([sku], {'unknown': 'value'}), isNull);
    },
  );
}
