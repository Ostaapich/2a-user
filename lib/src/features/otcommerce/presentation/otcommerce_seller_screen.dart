import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/ui/app_layout.dart';
import '../../../core/utils/error_utils.dart';
import '../../../core/utils/locale_text.dart';
import '../data/otcommerce_catalog.dart';
import '../data/otcommerce_product_content_api.dart';
import '../data/otcommerce_store_api.dart';
import '../domain/otcommerce_product.dart';
import 'otcommerce_store_widgets.dart';

class OtcommerceSellerScreen extends ConsumerWidget {
  const OtcommerceSellerScreen({
    super.key,
    required this.provider,
    required this.itemId,
    this.preview,
  });
  final OtcommerceMarketplace provider;
  final String itemId;
  final OtcommerceProduct? preview;
  @override
  Widget build(BuildContext context, WidgetRef ref) => _SellerBody(
    key: ValueKey(
      '${ref.watch(otcommerceIdentityProvider)}:${provider.code}:$itemId',
    ),
    provider: provider,
    itemId: itemId,
    preview: preview,
  );
}

class _SellerBody extends ConsumerStatefulWidget {
  const _SellerBody({
    super.key,
    required this.provider,
    required this.itemId,
    this.preview,
  });
  final OtcommerceMarketplace provider;
  final String itemId;
  final OtcommerceProduct? preview;
  @override
  ConsumerState<_SellerBody> createState() => _SellerBodyState();
}

class _SellerBodyState extends ConsumerState<_SellerBody> {
  final _scroll = ScrollController();
  final _items = <OtcommerceProduct>[];
  final _favoriteBusy = <String>{};
  bool _loading = false, _hasMore = true;
  int _page = 0;
  Object? _error;
  @override
  void initState() {
    super.initState();
    _scroll.addListener(_nearEnd);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _load();
    });
  }

  void _nearEnd() {
    if (_scroll.hasClients &&
        _scroll.position.extentAfter < 500 &&
        !_loading &&
        _hasMore &&
        _error == null) {
      _load();
    }
  }

  Future<void> _load({bool refresh = false}) async {
    if (_loading || (!_hasMore && !refresh)) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await ref
          .read(otcommerceCatalogProvider)
          .discovery(
            provider: widget.provider,
            itemId: widget.itemId,
            kind: 'seller',
            page: _page + 1,
            language: isZh(context) ? 'zh' : 'ru',
            forceRefresh: refresh,
          );
      if (!mounted) return;
      setState(() {
        final ids = _items.map((p) => p.identity).toSet();
        final previous = _items.length;
        _items.addAll(result.items.where((p) => ids.add(p.identity)));
        _page++;
        _hasMore = result.hasMore && _items.length > previous;
        _loading = false;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _nearEnd();
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error;
      });
    }
  }

  Future<void> _favorite(OtcommerceProduct product, bool selected) async {
    setState(() => _favoriteBusy.add(product.identity));
    try {
      await ref.read(otcommerceStoreApiProvider).favorite(product, !selected);
      if (!mounted) return;
      ref.invalidate(otcommerceFavoritesProvider);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(ErrorUtils.getErrorInfo(error).getMessage(context)),
        ),
      );
    } finally {
      if (mounted) setState(() => _favoriteBusy.remove(product.identity));
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final request = (
      provider: widget.provider,
      itemId: widget.itemId,
      language: isZh(context) ? 'zh' : 'ru',
    );
    final overview = ref
        .watch(otcommerceProductOverviewProvider(request))
        .asData
        ?.value;
    final favoriteState = ref.watch(otcommerceFavoritesProvider);
    final favorites = favoriteState.isLoading
        ? <String>{}
        : favoriteState.asData?.value.map((p) => p.identity).toSet() ??
              <String>{};
    return LayoutBuilder(
      builder: (context, constraints) {
        Widget block(Widget child) => SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          sliver: SliverToBoxAdapter(child: child),
        );
        return CustomScrollView(
          controller: _scroll,
          cacheExtent: 160,
          slivers: [
            const SliverToBoxAdapter(child: SizedBox(height: 12)),
            block(
              Row(
                children: [
                  IconButton(
                    tooltip: tr(context, ru: 'Назад', zh: '返回'),
                    onPressed: () =>
                        context.canPop() ? context.pop() : context.go('/shop'),
                    icon: const Icon(Icons.arrow_back_rounded),
                  ),
                  Expanded(
                    child: Text(
                      overview?.vendor?.shopName.isNotEmpty == true
                          ? overview!.vendor!.shopName
                          : overview?.vendor?.name ??
                                widget.preview?.vendorName ??
                                tr(context, ru: 'Магазин продавца', zh: '商家店铺'),
                      maxLines: 2,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            block(
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: Text(
                  tr(context, ru: 'Товары продавца', zh: '商家商品'),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              sliver: SliverGrid(
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: constraints.maxWidth < 360
                      ? 1
                      : (constraints.maxWidth / 190).floor().clamp(2, 5),
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  mainAxisExtent: constraints.maxWidth < 360 ? 350 : 305,
                ),
                delegate: SliverChildBuilderDelegate((context, index) {
                  final item = _items[index];
                  return OtcommerceProductCard(
                    product: item,
                    favorite: favorites.contains(item.identity),
                    onOpen: () => context.pushNamed(
                      'otcommerce-product',
                      pathParameters: {
                        'provider': item.provider.code,
                        'itemId': item.id,
                      },
                      extra: item,
                    ),
                    onFavorite: () {
                      if (!_favoriteBusy.contains(item.identity)) {
                        _favorite(item, favorites.contains(item.identity));
                      }
                    },
                  );
                }, childCount: _items.length),
              ),
            ),
            if (_loading)
              block(
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()),
                ),
              ),
            if (_error != null)
              block(
                OtcommerceStoreNotice(
                  title: tr(
                    context,
                    ru: 'Товары продавца временно недоступны',
                    zh: '商家商品暂时不可用',
                  ),
                  message: ErrorUtils.getErrorInfo(_error).getMessage(context),
                  onRetry: () => _load(refresh: true),
                ),
              ),
            if (!_loading && _error == null && _items.isEmpty)
              block(
                OtcommerceStoreNotice(
                  title: tr(context, ru: 'Товаров пока нет', zh: '暂无商品'),
                  message: tr(
                    context,
                    ru: 'Поставщик не передал другие товары этого продавца.',
                    zh: '供应商尚未提供此商家的其他商品。',
                  ),
                ),
              ),
            SliverToBoxAdapter(
              child: SizedBox(
                height:
                    MediaQuery.paddingOf(context).bottom +
                    68 * AppLayout.compactScale(context) +
                    AppLayout.bottomBarBottomMarginFor(context) +
                    24,
              ),
            ),
          ],
        );
      },
    );
  }
}
