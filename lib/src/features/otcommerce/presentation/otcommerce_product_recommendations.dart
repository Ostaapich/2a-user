import 'otcommerce_product_loading.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/ui/app_colors.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/utils/error_utils.dart';
import '../../../core/utils/locale_text.dart';
import '../data/otcommerce_catalog.dart';
import '../data/otcommerce_store_api.dart';
import '../domain/otcommerce_product.dart';
import 'otcommerce_product_media.dart';
import 'otcommerce_store_design.dart';
import 'otcommerce_cached_image.dart';
import 'otcommerce_store_widgets.dart';

/// Slivers share the detail page's vertical scroll; seller goods stay horizontal.
class OtcommerceProductRecommendations extends StatelessWidget {
  const OtcommerceProductRecommendations({
    super.key,
    required this.product,
    required this.onOpen,
  });
  final OtcommerceProduct product;
  final ValueChanged<OtcommerceProduct> onOpen;

  @override
  Widget build(BuildContext context) => SliverMainAxisGroup(
    slivers: [
      SliverToBoxAdapter(
        child: OtcommerceDeferredMedia(
          key: ValueKey('${product.identity}:seller-deferred'),
          placeholder: const SizedBox(height: 120),
          preloadExtent: 0,
          builder: (_) => _DiscoverySection(
            key: ValueKey('${product.identity}:seller'),
            source: product,
            kind: 'seller',
            onOpen: onOpen,
          ),
        ),
      ),
      _DeferredSimilar(
        key: ValueKey('${product.identity}:similar-deferred'),
        product: product,
        onOpen: onOpen,
      ),
    ],
  );
}

class _DeferredSimilar extends StatefulWidget {
  const _DeferredSimilar({
    super.key,
    required this.product,
    required this.onOpen,
  });
  final OtcommerceProduct product;
  final ValueChanged<OtcommerceProduct> onOpen;
  @override
  State<_DeferredSimilar> createState() => _DeferredSimilarState();
}

class _DeferredSimilarState extends State<_DeferredSimilar> {
  bool _ready = false;
  @override
  Widget build(BuildContext context) => SliverLayoutBuilder(
    builder: (context, constraints) {
      _ready = _ready || constraints.remainingPaintExtent > 0;
      return _ready
          ? _DiscoverySection(
              key: ValueKey('${widget.product.identity}:similar'),
              source: widget.product,
              kind: 'similar',
              onOpen: widget.onOpen,
            )
          : const SliverToBoxAdapter(child: SizedBox(height: 120));
    },
  );
}

class _DiscoverySection extends ConsumerStatefulWidget {
  const _DiscoverySection({
    super.key,
    required this.source,
    required this.kind,
    required this.onOpen,
  });
  final OtcommerceProduct source;
  final String kind;
  final ValueChanged<OtcommerceProduct> onOpen;

  @override
  ConsumerState<_DiscoverySection> createState() => _DiscoverySectionState();
}

class _DiscoverySectionState extends ConsumerState<_DiscoverySection> {
  final _horizontal = ScrollController();
  final _items = <OtcommerceProduct>[];
  ScrollPosition? _outer;
  bool _loading = false, _hasMore = false, _scheduled = false;
  bool _partial = false;
  int _page = 0, _emptyPages = 0;
  Object? _error;
  String? _unavailableReason;
  bool get _similar => widget.kind == 'similar';

