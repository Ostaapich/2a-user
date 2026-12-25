import 'package:twoalogisticcabineuser/src/core/ui/app_colors.dart';
import 'package:flutter/material.dart';
import '../../../core/ui/cargo_design.dart';
import 'otcommerce_cached_image.dart';
import 'otcommerce_product_gallery.dart';
import 'otcommerce_product_identity.dart';
import '../domain/otcommerce_product_details.dart';
import '../../../core/utils/locale_text.dart';
import '../domain/otcommerce_product.dart';

class OtcommerceProductContent extends StatefulWidget {
  const OtcommerceProductContent({
    super.key,
    required this.product,
    this.descriptionText,
    this.descriptionBlocks = const [],
    this.descriptionImageUrls,
    this.sizeChartImageUrls = const [],
    this.article,
    this.showSpecifications = true,
    this.showDescription = true,
    this.descriptionImageBuilder,
  });
  final OtcommerceProduct product;
  final String? descriptionText;
  final List<OtcommerceDescriptionBlock> descriptionBlocks;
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
  (OtcommerceProduct, String?, String)? _specificationKey;
  List<({String label, List<String> values})> _rows = const [];

  List<({String label, List<String> values})> _specificationRows() {
    final article = widget.article ?? widget.product.article;
    final key = (widget.product, article, AppCopy.languageOf(context));
    if (_specificationKey != key) {
      _rows = _specifications(context, widget.product, article: article);
      _specificationKey = key;
    }
    return _rows;
  }

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final blocks = widget.showDescription
        ? _descriptionBlocks(widget)
        : <OtcommerceDescriptionBlock>[];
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
        if (widget.showSpecifications)
          if ((widget.article ?? widget.product.article)
              case final String article)
            OtcommerceProductArticle(article: article),
        if (specifications.isNotEmpty) ...[
          const SizedBox(height: 24),
          Text(
            tr(context, ru: 'Характеристики', zh: '商品参数'),
            style: design.text(17, FontWeight.w700),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            decoration: design.box(radius: 14, bubbleRadius: 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < visible.length; i++) ...[
                  if (i > 0) Divider(height: 1, color: design.divider),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          flex: 4,
                          child: Text(
                            visible[i].label,
                            style: design.text(
                              14,
                              FontWeight.w500,
                              color: design.secondary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          flex: 6,
                          child: Text(
                            visible[i].values.join(' · '),
                            style: design.text(14, FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                if (specifications.length > 6)
                  Padding(
                    padding: const EdgeInsets.only(top: 4, bottom: 10),
                    child: Semantics(
                      expanded: _allSpecifications,
                      child: OutlinedButton.icon(
                        key: const ValueKey('product-expand-specifications'),
                        style: design.outline(),
                        onPressed: () => setState(
                          () => _allSpecifications = !_allSpecifications,
                        ),
                        iconAlignment: IconAlignment.end,
                        icon: RotatedBox(
                          quarterTurns: _allSpecifications ? 2 : 0,
                          child: CargoIcon(
                            'chevronDown',
                            width: 12,
                            color: design.ink,
                          ),
                        ),
                        label: Text(
                          tr(
                            context,
                            ru: _allSpecifications
                                ? 'Свернуть характеристики'
                                : 'Показать все характеристики',
                            zh: _allSpecifications ? '收起参数' : '显示全部参数',
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                  ),
              ],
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
    if (const {'brand', 'бренд', '品牌'}.contains(normalizedName) &&
        (groups.containsKey('brand') || otcommerceBrand(value).isEmpty)) {
      continue;
    }
    if (article?.trim().isNotEmpty == true &&
        const {
          'article',
          'article number',
          'style code',
          'артикул',
          'товарный код',
          '货号',
          '款号',
        }.contains(normalizedName)) {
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

List<OtcommerceDescriptionBlock> _descriptionBlocks(
  OtcommerceProductContent widget,
) {
  if (widget.descriptionBlocks.isNotEmpty) return widget.descriptionBlocks;
  final source = (widget.product.descriptionHtml ?? '').replaceAll(
    RegExp(
      r'<(script|style|iframe|object|embed|noscript)\b[^>]*>[\s\S]*?</\1\s*>',
      caseSensitive: false,
    ),
    '',
  );
  // Older clients and stored products may only have the inline description.
  if (widget.descriptionText == null &&
      widget.descriptionImageUrls == null &&
      source.isNotEmpty) {
    final blocks = <OtcommerceDescriptionBlock>[];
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
