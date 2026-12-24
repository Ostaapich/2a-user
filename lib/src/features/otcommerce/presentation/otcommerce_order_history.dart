part of 'otcommerce_orders_screen.dart';

typedef _HistoryScope = ({String identity, int codeId, bool post});

// The list and the wide detail pane can be mounted at the same time.
// Release the pages when the last history view for this owner goes away.
final _historyProvider = NotifierProvider.autoDispose
    .family<_HistoryController, _History, _HistoryScope>(
      _HistoryController.new,
    );

class _HistoryOrder {
  _HistoryOrder(this.data, {required this.postDelivery});
  final bool postDelivery;
  final Map<String, dynamic> data;

  // The RUB formatter is independent of the UI locale. Status and dates
  // still use the current locale when a ticket is built.
  late final amount = _amount(data['totalRub'], '₽');

  // Keep the immutable widget, not a BuildContext. Each mounted pane resolves
  // its own theme, locale and navigation when the builder runs.
  late final ticket = Builder(
    key: ValueKey('store-order-${data['id']}'),
    builder: (context) => _orderTicket(
      context,
      data,
      total: amount,
      onTap: () {
        final path =
            '/shop/orders/${data['id']}${postDelivery ? '?delivery=post' : ''}';
        if (context.canPop() &&
            GoRouterState.of(context).uri.path.startsWith('/shop/orders/')) {
          context.pushReplacement(path);
        } else {
          context.push(path);
        }
      },
    ),
  );
}

class _History {
  const _History({
    this.orders = const [],
    this.nextPage = 1,
    this.loading = false,
    this.error,
  });

  final List<_HistoryOrder> orders;
  final int? nextPage;
  final bool loading;
  final Object? error;
}

class _HistoryController extends Notifier<_History> {
  _HistoryController(this.scope);
  final _HistoryScope scope;
  final _positions = <Object?, int>{};

  @override
  _History build() => const _History();

  // Only update an existing ticket, never insert an order outside its page.
  void updateTicket(Map<String, dynamic> order) {
    final index = _positions[order['id']];
    if (index == null) return;
    final ticket = state.orders[index].data;
    if (ticket['status'] == order['status'] &&
        ticket['totalRub'] == order['totalRub']) {
      return;
    }
    final orders = state.orders.toList();
    orders[index] = _HistoryOrder({
      ...ticket,
      'status': order['status'],
      'totalRub': order['totalRub'],
    }, postDelivery: scope.post);
    state = _History(
      orders: orders,
      nextPage: state.nextPage,
      loading: state.loading,
      error: state.error,
    );
  }

  Future<void> load({bool reset = false, bool initial = false}) async {
    final previous = state;
    if (previous.loading || (!reset && previous.error != null)) return;
    final page = reset ? 1 : previous.nextPage;
    if (page == null || (initial && page != 1)) return;
    final identity = ref.read(otcommerceIdentityProvider);
    if (identity == null) return;
    final owner = (identity: scope.identity, codeId: scope.codeId);
    bool current() =>
        ref.mounted &&
        ref.read(otcommerceIdentityProvider) == identity &&
        ref.read(otcommerceCartScopeProvider) == owner;

    state = _History(
      orders: previous.orders,
      nextPage: previous.nextPage,
      loading: true,
    );
    try {
      final data = await ref
          .read(otcommerceOrdersApiProvider)
          .list(scope.codeId, page: page, postDelivery: scope.post);
      if (!current()) return;
      // Validate the full page before changing the deduplication index.
      final rows = (data['items'] as List)
          .map(otcommerceMap)
          .toList(growable: false);
      if (reset) _positions.clear();
      final orders = <_HistoryOrder>[if (!reset) ...state.orders];
      for (final row in rows) {
        final id = row['id'];
        if (_positions.containsKey(id)) continue;
        _positions[id] = orders.length;
        orders.add(_HistoryOrder(row, postDelivery: scope.post));
      }
      state = _History(
        orders: orders,
        nextPage: data['hasMore'] == true ? page + 1 : null,
      );
    } catch (error) {
      if (!current()) return;
      state = _History(
        orders: state.orders,
        nextPage: previous.nextPage,
        error: error,
      );
    }
  }
}

Widget _orderTicket(
  BuildContext context,
  Map<String, dynamic> order, {
  bool paid = false,
  String? total,
  VoidCallback? onTap,
}) {
  final status = paid ? 'paid' : order['status'];
  final amount = total ?? _amount(order['totalRub'], '₽');
  final design = CargoDesign(context);
  final color = design.statusInk(switch (status) {
    'awaiting_payment' => 'return_requested',
    'order_review' || 'payment_review' => 'shipped',
    'paid' => 'delivered',
    'cancelled' => 'returned',
    _ => 'pending',
  });
  final date = DateTime.tryParse(
    order['createdAt']?.toString() ?? '',
  )?.toLocal();
  final formattedDate = date == null
      ? '—'
      : MaterialLocalizations.of(context).formatCompactDate(date);
  return Padding(
    padding: const EdgeInsets.only(bottom: 9),
    child: StoreTicket(
      onTap: onTap,
      top: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
        child: Row(
          children: [
            Expanded(
              child: Text(
                order['number']?.toString() ?? '—',
                style: design.text(18, FontWeight.w900),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '• ${_status(context, status)}',
                textAlign: TextAlign.end,
                style: design.text(12, FontWeight.w800, color: color),
              ),
            ),
          ],
        ),
      ),
      bottom: Padding(
        padding: const EdgeInsets.fromLTRB(12, 7, 12, 12),
        child: Row(
          children: [
            Expanded(
              child: Text(
                formattedDate,
                style: design.text(
                  13,
                  FontWeight.w600,
                  color: design.secondary,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              flex: 2,
              child: Text(
                amount,
                style: design.text(23, FontWeight.w900),
                textAlign: TextAlign.right,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
