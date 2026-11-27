import 'package:twoalogisticcabineuser/src/core/ui/app_colors.dart';
import 'package:dio/dio.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/ui/app_refresh_indicator.dart';
import '../../../core/ui/app_layout.dart';
import '../../../core/ui/blurred_modal_bottom_sheet.dart';
import '../../../core/utils/error_utils.dart';
import '../../../core/utils/locale_text.dart';
import '../data/otcommerce_catalog.dart';
import '../data/otcommerce_store_api.dart';
import '../data/otcommerce_store_navigation.dart';
import '../domain/otcommerce_product.dart';
import '../domain/otcommerce_store.dart';
import 'otcommerce_catalog_header.dart';
import 'otcommerce_image_search_dialog.dart';
import 'otcommerce_store_widgets.dart';
import 'otcommerce_cart_view.dart';
import 'otcommerce_price_filter.dart';
import 'otcommerce_category_sheet.dart';

class OtcommerceShopScreen extends ConsumerWidget {
  const OtcommerceShopScreen({super.key, this.section});
  final OtcommerceStoreTab? section;
  @override
  Widget build(BuildContext context, WidgetRef ref) => _StoreBody(
    key: ValueKey((ref.watch(otcommerceIdentityProvider), section)),
    section: section,
  );
}

class _StoreBody extends ConsumerStatefulWidget {
  const _StoreBody({super.key, this.section});
  final OtcommerceStoreTab? section;
  @override
  ConsumerState<_StoreBody> createState() => _StoreBodyState();
}

