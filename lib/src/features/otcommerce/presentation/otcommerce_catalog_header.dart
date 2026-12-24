import 'package:flutter/material.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/ui/app_search_field.dart';
import '../../../core/ui/blurred_modal_bottom_sheet.dart';
import '../../../core/utils/locale_text.dart';
import '../domain/otcommerce_product.dart';
import 'otcommerce_store_design.dart';

/// Compact store controls. The surrounding AppScaffold owns the global menu.
class OtcommerceCatalogHeader extends StatelessWidget {
  const OtcommerceCatalogHeader({
    super.key,
    required this.controller,
    this.focusNode,
    this.scrollController,
    required this.provider,
    required this.sort,
    required this.imageSearch,
    required this.onSearch,
    required this.onPhotoSearch,
    this.onClearPhotoSearch,
    this.onClearSearch,
    required this.onProviderChanged,
    required this.onSortChanged,
    required this.onFilters,
    this.filtersActive = false,
    this.filterSummary,
    this.showControls = true,
    this.showSort = true,
    this.searchAllProviders = false,
    this.searchProvider,
    this.showProviderSelector = true,
    this.markets = OtcommerceMarketplace.values,
  });
  final List<OtcommerceMarketplace> markets;
  final TextEditingController controller;
  final FocusNode? focusNode;
  final ScrollController? scrollController;
  final OtcommerceMarketplace? provider;
  final String sort;
  final bool imageSearch, showControls, showSort;
  final VoidCallback onSearch, onPhotoSearch, onFilters;
  final VoidCallback? onClearPhotoSearch, onClearSearch;
  final bool filtersActive;
  final String? filterSummary;
  final bool searchAllProviders, showProviderSelector;
  final OtcommerceMarketplace? searchProvider;
  final ValueChanged<OtcommerceMarketplace?> onProviderChanged;
  final ValueChanged<String> onSortChanged;
  String _sortLabel(BuildContext context, String value) => switch (value) {
    'price' => tr(context, ru: 'Сначала дешевле', zh: '价格从低到高'),
    '-price' => tr(context, ru: 'Сначала дороже', zh: '价格从高到低'),
    _ => tr(context, ru: 'По популярности', zh: '按热度'),
  };
  @override
  Widget build(BuildContext context) {
    if (!showControls) return const SizedBox.shrink();
    final design = CargoDesign(context);
    return Container(
      key: const ValueKey('otcommerce-controls'),
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: AppSearchField(
                  controller: controller,
                  focusNode: focusNode,
                  scrollController: scrollController,
                  keepFocusOnScroll: true,
                  hintText: imageSearch
                      ? tr(context, ru: 'Поиск по фото', zh: '以图搜图')
                      : tr(
                          context,
                          ru: MediaQuery.sizeOf(context).width < 360
                              ? 'Поиск'
                              : 'Поиск товаров',
                          zh: '搜索商品',
                        ),
                  cargo: true,
                  cargoIcon: 'storeSearch',
                  radius: 12,
                  height: 45,
                  prefixWidth: 36,
                  textInputAction: TextInputAction.search,
                  onChanged: (_) {},
                  onClear: onClearSearch,
                  onSubmitted: (_) => onSearch(),
                  trailingAction: ValueListenableBuilder<TextEditingValue>(
                    valueListenable: controller,
                    builder: (context, value, _) {
                      // The field already has an X for a text draft. Show the
                      // photo X again only once that draft has been cleared.
                      final clearPhoto =
                          imageSearch &&
                          onClearPhotoSearch != null &&
                          value.text.isEmpty;
                      return IconButton(
                        tooltip: clearPhoto
                            ? tr(
                                context,
                                ru: 'Отменить поиск по фото',
                                zh: '取消图片搜索',
                              )
                            : tr(context, ru: 'Поиск по фото', zh: '以图搜图'),
                        onPressed: clearPhoto
                            ? onClearPhotoSearch
                            : onPhotoSearch,
                        style: design.bubble
                            ? IconButton.styleFrom(
                                backgroundColor: design.surface,
                                side: BorderSide(color: design.border),
                                shape: const CircleBorder(),
                                minimumSize: const Size.square(40),
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              )
                            : null,
                        icon: clearPhoto
                            ? Icon(
                                Icons.close_rounded,
                                color: design.accentInk,
                                size: 20,
                              )
                            : CargoIcon(
                                'storePhoto',
                                width: 17,
                                height: 14,
                                color: design.ink,
                              ),
                      );
                    },
                  ),
                ),
              ),
              if (showSort) const SizedBox(width: 6),
              if (showSort)
                _ControlButton(
                  icon: 'storeSort',
                  active: sort != 'default',
                  tooltip: tr(context, ru: 'Сортировка', zh: '排序'),
                  onTap: () async {
                    final value = await showBlurredModalBottomSheet<String>(
                      context: context,
                      useRootNavigator: true,
                      isScrollControlled: true,
                      backgroundColor: design.surface,
                      mobileBorderRadius: const BorderRadius.vertical(
                        top: Radius.circular(29),
                      ),
                      builder: (sheetContext) => SafeArea(
                        top: false,
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const CargoSheetHandle(),
                              Text(
                                tr(context, ru: 'Сортировка', zh: '排序'),
                                style: design.text(24, FontWeight.w800),
                              ),
                              const SizedBox(height: 12),
                              Material(
                                color: design.inset,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(15),
                                  side: BorderSide(color: design.border),
                                ),
                                clipBehavior: Clip.antiAlias,
                                child: Column(
                                  children: [
                                    for (final value in [
                                      'default',
                                      'price',
                                      '-price',
                                    ]) ...[
                                      if (value != 'default')
                                        Divider(
                                          height: 1,
                                          indent: 12,
                                          endIndent: 12,
                                          color: design.border,
                                        ),
                                      ListTile(
                                        selected: value == sort,
                                        selectedTileColor: design.muted,
                                        title: Text(
                                          _sortLabel(context, value),
                                          style: design.text(
                                            15,
                                            FontWeight.w700,
                                          ),
                                        ),
                                        trailing: Icon(
                                          value == sort
                                              ? Icons.check_circle_rounded
                                              : Icons
                                                    .radio_button_unchecked_rounded,
                                          color: value == sort
                                              ? design.ink
                                              : design.border,
                                          size: 19,
                                        ),
                                        onTap: () =>
                                            Navigator.pop(sheetContext, value),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                    if (!context.mounted) return;
                    if (value != null) onSortChanged(value);
                  },
                ),
              const SizedBox(width: 6),
              _ControlButton(
                icon: 'storeFilter',
                active: filtersActive,
                tooltip: tr(context, ru: 'Фильтры', zh: '筛选'),
                onTap: onFilters,
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (showProviderSelector)
            StoreMarketplaceSelector(
              selected: provider,
              onSelect: onProviderChanged,
              keyPrefix: 'store-provider',
              markets: markets,
            ),
          if (sort != 'default' || filterSummary != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 6, 4, 0),
              child: Text(
                [
                  if (sort != 'default') _sortLabel(context, sort),
                  if (filterSummary != null) filterSummary!,
                ].join(' · '),
                style: TextStyle(fontSize: 12, color: design.secondary),
              ),
            ),
        ],
      ),
    );
  }
}

class _ControlButton extends StatelessWidget {
  const _ControlButton({
    required this.icon,
    required this.tooltip,
    this.onTap,
    this.active = false,
  });
  final String icon;
  final String tooltip;
  final VoidCallback? onTap;
  final bool active;
  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final radius = design.corners(12, icon == 'storeFilter' ? 12 : 22);
    final content = Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: active ? design.accent : design.surface,
        border: Border.all(color: active ? design.accent : design.border),
        borderRadius: radius,
      ),
      alignment: Alignment.center,
      child: CargoIcon(
        icon,
        width: 18,
        height: 18,
        color: active ? design.onAccent : design.ink,
      ),
    );
    return onTap == null
        ? content
        : Semantics(
            button: true,
            label: tooltip,
            selected: active,
            child: Tooltip(
              message: tooltip,
              child: InkWell(
                onTap: onTap,
                borderRadius: radius,
                child: content,
              ),
            ),
          );
  }
}
