import 'dart:collection';

import 'otcommerce_product.dart';

/// Bounds one run of automatic text-search reads. Editing the query or
/// reaching a new visible product ends the run. A cursor restart counts
/// towards the same limit, unlike a new action by the customer.
class OtcommerceSearchWindow {
  OtcommerceSearchWindow({Stopwatch? clock}) : _clock = clock ?? Stopwatch();

  static const _budget = Duration(seconds: 45);
  static const _maxContinuations = 12;
  final Stopwatch _clock;
  int _continuations = 0;

  bool get canContinue =>
      !_clock.isRunning ||
      (_clock.elapsed < _budget && _continuations < _maxContinuations);

  Duration startRead({required bool automatic}) {
    if (!automatic || !_clock.isRunning) {
      _clock
        ..reset()
        ..start();
      _continuations = 0;
    }
    if (automatic) _continuations++;
    return _budget - _clock.elapsed;
  }

  void finish() => _clock.stop();
}

/// One server-ordered result set. Start a new instance for a new query.
/// A later occurrence updates the product in its original position.
class OtcommerceProductPages {
  final _positions = <String, int>{};
  final _items = <OtcommerceProduct>[];
  late final items = UnmodifiableListView(_items);
  List<OtcommerceSearchCategory> _suggestions = const [];
  List<OtcommerceSearchCategory> get suggestions => _suggestions;

  void addSearchPage(
    OtcommerceSearchPage page, {
    List<OtcommerceMarketplace> markets = OtcommerceMarketplace.values,
  }) {
    // Omission keeps the previous suggestions. An explicit empty list
    // withdraws a category when all its matching products have expired.
    if (page.updatesCategorySuggestions) {
      _suggestions = page.categorySuggestions;
    }
    addPage([
      for (final item in page.items)
        if (markets.contains(item.provider)) item,
    ]);
  }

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
