import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import '../../../core/ui/cargo_design.dart';
import '../../../core/utils/error_utils.dart';
import '../../../core/utils/locale_text.dart';
import '../domain/otcommerce_product.dart';
import 'otcommerce_store_widgets.dart';

/// Optional server suggestions stay in one scrollable row above the products.
class OtcommerceSearchCategories extends StatelessWidget {
  const OtcommerceSearchCategories({
    super.key,
    required this.selected,
    required this.scope,
    required this.suggestions,
    required this.onChanged,
  });

  final OtcommerceSearchCategory? selected;
  final OtcommerceMarketplace? scope;
  final List<OtcommerceSearchCategory> suggestions;
  final ValueChanged<OtcommerceSearchCategory?> onChanged;

  @override
  Widget build(BuildContext context) {
    final categories = [
      if (selected case final category?)
        category
      else
        for (final category in suggestions)
          if (scope == null || category.provider == scope) category,
    ];
    if (categories.isEmpty) return const SizedBox.shrink();
    final design = CargoDesign(context);
    final clear = selected != null;
    Widget button(OtcommerceSearchCategory category) {
      final label = scope == null
          ? '${category.provider.label} · ${category.name}'
          : category.name;
      final action = clear
          ? tr(context, ru: 'Снять уточнение', zh: '清除分类筛选')
          : tr(context, ru: 'Искать в категории', zh: '在分类中搜索');
      return Tooltip(
        message: '$action · $label',
        child: OutlinedButton(
          key: ValueKey(
            'search-category-${category.provider.code}-${category.id}',
          ),
          style: design.outline(
            foreground: clear ? design.accentInk : design.ink,
            radius: 10,
          ),
          onPressed: () => onChanged(clear ? null : category),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 6,
            children: [
              if (!clear) const Icon(Icons.category_outlined, size: 16),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (clear) const Icon(Icons.close_rounded, size: 17),
            ],
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: LayoutBuilder(
        builder: (context, bounds) => SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            spacing: 7,
            children: [
              for (final category in categories)
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: bounds.maxWidth),
                  child: button(category),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Empty results offer a change of search criteria. Paging controls belong
/// after visible products, and retry is reserved for a failed request.
class OtcommerceSearchStatus extends StatelessWidget {
  const OtcommerceSearchStatus({
    super.key,
    required this.result,
    required this.imageSearch,
    required this.photoExpired,
    required this.empty,
    required this.hasMore,
    required this.manual,
    required this.loading,
    required this.error,
    required this.onPhoto,
    required this.onReset,
    required this.onRetry,
    required this.onMore,
    this.onRefine,
    this.onClearCategory,
    this.onClearOptions,
    this.onSearchAll,
    this.onApplyDraft,
  });

  final OtcommerceSearchPage? result;
  final bool imageSearch, photoExpired, empty, hasMore, manual, loading;
  final Object? error;
  final VoidCallback onPhoto, onReset, onRetry, onMore;
  final VoidCallback? onRefine, onApplyDraft;
  final VoidCallback? onClearCategory, onClearOptions, onSearchAll;

  @override
  Widget build(BuildContext context) {
    if (onApplyDraft != null) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: OutlinedButton.icon(
          style: CargoDesign(context).outline(),
          icon: const Icon(Icons.search_rounded, size: 18),
          label: Text(tr(context, ru: 'Найти', zh: '搜索')),
          onPressed: onApplyDraft,
        ),
      );
    }
    if (photoExpired) {
      return OtcommerceStoreNotice(
        icon: Icons.image_search,
        title: tr(context, ru: 'Срок поиска по фото истёк', zh: '图片搜索已过期'),
        message: tr(
          context,
          ru: 'Выберите фото заново. Площадка и фильтры сохранятся.',
          zh: '请重新选择图片，平台和筛选条件将保留。',
        ),
        actionLabel: tr(context, ru: 'Выбрать фото', zh: '选择图片'),
        onRetry: onPhoto,
      );
    }
    if (loading) return const SizedBox.shrink();
    final failure = error;
    final interrupted =
        failure != null ||
        (empty && manual && result?.incomplete == true) ||
        (!hasMore &&
            (result?.incomplete == true ||
                result?.pendingProviders.isNotEmpty == true ||
                result?.hasMore == true));
    if (interrupted) {
      final status = failure is DioException
          ? failure.response?.statusCode
          : null;
      if (!empty && status != 401 && status != 403) {
        return OtcommerceContinueBrowsing(onPressed: onRetry);
      }
      final timeout =
          failure is DioException &&
          (failure.type == DioExceptionType.connectionTimeout ||
              failure.type == DioExceptionType.receiveTimeout ||
              failure.type == DioExceptionType.sendTimeout ||
              failure.response?.statusCode == 410);
      final info = failure is DioException && !timeout
          ? ErrorUtils.getErrorInfo(failure)
          : null;
      return OtcommerceStoreNotice(
        title:
            info?.getTitle(context) ??
            tr(context, ru: 'Не удалось загрузить товары', zh: '商品加载失败'),
        message:
            info?.getMessage(context) ??
            tr(
              context,
              ru: 'Попробуйте ещё раз. Фильтры сохранятся.',
              zh: '请重试，筛选条件将保留。',
            ),
        tone: OtcommerceNoticeTone.error,
        onRetry: onRetry,
      );
    }
    if (!empty) {
      return hasMore && manual
          ? OtcommerceContinueBrowsing(onPressed: onMore)
          : const SizedBox.shrink();
    }
    if (hasMore && !manual) return const SizedBox.shrink();
    final broaden = onClearCategory ?? onClearOptions ?? onSearchAll;
    final notice = OtcommerceStoreNotice(
      title: hasMore && onRefine != null
          ? tr(context, ru: 'Уточните запрос', zh: '请调整关键词')
          : tr(context, ru: 'Товары не найдены', zh: '未找到商品'),
      icon: Icons.search_rounded,
      actionLabel: onRefine != null
          ? tr(context, ru: 'Изменить запрос', zh: '修改关键词')
          : tr(context, ru: 'Сбросить', zh: '重置'),
      onRetry: onRefine ?? onReset,
      message: imageSearch
          ? tr(
              context,
              ru: 'Попробуйте другое фото или выберите другую площадку.',
              zh: '请尝试其他照片或选择其他平台。',
            )
          : onClearCategory != null
          ? tr(context, ru: 'Попробуйте поиск без категории.', zh: '请尝试清除分类筛选。')
          : onSearchAll != null
          ? tr(
              context,
              ru: 'Попробуйте поиск на других площадках.',
              zh: '请尝试搜索其他平台。',
            )
          : onRefine != null && onClearOptions == null
          ? tr(
              context,
              ru: 'Попробуйте другое название товара.',
              zh: '请尝试其他商品名称。',
            )
          : tr(context, ru: 'Измените запрос или фильтры.', zh: '请修改关键词或筛选条件。'),
    );
    if (onRefine == null || broaden == null) return notice;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        notice,
        FilledButton(
          style: CargoDesign(context).filled(),
          onPressed: broaden,
          child: Text(
            onClearCategory != null
                ? tr(context, ru: 'Убрать категорию', zh: '清除分类筛选')
                : onClearOptions != null
                ? tr(context, ru: 'Сбросить', zh: '重置')
                : tr(context, ru: 'Искать на всех площадках', zh: '搜索所有平台'),
          ),
        ),
      ],
    );
  }
}
