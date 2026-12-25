import 'package:dio/dio.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kDebugMode, mapEquals;
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/ui/app_refresh_indicator.dart';
import '../../../core/ui/app_layout.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/ui/blurred_modal_bottom_sheet.dart';
import '../../../core/utils/error_utils.dart';
import '../../../core/utils/locale_text.dart';
import '../data/otcommerce_markets.dart';
import '../data/otcommerce_catalog.dart';
import '../data/otcommerce_store_api.dart';
import '../data/otcommerce_store_navigation.dart';
import '../domain/otcommerce_product.dart';
import '../domain/otcommerce_store.dart';
import '../domain/otcommerce_product_pages.dart';
import 'otcommerce_catalog_header.dart';
import 'otcommerce_search_status.dart';
import 'otcommerce_post_delivery.dart';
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
    this.collection,
    this.postDelivery = false,
  });
  final OtcommerceCollection? collection;
  final bool postDelivery;
  final OtcommerceStoreTab? section;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final markets = ref.watch(otcommerceMarketsProvider);
    // The route gate handles loading and the history-only state.
    if (markets.isEmpty) return const SizedBox.shrink();
    return _StoreBody(
      key: ValueKey((
        ref.watch(otcommerceIdentityProvider),
        markets.map((market) => market.code).join(','),
        section,
        collection,
        postDelivery,
      )),
      markets: markets,
      section: section,
      collection: collection != null && markets.contains(collection!.provider)
          ? collection
          : null,
      postDelivery: postDelivery,
    );
  }
}

class _StoreBody extends ConsumerStatefulWidget {
  const _StoreBody({
    super.key,
    this.section,
    this.collection,
    required this.postDelivery,
    required this.markets,
  });
  final List<OtcommerceMarketplace> markets;
  final OtcommerceCollection? collection;
  final bool postDelivery;
  final OtcommerceStoreTab? section;
  @override
  ConsumerState<_StoreBody> createState() => _StoreBodyState();
}

class _StoreBodyState extends ConsumerState<_StoreBody> {
  final _search = TextEditingController();
  final _searchScroll = ScrollController(keepScrollOffset: false);
  final _scroll = ScrollController();
  final _searchFocus = FocusNode();
  final _controlsKey = GlobalKey();
  late OtcommerceMarketplace _provider = widget.markets.first;
  OtcommerceStoreTab get _tab => widget.section ?? ref.read(_tabs);
  NotifierProvider<OtcommerceStoreTabController, OtcommerceStoreTab>
  get _tabs => storeTabsFor(widget.postDelivery);

  void _selectTab(OtcommerceStoreTab tab) {
    ref.read(_tabs.notifier).select(tab);
  }

  String _query = '', _sort = 'default';
  // One selected scope owns browsing, text/photo search, sorting and filters.
  OtcommerceMarketplace? _searchProvider;
  // A suggested category narrows only this text query. Removing it restores
  // the original marketplace scope, including "all".
  OtcommerceSearchCategory? _refinement;
  OtcommerceMarketplace? get _selectedProvider =>
      _refinement?.provider ?? _searchProvider;
  String? _photoToken, _searchCursor;
  double? _minPrice, _maxPrice;
  final _facets = <OtcommerceMarketplace, OtcommerceFacets>{};
  OtcommerceFacetValue? _brand;
  Map<String, OtcommerceFacetValue> _properties = const {};
  bool _tmallOnly = false;
  bool get _hasOptions =>
      _tmallOnly || _brand != null || _properties.isNotEmpty;

  void _clearOptions({bool keepChoices = false}) {
    _brand = null;
    _tmallOnly = false;
    _properties = const {};
    if (!keepChoices) _facets.clear();
  }

  void _removeOptions() {
    _clearOptions(keepChoices: true);
    _load();
  }

  List<OtcommerceCategory> _path = [];
  OtcommerceStorefront? _home;
  var _searchPages = OtcommerceProductPages();
  List<OtcommerceProduct> get _items => _searchPages.items;
  int _generation = 0, _homeGeneration = 0;
  int _emptySearchPages = 0;
  OtcommerceSearchPage? _searchResult;
  bool _restartedCursor = false, _photoExpired = false;
  bool get _imageSearch => _photoToken != null || _photoExpired;
  bool get _textSearch => _query.isNotEmpty && !_imageSearch;
  bool _pausedForEdit = false, _draftChanged = false;
  bool get _searchPaused => _textSearch && _pausedForEdit;
  bool get _searchPartial => _searchResult?.incomplete ?? false;
  bool get _searchPending =>
      _hasMore && (_searchResult?.pendingProviders.isNotEmpty ?? false);
  final _searchWindow = OtcommerceSearchWindow();
  bool get _defaultSearch => _textSearch && _sort == 'default';

  bool get _canAutoPage {
    if (_defaultSearch) {
      if (!_searchWindow.canContinue) return false;
      final automatic = _searchResult?.autoContinue;
      if (_emptySearchPages > 0 && automatic != null) return automatic;
    }
    return _emptySearchPages <
        (_searchPending ? 3 : otcommerceMaxEmptyAutoPages);
  }

