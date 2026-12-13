import 'package:dio/dio.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/ui/app_refresh_indicator.dart';
import '../../../core/ui/app_layout.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/ui/blurred_modal_bottom_sheet.dart';
import '../../../core/utils/error_utils.dart';
import '../../../core/utils/locale_text.dart';
import '../../post/presentation/post_design.dart';
import '../../post/presentation/post_widgets.dart';
import '../data/otcommerce_catalog.dart';
import '../data/otcommerce_store_api.dart';
import '../data/otcommerce_store_navigation.dart';
import '../domain/otcommerce_product.dart';
import '../domain/otcommerce_store.dart';
import '../domain/otcommerce_product_pages.dart';
import 'otcommerce_catalog_header.dart';
import 'otcommerce_post_delivery.dart';
import 'otcommerce_pricing_scope.dart';
import 'otcommerce_image_search_dialog.dart';
import 'otcommerce_store_design.dart';
import 'otcommerce_store_widgets.dart';
import 'otcommerce_cart_view.dart';
import 'otcommerce_price_filter.dart';
import 'otcommerce_category_sheet.dart';

class OtcommerceShopScreen extends ConsumerWidget {
  const OtcommerceShopScreen({
    super.key,
    this.section,
    this.postDelivery = false,
  });
  final bool postDelivery;
  final OtcommerceStoreTab? section;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final store = _StoreBody(
      key: ValueKey((
        ref.watch(otcommerceIdentityProvider),
        section,
        postDelivery,
      )),
      section: section,
      postDelivery: postDelivery,
    );
    return postDelivery && !OtcommercePricingScope.contains(context)
        ? OtcommercePricingScope(child: store)
        : store;
  }
}

class _StoreBody extends ConsumerStatefulWidget {
  const _StoreBody({super.key, this.section, required this.postDelivery});
  final bool postDelivery;
  final OtcommerceStoreTab? section;
  @override
  ConsumerState<_StoreBody> createState() => _StoreBodyState();
}

class _StoreBodyState extends ConsumerState<_StoreBody> {
  final _search = TextEditingController();
  final _scroll = ScrollController();
  final _searchFocus = FocusNode();
  final _controlsKey = GlobalKey();
  OtcommerceMarketplace _provider = OtcommerceMarketplace.alibaba1688;
  // Post is embedded above Cargo. Its cart and category selection must not
  // change the store tab underneath it.
  OtcommerceStoreTab _postTab = OtcommerceStoreTab.home;
  OtcommerceStoreTab get _tab =>
      widget.section ??
      (widget.postDelivery ? _postTab : ref.read(otcommerceStoreTabProvider));

  void _selectTab(OtcommerceStoreTab tab) {
    if (!widget.postDelivery) {
      ref.read(otcommerceStoreTabProvider.notifier).select(tab);
      return;
    }
    if (_postTab == tab) return;
    _searchFocus.unfocus();
    if (_scroll.hasClients) _scroll.jumpTo(0);
    setState(() => _postTab = tab);
  }

  String _query = '', _sort = 'default';
  // One selected scope owns browsing, text/photo search, sorting and filters.
  OtcommerceMarketplace? _searchProvider;
  String? _photoToken, _searchCursor;
  double? _minPrice, _maxPrice;
  List<OtcommerceCategory> _path = [];
  OtcommerceStorefront? _home;
  var _searchPages = OtcommerceProductPages();
  List<OtcommerceProduct> get _items => _searchPages.items;
  int _generation = 0, _homeGeneration = 0;
  int _emptySearchPages = 0;
  bool _loading = false,
      _hasMore = false,
      _searchPartial = false,
      _feedPartial = false,
      _catalogStarted = false;
  bool get _partial =>
      _tab == OtcommerceStoreTab.home ? _feedPartial : _searchPartial;
  String? _resultsLanguage;
  bool get _canKeepResults =>
      _tab == OtcommerceStoreTab.catalog &&
      _items.isNotEmpty &&
      !_loading &&
      !_searchPartial &&
      _error == null &&
      _resultsLanguage == (isZh(context) ? 'zh' : 'ru');

