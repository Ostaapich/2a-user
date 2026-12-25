import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart' hide SearchController;
import '../../../core/ui/app_skeleton.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_toast.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:twoalogisticcabineuser/src/core/ui/blurred_modal_bottom_sheet.dart';

import '../../training/presentation/training_target.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/ui/app_cached_media_image.dart';
import '../../../core/ui/app_search_field.dart';
import '../../../core/utils/locale_text.dart';
import '../../../core/ui/app_layout.dart';
import '../../../core/ui/scroll_to_top_button.dart';
import '../../../core/utils/error_utils.dart';
import '../../auth/data/auth_provider.dart';
import '../../clients/application/client_codes_controller.dart';
import '../../photos/presentation/photo_viewer_screen.dart';
import '../domain/search_result.dart';
import '../data/fake_search_repository.dart' show TrackBindingRequestErrorCode;
import 'search_controller.dart';

class _SearchPageHeader extends StatelessWidget {
  const _SearchPageHeader();

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return Row(
      children: [
        _SearchIconButton(
          icon: 'noCodeBack',
          label: tr(context, ru: 'Назад', zh: '返回'),
          onTap: () => context.canPop() ? context.pop() : context.go('/'),
        ),
        const SizedBox(width: 11),
        Expanded(
          child: Text(
            tr(context, ru: 'Товары без кода', zh: '无客户代码的货物'),
            style: design.text(22, FontWeight.w800, lineHeight: 28),
          ),
        ),
        const SizedBox(width: 8),
        _SearchIconButton(
          icon: 'noCodeHelp',
          label: tr(context, ru: 'Как найти свою посылку', zh: '如何找到我的包裹'),
          onTap: () => showBlurredModalBottomSheet<void>(
            context: context,
            useRootNavigator: true,
            isScrollControlled: true,
            backgroundColor: CargoDesign(context).surface,
            barrierColor: const Color(0x7814110F),
            backdropBlurSigma: 0,
            mobileBorderRadius: const BorderRadius.vertical(
              top: Radius.circular(26),
            ),
            builder: (_) => const _NoCodeHelpSheet(),
          ),
        ),
      ],
    );
  }
}

class _SearchIconButton extends StatelessWidget {
  const _SearchIconButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });
  final String icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return Tooltip(
      message: label,
      child: SizedBox.square(
        dimension: 44,
        child: OutlinedButton(
          onPressed: onTap,
          style: design
              .outline(radius: 14)
              .copyWith(padding: const WidgetStatePropertyAll(EdgeInsets.zero)),
          child: CargoIcon(icon, width: 22, color: design.ink),
        ),
      ),
    );
  }
}

class _NoCodeHelpSheet extends StatelessWidget {
  const _NoCodeHelpSheet();

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final steps = [
      tr(
        context,
        ru: 'Введите трек-номер или его часть. Достаточно 3 символов.',
        zh: '输入完整或部分运单号，至少 3 个字符。',
      ),
      tr(
        context,
        ru: 'Сверьте фото посылки с данными заказа.',
        zh: '将包裹照片与订单信息核对。',
      ),
      tr(
        context,
        ru: 'Запросите привязку и приложите подтверждение.',
        zh: '提交关联申请并附上证明。',
      ),
    ];
    return ColoredBox(
      color: design.surface,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          16,
          0,
          16,
          math.max(24, MediaQuery.paddingOf(context).bottom),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const CargoSheetHandle(bottom: 15),
            Text(
              tr(context, ru: 'Как найти свою посылку', zh: '如何找到我的包裹'),
              style: design.text(24, FontWeight.w800, lineHeight: 30),
            ),
            const SizedBox(height: 6),
            Text(
              tr(
                context,
                ru: 'Здесь собраны посылки, которые склад принял без кода клиента.',
                zh: '这里展示仓库收到的无客户代码包裹。',
              ),
              style: design.text(
                15,
                FontWeight.w600,
                color: design.secondary,
                lineHeight: 20,
              ),
            ),
            const SizedBox(height: 15),
            for (final (index, step) in steps.indexed)
              Padding(
                padding: EdgeInsets.only(top: index == 0 ? 0 : 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 28,
                      height: 28,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: design.muted,
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Text(
                        '${index + 1}',
                        style: design.text(14, FontWeight.w800, lineHeight: 18),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          step,
                          style: design.text(
                            15,
                            FontWeight.w600,
                            lineHeight: 20,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 15),
            OutlinedButton(
              style: design
                  .outline(radius: 13, height: 48)
                  .copyWith(
                    textStyle: WidgetStatePropertyAll(
                      design.text(15, FontWeight.w800, lineHeight: 19),
                    ),
                  ),
              onPressed: () => Navigator.of(context).pop(),
              child: Text(tr(context, ru: 'Понятно', zh: '明白了')),
            ),
          ],
        ),
      ),
    );
  }
}

