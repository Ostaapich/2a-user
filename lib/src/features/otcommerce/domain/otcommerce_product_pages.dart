import 'dart:collection';

import 'otcommerce_product.dart';

/// One server-ordered result set. Start a new instance for a new query.
/// A later occurrence updates the product in its original position.
class OtcommerceProductPages {
  final _positions = <String, int>{};
  final _items = <OtcommerceProduct>[];
  late final items = UnmodifiableListView(_items);

  void addPage(List<OtcommerceProduct> page) {
    for (final product in page) {
      final id = product.identity;
      final index = _positions[id];
      if (index == null) {
        _positions[id] = _items.length;
        _items.add(product);
      } else {
        _items[index] = product;
      }
    }
  }
}