  Object? _error, _homeError;
  bool _catalogOpen = false;
  ModalRoute<dynamic>? _catalogRoute;
  var _homePages = OtcommerceProductPages();
  List<OtcommerceProduct> get _homeItems => _homePages.items;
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
        _loadHomeFeed(reset: true);
        _loadHome();
        unawaited(_warmCategoryTrees());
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
    _searchFocus.dispose();
    _search.dispose();
    super.dispose();
  }

  // Category navigation must not wait for optional storefront selections.
  // The owner-scoped API cache coalesces warming and a simultaneous modal open.
  int _warmGeneration = 0;
  Future<void> _warmCategoryTrees() async {
    final generation = ++_warmGeneration;
    final api = ref.read(otcommerceStoreApiProvider);
    final language = isZh(context) ? 'zh' : 'ru';
    for (final provider in OtcommerceMarketplace.values) {
      // Let the feed start before decompressing each saved category tree.
      await Future<void>.delayed(Duration.zero);
      if (!mounted ||
          generation != _warmGeneration ||
          !identical(api, ref.read(otcommerceStoreApiProvider)) ||
          language != (isZh(context) ? 'zh' : 'ru')) {
        return;
      }
      unawaited(
        api
            .categories(provider, language: language)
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
      if (!forceRefresh) _homePages = OtcommerceProductPages();
      _homeCursor = null;
      _emptyFeedPages = 0;
    }
    final cursor = _homeCursor;
    setState(() {
      _feedLoading = true;
      if (reset) _feedPartial = false;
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
        final previous = reset ? 0 : _homeItems.length;
        if (reset && forceRefresh) _homePages = OtcommerceProductPages();
        _homePages.addPage(result.items);
        _homeCursor = result.nextCursor;
        _feedPartial = result.partial;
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
    final reset = _feedSessionExpired || _homeCursor == null;
    if (reset && _scroll.hasClients) _scroll.jumpTo(0);
    _loadHomeFeed(reset: reset, forceRefresh: true);
  }

  void _loadNearEnd() {
    if (!_scroll.hasClients || _scroll.position.extentAfter >= 500) return;
    if (_tab == OtcommerceStoreTab.home &&
        !_feedLoading &&
        _feedHasMore &&
        _emptyFeedPages < otcommerceMaxEmptyAutoPages &&
        _feedError == null) {
      _loadHomeFeed();
    } else if (_tab == OtcommerceStoreTab.catalog &&
        !_loading &&
        _hasMore &&
        _emptySearchPages < otcommerceMaxEmptyAutoPages &&
        _error == null) {
      _load(reset: false);
    }
  }

  Future<void> _refresh() async {
    switch (_tab) {
      case OtcommerceStoreTab.home:
        unawaited(_warmCategoryTrees());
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
        if (!forceRefresh) _searchPages = OtcommerceProductPages();
        _hasMore = false;
        _searchPartial = false;
        _searchCursor = null;
        _emptySearchPages = 0;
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
      final previousCount = reset ? 0 : _items.length;
      setState(() {
        if (reset && forceRefresh) _searchPages = OtcommerceProductPages();
        _searchPages.addPage(result.items);
        if (reset) _resultsLanguage = language;
        final previousCursor = _searchCursor;
        _searchCursor = result.nextCursor;
        _hasMore =
            result.hasMore &&
            result.nextCursor != null &&
            result.nextCursor != previousCursor;
        _emptySearchPages = _items.length > previousCount
            ? 0
            : _emptySearchPages + 1;
        if (_items.length == previousCount &&
            result.unavailableReason != null) {
          _error = StateError(result.unavailableReason!);
        }
        _searchPartial = result.partial;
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
      _searchPages = OtcommerceProductPages();
      _catalogStarted = false;
      _loading = false;
      _searchPartial = false;
      _home = null;
      _homePages = OtcommerceProductPages();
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
      useRootNavigator: true,
      backgroundColor: CargoDesign(context).surface,
      mobileBorderRadius: const BorderRadius.vertical(top: Radius.circular(29)),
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
      _searchPages = OtcommerceProductPages()..addPage(result.items);
      _resultsLanguage = isZh(context) ? 'zh' : 'ru';
      _emptySearchPages = _items.isEmpty ? 1 : 0;
      _catalogStarted = true;
      _loading = false;
      _error = null;
      _hasMore =
          result.hasMore &&
          result.photoToken != null &&
          result.nextCursor != null;
      _searchPartial = result.partial;
    });
    _selectTab(OtcommerceStoreTab.catalog);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _loadNearEnd();
    });
  }

  void _openProduct(OtcommerceProduct product) => context.pushNamed(
    'otcommerce-product',
    pathParameters: {'provider': product.provider.code, 'itemId': product.id},
    queryParameters: {if (widget.postDelivery) 'delivery': 'post'},
    extra: product,
  );
  Future<void> _filters() async {
    final result =
        await showBlurredModalBottomSheet<
          ({double? min, double? max, OtcommerceMarketplace? provider})
        >(
          context: context,
          isScrollControlled: true,
          useRootNavigator: true,
          backgroundColor: CargoDesign(context).surface,
          mobileBorderRadius: const BorderRadius.vertical(
            top: Radius.circular(29),
          ),
          builder: (_) => OtcommercePriceFilter(
            minimum: _minPrice,
            maximum: _maxPrice,
            provider: _searchProvider,
          ),
        );
    if (!mounted) return;
    if (result != null) {
      if (_canKeepResults &&
          _searchProvider == result.provider &&
          _minPrice == result.min &&
          _maxPrice == result.max &&
          _query == _search.text.trim()) {
        return;
      }
      if (_searchProvider != result.provider) {
        _path = [];
        _homeGeneration++;
        _feedGeneration++;
        _home = null;
        _homePages = OtcommerceProductPages();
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
    // The root sheet may rebuild while its caller is being removed.
    // Keep its requests bound to the same account-scoped cache.
    final api = ref.read(otcommerceStoreApiProvider);
    final language = isZh(context) ? 'zh' : 'ru';
    final path = await showBlurredModalBottomSheet<List<OtcommerceCategory>>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: CargoDesign(context).surface,
      mobileBorderRadius: const BorderRadius.vertical(top: Radius.circular(29)),
      builder: (sheetContext) {
        _catalogRoute = ModalRoute.of(sheetContext);
        return OtcommerceCategorySheet(
          provider: provider,
          initialPath: initialPath,
          categoryUpdates: api.categoryUpdates,
          language: language,
          loadProviderCategories: (selectedProvider) =>
              api.categories(selectedProvider, language: language),
          loadCategories: () => api.categories(provider, language: language),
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
          _homePages = OtcommerceProductPages();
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
      _searchPages = OtcommerceProductPages();
      _loading = false;
      _catalogStarted = false;
      _error = null;
      _hasMore = false;
    });
    _selectTab(OtcommerceStoreTab.catalog);
    if (path.isNotEmpty) _load();
  }

  void _returnToStore() {
    // Cargo's tab listener also handles returns from the navigation bar.
    // Let it perform the reset once. Post owns its tab locally.
    if (!widget.postDelivery && _tab != OtcommerceStoreTab.home) {
      _selectTab(OtcommerceStoreTab.home);
      return;
    }
    _generation++;
    setState(() {
      _search.clear();
      _query = '';
      _photoToken = null;
      _searchPages = OtcommerceProductPages();
      _catalogStarted = false;
      _hasMore = false;
      _error = null;
      _searchCursor = null;
      _minPrice = null;
      _maxPrice = null;
      _sort = 'default';
      _path = [];
      _searchPartial = false;
      _loading = false;
    });
    if (widget.postDelivery) _selectTab(OtcommerceStoreTab.home);
    _loadHome();
    _loadHomeFeed(reset: true);
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _backFromSection() {
    if (context.canPop()) {
      context.pop();
    } else {
      _selectTab(OtcommerceStoreTab.home);
      context.go(widget.postDelivery ? '/post?tab=shop' : '/shop');
    }
  }

  Widget _title(String value, {VoidCallback? onAll}) {
    final design = CargoDesign(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(value, style: design.text(18, FontWeight.w800)),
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
  }

  Widget _postControls(BuildContext context, Widget searchResultsHeader) {
    final d = PostDesign(context);
    final wide = d.wide;
    final orders = tr(context, ru: 'Заказы', zh: '订单');
    final cart = tr(context, ru: 'Корзина', zh: '购物车');
    final catalog = tr(context, ru: 'Каталог', zh: '分类');
    final favorites = tr(context, ru: 'Избранное', zh: '收藏');
    void showOrders() => context.push('/shop/orders?delivery=post');
    void showCart() => _selectTab(OtcommerceStoreTab.cart);
    void showFavorites() => _selectTab(OtcommerceStoreTab.favorites);
    OutlineInputBorder searchBorder(Color color) => OutlineInputBorder(
      borderSide: BorderSide(color: color),
      borderRadius: BorderRadius.circular(
        wide ? (d.bubble ? 18 : 8) : (d.bubble ? 22 : 12),
      ),
    );
    ButtonStyle buttonStyle(double height) => OutlinedButton.styleFrom(
      minimumSize: Size(0, height),
      visualDensity: VisualDensity.standard,
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      backgroundColor: d.inset,
      foregroundColor: d.ink,
      side: BorderSide(color: d.border),
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(
          height == 44
              ? (d.bubble ? 22 : 12)
              : d.bubble
              ? 18
              : d.controlRadius,
        ),
      ),
      textStyle: d.text(height == 44 ? 13 : 12, FontWeight.w700),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_tab == OtcommerceStoreTab.catalog)
          searchResultsHeader
        else ...[
          Row(
            spacing: wide ? 12 : 9,
            children: [
              Expanded(
                child: TextField(
                  controller: _search,
                  focusNode: _searchFocus,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (_) => _submit(),
                  onTapOutside: (_) => _searchFocus.unfocus(),
                  style: wide
                      ? d.text(14, FontWeight.w500)
                      : d.text(13, FontWeight.w700),
                  decoration: InputDecoration(
                    enabledBorder: searchBorder(d.border),
                    focusedBorder: searchBorder(d.accent),
                    prefixIcon: wide
                        ? Center(child: PostIcon('search', color: d.secondary))
                        : null,
                    prefixIconConstraints: wide
                        ? const BoxConstraints.tightFor(width: 40, height: 44)
                        : null,
                    hintText: tr(context, ru: 'Поиск товаров', zh: '搜索商品'),
                    hintStyle: wide
                        ? d.text(14, FontWeight.w500, color: d.secondary)
                        : d.text(13, FontWeight.w700, color: d.secondary),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 10,
                    ),
                    suffixIconConstraints: const BoxConstraints.tightFor(
                      width: 38,
                      height: 44,
                    ),
                    suffixIcon: IconButton(
                      tooltip: tr(context, ru: 'Поиск по фото', zh: '以图搜图'),
                      onPressed: _photoSearch,
                      icon: PostIcon('camera', size: 17, color: d.secondary),
                    ),
                  ),
                ),
              ),
              if (wide) ...[
                PostWideButton(
                  orders,
                  width: 124,
                  outlined: true,
                  onPressed: showOrders,
                ),
                PostWideButton(
                  cart,
                  width: 140,
                  outlined: true,
                  onPressed: showCart,
                ),
              ] else
                SizedBox(
                  width: 103,
                  child: OutlinedButton.icon(
                    style: buttonStyle(44),
                    onPressed: showOrders,
                    icon: const PostIcon('calculator', size: 14),
                    label: Text(orders),
                  ),
                ),
            ],
          ),
          SizedBox(height: wide ? 14 : 13),
          Row(
            children: [
              Expanded(
                child: PostStoreTabs<OtcommerceMarketplace?>(
                  options: {
                    null: tr(context, ru: 'Все', zh: '全部'),
                    for (final market in OtcommerceMarketplace.values)
                      market: market.label,
                  },
                  selected: _searchProvider,
                  onSelect: _changeProvider,
                  keyFor: (market) =>
                      ValueKey('store-provider-${market?.name ?? 'all'}'),
                ),
              ),
              if (wide) ...[
                TextButton.icon(
                  style: buttonStyle(34),
                  onPressed: _openCatalog,
                  icon: const PostIcon('menu', size: 16),
                  label: Text(catalog),
                ),
                const SizedBox(width: 8),
                TextButton.icon(
                  style: buttonStyle(34),
                  onPressed: showFavorites,
                  icon: const Icon(Icons.favorite_border_rounded, size: 16),
                  label: Text(favorites),
                ),
              ],
            ],
          ),
          if (_partial)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                tr(
                  context,
                  ru: 'Часть данных временно недоступна. Повторите поиск.',
                  zh: '部分数据暂时不可用，请重试。',
                ),
                style: d.text(12, FontWeight.w600, color: d.secondary),
              ),
            ),
        ],
        if (!wide || _tab == OtcommerceStoreTab.catalog) ...[
          const SizedBox(height: 11),
          Row(
            spacing: 6,
            children: [
              for (final (label, action) in <(String, VoidCallback)>[
                (catalog, _openCatalog),
                (favorites, showFavorites),
                (cart, showCart),
              ])
                Expanded(
                  child: OutlinedButton(
                    style: buttonStyle(39),
                    onPressed: action,
                    child: Text(label, textAlign: TextAlign.center),
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _grid(
    List<OtcommerceProduct> products,
    double width, {
    required bool loading,
  }) => storeProductSliver(
    context,
    width,
    itemCount: products.length,
    loading: loading,
    postDelivery: widget.postDelivery,
    itemBuilder: (context, index) {
      final item = products[index];
      return OtcommerceStoreGridTile(
        key: ValueKey(item.identity),
        product: item,
        postDelivery: widget.postDelivery,
        onOpen: _openProduct,
      );
    },
  );
  @override
  Widget build(BuildContext context) {
    if (widget.section == null && !widget.postDelivery) {
      ref.watch(otcommerceStoreTabProvider);
      ref.listen(otcommerceStoreTabProvider, (previous, next) {
        if (previous == next) return;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || next != _tab) return;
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
    if (_tab == OtcommerceStoreTab.cart) {
      return OtcommerceCartView(
        pageMode: true,
        postDelivery: widget.postDelivery,
        onBack: widget.section == null ? _returnToStore : null,
      );
    }
    final favoriteState = _tab == OtcommerceStoreTab.favorites
        ? ref.watch(otcommerceFavoritesProvider)
        : null;
    final canDeliverToPost =
        widget.postDelivery && ref.watch(otcommercePostDeliveryProvider);
    return LayoutBuilder(
      builder: (context, constraints) {
        final postWide = widget.postDelivery && PostDesign(context).wide;
        final inset = postWide ? 0.0 : 16.0;
        Widget block(Widget child) => SliverPadding(
          padding: EdgeInsets.symmetric(horizontal: inset),
          sliver: SliverToBoxAdapter(child: child),
        );
        Widget grid(List<OtcommerceProduct> products, {bool loading = false}) =>
            SliverPadding(
              padding: EdgeInsets.symmetric(horizontal: inset),
              sliver: _grid(
                products,
                constraints.maxWidth - 2 * inset,
                loading: loading,
              ),
            );
        final wideHeader = WidePageHeaderScope.isVisible(context);
        final hasCatalogControls =
            _tab == OtcommerceStoreTab.home ||
            _tab == OtcommerceStoreTab.catalog;
        final header = OtcommerceCatalogHeader(
          showSort: true,
          controller: _search,
          focusNode: _searchFocus,
          provider: _searchProvider,
          searchProvider: _searchProvider,
          searchAllProviders: _searchProvider == null,
          showProviderSelector: true,
          sort: _sort,
          imageSearch: _photoToken != null,
          onFilters: _filters,
          filtersActive:
              _minPrice != null || _maxPrice != null || _searchProvider != null,
          partial: _partial,
          onSearch: _submit,
          onPhotoSearch: _photoSearch,
          onClearPhotoSearch: _clearPhotoSearch,
          onProviderChanged: _changeProvider,
          onSortChanged: (value) {
            if (_sort == value && _canKeepResults) return;
            _sort = value;
            _load();
          },
        );
        final widgets = <Widget>[
          if (hasCatalogControls && widget.postDelivery) ...[
            block(
              Padding(
                padding: EdgeInsets.only(bottom: postWide ? 24 : 17),
                child: PostStoreHeading(
                  title: tr(context, ru: 'Магазин', zh: '商城'),
                  subtitle: canDeliverToPost
                      ? tr(
                          context,
                          ru: postWide
                              ? 'Товары с доставкой через 2A Post'
                              : 'Доставка заказов через 2A Post',
                          zh: '订单通过 2A Post 配送',
                        )
                      : tr(
                          context,
                          ru: 'Доставка Post пока недоступна. Можно выбирать товары и добавлять их в корзину.',
                          zh: 'Post 配送暂不可用，您仍可选购商品并加入购物车。',
                        ),
                  onBack: _tab == OtcommerceStoreTab.catalog
                      ? _returnToStore
                      : null,
                ),
              ),
            ),
            ListenableBuilder(
              listenable: _searchFocus,
              builder: (_, _) {
                final toolbar = ColoredBox(
                  key: _controlsKey,
                  color: PostDesign(context).background,
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      inset,
                      0,
                      inset,
                      postWide ? 19 : 11,
                    ),
                    child: _postControls(context, header),
                  ),
                );
                return _searchFocus.hasFocus
                    ? PinnedHeaderSliver(child: toolbar)
                    : SliverToBoxAdapter(child: toolbar);
              },
            ),
          ] else if (hasCatalogControls) ...[
            if (!wideHeader)
              block(
                Padding(
                  padding: const EdgeInsets.only(bottom: 9),
                  child: _StoreHeading(postDelivery: widget.postDelivery),
                ),
              ),
            ListenableBuilder(
              listenable: _searchFocus,
              child: ColoredBox(
                key: _controlsKey,
                color: CargoDesign(context).background,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 5, 16, 7),
                  child: header,
                ),
              ),
              builder: (_, child) => _searchFocus.hasFocus
                  ? PinnedHeaderSliver(child: child)
                  : SliverFloatingHeader(
                      snapMode: FloatingHeaderSnapMode.scroll,
                      animationStyle: MediaQuery.disableAnimationsOf(context)
                          ? AnimationStyle.noAnimation
                          : null,
                      child: child!,
                    ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 10)),
          ] else if (postWide)
            block(
              Padding(
                padding: const EdgeInsets.only(bottom: 24),
                child: PostWideTitle(
                  tr(context, ru: 'Избранное', zh: '收藏'),
                  onBack: widget.section == null
                      ? _returnToStore
                      : _backFromSection,
                ),
              ),
            )
          else if (!wideHeader || widget.section == null)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
              sliver: SliverToBoxAdapter(
                child: StorePageHeading(
                  title: tr(context, ru: 'Избранное', zh: '收藏'),
                  back: StoreBackButton(
                    key: ValueKey(
                      widget.section == null
                          ? 'store-return-home'
                          : 'store-section-back',
                    ),
                    onPressed: widget.section == null
                        ? _returnToStore
                        : _backFromSection,
                  ),
                ),
              ),
            ),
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
          if (!widget.postDelivery) {
            widgets.add(block(_title(tr(context, ru: 'Товары', zh: '商品'))));
          }
          widgets.add(
            grid(_homeItems, loading: _feedLoading || _feedGeneration == 0),
          );
          if (_feedError != null) {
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
          } else if (!_feedLoading &&
              _feedHasMore &&
              _emptyFeedPages >= otcommerceMaxEmptyAutoPages) {
            widgets.add(
              block(OtcommerceContinueBrowsing(onPressed: _loadHomeFeed)),
            );
          } else if (!_feedLoading && _homeItems.isEmpty && !_feedHasMore) {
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
              _title(
                tr(
                  context,
                  ru: _photoToken != null
                      ? 'Поиск по фото'
                      : 'Результаты поиска',
                  zh: _photoToken != null ? '图片搜索' : '搜索结果',
                ),
              ),
            ),
          );
          final filters = [
            if (_path.isNotEmpty) _path.last.name,
            if (_minPrice != null || _maxPrice != null)
              [
                if (_searchProvider != null) _searchProvider!.label,
                if (_minPrice != null)
                  tr(context, ru: 'от ${_minPrice!} ₽', zh: '${_minPrice!} ₽起'),
                if (_maxPrice != null)
                  tr(context, ru: 'до ${_maxPrice!} ₽', zh: '至${_maxPrice!} ₽'),
              ].join(' · '),
          ];
          if (filters.isNotEmpty) {
            widgets.add(
              block(
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: filters.map((label) {
                      final design = CargoDesign(context);
                      return DecoratedBox(
                        decoration: design.box(radius: 9),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          child: Text(
                            label,
                            style: design.text(13, FontWeight.w700),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ),
            );
          }
          if (_error != null) {
            widgets.add(
              block(
                OtcommerceStoreNotice(
                  title: ErrorUtils.getErrorInfo(_error).getTitle(context),
                  tone: OtcommerceNoticeTone.error,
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
              !_hasMore &&
              _items.isEmpty) {
            widgets.add(
              block(
                OtcommerceStoreNotice(
                  title: tr(context, ru: 'Товары не найдены', zh: '未找到商品'),
                  icon: Icons.search_rounded,
                  actionLabel: tr(context, ru: 'Сбросить', zh: '重置'),
                  onRetry: () {
                    if (_searchProvider != null) {
                      _searchProvider = null;
                      _homeGeneration++;
                      _home = null;
                    }
                    _returnToStore();
                  },
                  message: tr(
                    context,
                    ru: _photoToken != null
                        ? 'Попробуйте другое фото или выберите другую площадку.'
                        : 'Уточните запрос или выберите другую площадку.',
                    zh: _photoToken != null
                        ? '请尝试其他照片或选择其他平台。'
                        : '请尝试其他分类或关键词。',
                  ),
                ),
              ),
            );
          }
          widgets.add(grid(_items, loading: _loading));
          if (!_loading &&
              _error == null &&
              _hasMore &&
              _emptySearchPages >= otcommerceMaxEmptyAutoPages) {
            widgets.add(
              block(
                OtcommerceContinueBrowsing(
                  onPressed: () => _load(reset: false),
                ),
              ),
            );
          }
        } else if (favoriteState != null) {
          final favorites =
              favoriteState.asData?.value ?? const <OtcommerceProduct>[];
          if (favoriteState.isLoading && !favoriteState.isRefreshing) {
            widgets.add(grid(const [], loading: true));
          } else if (favoriteState.hasError) {
            widgets.add(
              block(
                OtcommerceStoreNotice(
                  tone: OtcommerceNoticeTone.error,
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
                  actionLabel: tr(context, ru: 'Перейти в магазин', zh: '前往商城'),
                  onRetry: widget.section == null
                      ? _returnToStore
                      : _backFromSection,
                ),
              ),
            );
          } else {
            widgets.add(grid(favorites));
          }
        }
        widgets.add(const SliverToBoxAdapter(child: SizedBox(height: 8)));
        final footer =
            widget.postDelivery ||
                wideHeader ||
                MediaQuery.viewInsetsOf(context).bottom > 0
            ? 0.0
            : MediaQuery.paddingOf(context).bottom +
                  62 +
                  AppLayout.bottomBarBottomMarginFor(context) +
                  12;
        return Padding(
          padding: EdgeInsets.only(bottom: footer),
          child: AppRefreshIndicator(
            onRefresh: _refresh,
            child: CustomScrollView(
              key: PageStorageKey(
                widget.postDelivery ? 'post-store-$_tab' : 'otcommerce-store',
              ),
              controller: _scroll,
              cacheExtent: 160,
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: widgets,
            ),
          ),
        );
      },
    );
  }
}

class _StoreHeading extends StatelessWidget {
  const _StoreHeading({required this.postDelivery});

  final bool postDelivery;

  @override
  Widget build(BuildContext context) => StorePageHeading(
    title: tr(context, ru: 'Магазин', zh: '商城'),
    action: StoreOrdersButton(postDelivery: postDelivery),
  );
}
