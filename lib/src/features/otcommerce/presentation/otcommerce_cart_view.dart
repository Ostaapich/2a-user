import 'otcommerce_order_error.dart';
import '../data/otcommerce_orders_api.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../clients/presentation/client_switcher_sheet.dart';
import '../../../core/ui/app_colors.dart';
import '../../../core/ui/blurred_modal_bottom_sheet.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/utils/error_utils.dart';
import '../../../core/utils/locale_text.dart';
import '../data/otcommerce_store_api.dart';
import '../domain/otcommerce_product.dart';
import '../domain/otcommerce_store.dart';
import 'otcommerce_product_media.dart';
import 'otcommerce_quantity_editor.dart';
import 'otcommerce_pricing_scope.dart';
import '../domain/otcommerce_pricing.dart';
import 'otcommerce_store_widgets.dart';

class OtcommerceCartView extends ConsumerStatefulWidget {
  const OtcommerceCartView({super.key, this.showTitle = true});
  final bool showTitle;
  @override
  ConsumerState<OtcommerceCartView> createState() => _OtcommerceCartViewState();
}

class _OtcommerceCartViewState extends ConsumerState<OtcommerceCartView> {
  final Set<String> _busy = {};
  bool _confirmingRemoval = false;
  Future<void> _change(
    OtcommerceCartLine line, {
    int? quantity,
    bool? selected,
    bool remove = false,
  }) async {
    final scope = ref.read(otcommerceCartScopeProvider);
    if (scope == null || _busy.contains(line.id)) return;
    setState(() => _busy.add(line.id));
    try {
      final api = ref.read(otcommerceStoreApiProvider);
      if (remove) {
        await api.remove(scope.codeId, line);
      } else {
        await api.update(
          scope.codeId,
          line,
          quantity: quantity,
          selected: selected,
        );
      }
      if (!mounted) return;
      if (scope != ref.read(otcommerceCartScopeProvider)) return;
      ref.invalidate(otcommerceCartProvider);
      // Keep this row disabled until its fresh revision is available.
      await ref.read(otcommerceCartProvider.future);
      if (!mounted) return;
    } catch (error) {
      if (!mounted) return;
      if (scope != ref.read(otcommerceCartScopeProvider)) return;
      ref.invalidate(otcommerceCartProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(ErrorUtils.getErrorInfo(error).getMessage(context)),
        ),
      );
    } finally {
      if (mounted) setState(() => _busy.remove(line.id));
    }
  }

  void _openProduct(OtcommerceProduct product) => context.pushNamed(
    'otcommerce-product',
    pathParameters: {'provider': product.provider.code, 'itemId': product.id},
    extra: product,
  );

  int? _stock(OtcommerceCartLine line) =>
      line.configurationId == null ? line.product.quantity : line.sku?.quantity;

  Future<void> _editQuantity(OtcommerceCartLine line) async {
    final scope = ref.read(otcommerceCartScopeProvider);
    final quantity = await showOtcommerceQuantityEditor(
      context,
      quantity: line.quantity,
      minimum: line.product.minOrderQuantity ?? 1,
      step: line.product.orderQuantityStep ?? 1,
      maximum: _stock(line),
    );
    if (!mounted) return;
    if (quantity != null &&
        quantity != line.quantity &&
        scope == ref.read(otcommerceCartScopeProvider)) {
      await _change(line, quantity: quantity);
      if (!mounted) return;
    }
  }

  Future<void> _confirmRemove(OtcommerceCartLine line) async {
    final scope = ref.read(otcommerceCartScopeProvider);
    if (scope == null || _confirmingRemoval || _busy.contains(line.id)) return;
    final design = CargoDesign(context);
    _confirmingRemoval = true;
    bool? confirmed;
    try {
      confirmed = await showBlurredModalBottomSheet<bool>(
        context: context,
        useRootNavigator: true,
        isScrollControlled: true,
        backgroundColor: design.surface,
        barrierColor: const Color(0x5914110F),
        backdropBlurSigma: 6,
        mobileBorderRadius: const BorderRadius.vertical(
          top: Radius.circular(29),
        ),
        builder: (_) => _RemoveCartItemSheet(
          productLabel: [
            line.product.title,
            if (line.variantLabel.isNotEmpty) line.variantLabel,
          ].join(' · '),
        ),
      );
    } finally {
      _confirmingRemoval = false;
    }
    if (!mounted) return;
    if (confirmed == true && scope == ref.read(otcommerceCartScopeProvider)) {
      await _change(line, remove: true);
      if (!mounted) return;
    }
  }

  @override
  Widget build(BuildContext context) {
    final scope = ref.watch(otcommerceCartScopeProvider);
    if (scope == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          OtcommerceStoreNotice(
            title: tr(context, ru: 'Выберите код клиента', zh: '选择客户代码'),
            message: tr(
              context,
              ru: 'Корзина сохраняется отдельно для каждого кода.',
              zh: '购物车按客户代码分别保存。',
            ),
          ),
          OutlinedButton.icon(
            key: const ValueKey('cart-select-client'),
            onPressed: () => showBlurredModalBottomSheet<void>(
              context: context,
              backgroundColor: Colors.transparent,
              barrierColor: Colors.black.withValues(alpha: .22),
              useSafeArea: true,
              isScrollControlled: true,
              builder: (_) => const ClientSwitcherSheet(),
            ),
            icon: const Icon(Icons.person_outline_rounded),
            label: Text(tr(context, ru: 'Выбрать код клиента', zh: '选择客户代码')),
          ),
        ],
      );
    }
    final cart = ref.watch(otcommerceCartProvider);
    final content = cart.when(
      skipLoadingOnRefresh: true,
      skipLoadingOnReload: false,
      loading: () => const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: CircularProgressIndicator(),
        ),
      ),
      error: (error, _) => OtcommerceStoreNotice(
        title: tr(context, ru: 'Не удалось загрузить корзину', zh: '购物车加载失败'),
        message: ErrorUtils.getErrorInfo(error).getMessage(context),
        onRetry: () => ref.invalidate(otcommerceCartProvider),
      ),
      data: (lines) {
        if (lines.isEmpty) {
          return OtcommerceStoreNotice(
            icon: Icons.shopping_bag_outlined,
            title: tr(context, ru: 'В корзине пока пусто', zh: '购物车为空'),
            message: tr(
              context,
              ru: 'Выберите товары в каталоге и добавьте нужные варианты.',
              zh: '请在商品详情中选择规格并加入购物车。',
            ),
          );
        }
        final selected = lines.where((line) => line.selected).toList();
        final pricing = OtcommercePricingScope.of(context);
        final preview = _cartPreview(
          selected,
          pricing,
          OtcommercePricingScope.policyKnown(context),
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.showTitle) ...[
              Text(
                tr(
                  context,
                  ru: 'Корзина · ${lines.length}',
                  zh: '购物车 · ${lines.length}',
                ),
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: context.appForeground(const Color(0xFF202024)),
                ),
              ),
              const SizedBox(height: 14),
            ],
            for (final provider in OtcommerceMarketplace.values)
              if (lines.any((line) => line.product.provider == provider)) ...[
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    provider.label,
                    style: TextStyle(
                      color: context.appForeground(const Color(0xFF202024)),
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                ...lines
                    .where((line) => line.product.provider == provider)
                    .map(
                      (line) => Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: context.appSurface(Colors.white),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Column(
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Checkbox(
                                  value: line.selected,
                                  onChanged: _busy.contains(line.id)
                                      ? null
                                      : (v) => _change(line, selected: v),
                                ),
                                InkWell(
                                  key: ValueKey(
                                    'cart-product-image-${line.id}',
                                  ),
                                  onTap: () => _openProduct(line.product),
                                  borderRadius: BorderRadius.circular(14),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(14),
                                    child: SizedBox(
                                      width: 72,
                                      height: 88,
                                      child: OtcommerceProductImage(
                                        url: line.product.imageUrls.firstOrNull,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      InkWell(
                                        key: ValueKey(
                                          'cart-product-title-${line.id}',
                                        ),
                                        onTap: () => _openProduct(line.product),
                                        child: Text(
                                          line.product.title,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 14,
                                            height: 1.25,
                                            fontWeight: FontWeight.w500,
                                            color: context.appForeground(
                                              const Color(0xFF202024),
                                            ),
                                          ),
                                        ),
                                      ),
                                      if (line.variantLabel.isNotEmpty)
                                        Text(
                                          line.variantLabel,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: context.appSecondaryInk,
                                          ),
                                        ),
                                      const SizedBox(height: 6),
                                      Text(
                                        otcommercePrice(
                                          context,
                                          _effectiveCartPrice(line),
                                        ),
                                        style: TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w700,
                                          color: context.appForeground(
                                            const Color(0xFF202024),
                                          ),
                                        ),
                                      ),
                                      if (line.selected) ...[
                                        const SizedBox(height: 4),
                                        Text(
                                          tr(
                                            context,
                                            ru: 'Комиссия: ${_previewMoney(context, preview.lines[line.id]?.commissionRub)}',
                                            zh: '服务费：${_previewMoney(context, preview.lines[line.id]?.commissionRub)}',
                                          ),
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: context.appSecondaryInk,
                                          ),
                                        ),
                                        Text(
                                          tr(
                                            context,
                                            ru: 'За ${line.quantity} шт.: ${_previewMoney(context, preview.lines[line.id]?.totalRub)}',
                                            zh: '${line.quantity} 件：${_previewMoney(context, preview.lines[line.id]?.totalRub)}',
                                          ),
                                          style: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                IconButton(
                                  tooltip: tr(context, ru: 'Удалить', zh: '删除'),
                                  onPressed: _busy.contains(line.id)
                                      ? null
                                      : () => _confirmRemove(line),
                                  icon: const Icon(
                                    Icons.delete_outline_rounded,
                                    size: 20,
                                  ),
                                ),
                                const Spacer(),
                                IconButton(
                                  tooltip: tr(
                                    context,
                                    ru: 'Уменьшить',
                                    zh: '减少',
                                  ),
                                  onPressed:
                                      _busy.contains(line.id) ||
                                          line.quantity <=
                                              (line.product.minOrderQuantity ??
                                                  1)
                                      ? null
                                      : () => _change(
                                          line,
                                          quantity:
                                              line.quantity -
                                              (line.product.orderQuantityStep ??
                                                  1),
                                        ),
                                  icon: const Icon(Icons.remove_rounded),
                                ),
                                TextButton(
                                  key: ValueKey('cart-quantity-${line.id}'),
                                  onPressed: _busy.contains(line.id)
                                      ? null
                                      : () => _editQuantity(line),
                                  style: TextButton.styleFrom(
                                    minimumSize: const Size(44, 44),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                    ),
                                  ),
                                  child: Text(
                                    '${line.quantity}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                IconButton(
                                  tooltip: tr(
                                    context,
                                    ru: 'Увеличить',
                                    zh: '增加',
                                  ),
                                  onPressed:
                                      _busy.contains(line.id) ||
                                          line.quantity +
                                                  (line
                                                          .product
                                                          .orderQuantityStep ??
                                                      1) >
                                              (_stock(line) ?? 1000000).clamp(
                                                0,
                                                1000000,
                                              )
                                      ? null
                                      : () => _change(
                                          line,
                                          quantity:
                                              line.quantity +
                                              (line.product.orderQuantityStep ??
                                                  1),
                                        ),
                                  icon: const Icon(Icons.add_rounded),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                const SizedBox(height: 6),
              ],
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: context.appSurface(Colors.white),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    tr(
                      context,
                      ru: 'Выбрано: ${selected.length}',
                      zh: '已选：${selected.length}',
                    ),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  _MoneyLine(
                    label: tr(context, ru: 'Товары', zh: '商品'),
                    value: _previewMoney(context, preview.subtotal),
                  ),
                  _MoneyLine(
                    label: tr(context, ru: 'Комиссия', zh: '服务费'),
                    value: _previewMoney(context, preview.fee),
                  ),
                  _MoneyLine(
                    key: const ValueKey('cart-preview-total'),
                    label: tr(context, ru: 'Итого', zh: '合计'),
                    value: _previewMoney(context, preview.total),
                    emphasis: true,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    tr(context, ru: 'Доставка не включена.', zh: '不含运费。'),
                    style: TextStyle(
                      fontSize: 12,
                      color: context.appSecondaryInk,
                    ),
                  ),
                  const SizedBox(height: 14),
                  FilledButton(
                    onPressed:
                        selected.isEmpty || _busy.isNotEmpty || cart.isLoading
                        ? null
                        : () => showBlurredModalBottomSheet(
                            context: context,
                            isScrollControlled: true,
                            builder: (_) => const OtcommerceCheckoutReview(),
                          ),
                    child: Text(tr(context, ru: 'Оформить заказ', zh: '提交订单')),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
    final pending = ref
        .watch(otcommercePendingOrdersProvider(scope))
        .asData
        ?.value;
    if (pending == null || !pending.pending && pending.confirmed.isEmpty) {
      return content;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (pending.pending)
          OtcommerceStoreNotice(
            title: tr(context, ru: 'Проверяем статус заказа', zh: '正在确认订单状态'),
            message: tr(
              context,
              ru: 'Ответ не получен. Проверьте, появился ли заказ.',
              zh: '尚未收到结果，请查询订单是否已生成。',
            ),
            onRetry: () => ref.invalidate(otcommercePendingOrdersProvider),
          ),
        for (final order in pending.confirmed.entries)
          OutlinedButton.icon(
            key: ValueKey('otcommerce-recovered-order-${order.value}'),
            onPressed: () async {
              await ref
                  .read(otcommerceOrdersApiProvider)
                  .acknowledgePending(order.key);
              if (!context.mounted ||
                  scope != ref.read(otcommerceCartScopeProvider)) {
                return;
              }
              ref.invalidate(otcommercePendingOrdersProvider);
              context.push('/shop/orders/${order.value}');
            },
            icon: const Icon(Icons.receipt_long_outlined),
            label: Text(
              tr(context, ru: 'Открыть оформленный заказ', zh: '查看已提交的订单'),
            ),
          ),
        content,
      ],
    );
  }
}

class _RemoveCartItemSheet extends StatelessWidget {
  const _RemoveCartItemSheet({required this.productLabel});

  final String productLabel;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final danger = design.dangerInk;
    final actionStyle = design
        .outline(radius: 12, height: 48)
        .copyWith(
          textStyle: WidgetStatePropertyAll(
            design.text(14, FontWeight.w800, lineHeight: 18),
          ),
        );
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 22),
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            const CargoSheetHandle(bottom: 0),
            Text(
              tr(context, ru: 'Убрать товар из корзины?', zh: '从购物车移除商品？'),
              style: design.text(24, FontWeight.w800, lineHeight: 29),
            ),
            Text(
              productLabel,
              style: design.text(
                14,
                FontWeight.w600,
                color: design.secondary,
                lineHeight: 19,
              ),
            ),
            Row(
              spacing: 8,
              children: [
                Expanded(
                  child: OutlinedButton(
                    style: actionStyle,
                    onPressed: () => Navigator.pop(context, false),
                    child: Text(
                      tr(context, ru: 'Отмена', zh: '取消'),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
                Expanded(
                  child: OutlinedButton(
                    style: actionStyle.copyWith(
                      backgroundColor: WidgetStatePropertyAll(
                        design.dangerFill,
                      ),
                      foregroundColor: WidgetStatePropertyAll(danger),
                      side: WidgetStatePropertyAll(BorderSide(color: danger)),
                    ),
                    onPressed: () => Navigator.pop(context, true),
                    child: Text(
                      tr(context, ru: 'Убрать', zh: '移除'),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class OtcommerceCheckoutReview extends ConsumerStatefulWidget {
  const OtcommerceCheckoutReview({super.key});
  @override
  ConsumerState<OtcommerceCheckoutReview> createState() =>
      _OtcommerceCheckoutReviewState();
}

class _OtcommerceCheckoutReviewState
    extends ConsumerState<OtcommerceCheckoutReview> {
  Map<String, dynamic>? _quote;
  Object? _error;
  bool _submitting = false;
  List<Map<String, dynamic>>? _pendingRevision;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _load();
    });
  }

  Future<void> _load() async {
    setState(() {
      _error = null;
      _quote = null;
    });
    final scope = ref.read(otcommerceCartScopeProvider);
    if (scope == null) return;
    try {
      final q = await ref.read(otcommerceStoreApiProvider).quote(scope.codeId);
      if (!mounted) return;
      if (scope != ref.read(otcommerceCartScopeProvider)) return;
      setState(() => _quote = q);
      ref.invalidate(otcommerceCartProvider);
    } catch (error) {
      if (!mounted) return;
      if (scope != ref.read(otcommerceCartScopeProvider)) return;
      setState(() => _error = error);
    }
  }

  Future<void> _submitOrder() async {
    if (_submitting) return;
    final scope = ref.read(otcommerceCartScopeProvider);
    final token = _quote?['quoteToken'];
    final selected = ref
        .read(otcommerceCartProvider)
        .asData
        ?.value
        .where((line) => line.selected)
        .toList();
    if (scope == null || token is! String) return;
    final revision =
        _pendingRevision ??
        [
          for (final line in selected ?? const <OtcommerceCartLine>[])
            {
              'id': line.id,
              'revision': line.revision,
              'quantity': line.quantity,
            },
        ];
    if (revision.isEmpty) return;
    setState(() {
      _submitting = true;
      _error = null;
    });
    bool isCurrent() =>
        mounted && scope == ref.read(otcommerceCartScopeProvider);
    try {
      final order = await ref
          .read(otcommerceOrdersApiProvider)
          .submit(
            owner: scope.identity,
            codeId: scope.codeId,
            quoteToken: token,
            cartRevision: revision,
            isCurrent: isCurrent,
          );
      if (!isCurrent()) return;
      _openOrder(order['id'] as int);
    } catch (error) {
      if (!isCurrent()) return;
      if (OtcommerceOrdersApi.outcomeUnknown(error)) {
        setState(() => _pendingRevision = revision);
        await _checkSubmission();
      } else {
        setState(() {
          _error = error;
          if (OtcommerceOrdersApi.requiresNewQuote(error)) {
            _quote = null;
            _pendingRevision = null;
          }
        });
      }
    } finally {
      if (isCurrent()) setState(() => _submitting = false);
    }
  }

  Future<void> _checkSubmission() async {
    final scope = ref.read(otcommerceCartScopeProvider);
    final revision = _pendingRevision;
    if (scope == null || revision == null) return;
    final wasSubmitting = _submitting;
    if (!wasSubmitting) setState(() => _submitting = true);
    try {
      final result = await ref
          .read(otcommerceOrdersApiProvider)
          .checkPending(
            owner: scope.identity,
            codeId: scope.codeId,
            cartRevision: revision,
            isCurrent: () =>
                mounted && scope == ref.read(otcommerceCartScopeProvider),
          );
      if (!mounted || scope != ref.read(otcommerceCartScopeProvider)) return;
      ref.invalidate(otcommercePendingOrdersProvider);
      final saved = result.confirmed.entries.firstOrNull;
      if (saved == null) return;
      await ref.read(otcommerceOrdersApiProvider).acknowledgePending(saved.key);
      if (!mounted || scope != ref.read(otcommerceCartScopeProvider)) return;
      _openOrder(saved.value);
    } catch (_) {
      // The previously saved intention is still available for a later lookup.
    } finally {
      if (!wasSubmitting &&
          mounted &&
          scope == ref.read(otcommerceCartScopeProvider)) {
        setState(() => _submitting = false);
      }
    }
  }

  void _openOrder(int id) {
    ref.invalidate(otcommerceCartProvider);
    ref.invalidate(otcommercePendingOrdersProvider);
    final router = GoRouter.of(context);
    Navigator.of(context).pop();
    router.push('/shop/orders/$id');
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(otcommerceCartScopeProvider, (previous, next) {
      if (previous != next && mounted) Navigator.pop(context);
    });
    final groups = (_quote?['groups'] as List? ?? [])
        .cast<Map<String, dynamic>>();
    final issues = (_quote?['issues'] as List? ?? []);
    final cartReady =
        ref
            .watch(otcommerceCartProvider)
            .asData
            ?.value
            .any((line) => line.selected) ??
        false;
    return SafeArea(
      top: false,
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * .75,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      tr(context, ru: 'Оформление заказа', zh: '提交订单'),
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_quote == null && _error == null)
                        const Center(child: CircularProgressIndicator()),
                      if (_pendingRevision != null)
                        OtcommerceStoreNotice(
                          title: tr(
                            context,
                            ru: 'Проверяем статус заказа',
                            zh: '正在确认订单状态',
                          ),
                          message: tr(
                            context,
                            ru: 'Ответ не получен. Проверьте статус. Повтор отправит тот же запрос.',
                            zh: '尚未收到结果。请查询状态，重试会使用同一请求。',
                          ),
                          onRetry: _submitting ? null : _checkSubmission,
                        ),
                      if (_error != null)
                        OtcommerceStoreNotice(
                          title: tr(
                            context,
                            ru: _quote == null
                                ? 'Не удалось проверить товары'
                                : 'Не удалось оформить заказ',
                            zh: _quote == null ? '商品校验失败' : '订单提交失败',
                          ),
                          message: otcommerceOrderError(context, _error!),
                          onRetry: _load,
                        ),
                      for (final group in groups)
                        Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: context.appBackground(
                              const Color(0xFFF5F5F7),
                            ),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                OtcommerceMarketplace.parse(
                                  group['provider'],
                                ).label,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 8),
                              ...((group['items'] as List? ?? [])
                                      .cast<Map<String, dynamic>>())
                                  .map((value) {
                                    final line = OtcommerceCartLine.fromJson(
                                      value,
                                    );
                                    return Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 4,
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            '${line.product.title} × ${line.quantity}',
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                          const SizedBox(height: 3),
                                          Text(
                                            _serverMoney(
                                              context,
                                              value['pricing'] is Map
                                                  ? (value['pricing']
                                                        as Map)['totalRub']
                                                  : null,
                                            ),
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ],
                                      ),
                                    );
                                  }),
                              const SizedBox(height: 8),
                              _MoneyLine(
                                label: tr(context, ru: 'Товары', zh: '商品'),
                                value: _serverMoney(
                                  context,
                                  group['subtotalRub'],
                                ),
                              ),
                              _MoneyLine(
                                label: tr(context, ru: 'Комиссия', zh: '服务费'),
                                value: _serverMoney(
                                  context,
                                  group['commissionRub'],
                                ),
                              ),
                              _MoneyLine(
                                label: tr(context, ru: 'Итого', zh: '合计'),
                                value: _serverMoney(context, group['totalRub']),
                                emphasis: true,
                              ),
                            ],
                          ),
                        ),
                      if (_quote != null) ...[
                        _MoneyLine(
                          label: tr(context, ru: 'Товары', zh: '商品'),
                          value: _serverMoney(context, _quote!['subtotalRub']),
                        ),
                        _MoneyLine(
                          label: tr(context, ru: 'Комиссия', zh: '服务费'),
                          value: _serverMoney(
                            context,
                            _quote!['commissionRub'],
                          ),
                        ),
                        _MoneyLine(
                          key: const ValueKey('checkout-server-total'),
                          label: tr(context, ru: 'Итого', zh: '合计'),
                          value: _serverMoney(context, _quote!['totalRub']),
                          emphasis: true,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          tr(
                            context,
                            ru: 'Расчёт сервера. Доставка в сумму не входит.',
                            zh: '以上为服务器计算结果，不含运费。',
                          ),
                          style: TextStyle(
                            fontSize: 12,
                            color: context.appSecondaryInk,
                          ),
                        ),
                        const SizedBox(height: 12),
                        if (issues.any(
                          (issue) =>
                              issue is Map &&
                              issue['reason'] ==
                                  'tier_price_requires_confirmation',
                        ))
                          OtcommerceStoreNotice(
                            title: tr(context, ru: 'Оптовая цена', zh: '批发价格'),
                            message: tr(
                              context,
                              ru: 'Оптовую цену выбранного варианта нужно уточнить.',
                              zh: '所选规格的阶梯价格需要确认。',
                            ),
                          ),
                        OtcommerceStoreNotice(
                          title: tr(
                            context,
                            ru: issues.isEmpty
                                ? (_quote?['canSubmit'] == true
                                      ? 'Заказ готов к отправке'
                                      : 'Обновите проверку заказа')
                                : 'Нужно уточнить товары',
                            zh: issues.isEmpty ? '校验完成' : '商品需要确认',
                          ),
                          message: tr(
                            context,
                            ru: issues.isEmpty
                                ? (_quote?['canSubmit'] == true
                                      ? 'Заявка и счёт будут созданы после подтверждения. Доставка оплачивается отдельно.'
                                      : 'Оформление заказа пока недоступно. Повторите проверку.')
                                : 'У некоторых товаров изменились цена, наличие или варианты. Проверьте корзину перед заказом.',
                            zh: issues.isEmpty
                                ? '确认后将创建订单和付款账单，运费另付。'
                                : '部分商品的价格、库存或规格需要确认，请检查购物车。',
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              if (_quote?['canSubmit'] == true &&
                  _quote?['quoteToken'] is String)
                FilledButton(
                  key: const ValueKey('otcommerce-submit-order'),
                  onPressed:
                      _submitting || !cartReady && _pendingRevision == null
                      ? null
                      : _submitOrder,
                  child: Text(
                    tr(
                      context,
                      ru: _submitting
                          ? 'Проверяем…'
                          : _pendingRevision != null
                          ? 'Повторить отправку'
                          : 'Подтвердить заказ',
                      zh: _submitting
                          ? '处理中…'
                          : _pendingRevision != null
                          ? '重新提交'
                          : '确认订单',
                    ),
                  ),
                ),
              OutlinedButton(
                onPressed: _submitting ? null : () => Navigator.pop(context),
                child: Text(
                  tr(context, ru: 'Вернуться в корзину', zh: '返回购物车'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

typedef _LineRubQuote = ({
  BigInt baseRub,
  BigInt commissionRub,
  BigInt totalRub,
  int percent,
});
typedef _CartRubPreview = ({
  BigInt? subtotal,
  BigInt? fee,
  BigInt? total,
  Map<String, _LineRubQuote?> lines,
});

double? _effectiveCartPrice(OtcommerceCartLine line) {
  final product = line.product;
  // Show the saved SKU price in the cart preview. Checkout revalidates freshness.
  if (product.isSellAllowed == false || !product.configurationsAvailable) {
    return null;
  }
  final tiers =
      product.priceTiers
          .where((tier) => tier.minQuantity <= line.quantity)
          .toList()
        ..sort((a, b) => b.minQuantity.compareTo(a.minQuantity));
  final tier = tiers.firstOrNull;
  if (line.configurationId != null) {
    final sku = line.sku;
    if (sku == null || tier != null && tier.priceCny != sku.priceCny) {
      return null;
    }
    return sku.priceCny;
  }
  if (product.configuredItems.isNotEmpty) return null;
  return tier?.priceCny ?? product.priceCny;
}

_CartRubPreview _cartPreview(
  List<OtcommerceCartLine> selected,
  OtcommercePricingMetadata? pricing,
  bool policyKnown,
) {
  BigInt? subtotal;
  if (selected.isNotEmpty && pricing != null) {
    var sum = BigInt.zero;
    var known = true;
    for (final line in selected) {
      final base = pricing.baseRub(
        _effectiveCartPrice(line),
        quantity: line.quantity,
      );
      if (base == null) {
        known = false;
        break;
      }
      sum += base;
    }
    if (known) subtotal = sum;
  }
  final quotes = <String, _LineRubQuote?>{};
  for (final line in selected) {
    quotes[line.id] = policyKnown
        ? pricing?.quote(
            _effectiveCartPrice(line),
            quantity: line.quantity,
            orderSubtotalRub: subtotal,
          )
        : null;
  }
  BigInt? fee, total;
  if (subtotal != null && quotes.values.every((value) => value != null)) {
    final knownFee = quotes.values.fold<BigInt>(
      BigInt.zero,
      (sum, value) => sum + value!.commissionRub,
    );
    fee = knownFee;
    total = subtotal + knownFee;
  }
  return (subtotal: subtotal, fee: fee, total: total, lines: quotes);
}

String _previewMoney(BuildContext context, BigInt? amount) => amount == null
    ? tr(context, ru: 'Уточняется', zh: '待确认')
    : otcommerceRubles(amount);

/// These values are already RUB from the fresh server quote; never apply FX again.
String _serverMoney(BuildContext context, Object? amount) {
  final cents =
      amount is String && RegExp(r'^\d+(?:\.\d{1,2})?$').hasMatch(amount)
      ? otcommerceScaledAmount(amount, 2)
      : null;
  return _previewMoney(context, cents);
}

class _MoneyLine extends StatelessWidget {
  const _MoneyLine({
    super.key,
    required this.label,
    required this.value,
    this.emphasis = false,
  });
  final String label, value;
  final bool emphasis;
  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.symmetric(vertical: emphasis ? 9 : 4),
    child: Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontWeight: emphasis ? FontWeight.w700 : FontWeight.w400,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: TextStyle(
              fontSize: emphasis ? 22 : 14,
              fontWeight: emphasis ? FontWeight.w700 : FontWeight.w600,
              color: emphasis ? context.brandPrimary : null,
            ),
          ),
        ),
      ],
    ),
  );
}
