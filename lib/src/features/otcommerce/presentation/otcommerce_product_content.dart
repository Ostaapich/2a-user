import 'package:twoalogisticcabineuser/src/core/ui/app_colors.dart';
import 'package:flutter/material.dart';
import 'otcommerce_cached_image.dart';
import 'otcommerce_product_gallery.dart';
import '../../../core/utils/locale_text.dart';
import '../domain/otcommerce_product.dart';

class OtcommerceProductContent extends StatefulWidget {
  const OtcommerceProductContent({
    super.key,
    required this.product,
    this.descriptionText,
    this.descriptionImageUrls,
    this.sizeChartImageUrls = const [],
    this.article,
    this.showSpecifications = true,
    this.showDescription = true,
    this.descriptionImageBuilder,
  });
  final OtcommerceProduct product;
  final String? descriptionText;
  final List<String>? descriptionImageUrls;
  final List<String> sizeChartImageUrls;
  final String? article;
  final bool showSpecifications, showDescription;
  final Widget Function(BuildContext, String)? descriptionImageBuilder;
  @override
  State<OtcommerceProductContent> createState() => _ProductContentState();
}

class _ProductContentState extends State<OtcommerceProductContent> {
  bool _allSpecifications = false;
  (OtcommerceProduct, String?, bool)? _specificationKey;
  List<({String label, List<String> values})> _rows = const [];

  List<({String label, List<String> values})> _specificationRows() {
    final key = (widget.product, widget.article, isZh(context));
    if (_specificationKey != key) {
      _rows = _specifications(context, widget.product, article: widget.article);
      _specificationKey = key;
    }
    return _rows;
  }

  @override
  Widget build(BuildContext context) {
    final blocks = widget.showDescription
        ? _descriptionBlocks(widget)
        : <_DescriptionBlock>[];
    final images = blocks
        .where((block) => block.imageUrl != null)
        .map((block) => block.imageUrl!)
        .toList();
    final specifications = widget.showSpecifications
        ? _specificationRows()
        : <({String label, List<String> values})>[];
    final visible = _allSpecifications
        ? specifications
        : specifications.take(6).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (specifications.isNotEmpty) ...[
          const SizedBox(height: 24),
          Text(
            tr(context, ru: 'Характеристики', zh: '商品参数'),
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: context.appForeground(const Color(0xFF202024)),
            ),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            decoration: BoxDecoration(
              color: context.appSurface(Colors.white),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              children: [
                for (var i = 0; i < visible.length; i++) ...[
                  if (i > 0)
                    Divider(
                      height: 1,
                      color: context.appMuted(const Color(0xFFEEEEF1)),
                    ),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          flex: 4,
                          child: Text(
                            visible[i].label,
                            style: const TextStyle(
                              color: Color(0xFF6B7280),
                              fontSize: 14,
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          flex: 6,
                          child: Text(
                            visible[i].values.join(' · '),
                            style: TextStyle(
                              fontWeight: FontWeight.w500,
                              fontSize: 14,
                              color: context.appForeground(
                                const Color(0xFF202024),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (specifications.length > 6)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                key: const ValueKey('product-expand-specifications'),
                onPressed: () =>
                    setState(() => _allSpecifications = !_allSpecifications),
                child: Text(
                  tr(
                    context,
                    ru: _allSpecifications
                        ? 'Скрыть характеристики'
                        : 'Показать все характеристики',
                    zh: _allSpecifications ? '收起参数' : '显示全部参数',
                  ),
                ),
              ),
            ),
        ],
        if (blocks.isNotEmpty) ...[
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                child: Text(
                  tr(context, ru: 'Описание', zh: '商品详情'),
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: context.appForeground(const Color(0xFF202024)),
                  ),
                ),
              ),
              if (widget.sizeChartImageUrls.isNotEmpty)
                TextButton.icon(
                  onPressed: () => showOtcommerceImageGallery(
                    context,
                    imageUrls: widget.sizeChartImageUrls,
                  ),
                  icon: const Icon(Icons.straighten_rounded, size: 18),
                  label: Text(tr(context, ru: 'Размеры', zh: '尺码表')),
                ),
            ],
          ),
          const SizedBox(height: 10),
          for (var index = 0; index < blocks.length; index++)
            if (blocks[index].imageUrl case final String url)
              GestureDetector(
                key: ValueKey('description-image-$index'),
                onTap: () => showOtcommerceImageGallery(
                  context,
                  imageUrls: images,
                  initialIndex: images.indexOf(url),
                ),
                child:
                    widget.descriptionImageBuilder?.call(context, url) ??
                    OtcommerceCachedImage(url: url, fit: BoxFit.fitWidth),
              )
            else if (blocks[index].text case final String text)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  text,
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.45,
                    color: context.appForeground(const Color(0xFF202024)),
                  ),
                ),
              ),
        ],
      ],
    );
  }
}