  bool _loading = false, _hasMore = false, _catalogStarted = false;
  String? _resultsLanguage;
  bool get _canKeepResults =>
      _tab == OtcommerceStoreTab.catalog &&
      _items.isNotEmpty &&
      !_loading &&
      !_searchPartial &&
      !_photoExpired &&
      !_searchPending &&
      _error == null &&
      _resultsLanguage == AppCopy.languageOf(context);

  Object? _error, _homeError;
  bool _catalogOpen = false;
  ModalRoute<dynamic>? _catalogRoute, _filtersRoute, _photoRoute;
  var _homePages = OtcommerceProductPages();
  List<OtcommerceProduct> get _homeItems => _homePages.items;
  String? _homeCursor;
  int _feedGeneration = 0, _emptyFeedPages = 0;
  bool _feedLoading = false, _feedHasMore = true;
  Object? _feedError;
  List<OtcommerceMarketplace> _feedMaintenance = const [];
  OtcommerceMarketplace? _recentMaintenance;
  Timer? _noticeExpiry;

  // A progressive first page may contain only the fastest marketplace.
  // Carry a recent confirmation into that list as a hint, never a block.
  List<OtcommerceMarketplace> get _maintenance {
    final home = _tab == OtcommerceStoreTab.home;
    if (!home && _tab != OtcommerceStoreTab.catalog) return const [];
    final scope = _selectedProvider;
    final recent = _recentMaintenance;
    final markets = home
        ? <OtcommerceMarketplace>{
            ..._feedMaintenance,
            if (scope == null &&
                recent != null &&
                _feedHasMore &&
                _homeItems.isNotEmpty)
              recent,
          }
        : _searchResult?.maintenanceProviders;
    if (markets == null || markets.isEmpty) return const [];
    final items = home ? _homeItems : _items;
    final highlights = home
        ? _home?.sections.where((section) => section.kind != 'catalog')
        : null;
    return [
      for (final market in markets)
        if (widget.markets.contains(market) &&
            (scope == null || market == scope) &&
            !items.any((item) => item.provider == market) &&
            !(highlights?.any(
                  (section) =>
                      section.items.any((item) => item.provider == market),
                ) ??
                false))
          market,
    ];
  }

  String? _catalogLanguage;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final language = AppCopy.languageOf(context);
    final previous = _catalogLanguage;
    _catalogLanguage = language;
    if (previous == null || previous == language) return;

