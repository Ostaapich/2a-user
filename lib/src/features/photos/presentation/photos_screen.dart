import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/ui/app_skeleton.dart';
import '../../../core/ui/app_refresh_indicator.dart';
import '../../../core/ui/app_cached_media_image.dart';
import '../../../core/ui/app_input_decoration.dart';
import '../../../core/ui/app_layout.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/ui/scroll_to_top_button.dart';
import '../../../core/ui/tutorial_card.dart';
import '../../../core/utils/error_utils.dart';
import '../../../core/utils/locale_text.dart';
import '../../clients/application/client_codes_controller.dart';
import '../../training/presentation/training_target.dart';
import '../data/photos_provider.dart';
import '../domain/photo_item.dart';
import 'photo_date_sheet.dart';
import 'photo_design.dart';
import 'photo_viewer_screen.dart';

part 'photo_gallery_widgets.dart';

class PhotosScreen extends ConsumerStatefulWidget {
  const PhotosScreen({super.key});

  @override
  ConsumerState<PhotosScreen> createState() => _PhotosScreenState();
}

class _PhotosScreenState extends ConsumerState<PhotosScreen> {
  final _scrollController = ScrollController();
  final _searchController = TextEditingController();
  final _hasSearchText = ValueNotifier(false);
  final _statsKey = GlobalKey();
  final _photoGridKey = GlobalKey();
  PaginatedPhotosNotifier? _photosNotifier;
  Timer? _searchDebounce;
  String _search = '';
  DateTime? _date;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    _hasSearchText.dispose();
    _scrollController.dispose();
    _photosNotifier?.removeListener(_onPhotosChanged);
    super.dispose();
  }

  void _onPhotosChanged() {
    if (mounted) setState(() {});
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final notifier = _photosNotifier;
    final position = _scrollController.position;
    if (notifier != null &&
        notifier.state.error == null &&
        position.pixels >= position.maxScrollExtent * .9) {
      unawaited(notifier.loadMore());
    }
  }

  void _changeSearch(String value) {
    _searchDebounce?.cancel();
    _hasSearchText.value = value.isNotEmpty;
    _searchDebounce = Timer(
      const Duration(milliseconds: 350),
      () => _applySearch(value),
    );
  }

  void _applySearch(String value) {
    _searchDebounce?.cancel();
    final query = value.trim();
    if (!mounted || _search == query) return;
    setState(() => _search = query);
  }

  void _clearSearch({bool clearDate = false}) {
    _searchDebounce?.cancel();
    _searchController.clear();
    _hasSearchText.value = false;
    if (_search.isEmpty && !clearDate) return;
    setState(() {
      _search = '';
      if (clearDate) _date = null;
    });
  }

  Future<void> _selectDate() async {
    final now = DateTime.now();
    final date = await showPhotoDateSheet(
      context: context,
      initialDate: _date ?? now,
      firstDate: DateTime(2015),
      lastDate: now,
    );
    if (mounted && date != null) setState(() => _date = date);
  }

  void _openMedia(PhotoItem item, List<PhotoItem> gallery) {
    final index = photoReportGalleryIndex(gallery, item);
    if (!item.isVideo) {
      PhotoViewerScreen.openFullscreen(
        context,
        item: item,
        gallery: gallery,
        initialIndex: index,
      );
      return;
    }
    Navigator.of(context, rootNavigator: true).push(
      PageRouteBuilder<void>(
        opaque: false,
        barrierColor: Colors.transparent,
        transitionDuration: const Duration(milliseconds: 180),
        reverseTransitionDuration: const Duration(milliseconds: 150),
        pageBuilder: (_, animation, _) => FadeTransition(
          opacity: animation,
          child: PhotoViewerScreen(
            item: item,
            allPhotos: gallery,
            initialIndex: index,
            reportLightbox: true,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final clientCode = ref.watch(activeClientCodeProvider);
    final topPad = AppLayout.useSideNavigation(context)
        ? 16.0
        : AppLayout.topBarTotalHeight(context) +
              3 * AppLayout.compactScale(context);
    if (clientCode == null) {
      return Padding(
        padding: EdgeInsets.fromLTRB(16, topPad, 16, 0),
        child: Align(
          alignment: Alignment.topCenter,
          child: _PhotosStateCard(
            icon: 'empty',
            title: tr(context, ru: 'Выберите код клиента', zh: '请选择客户代码'),
            message: tr(
              context,
              ru: 'Чтобы увидеть фотографии, сначала выберите или добавьте код клиента.',
              zh: '请选择或添加客户代码后查看照片。',
            ),
          ),
        ),
      );
    }

    ref.watch(photosRealtimeBridgeProvider);
    final notifier = ref.watch(
      filteredPhotosProvider((
        clientCode: clientCode,
        date: _date == null ? null : DateFormat('yyyy-MM-dd').format(_date!),
        search: _search,
      )),
    );
    if (_photosNotifier != notifier) {
      _photosNotifier?.removeListener(_onPhotosChanged);
      _photosNotifier = notifier;
      notifier.addListener(_onPhotosChanged);
    }

    return TutorialScreenWrapper(
      screenKey: 'photos',
      steps: [
        TutorialStep(
          icon: Icons.photo_camera_rounded,
          title: tr(
            context,
            ru: 'Фотоотчёты',
            en: 'Photo reports',
            be: 'Фотаздымкі',
            zh: '照片报告',
          ),
          description: tr(
            context,
            ru: 'Мы фотографируем ваши посылки на складе. Здесь хранятся все снимки и видео по вашим отправлениям.',
            en: 'We\'re taking pictures of your packages in the warehouse, where all the pictures and videos of your shipments are stored.',
            be: 'Мы фатаграфуем вашы пасылкі на складзе. Тут захоўваюцца ўсе здымкі і відэа па вашых адпраўленнях.',
            zh: '我们在仓库里拍摄你的包裹 存放你货物的所有照片和录像',
          ),
          targetKey: _statsKey,
        ),
        TutorialStep(
          icon: Icons.fullscreen_rounded,
          title: tr(
            context,
            ru: 'Просмотр фото',
            en: 'Photo Viewer',
            be: 'Прагляд фота',
            zh: '图片查看器',
          ),
          description: tr(
            context,
            ru: 'Нажмите на любое фото для полноэкранного просмотра. Видеофайлы отмечены значком воспроизведения.',
            en: 'Press any photo for full screen view. Video files are marked with a playback badge.',
            be: 'Націсніце на любое фота для поўнаэкраннага прагляду. Відэафайлы адзначаны значком прайгравання.',
            zh: '按下任何照片以获取全屏视图。 视频文件将标记为播放徽章 。',
          ),
          targetKey: _photoGridKey,
        ),
      ],
      child: LayoutBuilder(
        builder: (context, constraints) {
          final available = constraints.maxWidth - 32;
          final columns = available >= 620 ? 4 : (available >= 500 ? 3 : 2);
          final tileWidth = (available - (columns - 1) * 10) / columns;
          final previewHeight = tileWidth * 167 / 199;
          final captionHeight = math.max(
            31.0,
            MediaQuery.textScalerOf(context).scale(13) * 18 / 13 + 13,
          );
          return AppRefreshIndicator(
            onRefresh: notifier.loadInitial,
            isRefreshSuccessful: () => notifier.state.error == null,
            child: Stack(
              children: [
                CustomScrollView(
                  controller: _scrollController,
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: [
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(16, topPad, 16, 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (WidePageHeaderScope.isVisible(context))
                              KeyedSubtree(
                                key: _statsKey,
                                child: _filters(context, design),
                              )
                            else ...[
                              _PhotosHeaderSection(key: _statsKey),
                              const SizedBox(height: 13),
                              _filters(context, design),
                            ],
                          ],
                        ),
                      ),
                    ),
                    ..._gallerySlivers(
                      context,
                      notifier,
                      columns: columns,
                      previewSize: Size(tileWidth, previewHeight),
                      captionHeight: captionHeight,
                    ),
                    SliverToBoxAdapter(
                      child: SizedBox(
                        height: AppLayout.bottomScrollPadding(context),
                      ),
                    ),
                  ],
                ),
                ScrollToTopButton(controller: _scrollController),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _filters(BuildContext context, CargoDesign design) {
    final textHeight = MediaQuery.textScalerOf(context).scale(14) * 18 / 14;
    final fieldHeight = math.max(46.0, textHeight + 28);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: AppOutlinedInputFrame(
                height: fieldHeight,
                compact: false,
                radius: 12,
                bubbleRadius: 18.4,
                fillColor: design.inputSurface,
                borderColor: design.inputBorder,
                focusedBorderColor: design.accent,
                builder: (context, focusNode) => ValueListenableBuilder<bool>(
                  valueListenable: _hasSearchText,
                  builder: (context, hasText, _) => TextField(
                    focusNode: focusNode,
                    controller: _searchController,
                    onChanged: _changeSearch,
                    onSubmitted: _applySearch,
                    textInputAction: TextInputAction.search,
                    style: design.text(14, FontWeight.w600, lineHeight: 18),
                    textAlignVertical: TextAlignVertical.center,
                    decoration: InputDecoration(
                      filled: false,
                      isDense: true,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      contentPadding: const EdgeInsets.fromLTRB(0, 14, 10, 14),
                      hintText: tr(context, ru: 'Трек-номер', zh: '运单号'),
                      hintStyle: design.text(
                        14,
                        FontWeight.w600,
                        lineHeight: 18,
                        color: design.secondary,
                      ),
                      prefixIconConstraints: const BoxConstraints.tightFor(
                        width: 39,
                      ),
                      prefixIcon: Align(
                        heightFactor: 1,
                        alignment: Alignment.centerLeft,
                        child: Padding(
                          padding: const EdgeInsets.only(left: 11),
                          child: PhotoDesignIcon('search', color: design.ink),
                        ),
                      ),
                      suffixIcon: !hasText
                          ? null
                          : IconButton(
                              tooltip: tr(
                                context,
                                ru: 'Очистить поиск',
                                zh: '清除搜索',
                              ),
                              onPressed: _clearSearch,
                              icon: PhotoDesignIcon(
                                'clear',
                                size: 16,
                                color: design.ink,
                              ),
                            ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Tooltip(
              message: tr(context, ru: 'Выбрать дату', zh: '选择日期'),
              child: OutlinedButton(
                onPressed: _selectDate,
                style: design
                    .outline(
                      fill: _date == null ? design.surface : design.inset,
                      radius: 12,
                      height: fieldHeight,
                    )
                    .copyWith(
                      minimumSize: WidgetStatePropertyAll(
                        Size(84, fieldHeight),
                      ),
                      padding: const WidgetStatePropertyAll(
                        EdgeInsets.symmetric(horizontal: 11),
                      ),
                      side: WidgetStatePropertyAll(
                        BorderSide(
                          color: _date == null ? design.border : design.accent,
                        ),
                      ),
                    ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    PhotoDesignIcon('calendar', size: 20, color: design.ink),
                    const SizedBox(width: 6),
                    Text(
                      tr(context, ru: 'Дата', zh: '日期'),
                      style: design.text(14, FontWeight.w700, lineHeight: 18),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        if (_date case final date?) ...[
          const SizedBox(height: 8),
          Tooltip(
            message: tr(context, ru: 'Сбросить дату', zh: '清除日期'),
            child: Material(
              color: design.muted,
              borderRadius: design.corners(9, 17),
              child: InkWell(
                borderRadius: design.corners(9, 17),
                onTap: () => setState(() => _date = null),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 34),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 5,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            photoDateLabel(context, date),
                            style: design.text(
                              13,
                              FontWeight.w700,
                              lineHeight: 17,
                            ),
                          ),
                        ),
                        const SizedBox(width: 7),
                        PhotoDesignIcon('clear', size: 16, color: design.ink),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  List<Widget> _gallerySlivers(
    BuildContext context,
    PaginatedPhotosNotifier notifier, {
    required int columns,
    required Size previewSize,
    required double captionHeight,
  }) {
    final previewHeight = previewSize.height;
    final pixels = previewSize * MediaQuery.devicePixelRatioOf(context);
    final state = notifier.state;
    Widget panel(Widget child, {double top = 0}) => SliverToBoxAdapter(
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, top, 16, 0),
        child: child,
      ),
    );
    if (state.photos.isEmpty) {
      if (state.isLoading) {
        return [
          panel(_PhotosLoading(columns: columns, previewHeight: previewHeight)),
        ];
      }
      if (state.error case final error?) {
        return [
          panel(
            _PhotosStateCard.error(
              context,
              error,
              onRetry: notifier.retryFailedLoad,
            ),
          ),
        ];
      }
      final filtered = _date != null || _search.isNotEmpty;
      return [
        panel(
          _PhotosStateCard(
            icon: filtered ? 'search' : 'empty',
            title: filtered
                ? tr(context, ru: 'Ничего не найдено', zh: '没有找到结果')
                : tr(context, ru: 'Фотоотчётов пока нет', zh: '暂无照片报告'),
            message: filtered
                ? tr(
                    context,
                    ru: 'Измените трек-номер или дату и попробуйте снова.',
                    zh: '请修改运单号或日期后重试。',
                  )
                : tr(
                    context,
                    ru: 'Снимки и видео появятся здесь после подготовки отчёта на складе.',
                    zh: '仓库完成报告后，照片和视频将显示在这里。',
                  ),
            action: filtered
                ? tr(context, ru: 'Сбросить фильтры', zh: '清除筛选')
                : null,
            onAction: filtered ? () => _clearSearch(clearDate: true) : null,
          ),
        ),
      ];
    }

    final gallery = photoReportGallery(state.photos);
    final groups = <DateTime, List<PhotoItem>>{};
    for (final item in state.photos) {
      (groups[DateUtils.dateOnly(item.date)] ??= []).add(item);
    }

    final slivers = <Widget>[];
    var start = 0;
    for (final entry in groups.entries) {
      final startIndex = start;
      if (_date == null) {
        slivers.add(
          panel(
            _PhotoDateDivider(date: entry.key),
            top: startIndex == 0 ? 0 : 18,
          ),
        );
      }
      slivers.add(
        SliverPadding(
          key: startIndex == 0 ? _photoGridKey : null,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          sliver: SliverGrid(
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              mainAxisExtent: previewHeight + 10 + captionHeight,
            ),
            delegate: SliverChildBuilderDelegate(
              (context, index) {
                final item = entry.value[index];
                return TrainingTarget(
                  id: startIndex + index == 0
                      ? 'photos.open'
                      : 'photos.open.${startIndex + index}',
                  child: _PhotoThumbnail(
                    item: item,
                    previewPixels: pixels,
                    captionHeight: captionHeight,
                    onOpen: () => _openMedia(item, gallery),
                    onOpenVideos: () =>
                        _openMedia(item.reportVideos.first, gallery),
                  ),
                );
              },
              childCount: entry.value.length,
              addAutomaticKeepAlives: false,
              addSemanticIndexes: false,
            ),
          ),
        ),
      );
      start += entry.value.length;
    }
    if (state.isLoading) {
      slivers.add(panel(const _PhotosLoadingLabel(), top: 16));
    }
    if (state.error != null) {
      slivers.add(
        panel(
          _PhotosStateCard(
            icon: 'error',
            isError: true,
            title: notifier.failedInitialLoad
                ? tr(
                    context,
                    ru: 'Не удалось обновить фотоотчёты',
                    zh: '无法刷新照片报告',
                  )
                : tr(
                    context,
                    ru: 'Не удалось загрузить ещё материалы',
                    zh: '无法加载更多照片和视频',
                  ),
            message: tr(
              context,
              ru: 'Снимки, которые уже загрузились, доступны.',
              zh: '已加载的照片仍可以查看。',
            ),
            action: tr(context, ru: 'Повторить', zh: '重试'),
            onAction: notifier.retryFailedLoad,
          ),
          top: 16,
        ),
      );
    }
    return slivers;
  }
}