class TrackSearchNoCodeScreen extends ConsumerStatefulWidget {
  const TrackSearchNoCodeScreen({super.key, this.initialQuery});

  final String? initialQuery;

  @override
  ConsumerState<TrackSearchNoCodeScreen> createState() =>
      _TrackSearchNoCodeScreenState();
}

class _TrackSearchNoCodeScreenState
    extends ConsumerState<TrackSearchNoCodeScreen> {
  final _ctrl = TextEditingController();
  final _focusNode = FocusNode();
  final _scrollController = ScrollController();
  String? _validationMessage;
  String _submittedQuery = '';

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(() {
      if (!mounted) return;
      setState(() {});
    });
    _scrollController.addListener(_onScroll);
    final initialQuery = widget.initialQuery?.trim();
    if (initialQuery == null || initialQuery.isEmpty) return;

    _ctrl.text = initialQuery;
    _ctrl.selection = TextSelection.collapsed(offset: initialQuery.length);

    if (initialQuery.length >= 3) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _run();
      });
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _focusNode.dispose();
    _scrollController.dispose();
    _ctrl.dispose();
    super.dispose();
  }

  void _run() {
    FocusScope.of(context).unfocus();
    final query = _ctrl.text.trim();
    if (query.isNotEmpty && query.length < 3) {
      setState(
        () => _validationMessage = tr(
          context,
          ru: 'Введите минимум 3 символа трек-номера.',
          zh: '请输入至少 3 个运单号字符。',
        ),
      );
      return;
    }
    setState(() {
      _validationMessage = null;
      _submittedQuery = query;
    });
    ref.read(searchControllerProvider.notifier).search(query);
  }

  void _clearSearch() {
    _ctrl.clear();
    _run();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    if (position.extentAfter < 420) {
      ref.read(searchControllerProvider.notifier).loadMore();
    }
  }

  @override
  Widget build(BuildContext context) {
    final activeClientCode = ref.watch(activeClientCodeProvider);
    final results = ref.watch(searchControllerProvider);
    final design = CargoDesign(context);
    final topPad = AppLayout.useSideNavigation(context)
        ? 16.0
        : AppLayout.topBarTotalHeight(context) - 4;
    final bottomPad = AppLayout.bottomScrollPadding(context);

    return ColoredBox(
      color: design.background,
      child: Stack(
        children: [
          CustomScrollView(
            controller: _scrollController,
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            slivers: [
              SliverPadding(
                padding: EdgeInsets.fromLTRB(16, topPad, 16, 0),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    const _SearchPageHeader(),
                    const SizedBox(height: 18),
                    _buildSearchField(context),
                    if (_validationMessage case final String message) ...[
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          message,
                          style: design.text(
                            13,
                            FontWeight.w600,
                            color: Theme.of(context).colorScheme.error,
                            lineHeight: 18,
                          ),
                        ),
                      ),
                    ] else ...[
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          CargoIcon(
                            'noCodeInfo',
                            width: 18,
                            color: design.secondary,
                          ),
                          const SizedBox(width: 7),
                          Expanded(
                            child: Text(
                              tr(
                                context,
                                ru: 'Сверьте трек-номер и фото с данными заказа.',
                                zh: '请根据订单信息核对运单号和照片。',
                              ),
                              style: design.text(
                                14,
                                FontWeight.w600,
                                color: design.secondary,
                                lineHeight: 19,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 16),
                  ]),
                ),
              ),
              ..._buildResultSlivers(results, activeClientCode),
              SliverToBoxAdapter(child: SizedBox(height: bottomPad + 16)),
            ],
          ),
          ScrollToTopButton(controller: _scrollController),
        ],
      ),
    );
  }

  Widget _buildSearchField(BuildContext context) {
    final design = CargoDesign(context);
    return Row(
      children: [
        Expanded(
          child: TrainingTarget(
            id: 'nocode.search',
            child: AppSearchField(
              cargo: true,
              controller: _ctrl,
              focusNode: _focusNode,
              hasError: _validationMessage != null,
              hintText: tr(context, ru: 'Введите трек-номер', zh: '输入运单号'),
              textInputAction: TextInputAction.search,
              onChanged: (_) => setState(() => _validationMessage = null),
              onClear: _clearSearch,
              onSubmitted: (_) => _run(),
            ),
          ),
        ),
        const SizedBox(width: 8),
        FilledButton(
          style: design
              .filled(radius: 14)
              .copyWith(
                minimumSize: const WidgetStatePropertyAll(Size(82, 48)),
              ),
          onPressed: _run,
          child: Text(tr(context, ru: 'Найти', zh: '搜索')),
        ),
      ],
    );
  }

  List<Widget> _buildResultSlivers(
    AsyncValue<NoCodeCatalogState> results,
    String? activeClientCode,
  ) {
    return results.when(
      loading: () => const [
        SliverPadding(
          padding: EdgeInsets.symmetric(horizontal: 16),
          sliver: SliverToBoxAdapter(child: AppSkeleton()),
        ),
      ],
      error: (error, _) {
        final info = ErrorUtils.getErrorInfo(error);
        return [
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverToBoxAdapter(
              child: _SearchStateCard(
                icon: 'noCodeLoadError',
                title: tr(
                  context,
                  ru: 'Не удалось загрузить каталог',
                  zh: '无法加载目录',
                ),
                message: info.getMessage(context),
                isError: true,
                actionLabel: tr(context, ru: 'Повторить', zh: '重试'),
                onAction: () => ref
                    .read(searchControllerProvider.notifier)
                    .search(_submittedQuery),
              ),
            ),
          ),
        ];
      },
      data: (catalog) {
        if (catalog.items.isEmpty) {
          final searching = catalog.query.isNotEmpty;
          return [
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              sliver: SliverToBoxAdapter(
                child: _SearchStateCard(
                  icon: searching ? 'noCodeNoMatches' : 'noCodeEmpty',
                  title: searching
                      ? tr(context, ru: 'Ничего не найдено', zh: '没有匹配结果')
                      : tr(
                          context,
                          ru: 'Пока нет товаров без кода',
                          zh: '目录暂无包裹',
                        ),
                  message: searching
                      ? tr(
                          context,
                          ru: 'Проверьте трек-номер или вернитесь в каталог.',
                          zh: '请核对运单号或清除搜索。',
                        )
                      : tr(
                          context,
                          ru: 'Новые посылки без кода появятся здесь.',
                          zh: '请稍后查看目录。',
                        ),
                  actionLabel: searching
                      ? tr(context, ru: 'Очистить поиск', zh: '清除搜索')
                      : null,
                  onAction: searching ? _clearSearch : null,
                ),
              ),
            ),
          ];
        }

        return [
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverList(
              delegate: SliverChildBuilderDelegate((context, index) {
                if (index == 0) {
                  return Padding(
                    padding: const EdgeInsets.only(top: 5, bottom: 10),
                    child: _ResultsHeader(
                      count: catalog.total,
                      searching: catalog.query.isNotEmpty,
                    ),
                  );
                }
                if (index <= catalog.items.length) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: NoCodeResultTile(
                      result: catalog.items[index - 1],
                      activeClientCode: activeClientCode,
                    ),
                  );
                }
                return NoCodeLoadMoreFooter(catalog: catalog);
              }, childCount: catalog.items.length + 2),
            ),
          ),
        ];
      },
    );
  }
}

