import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/otcommerce_product.dart';
import '../domain/otcommerce_store.dart';
import 'otcommerce_store_api.dart';

final otcommerceCartMutationsProvider = Provider(OtcommerceCartMutations.new);

/// Cart writes replace quantities and advance revisions. A lost acknowledgement
/// must not trigger another write, even if the caller has already left the page.
class OtcommerceCartMutations {
  OtcommerceCartMutations(this._ref);
  final Ref _ref;
  final _pending = <Record, Future<void>>{};

  Future<void> add(OtcommerceProduct product, String? sku, int quantity) =>
      _write(
        (product.identity, sku, quantity),
        (api, code) => api.add(code, product, sku, quantity),
        (rows) =>
            rows.any((row) => row.confirmsAddition(product, sku, quantity)),
      );

  Future<void> change(
    OtcommerceCartLine line, {
    int? quantity,
    bool? selected,
    bool remove = false,
  }) => _write(
    (line.id, line.revision, quantity, selected, remove),
    (api, code) => remove
        ? api.remove(code, line)
        : api.update(code, line, quantity: quantity, selected: selected),
    (rows) => remove
        ? !rows.any((row) => row.id == line.id)
        : rows.any((row) => row.confirmsChange(line, quantity, selected)),
    waitForRevision: true,
  );

  Future<void> _write(
    Record change,
    Future<void> Function(OtcommerceStoreApi api, int code) write,
    bool Function(List<OtcommerceCartLine> rows) matches, {
    bool waitForRevision = false,
  }) async {
    final scope = _ref.read(otcommerceCartScopeProvider);
    if (scope == null) return;
    final api = _ref.read(otcommerceStoreApiProvider);
    bool current() =>
        _ref.mounted &&
        scope == _ref.read(otcommerceCartScopeProvider) &&
        identical(api, _ref.read(otcommerceStoreApiProvider));
    final key = (scope, api, change);
    await _pending.putIfAbsent(
      key,
      () =>
          _confirm(
            () => write(api, scope.codeId),
            matches,
            current,
            waitForRevision,
          ).whenComplete(() {
            _pending.remove(key);
          }),
    );
  }

  Future<void> _confirm(
    Future<void> Function() write,
    bool Function(List<OtcommerceCartLine> rows) matches,
    bool Function() current,
    bool waitForRevision,
  ) async {
    var uncertain = false;
    try {
      await write();
    } catch (error) {
      if (!current()) return;
      if (!otcommerceWriteUncertain(error)) {
        if (waitForRevision) _ref.invalidate(otcommerceCartProvider);
        rethrow;
      }
      uncertain = true;
    }
    if (!current()) return;
    _ref.invalidate(otcommerceCartProvider);
    if (!uncertain && !waitForRevision) return;

    // The same GET refreshes the badge and keeps the row busy until the
    // server revision is available. Never consult another owner's cart.
    final List<OtcommerceCartLine> rows;
    try {
      rows = await _ref.read(otcommerceCartProvider.future);
    } catch (_) {
      if (!current()) return;
      throw OtcommerceCartRefreshFailed(unknownWrite: uncertain);
    }
    if (current() && uncertain && !matches(rows)) {
      throw const OtcommerceCartRefreshFailed(unknownWrite: true);
    }
  }
}

class OtcommerceCartRefreshFailed implements Exception {
  const OtcommerceCartRefreshFailed({required this.unknownWrite});
  final bool unknownWrite;
}
