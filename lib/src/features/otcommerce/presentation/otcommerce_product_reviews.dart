import 'otcommerce_product_loading.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/ui/app_colors.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/ui/blurred_modal_bottom_sheet.dart';
import '../../../core/utils/locale_text.dart';
import '../data/otcommerce_product_content_api.dart';
import '../data/otcommerce_store_api.dart';
import '../domain/otcommerce_product_details.dart';
import 'otcommerce_cached_image.dart';
import 'otcommerce_product_gallery.dart';

class OtcommerceProductReviews extends ConsumerStatefulWidget {
  const OtcommerceProductReviews({
    super.key,
    required this.request,
    this.compact = false,
    this.knownReviewCount,
    this.sellerAction,
  });
  final OtcommerceContentRequest request;
  final bool compact;
  final Widget? sellerAction;
  final int? knownReviewCount;
  @override
  ConsumerState<OtcommerceProductReviews> createState() => _ReviewsState();
}

class _ReviewsState extends ConsumerState<OtcommerceProductReviews> {
  OtcommerceReviewsPage? _page;
  bool _loading = true;
  Object? _error;
  @override
  void initState() {
    super.initState();
    if (widget.knownReviewCount == 0) {
      _page = const OtcommerceReviewsPage(
        available: true,
        items: [],
        hasMore: false,
        total: 0,
      );
      _loading = false;
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _load();
    });
  }

  Future<void> _load({bool refresh = false}) async {
    final identity = ref.read(otcommerceIdentityProvider);
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final page = await ref
          .read(otcommerceProductContentApiProvider)
          .reviews(widget.request, forceRefresh: refresh);
      if (!mounted) return;
      if (identity != ref.read(otcommerceIdentityProvider)) return;
      setState(() {
        _page = page;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) => widget.compact
      ? _summary(context)
      : Padding(
          padding: const EdgeInsets.only(top: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      tr(context, ru: 'Отзывы покупателей', zh: '买家评价'),
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (_page?.total != null)
                    Text(
                      '${_page!.total}',
                      style: TextStyle(color: context.appSecondaryInk),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              if (_loading)
                const OtcommerceProductLoading()
              else if (_error != null)
                _reviewRetry(context, () => _load(refresh: true))
              else if (_page?.available != true)
                Text(
                  tr(
                    context,
                    ru: 'Отзывы поставщика пока недоступны.',
                    zh: '商家评价暂不可用。',
                  ),
                  style: TextStyle(color: context.appSecondaryInk),
                )
              else if (_page!.items.isEmpty)
                Text(
                  tr(
                    context,
                    ru: 'У этого товара пока нет отзывов.',
                    zh: '此商品暂无评价。',
                  ),
                  style: TextStyle(color: context.appSecondaryInk),
                )
              else ...[
                for (final review in _page!.items.take(3))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _ReviewCard(review: review),
                  ),
                if (_page!.items.length > 3 || _page!.hasMore)
                  OutlinedButton(
                    onPressed: () => showBlurredModalBottomSheet<void>(
                      context: context,
                      useRootNavigator: true,
                      isScrollControlled: true,
                      backgroundColor: context.appSurface(Colors.white),
                      builder: (_) => _ReviewsSheet(
                        request: widget.request,
                        initial: _page!,
                      ),
                    ),
                    child: Text(tr(context, ru: 'Все отзывы', zh: '全部评价')),
                  ),
              ],
              if (_page?.partial == true)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    tr(
                      context,
                      ru: 'Часть отзывов временно недоступна.',
                      zh: '部分评价暂不可用。',
                    ),
                    style: TextStyle(
                      fontSize: 12,
                      color: context.appSecondaryInk,
                    ),
                  ),
                ),
            ],
          ),
        );

  Widget _summary(BuildContext context) {
    final page = _page;
    final design = CargoDesign(context);
    final photos =
        page?.items.expand((review) => review.imageUrls).take(3).toList() ??
        <String>[];
    return Material(
      color: design.surface,
      shape: RoundedRectangleBorder(
        borderRadius: design.corners(15, 24),
        side: BorderSide(color: design.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          if (widget.sellerAction case final action?) ...[
            action,
            Divider(height: 1, indent: 10, endIndent: 10, color: design.border),
          ],
          InkWell(
            onTap: page?.available == true && page!.items.isNotEmpty
                ? () => showBlurredModalBottomSheet<void>(
                    context: context,
                    useRootNavigator: true,
                    isScrollControlled: true,
                    backgroundColor: design.surface,
                    mobileBorderRadius: const BorderRadius.vertical(
                      top: Radius.circular(29),
                    ),
                    builder: (_) =>
                        _ReviewsSheet(request: widget.request, initial: page),
                  )
                : _error != null
                ? () => _load(refresh: true)
                : null,
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Row(
                children: [
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: design.inset,
                      borderRadius: design.corners(9, 17),
                    ),
                    child: SizedBox.square(
                      dimension: 34,
                      child: Center(
                        child: CargoIcon(
                          'procurementSupport',
                          color: design.ink,
                          width: 19,
                          height: 19,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          tr(context, ru: 'Отзывы покупателей', zh: '买家评价'),
                          style: design.text(15, FontWeight.w800),
                        ),
                        const SizedBox(height: 3),
                        if (_loading)
                          const OtcommerceProductLoading(compact: true)
                        else
                          Text(
                            _error != null
                                ? tr(
                                    context,
                                    ru: 'Повторить загрузку',
                                    zh: '重新加载',
                                  )
                                : page?.available != true
                                ? tr(context, ru: 'Пока недоступны', zh: '暂不可用')
                                : page!.total == 0
                                ? tr(
                                    context,
                                    ru: 'Пока нет отзывов',
                                    zh: '暂无评价',
                                  )
                                : page.total != null
                                ? '${page.total}'
                                : tr(
                                    context,
                                    ru: 'Смотреть отзывы',
                                    zh: '查看评价',
                                  ),
                            style: design.text(
                              13,
                              FontWeight.w600,
                              color: design.secondary,
                            ),
                          ),
                      ],
                    ),
                  ),
                  for (final url in photos)
                    Padding(
                      padding: const EdgeInsets.only(left: 4),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(9),
                        child: SizedBox(
                          width: 32,
                          height: 42,
                          child: OtcommerceCachedImage(
                            url: url,
                            fit: BoxFit.cover,
                            cacheWidth: 128,
                          ),
                        ),
                      ),
                    ),
                  if (page?.items.isNotEmpty == true)
                    const Icon(Icons.chevron_right_rounded),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReviewsSheet extends ConsumerStatefulWidget {
  const _ReviewsSheet({required this.request, required this.initial});
  final OtcommerceContentRequest request;
  final OtcommerceReviewsPage initial;
  @override
  ConsumerState<_ReviewsSheet> createState() => _ReviewsSheetState();
}

class _ReviewsSheetState extends ConsumerState<_ReviewsSheet> {
  final _scroll = ScrollController();
  late final List<OtcommerceReview> _items = [...widget.initial.items];
  late bool _hasMore = widget.initial.hasMore;
  bool _loading = false;
  int _page = 1;
  Object? _error;
  @override
  void initState() {
    super.initState();
    _scroll.addListener(_nearEnd);
  }

  void _nearEnd() {
    if (_scroll.hasClients &&
        _scroll.position.extentAfter < 300 &&
        _hasMore &&
        !_loading &&
        _error == null) {
      _load();
    }
  }

  Future<void> _load({bool refresh = false}) async {
    if (_loading || !_hasMore) return;
    final identity = ref.read(otcommerceIdentityProvider);
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await ref
          .read(otcommerceProductContentApiProvider)
          .reviews(widget.request, page: _page + 1, forceRefresh: refresh);
      if (!mounted) return;
      if (identity != ref.read(otcommerceIdentityProvider)) return;
      setState(() {
        final ids = _items.map((v) => v.id).toSet();
        final previous = _items.length;
        _items.addAll(result.items.where((v) => ids.add(v.id)));
        _page++;
        _hasMore = result.hasMore && _items.length > previous;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error;
        _loading = false;
      });
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    height: MediaQuery.sizeOf(context).height * .84,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  tr(context, ru: 'Отзывы покупателей', zh: '买家评价'),
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Expanded(
            child: ListView.separated(
              controller: _scroll,
              itemCount: _items.length + 1,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                if (index < _items.length) {
                  return _ReviewCard(review: _items[index]);
                }
                if (_loading) {
                  return const Padding(
                    padding: EdgeInsets.all(16),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                if (_error != null) {
                  return _reviewRetry(context, () => _load(refresh: true));
                }
                return const SizedBox(height: 24);
              },
            ),
          ),
        ],
      ),
    ),
  );
}

Widget _reviewRetry(BuildContext context, VoidCallback retry) => Column(
  crossAxisAlignment: CrossAxisAlignment.start,
  children: [
    Text(
      tr(context, ru: 'Не удалось загрузить отзывы.', zh: '无法加载评价。'),
      style: TextStyle(color: context.appSecondaryInk),
    ),
    TextButton.icon(
      onPressed: retry,
      icon: const Icon(Icons.refresh_rounded, size: 18),
      label: Text(tr(context, ru: 'Повторить', zh: '重试')),
    ),
  ],
);

class _ReviewCard extends StatelessWidget {
  const _ReviewCard({required this.review});
  final OtcommerceReview review;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: CargoDesign(context).bubble
        ? CargoDesign(
            context,
          ).box(color: CargoDesign(context).muted, bubbleRadius: 14)
        : BoxDecoration(
            color: context.appBackground(const Color(0xFFF5F5F7)),
            borderRadius: BorderRadius.circular(12),
          ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                review.author.isEmpty
                    ? tr(context, ru: 'Покупатель', zh: '买家')
                    : review.author,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            if (review.rating != null) ...[
              const Icon(
                Icons.star_rounded,
                size: 17,
                color: Color(0xFFEEA22A),
              ),
              Text(review.rating!.toStringAsFixed(1)),
            ],
          ],
        ),
        if (review.createdAt != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              '${review.createdAt!.day.toString().padLeft(2, '0')}.${review.createdAt!.month.toString().padLeft(2, '0')}.${review.createdAt!.year}',
              style: TextStyle(fontSize: 12, color: context.appSecondaryInk),
            ),
          ),
        if (review.features.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              review.features.join(' · '),
              style: TextStyle(fontSize: 12, color: context.appSecondaryInk),
            ),
          ),
        if (review.text.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(
              review.text,
              style: TextStyle(
                fontSize: 14,
                height: 1.4,
                color: context.appForeground(const Color(0xFF202024)),
              ),
            ),
          ),
        if (review.imageUrls.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: _ReviewPhotos(urls: review.imageUrls),
          ),
        for (final answer in review.answers)
          Container(
            margin: const EdgeInsets.only(top: 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: context.appSurface(Colors.white),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  answer.author.isEmpty
                      ? tr(context, ru: 'Ответ продавца', zh: '商家回复')
                      : answer.author,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
                ),
                if (answer.text.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(answer.text),
                  ),
                if (answer.imageUrls.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: _ReviewPhotos(urls: answer.imageUrls),
                  ),
              ],
            ),
          ),
      ],
    ),
  );
}

class _ReviewPhotos extends StatelessWidget {
  const _ReviewPhotos({required this.urls});
  final List<String> urls;
  @override
  Widget build(BuildContext context) => SizedBox(
    height: 72,
    child: ListView.separated(
      scrollDirection: Axis.horizontal,
      itemCount: urls.length,
      separatorBuilder: (_, _) => const SizedBox(width: 8),
      itemBuilder: (context, index) => GestureDetector(
        onTap: () => showOtcommerceImageGallery(
          context,
          imageUrls: urls,
          initialIndex: index,
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: SizedBox(
            width: 72,
            child: OtcommerceCachedImage(
              url: urls[index],
              fit: BoxFit.cover,
              cacheWidth: 216,
            ),
          ),
        ),
      ),
    ),
  );
}