class _ResultsHeader extends StatelessWidget {
  const _ResultsHeader({required this.count, required this.searching});
  final int count;
  final bool searching;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return Row(
      children: [
        Expanded(
          child: Text(
            searching
                ? tr(context, ru: 'Результаты поиска', zh: '搜索结果')
                : tr(context, ru: 'Посылки в каталоге', zh: '目录中的包裹'),
            style: design.text(19, FontWeight.w800),
          ),
        ),
        Container(
          constraints: const BoxConstraints(minWidth: 29, minHeight: 24),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: design.muted,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text('$count', style: design.text(13, FontWeight.w800)),
        ),
      ],
    );
  }
}

class NoCodeLoadMoreFooter extends ConsumerWidget {
  const NoCodeLoadMoreFooter({
    super.key,
    required this.catalog,
    this.controllerProvider,
  });

  final NoCodeCatalogState catalog;
  final AsyncNotifierProvider<SearchController, NoCodeCatalogState>?
  controllerProvider;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void loadMore() => ref
        .read((controllerProvider ?? searchControllerProvider).notifier)
        .loadMore();

    if (catalog.isLoadingMore) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Center(
          child: SizedBox.square(
            dimension: 24,
            child: CircularProgressIndicator(
              strokeWidth: 2.4,
              color: CargoDesign(context).accent,
            ),
          ),
        ),
      );
    }
    if (catalog.loadMoreError != null) {
      return Padding(
        padding: const EdgeInsets.only(top: 2),
        child: OutlinedButton.icon(
          onPressed: loadMore,
          icon: const Icon(Icons.refresh_rounded, size: 18),
          label: Text(tr(context, ru: 'Загрузить ещё раз', zh: '重新加载')),
        ),
      );
    }
    if (!catalog.hasMore) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: OutlinedButton(
        onPressed: loadMore,
        child: Text(tr(context, ru: 'Показать ещё', zh: '加载更多')),
      ),
    );
  }
}

