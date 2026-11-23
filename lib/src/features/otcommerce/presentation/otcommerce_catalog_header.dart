import 'package:flutter/material.dart';
import '../../../core/ui/app_colors.dart';
import '../../../core/ui/app_search_field.dart';
import '../../../core/ui/blurred_modal_bottom_sheet.dart';
import '../../../core/utils/locale_text.dart';
import '../domain/otcommerce_product.dart';

/// Compact store controls. The surrounding AppScaffold owns the global menu.
class OtcommerceCatalogHeader extends StatelessWidget {
  const OtcommerceCatalogHeader({
    super.key,
    required this.controller,
    required this.provider,
    required this.sort,
    required this.imageSearch,
    required this.partial,
    required this.onSearch,
    required this.onPhotoSearch,
    this.onClearPhotoSearch,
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
  });
  final TextEditingController controller;
  final OtcommerceMarketplace? provider;
  final String sort;
  final bool imageSearch, partial, showControls, showSort;
  final VoidCallback onSearch, onPhotoSearch, onFilters;
  final VoidCallback? onClearPhotoSearch;
  final bool filtersActive;
  final String? filterSummary;
  final bool searchAllProviders, showProviderSelector;
  final OtcommerceMarketplace? searchProvider;
  final ValueChanged<OtcommerceMarketplace?> onProviderChanged;
  final ValueChanged<String> onSortChanged;
  String _sortLabel(BuildContext context, String value) => switch (value) {
    'price' => tr(context, ru: 'Сначала дешевле', zh: '价格从低到高'),
    '-price' => tr(context, ru: 'Сначала дороже', zh: '价格从高到低'),
    _ => tr(context, ru: 'По умолчанию', zh: '默认排序'),
  };
  @override
  Widget build(BuildContext context) {
    if (!showControls) return const SizedBox.shrink();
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
                  hintText: imageSearch
                      ? tr(context, ru: 'Поиск по фото', zh: '以图搜图')
                      : tr(context, ru: 'Поиск', zh: '搜索商品'),
                  textInputAction: TextInputAction.search,
                  onChanged: (_) {},
                  onSubmitted: (_) => onSearch(),
                  trailingAction: IconButton(
                    tooltip: imageSearch && onClearPhotoSearch != null
                        ? tr(
                            context,
                            ru: 'Отменить поиск по фото',
                            zh: '取消图片搜索',
                          )
                        : tr(context, ru: 'Поиск по фото', zh: '以图搜图'),
                    onPressed: imageSearch && onClearPhotoSearch != null
                        ? onClearPhotoSearch
                        : onPhotoSearch,
                    icon: Icon(
                      imageSearch && onClearPhotoSearch != null
                          ? Icons.close_rounded
                          : Icons.camera_alt_outlined,
                      color: imageSearch
                          ? context.brandPrimary
                          : AppColors.textSecondary,
                      size: 22,
                    ),
                  ),
                ),
              ),
              if (showSort) const SizedBox(width: 6),
              if (showSort)
                _ControlButton(
                  icon: Icons.sort_rounded,
                  active: sort != 'default',
                  tooltip: tr(context, ru: 'Сортировка', zh: '排序'),
                  onTap: () async {
                    final value = await showBlurredModalBottomSheet<String>(
                      context: context,
                      builder: (sheetContext) => Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              tr(context, ru: 'Сортировка', zh: '排序'),
                              style: const TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 12),
                            for (final value in ['default', 'price', '-price'])
                              ListTile(
                                title: Text(_sortLabel(context, value)),
                                trailing: value == sort
                                    ? Icon(
                                        Icons.check_rounded,
                                        color: context.brandPrimary,
                                      )
                                    : null,
                                onTap: () => Navigator.pop(sheetContext, value),
                              ),
                          ],
                        ),
                      ),
                    );
                    if (!context.mounted) return;
                    if (value != null) onSortChanged(value);
                  },
                ),
              const SizedBox(width: 6),
              _ControlButton(
                icon: Icons.tune_rounded,
                active: filtersActive,
                tooltip: tr(context, ru: 'Фильтры', zh: '筛选'),
                onTap: onFilters,
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (showProviderSelector)
            Container(
              height: 44,
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: const Color(0xFFF0F0F3),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children:
                    <OtcommerceMarketplace?>[
                          null,
                          ...OtcommerceMarketplace.values,
                        ]
                        .map(
                          (entry) => Expanded(
                            child: Semantics(
                              selected: entry == provider,
                              button: true,
                              child: InkWell(
                                key: ValueKey(
                                  'store-provider-${entry?.name ?? 'all'}',
                                ),
                                onTap: () => onProviderChanged(entry),
                                borderRadius: BorderRadius.circular(12),
                                child: Container(
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: entry == provider
                                        ? context.brandPrimary.withValues(
                                            alpha: .10,
                                          )
                                        : Colors.transparent,
                                    borderRadius: BorderRadius.circular(9),
                                  ),
                                  child: Text(
                                    entry?.label ??
                                        tr(context, ru: 'Все', zh: '全部'),
                                    style: TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 13,
                                      color: entry == provider
                                          ? context.brandPrimary
                                          : AppColors.textSecondary,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        )
                        .toList(),
              ),
            ),
          if (sort != 'default' || filterSummary != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 6, 4, 0),
              child: Text(
                [
                  if (sort != 'default') _sortLabel(context, sort),
                  if (filterSummary != null) filterSummary!,
                ].join(' · '),
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
          if (partial)
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
              child: Text(
                tr(
                  context,
                  ru: 'Часть данных временно недоступна. Повторите поиск.',
                  zh: '部分数据暂时不可用，请重试。',
                ),
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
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
  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;
  final bool active;
  @override
  Widget build(BuildContext context) {
    final content = Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        color: active ? context.brandPrimary : Colors.white,
        border: Border.all(
          color: active ? context.brandPrimary : const Color(0xFFE3E7EE),
        ),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(
        icon,
        size: 22,
        color: active ? Colors.white : AppColors.textPrimary,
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
                borderRadius: BorderRadius.circular(12),
                child: content,
              ),
            ),
          );
  }
}