  @override
  void initState() {
    super.initState();
    _horizontal.addListener(_scheduleNearEnd);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _load();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_similar) return;
    final position = Scrollable.maybeOf(context)?.position;
    if (position != _outer) {
      _outer?.removeListener(_scheduleNearEnd);
      _outer = position;
      _outer?.addListener(_scheduleNearEnd);
    }
  }

  @override
  void dispose() {
    _outer?.removeListener(_scheduleNearEnd);
    _horizontal.dispose();
    super.dispose();
  }

  void _scheduleNearEnd() {
    if (_scheduled) return;
    _scheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scheduled = false;
      if (!mounted ||
          _loading ||
          !_hasMore ||
          _error != null ||
          _emptyPages >= otcommerceMaxEmptyAutoPages) {
        return;
      }
      final position = _similar
          ? _outer
          : _horizontal.hasClients
          ? _horizontal.position
          : null;
      if (_items.isEmpty ||
          (position != null &&
              position.hasContentDimensions &&
              position.extentAfter < (_similar ? 500 : 220))) {
        _load();
      }
    });
  }

  Future<void> _load({bool forceRefresh = false}) async {
    if (_loading) return;
    final identity = ref.read(otcommerceIdentityProvider);
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await ref
          .read(otcommerceCatalogProvider)
          .discovery(
            provider: widget.source.provider,
            itemId: widget.source.id,
            kind: widget.kind,
            page: _page + 1,
            language: isZh(context) ? 'zh' : 'ru',
            forceRefresh: forceRefresh,
          );
      if (!mounted) return;
      if (identity != ref.read(otcommerceIdentityProvider)) return;
      setState(() {
        final before = _items.length;
        final ids = _items.map((item) => item.identity).toSet();
        for (final item in result.items) {
          if (item.identity != widget.source.identity &&
              ids.add(item.identity)) {
            _items.add(item);
          }
        }
        _page++;
        // A provider repeating the current page cannot trigger an endless loop.
        _hasMore =
            result.hasMore && (_items.length > before || result.items.isEmpty);
        _emptyPages = result.items.isEmpty ? _emptyPages + 1 : 0;
        _partial = result.partial;
        _unavailableReason = result.unavailableReason;
        _loading = false;
      });
      _scheduleNearEnd();
    } catch (error) {
      if (!mounted) return;
      if (identity != ref.read(otcommerceIdentityProvider)) return;
      setState(() {
        _error = error;
        _loading = false;
      });
    }
  }

  Widget _heading(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 26, bottom: 12),
    child: Text(
      tr(
        context,
        ru: _similar ? 'Похожие товары' : 'Товары этого продавца',
        zh: _similar ? '相似商品' : '该卖家的商品',
      ),
      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
    ),
  );

  Widget _status(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (_loading)
        const Padding(
          padding: EdgeInsets.only(bottom: 16),
          child: OtcommerceProductLoading(cards: true),
        ),
      if (!_loading &&
          _hasMore &&
          _error == null &&
          _emptyPages >= otcommerceMaxEmptyAutoPages)
        OtcommerceContinueBrowsing(onPressed: _load),
      if (!_loading && !_hasMore && _items.isEmpty && _error == null)
        Text(
          tr(
            context,
            ru: _unavailableReason != null
                ? 'Подборка пока недоступна.'
                : _similar
                ? 'Похожие товары пока не найдены.'
                : 'Других товаров продавца пока нет.',
            zh: _unavailableReason != null
                ? '推荐暂时不可用。'
                : _similar
                ? '暂未找到相似商品。'
                : '暂无该卖家的其他商品。',
          ),
          style: TextStyle(color: context.appSecondaryInk),
        ),
      if (_partial && _items.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            tr(
              context,
              ru: 'Часть подборки временно недоступна.',
              zh: '部分推荐暂时不可用。',
            ),
            style: TextStyle(color: context.appSecondaryInk, fontSize: 12),
          ),
        ),
      if (_error != null) ...[
        const SizedBox(height: 10),
        Text(
          ErrorUtils.getErrorInfo(_error).getMessage(context),
          style: TextStyle(color: context.appSecondaryInk),
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: () => _load(forceRefresh: true),
            child: Text(tr(context, ru: 'Повторить', zh: '重试')),
          ),
        ),
      ],
    ],
  );

  @override
  Widget build(BuildContext context) {
    if (_similar) {
      return SliverMainAxisGroup(
        slivers: [
          SliverToBoxAdapter(child: _heading(context)),
          SliverLayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.crossAxisExtent;
              final columns = width < 340
                  ? 1
                  : (width / 180).floor().clamp(2, 4);
              final cardWidth = (width - 12 * (columns - 1)) / columns;
              return SliverGrid(
                key: const ValueKey('similar-products-grid'),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: columns,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  mainAxisExtent: columns == 1 ? 350 : 290,
                ),
                delegate: SliverChildBuilderDelegate(
                  (context, index) => _DiscoveryCard(
                    item: _items[index],
                    kind: widget.kind,
                    width: cardWidth,
                    onOpen: widget.onOpen,
                  ),
                  childCount: _items.length,
                ),
              );
            },
          ),
          SliverToBoxAdapter(child: _status(context)),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _heading(context),
        if (_items.isNotEmpty)
          SizedBox(
            height: 250,
            child: ListView.separated(
              controller: _horizontal,
              scrollDirection: Axis.horizontal,
              itemCount: _items.length,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (context, index) => SizedBox(
                width: 160,
                child: _DiscoveryCard(
                  item: _items[index],
                  kind: widget.kind,
                  width: 160,
                  onOpen: widget.onOpen,
                ),
              ),
            ),
          ),
        _status(context),
      ],
    );
  }
}

class _DiscoveryCard extends StatelessWidget {
  const _DiscoveryCard({
    required this.item,
    required this.kind,
    required this.width,
    required this.onOpen,
  });
  final OtcommerceProduct item;
  final String kind;
  final double width;
  final ValueChanged<OtcommerceProduct> onOpen;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return StoreTicket(
      key: ValueKey('discovery-$kind-${item.identity}'),
      onTap: () => onOpen(item),
      top: Expanded(
        child: OtcommerceProductImage(
          url: item.imageUrls.firstOrNull,
          fit: BoxFit.cover,
          cacheWidth: (width * MediaQuery.devicePixelRatioOf(context))
              .round()
              .clamp(160, 768),
        ),
      ),
      bottom: Padding(
        padding: const EdgeInsets.fromLTRB(10, 6, 10, 9),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 3,
          children: [
            Text(
              item.provider.label,
              style: design.text(11, FontWeight.w800, color: design.secondary),
            ),
            Text(
              item.title.isEmpty ? item.originalTitle : item.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: design.text(13, FontWeight.w800),
            ),
            Text(
              otcommercePrice(context, item.priceCny),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: design.text(17, FontWeight.w900),
            ),
          ],
        ),
      ),
    );
  }
}