class _SearchStateCard extends StatelessWidget {
  const _SearchStateCard({
    required this.icon,
    required this.title,
    required this.message,
    this.onAction,
    this.actionLabel,
    this.isError = false,
  });
  final String icon;
  final String title;
  final String message;
  final VoidCallback? onAction;
  final String? actionLabel;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return Column(
      children: [
        Divider(height: 1, color: design.border),
        const SizedBox(height: 15),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: isError
                    ? Theme.of(context).colorScheme.errorContainer
                    : design.inset,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Center(
                child: CargoIcon(
                  icon,
                  color: isError
                      ? Theme.of(context).colorScheme.onErrorContainer
                      : design.ink,
                  width: 22,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 1),
                  Text(
                    title,
                    style: design.text(17, FontWeight.w800, lineHeight: 22),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    message,
                    style: design.text(
                      14,
                      FontWeight.w600,
                      color: design.secondary,
                      lineHeight: 19,
                    ),
                  ),
                  if (actionLabel case final String label) ...[
                    const SizedBox(height: 4),
                    OutlinedButton(
                      style: design
                          .outline(radius: 13)
                          .copyWith(
                            minimumSize: WidgetStatePropertyAll(
                              Size(isError ? 112 : 150, 44),
                            ),
                          ),
                      onPressed: onAction,
                      child: Text(label),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class NoCodeResultTile extends ConsumerWidget {
  const NoCodeResultTile({
    super.key,
    required this.result,
    required this.activeClientCode,
    this.controllerProvider,
  });
  final SearchResult result;
  final String? activeClientCode;
  final AsyncNotifierProvider<SearchController, NoCodeCatalogState>?
  controllerProvider;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = result;
    final design = CargoDesign(context);
    final locale = Localizations.localeOf(context);
    final status = locale.languageCode == 'zh' && r.statusZh?.isNotEmpty == true
        ? r.statusZh!
        : r.status;
    final statusFill = design.dark
        ? const Color(0xFF18382D)
        : const Color(0xFFDCEFE3);
    final statusInk = design.dark
        ? const Color(0xFFACDCC6)
        : const Color(0xFF24664F);
    final date = DateFormat('dd.MM.yyyy').format(r.updatedAt.toLocal());
    final bind = tr(context, ru: 'Запросить привязку', zh: '申请关联');
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: design.box(radius: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(r.trackCode, style: design.text(19, FontWeight.w800)),
          const SizedBox(height: 5),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 5,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: statusFill,
                  borderRadius: BorderRadius.circular(7),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 5,
                  ),
                  child: Text(
                    status,
                    style: design.text(12, FontWeight.w800, color: statusInk),
                  ),
                ),
              ),
              Text(
                tr(
                  context,
                  ru: 'Обновлён $date',
                  en: 'Updated $date',
                  be: 'Абноўлены $date',
                  zh: '更新于 $date',
                ),
                style: design.text(
                  13,
                  FontWeight.w600,
                  color: design.secondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Divider(height: 1, color: design.border),
          const SizedBox(height: 12),
          _PhotoReportSection(result: r),
          if (r.hasPendingQuestion) ...[
            const SizedBox(height: 12),
            const _PendingRequestBanner(),
          ] else if (r.showBindButton && activeClientCode != null) ...[
            const SizedBox(height: 12),
            if (r.photoReportPhotos.isEmpty)
              OutlinedButton(
                style: design.outline(radius: 13),
                onPressed: () => _openBindingSheet(context, ref),
                child: Text(bind),
              )
            else
              FilledButton(
                style: design.filled(radius: 13, height: 44),
                onPressed: () => _openBindingSheet(context, ref),
                child: Text(bind),
              ),
          ],
        ],
      ),
    );
  }

  void _openBindingSheet(BuildContext context, WidgetRef ref) {
    final code = activeClientCode;
    if (code == null) return;
    final auth = ref.read(authProvider);
    final clientId = auth.clientId;
    if (clientId == null) {
      AppToast.show(
        context,
        tr(context, ru: 'Сессия устарела. Войдите заново.', zh: '会话已过期，请重新登录。'),
        isError: true,
      );
      return;
    }
    showBlurredModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: CargoDesign(context).surface,
      barrierColor: const Color(0x7814110F),
      backdropBlurSigma: 0,
      mobileBorderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
      builder: (_) => _RequestBindingSheet(
        result: result,
        activeClientCode: code,
        clientId: clientId,
        controllerProvider: controllerProvider ?? searchControllerProvider,
      ),
    );
  }
}

class _PhotoReportSection extends StatelessWidget {
  const _PhotoReportSection({required this.result});