/// Configurator values are already shown as choices above the purchase controls.
/// Keep the specification table factual, compact and free of supplier IDs.
List<({String label, List<String> values})> _specifications(
  BuildContext context,
  OtcommerceProduct product, {
  String? article,
}) {
  final configurators = product.configuredItems
      .expand((sku) => sku.options)
      .map((option) => option.propertyId)
      .where((id) => id.isNotEmpty)
      .toSet();
  final groups = <String, ({String label, List<String> values})>{
    if (article?.trim().isNotEmpty == true)
      'article': (
        label: tr(context, ru: 'Артикул', zh: '货号'),
        values: [article!.trim()],
      ),
    if (product.brandName.trim().isNotEmpty)
      'brand': (
        label: tr(context, ru: 'Бренд', zh: '品牌'),
        values: [product.brandName.trim()],
      ),
  };
  const seasonNames = {'season', 'сезон', 'время года', '季節', '季节'};
  for (final attribute in product.attributes) {
    if (attribute.isConfigurator ||
        configurators.contains(attribute.propertyId)) {
      continue;
    }
    final name = attribute.name.trim(), value = attribute.value.trim();
    if (name.isEmpty || value.isEmpty) continue;
    final normalizedName = name.toLowerCase();
    if (groups.containsKey('brand') &&
        const {'brand', 'бренд', '品牌'}.contains(normalizedName)) {
      continue;
    }
    if (groups.containsKey('article') &&
        const {'article', 'артикул', '货号'}.contains(normalizedName)) {
      continue;
    }
    // Poizon sends the same season twice, under native and English properties.
    final season =
        seasonNames.contains(name.toLowerCase()) ||
        seasonNames.contains(attribute.propertyId.toLowerCase());
    final key = season
        ? 'season'
        : attribute.propertyId.isEmpty
        ? name.toLowerCase()
        : attribute.propertyId;
    final label = season ? tr(context, ru: 'Сезон', zh: '适用季节') : name;
    final group = groups.putIfAbsent(
      key,
      () => (label: label, values: <String>[]),
    );
    if (!group.values.any(
      (existing) => existing.toLowerCase() == value.toLowerCase(),
    )) {
      group.values.add(value);
    }
  }
  return groups.values.take(200).toList(growable: false);
}

typedef _DescriptionBlock = ({String? text, String? imageUrl});

String _descriptionText(String source) => source
    .replaceAll(RegExp(r'<[^>]*>'), ' ')
    .replaceAll('&nbsp;', ' ')
    .replaceAll('&amp;', '&')
    .replaceAll('&lt;', '<')
    .replaceAll('&gt;', '>')
    .replaceAll('&quot;', '"')
    .replaceAll('&#39;', "'")
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

String? _descriptionImage(String value) {
  final url = value.startsWith('//') ? 'https:$value' : value;
  final uri = Uri.tryParse(url);
  return uri != null &&
          uri.scheme == 'https' &&
          uri.host.isNotEmpty &&
          uri.userInfo.isEmpty
      ? url
      : null;
}

List<_DescriptionBlock> _descriptionBlocks(OtcommerceProductContent widget) {
  final source = (widget.product.descriptionHtml ?? '').replaceAll(
    RegExp(
      r'<(script|style|iframe|object|embed|noscript)\b[^>]*>[\s\S]*?</\1\s*>',
      caseSensitive: false,
    ),
    '',
  );
  // Preserve original interleaving only when raw HTML is actually available.
  // The normalized API's separate text/image arrays do not encode that order.
  if (widget.descriptionText == null &&
      widget.descriptionImageUrls == null &&
      source.isNotEmpty) {
    final blocks = <_DescriptionBlock>[];
    final imageTags = RegExp(
      r"""<img\b[^>]*\bsrc\s*=\s*["']([^"']+)["'][^>]*>""",
      caseSensitive: false,
    );
    var offset = 0, imageCount = 0;
    for (final match in imageTags.allMatches(source)) {
      final text = _descriptionText(source.substring(offset, match.start));
      if (text.isNotEmpty) blocks.add((text: text, imageUrl: null));
      final url = _descriptionImage(match.group(1)!);
      if (url != null && imageCount++ < 200) {
        blocks.add((text: null, imageUrl: url));
      }
      offset = match.end;
    }
    final text = _descriptionText(source.substring(offset));
    if (text.isNotEmpty) blocks.add((text: text, imageUrl: null));
    return blocks;
  }
  final text = widget.descriptionText?.trim() ?? _descriptionText(source);
  return [
    if (text.isNotEmpty) (text: text, imageUrl: null),
    for (final url in (widget.descriptionImageUrls ?? const <String>[]).take(
      200,
    ))
      if (_descriptionImage(url) case final String image)
        (text: null, imageUrl: image),
  ];
}