    // Supplier cursors and outstanding responses belong to the old language.
    _generation++;
    _homeGeneration++;
    _warmGeneration++;
    _feedGeneration++;
    _home = null;
    _homePages = OtcommerceProductPages();
    _homeCursor = null;
    _feedLoading = false;
    _feedHasMore = true;
    _loading = false;
    _hasMore = false;
    _searchCursor = null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || language != _catalogLanguage) return;
      if (_tab == OtcommerceStoreTab.home) {
        unawaited(_loadHomeFeed(reset: true));
        unawaited(_loadHome());
        unawaited(_warmCategoryTrees());
      } else if (_tab == OtcommerceStoreTab.catalog &&
          _catalogStarted &&
          !_photoExpired) {
        unawaited(_load(preserveDraft: true));
      }
    });
  }

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_loadNearEnd);
    _search.addListener(_onDraftChanged);
    _searchFocus.addListener(_onSearchFocusChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final collection = widget.collection;
      if (collection != null) {
        _provider = collection.provider;
        _searchProvider = collection.provider;
        if (collection.category case final category?) {
          _path = [category];
        } else {
          _query = collection.brand?.name ?? '';
          _search.text = _query;
        }
        _brand = collection.brand;
        unawaited(_load());
        return;
      }
      if (widget.section == null) {
        // The previous catalogue cursor belongs to the previous market set.
        if (_tab == OtcommerceStoreTab.catalog) {
          _selectTab(OtcommerceStoreTab.home);
          return;
        }
        _loadHomeFeed(reset: true);
        _loadHome();
        unawaited(_warmCategoryTrees());
      }
    });
  }

  @override
  void dispose() {
    _noticeExpiry?.cancel();
    _generation++;
    _homeGeneration++;
    _feedGeneration++;
    for (final route in [_catalogRoute, _filtersRoute, _photoRoute]) {
      if (route == null || !route.isActive) continue;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final navigator = route.navigator;
        if (route.isActive && navigator != null && navigator.mounted) {
          navigator.removeRoute(route);
        }
      });
    }
    _scroll.dispose();
    _searchScroll.dispose();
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
    final language = AppCopy.languageOf(context);
    for (final provider in widget.markets) {
      // Let the feed start before decompressing each saved category tree.
      await Future<void>.delayed(Duration.zero);
      if (!mounted ||
          generation != _warmGeneration ||
          _tab != OtcommerceStoreTab.home ||
          _searchFocus.hasFocus ||
          _catalogOpen ||
          !identical(api, ref.read(otcommerceStoreApiProvider)) ||
          language != AppCopy.languageOf(context)) {
        return;
      }
      // Keep the other GET slots free for a search or a product tap.
      // Failure of a speculative read must not block the next marketplace.
      try {
        await api.categories(
          provider,
          language: language,
          waitForRefresh: true,
        );
      } catch (_) {
        continue;
      }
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
            language: AppCopy.languageOf(context),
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
      if (forceRefresh || provider != null) {
        _noticeExpiry?.cancel();
        _recentMaintenance = null;
      }
      if (!forceRefresh) _homePages = OtcommerceProductPages();
      _feedMaintenance = const [];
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
      final language = AppCopy.languageOf(context);
      final result = provider == null
          ? await catalog.searchMarketplaces(
              markets: widget.markets,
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
        _homePages.addPage(_allowedProducts(result.items));
        _feedMaintenance = result.maintenanceProviders;
        if (provider != null &&
            _feedMaintenance.contains(provider) &&
            _homeItems.isEmpty) {
          _recentMaintenance = provider;
          _noticeExpiry?.cancel();
          _noticeExpiry = Timer(const Duration(minutes: 1), () {
            if (mounted) setState(() => _recentMaintenance = null);
          });
        }
        _homeCursor = result.nextCursor;
        _feedHasMore =
            !_feedMaintenance.contains(provider) &&
            result.hasMore &&
            result.nextCursor != null &&
            result.nextCursor != cursor;
        _emptyFeedPages = _homeItems.length > previous
            ? 0
            : _emptyFeedPages + 1;
        if (result.unavailableReason != null ||
            (provider == OtcommerceMarketplace.poizon &&
                result.incomplete &&
                _homeItems.isEmpty &&
                !_feedHasMore)) {
          _feedError = StateError(result.unavailableReason ?? 'partial_feed');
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

  // A server or local paging pause can be crossed with a new drag.
  // Capture the page at drag start so an in-flight response, a scroll animation
  // or a second overscroll from this drag cannot initiate another paid read.
  OtcommerceSearchPage? _dragPage;
  bool _dragTowardEnd = false;
  bool get _canResumeByDrag =>
      _tab == OtcommerceStoreTab.catalog &&
      _defaultSearch &&
      _items.isNotEmpty &&
      _hasMore &&
      !_loading &&
      _error == null &&
      !_searchPartial &&
      !_searchFocus.hasFocus &&
      !_draftChanged &&
      _search.text.trim() == _query &&
      ((_emptySearchPages > 0 &&
              _searchResult?.autoContinue != null &&
              !_canAutoPage) ||
          (_searchPaused && _canAutoPage));

  bool _onCatalogScroll(ScrollNotification event) {
    if (event.depth != 0 || event.metrics.axisDirection != AxisDirection.down) {
      return false;
    }
    if (event is ScrollStartNotification) {
      _dragTowardEnd = false;
      _dragPage = event.dragDetails != null && _canResumeByDrag
          ? _searchResult
          : null;
    } else if (event is ScrollEndNotification) {
      final page = _dragPage;
      _dragPage = null;
      // A fling can reach the bottom well after the finger left the screen.
      if (_dragTowardEnd && page != null && event.metrics.extentAfter <= 1) {
        // Allow iOS overscroll to settle before adding a row of placeholders.
        // A scroll end can be emitted during layout, so rebuild afterwards.
        scheduleMicrotask(() {
          if (mounted && page == _searchResult && _canResumeByDrag) {
            _load(reset: false);
          }
        });
      }
    } else if (_dragPage != null) {
      final delta = switch (event) {
        ScrollUpdateNotification(dragDetails: _?, scrollDelta: final d?) => d,
        OverscrollNotification(dragDetails: _?, overscroll: final d) => d,
        _ => 0.0,
      };
      if (delta < 0 || _dragPage != _searchResult || !_canResumeByDrag) {
        _dragPage = null;
      } else if (delta > 0) {
        _dragTowardEnd = true;
      }
    }
    return false;
  }

  void _loadNearEnd() {
    if (!_scroll.hasClients) return;
    if (_scroll.position.extentAfter >= 500 &&
        !(_tab == OtcommerceStoreTab.catalog && _items.isEmpty)) {
      return;
    }
    if (_tab == OtcommerceStoreTab.home &&
        !_feedLoading &&
        _feedHasMore &&
        _emptyFeedPages < otcommerceMaxEmptyAutoPages &&
        _feedError == null) {
      _loadHomeFeed();
    } else if (_tab == OtcommerceStoreTab.catalog &&
        !_loading &&
        !_searchPaused &&
        _hasMore &&
        _canAutoPage &&
        _error == null) {
      _load(reset: false, automatic: true);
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

  void _applyDraft() {
    final draft = _search.text.trim();
    if (draft != _query) {
      _refinement = null;
      _clearOptions();
    }
    _query = draft;
    if (_query.isNotEmpty) {
      _photoToken = null;
      _photoExpired = false;
    }
  }

  // The current read may be shared. Keep its result and cursor, but do not
  // start another request for the previous text while the user is editing.
  void _onDraftChanged() {
    if (!_textSearch || !_searchFocus.hasFocus) return;
    final changed = _search.text.trim() != _query;
    if (changed == _draftChanged) return;
    setState(() {
      _draftChanged = changed;
      _pausedForEdit = true;
    });
  }

  // Reveal the start of the submitted query without moving the caret.
  void _onSearchFocusChanged() {
    if (_searchFocus.hasFocus) {
      if (_textSearch && !_searchPaused) setState(() => _pausedForEdit = true);
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_searchFocus.hasFocus && _searchScroll.hasClients) {
        _searchScroll.jumpTo(0);
      }
    });
  }

  void _refineSearch() {
    setState(() => _pausedForEdit = true);
    if (_scroll.hasClients) _scroll.jumpTo(0);
    _searchFocus.requestFocus();
  }

  void _clearSearch() {
    // Clearing an unsubmitted draft must not cancel an active photo search.
    if (_query.isEmpty) return;
    _query = '';
    _refinement = null;
    _clearOptions();
    _load();
  }

  void _selectRefinement(OtcommerceSearchCategory? category) {
    if (!_textSearch ||
        _draftChanged ||
        _path.isNotEmpty ||
        _refinement == category) {
      return;
    }
    _searchFocus.unfocus();
    _refinement = category;
    _clearOptions();
    _load();
  }

  Future<void> _load({
    bool reset = true,
    bool forceRefresh = false,
    bool automatic = false,
    bool recoveringCursor = false,
    bool keepCards = false,
    bool preserveDraft = false,
  }) async {
    if (_photoExpired) {
      // Keep the filters editable without resending an invalid photo token.
      setState(() {});
      return;
    }
    if (!reset && (_loading || !_hasMore)) return;
    if (keepCards && _loading) return;
    final remaining = _defaultSearch
        ? _searchWindow.startRead(automatic: automatic || recoveringCursor)
        : null;
    final preserve = keepCards || recoveringCursor;
    final generation = reset ? ++_generation : _generation;
    if (reset) _restartedCursor = recoveringCursor;
    setState(() {
      _selectTab(OtcommerceStoreTab.catalog);
      _catalogStarted = true;
      if (!preserveDraft) {
        _pausedForEdit = false;
        _draftChanged = false;
      }
      _loading = true;
      _error = null;
      if (reset) {
        if (!forceRefresh && !preserve) _searchPages = OtcommerceProductPages();
        _hasMore = false;
        if (!preserve) _searchResult = null;
        _searchCursor = null;
        _emptySearchPages = 0;
      }
    });
    if (reset && !preserve && _scroll.hasClients) _scroll.jumpTo(0);
    try {
      final catalog = ref.read(otcommerceCatalogProvider);
      final language = AppCopy.languageOf(context);
      final result = await catalog.searchMarketplaces(
        markets: widget.markets,
        provider: _selectedProvider,
        query: _query,
        cursor: reset ? null : _searchCursor,
        photoToken: _photoToken,
        sort: _sort,
        categoryId: _refinement?.id ?? _path.lastOrNull?.id,
        brandId: _brand?.id,
        tmallOnly: _tmallOnly,
        properties: [for (final value in _properties.values) value.id],
        minPriceRub: _minPrice,
        maxPriceRub: _maxPrice,
        language: language,
        forceRefresh: forceRefresh,
        remaining: remaining,
      );
      if (!mounted) return;
      if (generation != _generation) return;
      final previousCount = reset && !preserve ? 0 : _items.length;
      setState(() {
        if (reset && forceRefresh && !preserve) {
          _searchPages = OtcommerceProductPages();
        }
        _searchPages.addSearchPage(result, markets: widget.markets);
        if (!_imageSearch && (_textSearch || _path.isNotEmpty)) {
          for (final options in result.facets) {
            if (!widget.markets.contains(options.provider) ||
                (_selectedProvider != null &&
                    options.provider != _selectedProvider)) {
              continue;
            }
            _facets[options.provider] =
                _facets[options.provider]?.merge(options) ?? options;
          }
        }
        if (reset) _resultsLanguage = language;
        final previousCursor = _searchCursor;
        _searchCursor = result.nextCursor;
        _hasMore =
            !result.maintenanceProviders.contains(_selectedProvider) &&
            result.hasMore &&
            result.nextCursor != null &&
            result.nextCursor != previousCursor;
        _emptySearchPages = _items.length > previousCount
            ? 0
            : _emptySearchPages + 1;
        if (_emptySearchPages == 0) _searchWindow.finish();
        if (_items.length == previousCount &&
            result.unavailableReason != null) {
          _error = StateError(result.unavailableReason!);
        }
        _searchResult = result;
        _loading = false;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && generation == _generation) _loadNearEnd();
      });
    } catch (error) {
      if (!mounted) return;
      if (generation != _generation) return;
      final expired =
          error is DioException && error.response?.statusCode == 410;
      if (expired) {
        final body = error.response?.data;
        final reason = body is Map ? body['reason'] : null;
        if (_photoToken != null && reason != 'search_cursor_expired') {
          setState(() {
            _photoToken = null;
            _photoExpired = true;
            _searchCursor = null;
            _searchResult = null;
            _hasMore = false;
            _loading = false;
          });
          return;
        }
        if (!reset &&
            !_restartedCursor &&
            (!_defaultSearch || _searchWindow.canContinue) &&
            !_searchPaused &&
            _tab == OtcommerceStoreTab.catalog) {
          // The query, marketplace and filters still belong to this generation.
          // A second expired cursor requires a user action, never a retry loop.
          return _load(forceRefresh: true, recoveringCursor: true);
        }
      }
      setState(() {
        if (expired) {
          _searchCursor = null;
          _hasMore = false;
        }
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
    if (_photoExpired && query.isEmpty) {
      _photoSearch();
      return;
    }
    if (_photoToken != null && query.isEmpty) {
      _load();
      return;
    }
    if (_textSearch &&
        query == _query &&
        _path.isEmpty &&
        _tab == OtcommerceStoreTab.catalog) {
      if (_loading) {
        if (_searchPaused) setState(() => _pausedForEdit = false);
        return;
      }
      if (_hasMore && (_items.isEmpty || _searchPending || _error != null)) {
        _load(reset: false, forceRefresh: _error != null);
        return;
      }
      if (_canKeepResults) {
        if (_searchPaused) {
          setState(() => _pausedForEdit = false);
          _loadNearEnd();
        }
        return;
      }
    }
    _applyDraft();
    _path = [];
    _load();
  }

  void _changeProvider(OtcommerceMarketplace? provider) {
    if (provider == _selectedProvider) return;
    final browsing = _tab == OtcommerceStoreTab.home;
    // Featured products can arrive after the feed and disprove its notice.
    if (_recentMaintenance != null &&
        !_maintenance.contains(_recentMaintenance)) {
      _noticeExpiry?.cancel();
      _recentMaintenance = null;
    }
    _generation++;
    _homeGeneration++;
    _feedGeneration++;
    setState(() {
      _clearOptions(keepChoices: _path.isEmpty && _refinement == null);
      _refinement = null;
      if (provider != null) _provider = provider;
      _searchProvider = provider;
      _searchCursor = null;
      _path = [];
      _searchPages = OtcommerceProductPages();
      _catalogStarted = _photoExpired;
      _loading = false;
      _hasMore = false;
      _error = null;
      _searchResult = null;
      _home = null;
      _homePages = OtcommerceProductPages();
      _feedMaintenance = const [];
      _homeCursor = null;
      _feedHasMore = true;
      _feedLoading = false;

      _homeError = null;
      _feedError = null;
      _applyDraft();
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
    _photoExpired = false;
    _query = '';
    _search.clear();
    _path = [];
    _load();
  }

  Future<void> _photoSearch() async {
    final provider = _selectedProvider;
    final identity = ref.read(otcommerceIdentityProvider);
    final generation = _generation;
    final result = await showBlurredModalBottomSheet<OtcommerceSearchPage>(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      backgroundColor: CargoDesign(context).surface,
      mobileBorderRadius: const BorderRadius.vertical(top: Radius.circular(29)),
      builder: (sheetContext) {
        _photoRoute = ModalRoute.of(sheetContext);
        return OtcommerceImageSearchSheet(
          provider: provider,
          sort: _sort,
          minPriceRub: _minPrice,
          maxPriceRub: _maxPrice,
        );
      },
    );
    _photoRoute = null;
    if (kDebugMode) {
      debugPrint(
        '[StorePhoto] sheet-return mounted=$mounted result=${result != null} generation=${generation == _generation}',
      );
    }
    if (!mounted) return;
    if (identity != ref.read(otcommerceIdentityProvider) ||
        generation != _generation ||
        provider != _selectedProvider ||
        result == null) {
      return;
    }
    if (_scroll.hasClients) _scroll.jumpTo(0);
    setState(() {
      _generation++;
      _clearOptions();
      _refinement = null;
      _searchProvider = provider;
      if (provider != null) _provider = provider;
      _photoToken = result.photoToken;
      _photoExpired = false;
      _restartedCursor = false;
      _searchCursor = result.nextCursor;
      _query = '';
      _search.clear();
      _path = [];
      _searchPages = OtcommerceProductPages()
        ..addPage(_allowedProducts(result.items));
      _resultsLanguage = AppCopy.languageOf(context);
      _emptySearchPages = _items.isEmpty ? 1 : 0;
      _catalogStarted = true;
      _loading = false;
      _error = null;
      _hasMore =
          !result.maintenanceProviders.contains(provider) &&
          result.hasMore &&
          result.photoToken != null &&
          result.nextCursor != null;
      _searchResult = result;
    });
    _selectTab(OtcommerceStoreTab.catalog);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _loadNearEnd();
    });
  }

  List<OtcommerceProduct> _allowedProducts(List<OtcommerceProduct> items) => [
    for (final item in items)
      if (widget.markets.contains(item.provider)) item,
  ];

  void _openProduct(OtcommerceProduct product) => context.pushNamed(
    'otcommerce-product',
    pathParameters: {'provider': product.provider.code, 'itemId': product.id},
    queryParameters: {if (widget.postDelivery) 'delivery': 'post'},
    extra: product,
  );
  Future<void> _filters() async {
    final current = !_imageSearch && _query == _search.text.trim();
    final result = await showBlurredModalBottomSheet<OtcommerceFilterSelection>(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      backgroundColor: CargoDesign(context).surface,
      mobileBorderRadius: const BorderRadius.vertical(top: Radius.circular(29)),
      builder: (sheetContext) {
        _filtersRoute = ModalRoute.of(sheetContext);
        return OtcommercePriceFilter(
          markets: widget.markets,
          minimum: _minPrice,
          maximum: _maxPrice,
          provider: _selectedProvider,
          facets: current ? Map.unmodifiable(_facets) : const {},
          brand: current ? _brand : null,
          allowTmall: !_imageSearch,
          tmallOnly: _tmallOnly,
          properties: current ? _properties : const {},
        );
      },
    );
    if (!mounted) return;
    _filtersRoute = null;
    if (result != null) {
      if ((_canKeepResults || (_textSearch && _loading)) &&
          _selectedProvider == result.provider &&
          _minPrice == result.min &&
          _maxPrice == result.max &&
          _tmallOnly == result.tmallOnly &&
          _brand == result.brand &&
          mapEquals(_properties, result.properties) &&
          _query == _search.text.trim()) {
        return;
      }
      if (_selectedProvider != result.provider) {
        _clearOptions(keepChoices: _path.isEmpty && _refinement == null);
        _refinement = null;
        _searchProvider = result.provider;
        if (result.provider != null) _provider = result.provider!;
        _path = [];
        _homeGeneration++;
        _feedGeneration++;
        _home = null;
        _homePages = OtcommerceProductPages();
        _homeCursor = null;
        _feedLoading = false;
      }
      _minPrice = result.min;
      _maxPrice = result.max;
      _applyDraft();
      _brand = result.brand;
      _tmallOnly = result.tmallOnly;
      _properties = result.properties;
      _load();
    }
  }

  Future<void> _openCatalog({
    List<OtcommerceCategory> initialPath = const [],
  }) async {
    if (_catalogOpen) return;
    _catalogOpen = true;
    final provider = _refinement?.provider ?? _provider;
    final selectedScope = _selectedProvider;
    final identity = ref.read(otcommerceIdentityProvider);
    // The root sheet may rebuild while its caller is being removed.
    // Keep its requests bound to the same account-scoped cache.
    final api = ref.read(otcommerceStoreApiProvider);
    final language = AppCopy.languageOf(context);
    final path = await showBlurredModalBottomSheet<List<OtcommerceCategory>>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: CargoDesign(context).surface,
      mobileBorderRadius: const BorderRadius.vertical(top: Radius.circular(29)),
      builder: (sheetContext) {
        _catalogRoute = ModalRoute.of(sheetContext);
        return OtcommerceCategorySheet(
          markets: widget.markets,
          provider: provider,
          maintenanceProviders: _maintenance,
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
        !widget.markets.contains(path.last.provider) ||
        provider != (_refinement?.provider ?? _provider) ||
        selectedScope != _selectedProvider ||
        identity != ref.read(otcommerceIdentityProvider)) {
      return;
    }
    _browsePath(path);
  }

  void _browsePath(List<OtcommerceCategory> path) {
    _generation++;
    setState(() {
      _clearOptions();
      _refinement = null;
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
      _photoExpired = false;
      _searchResult = null;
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
    if (_tab != OtcommerceStoreTab.home) {
      _selectTab(OtcommerceStoreTab.home);
      return;
    }
    _generation++;
    setState(() {
      _clearOptions();
      _refinement = null;
      _search.clear();
      _query = '';
      _photoToken = null;
      _photoExpired = false;
      _searchResult = null;
      _searchPages = OtcommerceProductPages();
      _catalogStarted = false;
      _hasMore = false;
      _error = null;
      _searchCursor = null;
      _minPrice = null;
      _maxPrice = null;
      _sort = 'default';
      _path = [];
      _loading = false;
    });
    _loadHome();
    _loadHomeFeed(reset: true);
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _backFromSection() {
    if (context.canPop()) {
      context.pop();
    } else {
      _selectTab(OtcommerceStoreTab.home);
      context.go(widget.postDelivery ? '/shop?delivery=post' : '/shop');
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

  Widget _maintenanceSelector() {
    final markets = widget.markets;
    if (markets.length < 2) return const SizedBox.shrink();
    return StoreMarketplaceSelector(
      selected: _selectedProvider,
      onSelect: _changeProvider,
      keyPrefix: 'store-provider',
      markets: markets,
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
    itemBuilder: (context, index) {
      final item = products[index];
      return OtcommerceStoreGridTile(
        key: ValueKey(item.identity),
        product: item,
        onOpen: _openProduct,
      );
    },
  );
  @override
  Widget build(BuildContext context) {
    if (widget.section == null) {
      ref.watch(_tabs);
      ref.listen(_tabs, (previous, next) {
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
        catalogRequestsFor(widget.postDelivery),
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
    final emptyPoizonFeed =
        _tab == OtcommerceStoreTab.home &&
        _searchProvider == OtcommerceMarketplace.poizon &&
        _homeItems.isEmpty &&
        !(_home?.sections.any(
              (section) =>
                  section.kind != 'catalog' && section.items.isNotEmpty,
            ) ??
            false) &&
        _feedGeneration > 0 &&
        !_feedLoading &&
        _feedError == null &&
        _homeError == null &&
        (!_feedHasMore || _emptyFeedPages >= otcommerceMaxEmptyAutoPages);
    final maintenance = _maintenance;
    final selected = _selectedProvider;
    final blocked =
        maintenance.isNotEmpty &&
        (selected != null || widget.markets.every(maintenance.contains));
    final canSearchAll =
        selected != null &&
        widget.markets.any(
          (market) => market != selected && !maintenance.contains(market),
        );
    return LayoutBuilder(
      builder: (context, constraints) {
        const inset = 16.0;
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
        final header = blocked
            ? _maintenanceSelector()
            : OtcommerceCatalogHeader(
                markets: widget.markets,
                showSort: true,
                controller: _search,
                focusNode: _searchFocus,
                scrollController: _searchScroll,
                provider: _selectedProvider,
                searchProvider: _selectedProvider,
                searchAllProviders: _selectedProvider == null,
                showProviderSelector: true,
                sort: _sort,
                imageSearch: _imageSearch,
                onFilters: _filters,
                filtersActive:
                    _minPrice != null ||
                    _maxPrice != null ||
                    _selectedProvider != null,
                onSearch: _submit,
                onClearSearch: _clearSearch,
                onPhotoSearch: _photoSearch,
                onClearPhotoSearch: _clearPhotoSearch,
                onProviderChanged: _changeProvider,
                onSortChanged: (value) {
                  if (_sort == value &&
                      (_canKeepResults || (_textSearch && _loading)) &&
                      _query == _search.text.trim()) {
                    return;
                  }
                  _sort = value;
                  _applyDraft();
                  _load();
                },
              );
        final widgets = <Widget>[
          if (hasCatalogControls) ...[
            if (!wideHeader)
              block(
                Padding(
                  padding: const EdgeInsets.only(bottom: 9),
                  child: _StoreHeading(postDelivery: widget.postDelivery),
                ),
              ),
            if (widget.postDelivery)
              block(const PostDeliveryUnavailableNotice()),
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
          ] else if (!wideHeader || widget.section == null)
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
        if (!blocked && maintenance.isNotEmpty) {
          widgets.add(
            block(
              OtcommerceMaintenanceNotice(
                providers: maintenance,
                compact: true,
              ),
            ),
          );
        }
        if (blocked) {
          widgets.add(
            block(
              OtcommerceMaintenanceNotice(
                key: const ValueKey('store-provider-maintenance'),
                providers: maintenance,
                onShowAll: canSearchAll ? () => _changeProvider(null) : null,
              ),
            ),
          );
        } else if (_tab == OtcommerceStoreTab.home) {
          if (_homeError != null &&
              _homeItems.isEmpty &&
              !_feedLoading &&
              _feedError == null) {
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
            for (final section in _home!.sections.where(
              (section) =>
                  section.kind != 'catalog' && section.items.isNotEmpty,
            )) {
              widgets.add(
                block(
                  _title(switch (section.kind) {
                    'popular' => tr(
                      context,
                      ru: section.title,
                      zh: '热门商品',
                      en: 'Popular products',
                      be: 'Папулярныя тавары',
                    ),
                    'catalog' => tr(
                      context,
                      ru: section.title,
                      zh: '商品',
                      en: 'Products',
                      be: 'Тавары',
                    ),
                    _ => tr(
                      context,
                      ru: section.title,
                      zh: '精选商品',
                      en: 'Featured products',
                      be: 'Выбраныя тавары',
                    ),
                  }, onAll: section.kind == 'catalog' ? () => _load() : null),
                ),
              );
              widgets.add(grid(_allowedProducts(section.items)));
              widgets.add(
                const SliverToBoxAdapter(child: SizedBox(height: 20)),
              );
            }
          }
          widgets.add(block(_title(tr(context, ru: 'Товары', zh: '商品'))));
          widgets.add(
            grid(_homeItems, loading: _feedLoading || _feedGeneration == 0),
          );
          if (_feedError != null && _homeItems.isNotEmpty) {
            widgets.add(
              block(OtcommerceContinueBrowsing(onPressed: _retryHomeFeed)),
            );
          } else if (_feedError != null) {
            widgets.add(
              block(
                OtcommerceStoreNotice(
                  title: tr(
                    context,
                    ru: 'Не удалось загрузить товары',
                    zh: '商品加载失败',
                  ),
                  message: tr(
                    context,
                    ru: 'Проверьте подключение и попробуйте ещё раз.',
                    zh: '请检查网络连接后重试。',
                  ),
                  onRetry: _retryHomeFeed,
                ),
              ),
            );
          } else if (emptyPoizonFeed) {
            widgets.add(
              block(
                OtcommerceStoreNotice(
                  title: tr(
                    context,
                    ru: 'В подборке Poizon пока нет товаров',
                    zh: 'Poizon 精选暂时没有商品',
                  ),
                  message: canSearchAll
                      ? tr(
                          context,
                          ru: 'Посмотрите товары на других площадках.',
                          zh: '可以浏览其他平台的商品。',
                        )
                      : tr(
                          context,
                          ru: 'Попробуйте поиск по названию или артикулу.',
                          zh: '请尝试按商品名称或货号搜索。',
                        ),
                  actionLabel: tr(context, ru: 'Все площадки', zh: '所有平台'),
                  onRetry: canSearchAll ? () => _changeProvider(null) : null,
                ),
              ),
            );
            // A filtered page is not the end of the catalog. Keep its cursor.
            if (_feedHasMore) {
              widgets.add(
                block(
                  OtcommerceContinueBrowsing(
                    label: tr(
                      context,
                      ru: 'Следующая страница Poizon',
                      zh: '浏览 Poizon 下一页',
                    ),
                    onPressed: _loadHomeFeed,
                  ),
                ),
              );
            }
          } else if (!_feedLoading &&
              _feedHasMore &&
              _emptyFeedPages >= otcommerceMaxEmptyAutoPages) {
            widgets.add(
              block(OtcommerceContinueBrowsing(onPressed: _loadHomeFeed)),
            );
          } else if (!_feedLoading &&
              _homeItems.isEmpty &&
              !_feedHasMore &&
              _homeError == null) {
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
                  ru: _imageSearch ? 'Поиск по фото' : 'Результаты поиска',
                  zh: _imageSearch ? '图片搜索' : '搜索结果',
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
                  tr(
                    context,
                    ru: 'от ${_minPrice!} ₽',
                    en: 'from ${_minPrice!} ₽',
                    be: 'ад ${_minPrice!} ₽',
                    zh: '${_minPrice!} ₽起',
                  ),
                if (_maxPrice != null)
                  tr(
                    context,
                    ru: 'до ${_maxPrice!} ₽',
                    en: 'up to ${_maxPrice!} ₽',
                    be: 'да ${_maxPrice!} ₽',
                    zh: '至${_maxPrice!} ₽',
                  ),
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
          final editing = _textSearch && _draftChanged;
          if (_hasOptions && !editing) {
            final summary = [
              if (_tmallOnly) 'Tmall',
              if (_brand != null) _brand!.name,
              for (final option in _properties.values) option.name,
            ].join(' · ');
            widgets.add(
              block(
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      Flexible(
                        child: OutlinedButton(
                          key: const ValueKey('store-selected-options'),
                          style: CargoDesign(context).outline(),
                          onPressed: _filters,
                          child: Text(
                            summary,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: _removeOptions,
                        tooltip: tr(
                          context,
                          ru: 'Убрать бренд и характеристики',
                          zh: '清除品牌和属性',
                        ),
                        icon: const Icon(Icons.close_rounded, size: 18),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }
          if (_textSearch &&
              !editing &&
              _path.isEmpty &&
              (_refinement != null || _searchPages.suggestions.isNotEmpty)) {
            widgets.add(
              block(
                OtcommerceSearchCategories(
                  // Keep this horizontal offset separate from the search field
                  // and reset it when a new set of criteria starts.
                  key: PageStorageKey(('search-categories', _generation)),
                  selected: _refinement,
                  scope: _searchProvider,
                  suggestions: [
                    for (final suggestion in _searchPages.suggestions)
                      if (widget.markets.contains(suggestion.provider))
                        suggestion,
                  ],
                  onChanged: _selectRefinement,
                ),
              ),
            );
          }
          final manual = _searchPaused || !_canAutoPage;
          final status = block(
            OtcommerceSearchStatus(
              result: _searchResult,
              imageSearch: _imageSearch,
              photoExpired: _photoExpired,
              empty: _items.isEmpty,
              loading: _loading,
              error: _error,
              hasMore: _hasMore,
              manual: manual,
              onRefine: _textSearch ? _refineSearch : null,
              onClearCategory: _refinement != null
                  ? () => _selectRefinement(null)
                  : null,
              onClearOptions: _hasOptions ? _removeOptions : null,
              onSearchAll: canSearchAll ? () => _changeProvider(null) : null,
              onApplyDraft: editing ? _submit : null,
              onPhoto: _photoSearch,
              onReset: () {
                if (_hasOptions) {
                  _removeOptions();
                  return;
                }
                if (_searchProvider != null) {
                  _searchProvider = null;
                  _homeGeneration++;
                  _home = null;
                }
                _returnToStore();
              },
              onRetry: () => _load(
                reset: _error == null || _searchCursor == null || !_hasMore,
                keepCards: _items.isNotEmpty,
                forceRefresh: true,
              ),
              onMore: () {
                _searchFocus.unfocus();
                _load(reset: false);
              },
            ),
          );
          // Refresh errors are reached from the top. A continuation error
          // belongs at the current end of the list, next to the last items.
          final beforeGrid =
              editing ||
              _items.isEmpty ||
              (_error != null && _searchResult == null);
          if (_catalogStarted && beforeGrid) widgets.add(status);
          widgets.add(
            grid(
              _items,
              loading:
                  !editing &&
                  (_loading ||
                      (_items.isEmpty &&
                          _hasMore &&
                          !manual &&
                          _error == null)),
            ),
          );

          if (_catalogStarted && !beforeGrid) widgets.add(status);
        } else if (favoriteState != null) {
          final favorites = _allowedProducts(
            favoriteState.asData?.value ?? const [],
          );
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
        // Keep products under the floating navigation; only the end of the list
        // needs to clear it. The scaffold already stops at the keyboard.
        widgets.add(
          SliverToBoxAdapter(
            child: SizedBox(height: storeNavigationInset(context) + 20),
          ),
        );
        return AppRefreshIndicator(
          onRefresh: _refresh,
          child: NotificationListener<ScrollNotification>(
            onNotification: _onCatalogScroll,
            child: CustomScrollView(
              key: const PageStorageKey('otcommerce-store'),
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