  final SearchResult result;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final photos = result.photoReportPhotos;
    if (photos.isEmpty) {
      return Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: design.inset,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Center(
              child: CargoIcon(
                'noCodePhotoPending',
                width: 23,
                color: design.ink,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              tr(context, ru: 'Фото ещё готовится', zh: '照片尚在准备中'),
              style: design.text(15, FontWeight.w800),
            ),
          ),
        ],
      );
    }
    return SizedBox(
      height: 78,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: photos.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final photo = photos[index];
          return Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(11),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => PhotoViewerScreen.openFullscreen(
                context,
                item: photo,
                gallery: photos,
                initialIndex: index,
              ),
              child: SizedBox.square(
                dimension: 78,
                child: photo.isVideo
                    ? DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              design.accent.withValues(alpha: 0.82),
                              Colors.black.withValues(alpha: 0.56),
                            ],
                          ),
                        ),
                        child: const Icon(
                          Icons.play_circle_fill_rounded,
                          color: Colors.white,
                          size: 38,
                        ),
                      )
                    : AppCachedMediaImage(
                        url: photo.url,
                        fit: BoxFit.cover,
                        thumbnailSize: 480,
                        memCacheWidth: 320,
                        memCacheHeight: 320,
                        maxWidthDiskCache: 640,
                        maxHeightDiskCache: 640,
                        filterQuality: FilterQuality.medium,
                      ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _PendingRequestBanner extends StatelessWidget {
  const _PendingRequestBanner();

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final ink = design.dark ? const Color(0xFFF3CB80) : const Color(0xFF825003);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: design.dark ? const Color(0xFF3D2D15) : const Color(0xFFFFEFCF),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          CargoIcon('noCodePending', width: 20, color: ink),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr(context, ru: 'Запрос отправлен', zh: '申请已发送'),
                  style: design.text(
                    14,
                    FontWeight.w800,
                    color: ink,
                    lineHeight: 19,
                  ),
                ),
                Text(
                  tr(
                    context,
                    ru: 'Склад проверит подтверждение.',
                    zh: '仓库将核对证明。',
                  ),
                  style: design.text(
                    13,
                    FontWeight.w600,
                    color: ink,
                    lineHeight: 18,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RequestBindingSheet extends ConsumerStatefulWidget {
  final SearchResult result;
  final String activeClientCode;
  final int clientId;
  final AsyncNotifierProvider<SearchController, NoCodeCatalogState>
  controllerProvider;

  const _RequestBindingSheet({
    required this.result,
    required this.activeClientCode,
    required this.clientId,
    required this.controllerProvider,
  });

  @override
  ConsumerState<_RequestBindingSheet> createState() =>
      _RequestBindingSheetState();
}

class _RequestBindingSheetState extends ConsumerState<_RequestBindingSheet> {
  Uint8List? _photoBytes;
  String? _photoFileName;
  String? _photoUrl;
  String? _error;
  bool _picking = false;
  bool _uploading = false;
  bool _sending = false;
  bool _checkPending = false;

  Future<void> _pickPhoto() async {
    if (_picking || _sending || _uploading) return;
    setState(() => _picking = true);
    try {
      final file = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 85,
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      setState(() {
        _photoBytes = bytes;
        _photoFileName = file.name;
        _photoUrl = null;
      });
      await _upload();
    } catch (_) {
      if (mounted) {
        AppToast.showCargo(
          context,
          tr(
            context,
            ru: 'Не удалось открыть выбор скриншота',
            zh: '无法打开截图选择器',
          ),
          message: tr(context, ru: 'Попробуйте ещё раз.', zh: '请重试。'),
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _upload() async {
    final bytes = _photoBytes;
    final name = _photoFileName;
    if (bytes == null || name == null || _uploading) return;
    setState(() {
      _uploading = true;
      _error = null;
    });
    final url = await ref
        .read(widget.controllerProvider.notifier)
        .uploadBindingPhoto(bytes, name);
    if (!mounted) return;
    setState(() {
      _uploading = false;
      _photoUrl = url;
      if (url == null) {
        _error = tr(
          context,
          ru: 'Не удалось загрузить фото. Повторите загрузку.',
          zh: '无法上传照片，请重新上传。',
        );
      }
    });
  }

  Future<void> _send() async {
    final url = _photoUrl;
    if (url == null || _sending || _uploading || _picking) return;
    final currentCode = ref.read(activeClientCodeProvider);
    final currentClient = ref.read(authProvider);
    if (currentCode != widget.activeClientCode ||
        currentClient.clientId != widget.clientId) {
      setState(
        () => _error = tr(
          context,
          ru: 'Код клиента изменился. Откройте форму заново.',
          zh: '客户代码已更改，请重新打开表单。',
        ),
      );
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    final controller = ref.read(widget.controllerProvider.notifier);
    final track = widget.result;
    try {
      if (_checkPending) {
        await _checkBinding(controller);
        return;
      }
      final result = await controller.requestBinding(
        trackId: track.id,
        trackNumber: track.trackCode,
        clientCode: widget.activeClientCode,
        clientId: widget.clientId,
        clientCodeId: ref.read(activeClientCodeIdProvider),
        currentClientCode: track.clientCode,
        photoUrl: url,
      );
      if (!mounted) return;
      if (result.isSuccess) {
        Navigator.of(context).pop();
        return;
      }
      if (result.errorCode == TrackBindingRequestErrorCode.unknown ||
          result.errorCode == TrackBindingRequestErrorCode.requestExists) {
        await _checkBinding(controller);
        return;
      }
      setState(
        () => _error = trackBindingRequestErrorMessage(
          result.errorCode,
          isZh: Localizations.localeOf(context).languageCode == 'zh',
        ),
      );
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _checkBinding(SearchController controller) async {
    final track = widget.result;
    final available = await controller.checkBindingAvailability(
      track.id,
      track.trackCode,
    );
    if (!mounted) return;
    if (available == false) {
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _checkPending = available == null;
      _error = available == null
          ? tr(
              context,
              ru: 'Не удалось проверить статус запроса. Проверьте подключение и повторите проверку.',
              zh: '无法查看申请状态，请检查网络并重试。',
            )
          : tr(
              context,
              ru: 'Склад ещё не получил запрос. Можно отправить его снова.',
              zh: '仓库尚未收到申请，可以重新发送。',
            );
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(widget.controllerProvider.notifier);
    final design = CargoDesign(context);
    final canSend = _photoUrl != null && !_uploading && !_sending && !_picking;
    final uploaded = _photoUrl != null;
    return PopScope(
      canPop: !_sending,
      child: Container(
        color: design.surface,
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * .88,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const CargoSheetHandle(bottom: 15),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 15),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      tr(context, ru: 'Запросить привязку', zh: '申请关联'),
                      style: design.text(24, FontWeight.w800, lineHeight: 30),
                    ),
                    const SizedBox(height: 15),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      constraints: const BoxConstraints(minHeight: 60),
                      decoration: BoxDecoration(
                        color: design.inset,
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(
                              child: _fact(
                                design,
                                tr(context, ru: 'Трек-номер', zh: '运单号'),
                                widget.result.trackCode,
                              ),
                            ),
                            const SizedBox(width: 14),
                            VerticalDivider(
                              width: 1,
                              indent: 3,
                              endIndent: 3,
                              color: design.border,
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: _fact(
                                design,
                                tr(context, ru: 'Код клиента', zh: '客户代码'),
                                widget.activeClientCode,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 15),
                    Text(
                      tr(
                        context,
                        ru: 'Приложите скриншот логистики или накладную, где виден трек-номер. Склад проверит документ.',
                        zh: '请附上可见运单号的物流截图或运单。仓库将核对文件。',
                      ),
                      style: design.text(
                        15,
                        FontWeight.w600,
                        color: design.secondary,
                        lineHeight: 20,
                      ),
                    ),
                    const SizedBox(height: 15),
                    Material(
                      color: uploaded ? design.inset : design.surface,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(13),
                        side: uploaded
                            ? BorderSide.none
                            : BorderSide(color: design.border),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(13),
                        onTap: _uploading || _sending || _picking
                            ? null
                            : _photoBytes != null && !uploaded
                            ? _upload
                            : _pickPhoto,
                        child: Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: uploaded ? 11 : 8,
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 36,
                                height: 36,
                                decoration: BoxDecoration(
                                  color: uploaded
                                      ? (design.dark
                                            ? const Color(0xFF1A382B)
                                            : const Color(0xFFDEF1E5))
                                      : design.muted,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: _uploading
                                    ? const Padding(
                                        padding: EdgeInsets.all(9),
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : Center(
                                        child: CargoIcon(
                                          uploaded
                                              ? 'noCodeUploaded'
                                              : 'noCodeUpload',
                                          width: 22,
                                          color: uploaded
                                              ? (design.dark
                                                    ? const Color(0xFFA4E5BB)
                                                    : const Color(0xFF206148))
                                              : design.ink,
                                        ),
                                      ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _photoFileName ??
                                          tr(
                                            context,
                                            ru: 'Прикрепить подтверждение',
                                            zh: '添加物流证明',
                                          ),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: design.text(
                                        15,
                                        FontWeight.w800,
                                        lineHeight: 19,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      _uploading
                                          ? tr(
                                              context,
                                              ru: 'Загружаем фото…',
                                              zh: '正在上传照片…',
                                            )
                                          : uploaded
                                          ? tr(
                                              context,
                                              ru: 'Фото загружено',
                                              zh: '照片已上传',
                                            )
                                          : _photoBytes != null
                                          ? tr(
                                              context,
                                              ru: 'Повторить загрузку',
                                              zh: '重新上传',
                                            )
                                          : tr(
                                              context,
                                              ru: 'JPG, PNG, WEBP или HEIC',
                                              zh: 'JPG、PNG、WEBP 或 HEIC',
                                            ),
                                      style: design.text(
                                        13,
                                        FontWeight.w600,
                                        color: design.secondary,
                                        lineHeight: 17,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (uploaded)
                                Text(
                                  tr(context, ru: 'Заменить', zh: '替换'),
                                  style: design.text(
                                    15,
                                    FontWeight.w800,
                                    lineHeight: 19,
                                  ),
                                )
                              else
                                CargoIcon(
                                  'noCodeAttachNext',
                                  width: 20,
                                  color: design.ink,
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    if (_error case final String error)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          error,
                          style: design.text(
                            13,
                            FontWeight.w600,
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(
                16,
                0,
                16,
                math.max(24, MediaQuery.paddingOf(context).bottom),
              ),
              child: Row(
                children: [
                  OutlinedButton(
                    style: design
                        .outline(height: 48, radius: 13)
                        .copyWith(
                          minimumSize: const WidgetStatePropertyAll(
                            Size(90, 48),
                          ),
                          textStyle: WidgetStatePropertyAll(
                            design.text(15, FontWeight.w800, lineHeight: 19),
                          ),
                        ),
                    onPressed: _sending
                        ? null
                        : () => Navigator.of(context).pop(),
                    child: Text(tr(context, ru: 'Отмена', zh: '取消')),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton(
                      style: design
                          .filled(radius: 13)
                          .copyWith(
                            textStyle: WidgetStatePropertyAll(
                              design.text(15, FontWeight.w800, lineHeight: 19),
                            ),
                            backgroundColor: WidgetStateProperty.resolveWith(
                              (states) => states.contains(WidgetState.disabled)
                                  ? design.muted
                                  : design.accent,
                            ),
                            foregroundColor: WidgetStateProperty.resolveWith(
                              (states) => states.contains(WidgetState.disabled)
                                  ? design.secondary
                                  : design.onAccent,
                            ),
                          ),
                      onPressed: canSend ? _send : null,
                      child: Text(
                        _sending
                            ? tr(context, ru: 'Проверяем…', zh: '正在检查…')
                            : _checkPending
                            ? tr(context, ru: 'Проверить статус', zh: '检查状态')
                            : tr(context, ru: 'Отправить запрос', zh: '发送申请'),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _fact(CargoDesign design, String label, String value) => Column(
    mainAxisAlignment: MainAxisAlignment.center,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: design.text(
          12,
          FontWeight.w700,
          color: design.secondary,
          lineHeight: 16,
        ),
      ),
      const SizedBox(height: 2),
      Text(value, style: design.text(16, FontWeight.w800, lineHeight: 19)),
    ],
  );
}