class _StoreBodyState extends ConsumerState<_StoreBody> {
  final _search = TextEditingController();
  final _scroll = ScrollController();
  final _headerKey = GlobalKey();
  double _headerHeight = 122;
  OtcommerceMarketplace _provider = OtcommerceMarketplace.alibaba1688;
  OtcommerceStoreTab get _tab =>
      widget.section ?? ref.read(otcommerceStoreTabProvider);
  void _selectTab(OtcommerceStoreTab tab) =>
      ref.read(otcommerceStoreTabProvider.notifier).select(tab);
  String _query = '', _sort = 'default';
  // One selected scope owns browsing, text/photo search, sorting and filters.
  OtcommerceMarketplace? _searchProvider;
  String? _photoToken, _searchCursor;
  double? _minPrice, _maxPrice;
  List<OtcommerceCategory> _path = [];
  OtcommerceStorefront? _home;
  List<OtcommerceProduct> _items = [];
  int _generation = 0, _homeGeneration = 0;
  bool _loading = false,
      _hasMore = false,
      _partial = false,
      _catalogStarted = false;
  Object? _error, _homeError;
  final Set<String> _favoriteBusy = {};
  bool _catalogOpen = false;
  ModalRoute<dynamic>? _catalogRoute;
  List<OtcommerceProduct> _homeItems = [];
  String? _homeCursor;
  int _feedGeneration = 0, _emptyFeedPages = 0;
  bool _feedLoading = false, _feedHasMore = true;
  Object? _feedError;
  @override
  void initState() {
    super.initState();
    _scroll.addListener(_loadNearEnd);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.section == null) {
        _warmCategoryTrees();
        _loadHome();
        _loadHomeFeed(reset: true);
      }
    });
  }

  @override
  void dispose() {
    _generation++;
    _homeGeneration++;
    _feedGeneration++;
    final catalogRoute = _catalogRoute;
    if (catalogRoute != null && catalogRoute.isActive) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final navigator = catalogRoute.navigator;
        if (catalogRoute.isActive && navigator != null && navigator.mounted) {
          navigator.removeRoute(catalogRoute);
        }
      });
    }
    _scroll.dispose();
    _search.dispose();
    super.dispose();
  }

  // Category navigation must not wait for optional storefront selections.
  // The owner-scoped API cache coalesces warming and a simultaneous modal open.
  void _warmCategoryTrees({bool forceRefresh = false}) {
    final api = ref.read(otcommerceStoreApiProvider);
    final language = isZh(context) ? 'zh' : 'ru';
    for (final provider in OtcommerceMarketplace.values) {
      unawaited(
        api
            .categories(
              provider,
              language: language,
              forceRefresh: forceRefresh,
            )
            .then<void>((_) {}, onError: (Object _, StackTrace _) {}),
      );
    }
  }

  Future<void> _loadHome({bool forceRefresh = false}) async {
    final generation = ++_homeGeneration;
    final provider = _searchProvider;
    if (provider == null) {
      setState(() {
        _home = null;

        _homeError = null;
      });
      return;
    }
    setState(() {
      _homeError = null;
    });
    try {
      final value = await ref
          .read(otcommerceStoreApiProvider)
          .storefront(
            provider,
            language: isZh(context) ? 'zh' : 'ru',
            forceRefresh: forceRefresh,
          );
      if (!mounted) return;
      if (generation != _homeGeneration) return;
      setState(() {
        _home = value;
      });
    } catch (error) {
      if (!mounted) return;
      if (generation != _homeGeneration) return;
      setState(() {
        _homeError = error;
      });
    }
  }

  Future<void> _loadHomeFeed({
    bool reset = false,
    bool forceRefresh = false,
  }) async {
    if (!reset && (_feedLoading || (!_feedHasMore && !forceRefresh))) return;
    final generation = reset ? ++_feedGeneration : _feedGeneration;
    final provider = _searchProvider;
    if (reset) {
      _homeItems = [];
      _homeCursor = null;
      _emptyFeedPages = 0;
    }
    final cursor = _homeCursor;
    setState(() {
      _feedLoading = true;
      _feedError = null;
    });
    try {
      final catalog = ref.read(otcommerceCatalogProvider);
      final language = isZh(context) ? 'zh' : 'ru';
      final result = provider == null
          ? await catalog.searchMarketplaces(
              query: '',
              sort: 'default',
              cursor: cursor,
              language: language,
              forceRefresh: forceRefresh,
            )
          : await catalog.feed(
              provider: provider,
              cursor: cursor,
              language: language,
              forceRefresh: forceRefresh,
            );
      if (!mounted) return;
      if (generation != _feedGeneration || provider != _searchProvider) return;
      setState(() {
        final previous = _homeItems.length;
        _homeItems = <String, OtcommerceProduct>{
          for (final item in _homeItems) item.identity: item,
          for (final item in result.items) item.identity: item,
        }.values.toList();
        _homeCursor = result.nextCursor;
        _partial = result.partial;
        _feedHasMore =
            result.hasMore &&
            result.nextCursor != null &&
            result.nextCursor != cursor;
        _emptyFeedPages = _homeItems.length > previous
            ? 0
            : _emptyFeedPages + 1;
        if (result.unavailableReason != null) {
          _feedError = StateError(result.unavailableReason!);
        }
        if (_emptyFeedPages >= 2 && _feedHasMore) {
          _feedError = StateError('feed_has_no_new_items');
        }
        _feedLoading = false;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && generation == _feedGeneration) _loadNearEnd();
      });
    } catch (error) {
      if (!mounted) return;
      if (generation != _feedGeneration || provider != _searchProvider) return;
      setState(() {
        _feedError = error;
        _feedLoading = false;
      });
    }
  }

  bool get _feedSessionExpired =>
      _feedError is DioException &&
      (_feedError as DioException).response?.statusCode == 410;

  void _retryHomeFeed() {
    final reset = _feedSessionExpired;
    if (reset && _scroll.hasClients) _scroll.jumpTo(0);
    _loadHomeFeed(reset: reset, forceRefresh: true);
  }

  void _loadNearEnd() {
    if (!_scroll.hasClients || _scroll.position.extentAfter >= 500) return;
    if (_tab == OtcommerceStoreTab.home &&
        !_feedLoading &&
        _feedHasMore &&
        _feedError == null) {
      _loadHomeFeed();
    } else if (_tab == OtcommerceStoreTab.catalog &&
        !_loading &&
        _hasMore &&
        _error == null) {
      _load(reset: false);
    }
  }

  Future<void> _refresh() async {
    switch (_tab) {
      case OtcommerceStoreTab.home:
        _warmCategoryTrees();
        await Future.wait([
          _loadHome(forceRefresh: true),
          _loadHomeFeed(reset: true, forceRefresh: true),
        ]);
        if (!mounted) return;
      case OtcommerceStoreTab.catalog:
        await _load(forceRefresh: true);
        if (!mounted) return;
      case OtcommerceStoreTab.favorites:
        ref.invalidate(otcommerceFavoritesProvider);
        await ref.read(otcommerceFavoritesProvider.future);
        if (!mounted) return;
      case OtcommerceStoreTab.cart:
        ref.invalidate(otcommerceCartProvider);
        await ref.read(otcommerceCartProvider.future);
        if (!mounted) return;
    }
  }

  Future<void> _load({bool reset = true, bool forceRefresh = false}) async {
    if (!reset && (_loading || !_hasMore)) return;
    final generation = reset ? ++_generation : _generation;
    if (reset && _scroll.hasClients) _scroll.jumpTo(0);
    setState(() {
      _selectTab(OtcommerceStoreTab.catalog);
      _catalogStarted = true;
      _loading = true;
      _error = null;
      if (reset) {
        _items = [];
        _hasMore = false;
        _partial = false;
        _searchCursor = null;
      }
    });
    try {
      final catalog = ref.read(otcommerceCatalogProvider);
      final language = isZh(context) ? 'zh' : 'ru';
      final result = await catalog.searchMarketplaces(
        provider: _searchProvider,
        query: _query,
        cursor: reset ? null : _searchCursor,
        photoToken: _photoToken,
        sort: _sort,
        categoryId: _path.lastOrNull?.id,
        minPriceRub: _minPrice,
        maxPriceRub: _maxPrice,
        language: language,
        forceRefresh: forceRefresh,
      );
      if (!mounted) return;
      if (generation != _generation) return;
      final previousCount = _items.length;
      setState(() {
        _items = <String, OtcommerceProduct>{
          for (final item in _items) item.identity: item,
          for (final item in result.items) item.identity: item,
        }.values.toList();
        final previousCursor = _searchCursor;
        _searchCursor = result.nextCursor;
        _hasMore =
            result.hasMore &&
            result.nextCursor != null &&
            result.nextCursor != previousCursor;
        if (_items.length == previousCount &&
            result.unavailableReason != null) {
          _error = StateError(result.unavailableReason!);
        }
        _partial = result.partial;
        _loading = false;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && generation == _generation) _loadNearEnd();
      });
    } catch (error) {
      if (!mounted) return;
      if (generation != _generation) return;
      setState(() {
        _error = error;
        _loading = false;
      });
    }
  }

  void _submit() {
    FocusScope.of(context).unfocus();
    final query = _search.text.trim();
    if (kDebugMode) {
      debugPrint(
        '[StorePhoto] submit photo=${_photoToken != null} empty=${query.isEmpty}',
      );
    }
    if (_photoToken != null && query.isEmpty) {
      _load();
      return;
    }
    _query = query;
    _photoToken = null;
    _path = [];
    _load();
  }

  void _changeProvider(OtcommerceMarketplace? provider) {
    if (provider == _searchProvider) return;
    final browsing = _tab == OtcommerceStoreTab.home;
    _generation++;
    _homeGeneration++;
    _feedGeneration++;
    setState(() {
      if (provider != null) _provider = provider;
      _searchProvider = provider;
      _searchCursor = null;
      _path = [];
      _items = [];
      _catalogStarted = false;
      _loading = false;
      _partial = false;
      _home = null;
      _homeItems = [];
      _homeCursor = null;
      _feedHasMore = true;
      _feedLoading = false;

      _homeError = null;
      _feedError = null;
      _query = _search.text.trim();
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
    if (browsing &&
        _query.isEmpty &&
        _photoToken == null &&
        _minPrice == null &&
        _maxPrice == null &&
        _sort == 'default') {
      _loadHome();
      _loadHomeFeed(reset: true);
    } else {
      _load();
    }
  }

  void _clearPhotoSearch() {
    FocusScope.of(context).unfocus();
    _photoToken = null;
    _query = '';
    _search.clear();
    _path = [];
    _load();
  }

  Future<void> _photoSearch() async {
    final provider = _searchProvider;
    final identity = ref.read(otcommerceIdentityProvider);
    final generation = _generation;
    final result = await showBlurredModalBottomSheet<OtcommerceSearchPage>(
      context: context,
      isScrollControlled: true,
      builder: (_) => OtcommerceImageSearchSheet(
        provider: provider,
        sort: _sort,
        minPriceRub: _minPrice,
        maxPriceRub: _maxPrice,
      ),
    );
    if (kDebugMode) {
      debugPrint(
        '[StorePhoto] sheet-return mounted=$mounted result=${result != null} generation=${generation == _generation}',
      );
    }
    if (!mounted) return;
    if (identity != ref.read(otcommerceIdentityProvider) ||
        generation != _generation ||
        provider != _searchProvider ||
        result == null) {
      return;
    }
    if (_scroll.hasClients) _scroll.jumpTo(0);
    setState(() {
      _generation++;
      _photoToken = result.photoToken;
      _searchCursor = result.nextCursor;
      _query = '';
      _search.clear();
      _path = [];
      _items = result.items;
      _catalogStarted = true;
      _loading = false;
      _error = null;
      _hasMore =
          result.hasMore &&
          result.photoToken != null &&
          result.nextCursor != null;
      _partial = result.partial;
    });
    _selectTab(OtcommerceStoreTab.catalog);
  }

  void _openProduct(OtcommerceProduct product) => context.pushNamed(
    'otcommerce-product',
    pathParameters: {'provider': product.provider.code, 'itemId': product.id},
    extra: product,
  );
  Future<void> _favorite(OtcommerceProduct product, bool selected) async {
    final identity = ref.read(otcommerceIdentityProvider);
    if (identity == null) return;
    setState(() => _favoriteBusy.add(product.identity));
    try {
      await ref.read(otcommerceStoreApiProvider).favorite(product, !selected);
      if (!mounted) return;
      if (identity != ref.read(otcommerceIdentityProvider)) return;
      ref.invalidate(otcommerceFavoritesProvider);
    } catch (error) {
      if (!mounted) return;
      if (identity != ref.read(otcommerceIdentityProvider)) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(ErrorUtils.getErrorInfo(error).getMessage(context)),
        ),
      );
    } finally {
      if (mounted) setState(() => _favoriteBusy.remove(product.identity));
    }
  }

  Future<void> _filters() async {
    final result =
        await showBlurredModalBottomSheet<
          ({double? min, double? max, OtcommerceMarketplace? provider})
        >(
          context: context,
          isScrollControlled: true,
          builder: (_) => OtcommercePriceFilter(
            minimum: _minPrice,
            maximum: _maxPrice,
            provider: _searchProvider,
          ),
        );
    if (!mounted) return;
    if (result != null) {
      if (_searchProvider != result.provider) {
        _path = [];
        _homeGeneration++;
        _feedGeneration++;
        _home = null;
        _homeItems = [];
        _homeCursor = null;
        _feedLoading = false;
      }
      _searchProvider = result.provider;
      if (result.provider != null) _provider = result.provider!;
      _minPrice = result.min;
      _maxPrice = result.max;
      _query = _search.text.trim();
      _load();
    }
  }

  Future<void> _openCatalog({
    List<OtcommerceCategory> initialPath = const [],
  }) async {
    if (_catalogOpen) return;
    _catalogOpen = true;
    final provider = _provider;
    final selectedScope = _searchProvider;
    final identity = ref.read(otcommerceIdentityProvider);
    final language = isZh(context) ? 'zh' : 'ru';
    final path = await showBlurredModalBottomSheet<List<OtcommerceCategory>>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: context.appSurface(Colors.white),
      builder: (sheetContext) {
        _catalogRoute = ModalRoute.of(sheetContext);
        return OtcommerceCategorySheet(
          provider: provider,
          initialPath: initialPath,
          categoryUpdates: ref.read(otcommerceStoreApiProvider).categoryUpdates,
          language: language,
          loadProviderCategories: (selectedProvider) => ref
              .read(otcommerceStoreApiProvider)
              .categories(selectedProvider, language: language),
          loadCategories: () => ref
              .read(otcommerceStoreApiProvider)
              .categories(provider, language: language),
        );
      },
    );
    if (!mounted) return;
    _catalogRoute = null;
    _catalogOpen = false;
    if (path == null ||
        path.isEmpty ||
        provider != _provider ||
        selectedScope != _searchProvider ||
        identity != ref.read(otcommerceIdentityProvider)) {
      return;
    }
    _browsePath(path);
  }

  void _browsePath(List<OtcommerceCategory> path) {
    _generation++;
    setState(() {
      _path = path;
      _minPrice = null;
      _maxPrice = null;
      _sort = 'default';
      if (path.isNotEmpty) {
        final selectedProvider = path.last.provider;
        if (selectedProvider != _searchProvider) {
          _homeGeneration++;
          _feedGeneration++;
          _home = null;
          _homeItems = [];
          _homeCursor = null;
          _feedHasMore = true;

          _feedLoading = false;
        }
        _provider = selectedProvider;
        _searchProvider = selectedProvider;
      }
      _searchCursor = null;
      _query = '';
      _search.clear();
      _photoToken = null;
      _items = [];
      _loading = false;
      _catalogStarted = false;
      _error = null;
      _hasMore = false;
    });
    _selectTab(OtcommerceStoreTab.catalog);
    if (path.isNotEmpty) _load();
  }

  void _returnToStore() {
    _generation++;
    setState(() {
      _search.clear();
      _query = '';
      _photoToken = null;
      _searchCursor = null;
      _minPrice = null;
      _maxPrice = null;
      _sort = 'default';
      _path = [];
      _partial = false;
      _loading = false;
    });
    _selectTab(OtcommerceStoreTab.home);
    _loadHome();
    _loadHomeFeed(reset: true);
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _backFromSection() {
    if (context.canPop()) {
      context.pop();
    } else {
      _selectTab(OtcommerceStoreTab.home);
      context.go('/shop');
    }
  }

  Widget _title(String value, {VoidCallback? onAll}) => Padding(
    padding: const EdgeInsets.only(top: 4, bottom: 12),
    child: Row(
      children: [
        Expanded(
          child: Text(
            value,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
          ),
        ),
        if (onAll != null)
          TextButton(
            onPressed: onAll,
            child: Text(tr(context, ru: 'Все', zh: '全部')),
          ),
      ],
    ),
  );
  Widget _grid(
    List<OtcommerceProduct> products,
    Set<String> favorites,
    double width,
  ) => SliverGrid(
    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
      crossAxisCount: MediaQuery.textScalerOf(context).scale(13) > 18
          ? 1
          : (width / 180).floor().clamp(2, 5),
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      mainAxisExtent: MediaQuery.textScalerOf(context).scale(13) > 18
          ? 360
          : width < 360
          ? 285
          : 310,
    ),
    delegate: SliverChildBuilderDelegate((context, index) {
      final item = products[index];
      return OtcommerceProductCard(
        key: ValueKey(item.identity),
        product: item,
        favorite: favorites.contains(item.identity),
        onOpen: () => _openProduct(item),
        onFavorite: () => _favoriteBusy.contains(item.identity)
            ? null
            : _favorite(item, favorites.contains(item.identity)),
      );
    }, childCount: products.length),
  );
  @override
  Widget build(BuildContext context) {
    if (widget.section == null) {
      ref.watch(otcommerceStoreTabProvider);
      ref.listen(otcommerceStoreTabProvider, (previous, next) {
        if (previous == next) return;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          if (next == OtcommerceStoreTab.home) {
            _returnToStore();
          } else if (_scroll.hasClients) {
            _scroll.jumpTo(0);
          }
        });
      });
      ref.listen(
        otcommerceCatalogOpenRequestProvider,
        (_, _) => _openCatalog(),
      );
    }
    final cartCount = _tab == OtcommerceStoreTab.cart
        ? ref.watch(otcommerceCartProvider).asData?.value.length
        : null;
    final favoriteState = ref.watch(otcommerceFavoritesProvider);
    final favorites = favoriteState.isLoading
        ? <OtcommerceProduct>[]
        : favoriteState.asData?.value ?? [];
    final favoriteIds = favorites.map((item) => item.identity).toSet();
    return LayoutBuilder(
      builder: (context, constraints) {
        Widget block(Widget child) => SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          sliver: SliverToBoxAdapter(child: child),
        );
        Widget grid(List<OtcommerceProduct> products) => SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          sliver: _grid(products, favoriteIds, constraints.maxWidth),
        );
        final pinned =
            _tab == OtcommerceStoreTab.home ||
            _tab == OtcommerceStoreTab.catalog;
        final header = OtcommerceCatalogHeader(
          showControls:
              _tab == OtcommerceStoreTab.home ||
              _tab == OtcommerceStoreTab.catalog,
          showSort: true,
          controller: _search,
          provider: _searchProvider,
          searchProvider: _searchProvider,
          searchAllProviders: _searchProvider == null,
          showProviderSelector: true,
          sort: _sort,
          imageSearch: _photoToken != null,
          onFilters: _filters,
          filterSummary: _minPrice == null && _maxPrice == null
              ? null
              : [
                  if (_minPrice != null)
                    tr(
                      context,
                      ru: 'от ${_minPrice!.toStringAsFixed(2)} ₽',
                      zh: '${_minPrice!.toStringAsFixed(2)} ₽起',
                    ),
                  if (_maxPrice != null)
                    tr(
                      context,
                      ru: 'до ${_maxPrice!.toStringAsFixed(2)} ₽',
                      zh: '至${_maxPrice!.toStringAsFixed(2)} ₽',
                    ),
                ].join(' '),
          filtersActive:
              _minPrice != null || _maxPrice != null || _searchProvider != null,
          partial: _partial,
          onSearch: _submit,
          onPhotoSearch: _photoSearch,
          onClearPhotoSearch: _clearPhotoSearch,
          onProviderChanged: _changeProvider,
          onSortChanged: (value) {
            _sort = value;
            _load();
          },
        );
        if (pinned) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            final box = _headerKey.currentContext?.findRenderObject();
            if (box is RenderBox &&
                box.hasSize &&
                (box.size.height - _headerHeight).abs() > .5) {
              setState(() => _headerHeight = box.size.height);
            }
          });
        }
        final widgets = <Widget>[
          if (pinned)
            SliverToBoxAdapter(child: SizedBox(height: _headerHeight + 34))
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
              sliver: SliverToBoxAdapter(
                child: Row(
                  children: [
                    Material(
                      color: context.appSurface(Colors.white),
                      borderRadius: BorderRadius.circular(14),
                      clipBehavior: Clip.antiAlias,
                      child: SizedBox(
                        width: 44,
                        height: 44,
                        child: IconButton(
                          key: ValueKey(
                            widget.section == null
                                ? 'store-return-home'
                                : 'store-section-back',
                          ),
                          tooltip: tr(context, ru: 'Назад', zh: '返回'),
                          onPressed: widget.section == null
                              ? _returnToStore
                              : _backFromSection,
                          icon: const Icon(Icons.arrow_back_rounded),
                        ),
                      ),
                    ),
                    if (_tab == OtcommerceStoreTab.favorites ||
                        _tab == OtcommerceStoreTab.cart) ...[
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          _tab == OtcommerceStoreTab.favorites
                              ? tr(context, ru: 'Избранное', zh: '收藏')
                              : tr(context, ru: 'Корзина', zh: '购物车') +
                                    (cartCount != null ? ' · $cartCount' : ''),
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            color: context.appForeground(
                              const Color(0xFF202024),
                            ),
                          ),
                        ),
                      ),
                    ],
                    if (_tab == OtcommerceStoreTab.cart)
                      TextButton.icon(
                        key: const ValueKey('store-orders'),
                        onPressed: () => context.push('/shop/orders'),
                        icon: const Icon(Icons.receipt_long_rounded),
                        label: Text(tr(context, ru: 'Мои заказы', zh: '我的订单')),
                      ),
                  ],
                ),
              ),
            ),
          if (_tab == OtcommerceStoreTab.cart)
            block(
              const Align(
                alignment: AlignmentDirectional.centerStart,
                child: StorePurchaseListLink(),
              ),
            ),
          if (!pinned) const SliverToBoxAdapter(child: SizedBox(height: 18)),
        ];
        if (_tab == OtcommerceStoreTab.home) {
          if (_homeError != null) {
            widgets.add(
              block(
                OtcommerceStoreNotice(
                  title: tr(
                    context,
                    ru: 'Витрина временно недоступна',
                    zh: '商城暂时不可用',
                  ),
                  message: ErrorUtils.getErrorInfo(
                    _homeError,
                  ).getMessage(context),
                  onRetry: () => _loadHome(forceRefresh: true),
                ),
              ),
            );
          }
          if (_home != null) {
            if (_home!.partial) {
              widgets.add(
                block(
                  OtcommerceStoreNotice(
                    title: tr(
                      context,
                      ru: 'Витрина загружена частично',
                      zh: '部分内容暂时不可用',
                    ),
                    message: tr(
                      context,
                      ru: 'Некоторые подборки временно недоступны. Доступные товары показаны ниже.',
                      zh: '部分推荐暂时不可用，以下商品仍可浏览。',
                    ),
                    onRetry: () => _loadHome(forceRefresh: true),
                  ),
                ),
              );
            }

            for (final section in _home!.sections.where(
              (section) =>
                  section.kind != 'catalog' && section.items.isNotEmpty,
            )) {
              widgets.add(
                block(
                  _title(
                    isZh(context)
                        ? section.kind == 'popular'
                              ? '热门商品'
                              : section.kind == 'catalog'
                              ? '商品'
                              : '精选商品'
                        : section.title,
                    onAll: section.kind == 'catalog' ? () => _load() : null,
                  ),
                ),
              );
              widgets.add(grid(section.items));
              widgets.add(
                const SliverToBoxAdapter(child: SizedBox(height: 20)),
              );
            }
          }
          widgets.add(block(_title(tr(context, ru: 'Товары', zh: '商品'))));
          widgets.add(grid(_homeItems));
          if (_feedLoading) {
            widgets.add(
              block(
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Center(
                    child: SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
                ),
              ),
            );
          } else if (_feedError != null) {
            widgets.add(
              block(
                OtcommerceStoreNotice(
                  title: tr(
                    context,
                    ru: _feedSessionExpired
                        ? 'Ленту нужно обновить'
                        : 'Не удалось продолжить ленту',
                    zh: _feedSessionExpired ? '请刷新商品列表' : '商品加载暂时失败',
                  ),
                  message: tr(
                    context,
                    ru: _feedSessionExpired
                        ? 'Срок загрузки этой ленты истёк. Нажмите «Повторить», чтобы получить свежие товары.'
                        : 'Уже загруженные товары сохранены. Попробуйте загрузить следующую часть ещё раз.',
                    zh: _feedSessionExpired
                        ? '商品列表已过期，请重试以获取最新商品。'
                        : '已加载的商品仍可浏览，请重试加载更多商品。',
                  ),
                  onRetry: _retryHomeFeed,
                ),
              ),
            );
          } else if (_homeItems.isEmpty) {
            widgets.add(
              block(
                OtcommerceStoreNotice(
                  title: tr(
                    context,
                    ru: 'Товаров в ленте пока нет',
                    zh: '暂无商品',
                  ),
                  message: tr(
                    context,
                    ru: 'Попробуйте поиск или выберите категорию.',
                    zh: '请尝试搜索或选择分类。',
                  ),
                ),
              ),
            );
          }
        } else if (_tab == OtcommerceStoreTab.catalog) {
          widgets.add(
            block(
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        _path.lastOrNull?.name ??
                            tr(
                              context,
                              ru: _photoToken != null
                                  ? 'Поиск по фото'
                                  : 'Результаты поиска',
                              zh: _photoToken != null ? '图片搜索' : '搜索结果',
                            ),
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
          if (_minPrice != null || _maxPrice != null) {
            widgets.add(
              block(
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    tr(
                      context,
                      ru: 'Цена: ${_minPrice ?? 0} — ${_maxPrice ?? '∞'} ₽',
                      zh: '价格：${_minPrice ?? 0} — ${_maxPrice ?? '∞'} ₽',
                    ),
                  ),
                ),
              ),
            );
          }
          if (_loading && _items.isEmpty) {
            widgets.add(
              block(
                const Padding(
                  padding: EdgeInsets.all(25),
                  child: Center(child: CircularProgressIndicator()),
                ),
              ),
            );
          }
          if (_error != null) {
            widgets.add(
              block(
                OtcommerceStoreNotice(
                  title: ErrorUtils.getErrorInfo(_error).getTitle(context),
                  message: ErrorUtils.getErrorInfo(_error).getMessage(context),
                  onRetry: () =>
                      _load(reset: _searchCursor == null, forceRefresh: true),
                ),
              ),
            );
          }
          if (_catalogStarted &&
              !_loading &&
              _error == null &&
              _items.isEmpty) {
            widgets.add(
              block(
                OtcommerceStoreNotice(
                  title: tr(context, ru: 'Товары не найдены', zh: '未找到商品'),
                  message: tr(
                    context,
                    ru: _photoToken != null
                        ? 'Попробуйте другое фото или выберите другую площадку.'
                        : 'Попробуйте другую категорию или запрос.',
                    zh: _photoToken != null
                        ? '请尝试其他照片或选择其他平台。'
                        : '请尝试其他分类或关键词。',
                  ),
                ),
              ),
            );
          }
          widgets.add(const SliverToBoxAdapter(child: SizedBox(height: 14)));
          widgets.add(grid(_items));
          if (_loading && _items.isNotEmpty) {
            widgets.add(
              block(
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Center(
                    child: SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
                ),
              ),
            );
          }
        } else if (_tab == OtcommerceStoreTab.favorites) {
          if (favoriteState.isLoading) {
            widgets.add(
              block(const Center(child: CircularProgressIndicator())),
            );
          } else if (favoriteState.hasError) {
            widgets.add(
              block(
                OtcommerceStoreNotice(
                  title: tr(
                    context,
                    ru: 'Не удалось загрузить избранное',
                    zh: '收藏加载失败',
                  ),
                  message: ErrorUtils.getErrorInfo(
                    favoriteState.error,
                  ).getMessage(context),
                  onRetry: () => ref.invalidate(otcommerceFavoritesProvider),
                ),
              ),
            );
          } else if (favorites.isEmpty) {
            widgets.add(
              block(
                OtcommerceStoreNotice(
                  icon: Icons.favorite_border_rounded,
                  title: tr(
                    context,
                    ru: 'Сохраните понравившееся',
                    zh: '收藏喜欢的商品',
                  ),
                  message: tr(
                    context,
                    ru: 'Нажимайте на сердечко в карточках — товары останутся здесь.',
                    zh: '点击商品卡片上的爱心，收藏的商品将显示在这里。',
                  ),
                ),
              ),
            );
          } else {
            widgets.add(grid(favorites));
          }
        } else {
          widgets.add(block(const OtcommerceCartView(showTitle: false)));
        }
        widgets.add(
          SliverToBoxAdapter(
            child: SizedBox(
              height:
                  MediaQuery.paddingOf(context).bottom +
                  24 +
                  (MediaQuery.viewInsetsOf(context).bottom > 0
                      ? 0
                      : 68 * AppLayout.compactScale(context) +
                            AppLayout.bottomBarBottomMarginFor(context)),
            ),
          ),
        );
        return Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: AppRefreshIndicator(
                onRefresh: _refresh,
                top: pinned ? _headerHeight + 22 : null,
                child: CustomScrollView(
                  key: const PageStorageKey('otcommerce-store'),
                  controller: _scroll,
                  cacheExtent: 160,
                  physics: const AlwaysScrollableScrollPhysics(),
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  slivers: widgets,
                ),
              ),
            ),
            if (pinned)
              Positioned(
                top: 16,
                left: 16,
                right: 16,
                child: SizedBox(key: _headerKey, child: header),
              ),
          ],
        );
      },
    );
  }
}
