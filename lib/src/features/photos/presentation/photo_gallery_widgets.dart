part of 'photos_screen.dart';

class _PhotosHeaderSection extends StatelessWidget {
  const _PhotosHeaderSection({super.key});

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(
      tr(context, ru: 'Фотоотчёты', zh: '照片报告'),
      style: CargoDesign(context).text(27, FontWeight.w800, lineHeight: 33),
    ),
  );
}

class _PhotoDateDivider extends StatelessWidget {
  const _PhotoDateDivider({required this.date});
  final DateTime date;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 25),
        child: Row(
          children: [
            Text(
              photoDateLabel(context, date),
              style: design.text(15, FontWeight.w800, lineHeight: 20),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: ColoredBox(
                color: design.border,
                child: const SizedBox(height: 1),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PhotosLoadingLabel extends StatelessWidget {
  const _PhotosLoadingLabel();

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return SizedBox(
      height: 36,
      child: Row(
        children: [
          PhotoDesignIcon('loading', color: design.secondary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              tr(context, ru: 'Загружаем фотоотчёты…', zh: '正在加载照片报告…'),
              style: design.text(
                14,
                FontWeight.w700,
                lineHeight: 18,
                color: design.secondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PhotosLoading extends StatelessWidget {
  const _PhotosLoading({required this.columns, required this.previewHeight});
  final int columns;
  final double previewHeight;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 11),
          child: SizedBox(
            width: 132,
            child: AppSkeleton(
              kind: SkeletonKind.bar,
              label: tr(context, ru: 'Загружаем фотоотчёты…', zh: '正在加载照片报告…'),
            ),
          ),
        ),
        const SizedBox(height: 9),
        Row(
          spacing: 10,
          children: [
            for (var i = 0; i < columns; i++)
              Expanded(
                child: Material(
                  color: design.inset,
                  clipBehavior: Clip.antiAlias,
                  shape: RoundedRectangleBorder(
                    borderRadius: design.corners(14, 24),
                    side: BorderSide(color: design.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ColoredBox(
                        color: design.muted,
                        child: SizedBox(
                          height: previewHeight,
                          width: double.infinity,
                        ),
                      ),
                      SizedBox(
                        height: 39,
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Padding(
                            padding: const EdgeInsets.only(left: 10),
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: design.muted,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: const SizedBox(width: 86, height: 7),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _PhotosStateCard extends StatelessWidget {
  const _PhotosStateCard({
    required this.icon,
    required this.title,
    required this.message,
    this.isError = false,
    this.action,
    this.onAction,
  });

  factory _PhotosStateCard.error(
    BuildContext context,
    Object error, {
    required VoidCallback onRetry,
  }) {
    final info = ErrorUtils.getErrorInfo(error);
    final (icon, title, message) = switch (info.icon) {
      Icons.wifi_off_rounded => (
        'network',
        tr(context, ru: 'Нет подключения к интернету', zh: '无网络连接'),
        tr(
          context,
          ru: 'Проверьте подключение и повторите загрузку.',
          zh: '请检查网络连接后重试。',
        ),
      ),
      Icons.access_time_rounded => (
        'timeout',
        tr(context, ru: 'Сервер не ответил вовремя', zh: '服务器响应超时'),
        tr(context, ru: 'Повторите загрузку чуть позже.', zh: '请稍后重试。'),
      ),
      Icons.lock_outline_rounded => (
        'error',
        info.getTitle(context),
        info.getMessage(context),
      ),
      _ => (
        'error',
        tr(context, ru: 'Не удалось загрузить фотоотчёты', zh: '无法加载照片报告'),
        tr(context, ru: 'Попробуйте загрузить их ещё раз.', zh: '请重新加载。'),
      ),
    };
    return _PhotosStateCard(
      icon: icon,
      title: title,
      message: message,
      isError: true,
      action: tr(context, ru: 'Повторить', zh: '重试'),
      onAction: onRetry,
    );
  }

  final String icon;
  final String title;
  final String message;
  final bool isError;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final stateCard = Material(
      color: design.surface,
      shape: RoundedRectangleBorder(
        borderRadius: design.corners(14, 24),
        side: BorderSide(color: design.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                color: isError
                    ? (design.dark
                          ? const Color(0xFF472829)
                          : const Color(0xFFFBE6E3))
                    : design.inset,
                borderRadius: design.corners(9, 17.5),
              ),
              child: SizedBox.square(
                dimension: 35,
                child: Center(
                  child: PhotoDesignIcon(
                    icon,
                    color: isError
                        ? (design.dark
                              ? const Color(0xFFFF9D99)
                              : const Color(0xFFB32929))
                        : design.ink,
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
                    title,
                    style: design.text(16, FontWeight.w800, lineHeight: 20),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    message,
                    style: design.text(
                      13,
                      FontWeight.w600,
                      lineHeight: 17,
                      color: design.secondary,
                    ),
                  ),
                  if (action case final label?) ...[
                    const SizedBox(height: 10),
                    OutlinedButton(
                      onPressed: onAction,
                      style: design
                          .outline(radius: 10)
                          .copyWith(
                            padding: const WidgetStatePropertyAll(
                              EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                            ),
                          ),
                      child: Text(
                        label,
                        style: design.text(14, FontWeight.w800, lineHeight: 18),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
    return design.withCardShadow(stateCard);
  }
}

class _PhotoThumbnail extends StatelessWidget {
  const _PhotoThumbnail({
    required this.item,
    required this.captionHeight,
    required this.previewPixels,
    required this.onOpen,
    required this.onOpenVideos,
  });

  final PhotoItem item;
  final double captionHeight;
  final Size previewPixels;
  final VoidCallback onOpen;
  final VoidCallback onOpenVideos;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final label = photoShipmentLabel(context, item);
    final openLabel = item.isVideo
        ? tr(context, ru: 'Открыть видеоотчёт', zh: '打开视频报告')
        : tr(context, ru: 'Открыть фотоотчёт', zh: '打开照片报告');
    final thumbnail = Material(
      color: design.surface,
      clipBehavior: design.bubble ? Clip.none : Clip.antiAlias,
      borderOnForeground: design.bubble && item.isVideo,
      shape: RoundedRectangleBorder(
        borderRadius: design.corners(14, 24),
        side: BorderSide(color: design.border),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Semantics(
            button: true,
            label: openLabel,
            child: InkWell(
              onTap: onOpen,
              child: Column(
                children: [
                  Expanded(child: _preview(context, design)),
                  CargoPerforation(
                    background: design.background,
                    height: 10,
                    lineInset: 12,
                    strokeWidth: 1,
                  ),
                  SizedBox(
                    height: captionHeight,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Padding(
                        padding: design.bubble
                            ? const EdgeInsets.symmetric(horizontal: 14)
                            : const EdgeInsets.fromLTRB(10, 0, 10, 4),
                        child: Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: design.text(
                            13,
                            FontWeight.w800,
                            lineHeight: 18,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (item.reportVideos.isNotEmpty)
            Positioned(
              top: 8,
              right: 8,
              left: 8,
              child: Align(
                alignment: Alignment.centerRight,
                child: Material(
                  color: photoOverlayInk.withValues(alpha: .86),
                  borderRadius: design.corners(9, 16),
                  child: InkWell(
                    borderRadius: design.corners(9, 16),
                    onTap: onOpenVideos,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 32),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const PhotoDesignIcon(
                              'playSmall',
                              size: 15,
                              color: Colors.white,
                            ),
                            const SizedBox(width: 5),
                            Flexible(
                              child: Text(
                                tr(
                                  context,
                                  ru: '${item.reportVideos.length} видео',
                                  en: '${item.reportVideos.length} videos',
                                  be: '${item.reportVideos.length} відэа',
                                  zh: '${item.reportVideos.length} 个视频',
                                ),
                                style: design.text(
                                  12,
                                  FontWeight.w700,
                                  lineHeight: 16,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
    return design.withCardShadow(thumbnail);
  }

  Widget _preview(BuildContext context, CargoDesign design) {
    final preview = item.isVideo
        ? _videoPreview(context, design)
        : _image(design);
    if (!design.bubble) return preview;
    return ClipRRect(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(item.isVideo ? 24 : 13),
      ),
      child: preview,
    );
  }

  Widget _videoPreview(BuildContext context, CargoDesign design) => ColoredBox(
    color: design.muted,
    child: Center(
      child: Transform.translate(
        offset: const Offset(0, 13),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                color: photoOverlayInk.withValues(alpha: .86),
                shape: BoxShape.circle,
              ),
              child: const SizedBox.square(
                dimension: 46,
                child: Center(
                  child: PhotoDesignIcon('play', size: 22, color: Colors.white),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              tr(context, ru: 'Видео', zh: '视频'),
              style: design.text(
                12,
                FontWeight.w700,
                lineHeight: 16,
                color: design.secondary,
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _image(CargoDesign design) => AppCachedMediaImage(
    url: item.url,
    thumbnailSize: 720,
    coverDecode: (
      width: previewPixels.width.ceil(),
      height: previewPixels.height.ceil(),
      maxSide: 420,
    ),
    maxWidthDiskCache: 720,
    maxHeightDiskCache: 720,
    fadeInDuration: const Duration(milliseconds: 120),
    fadeOutDuration: Duration.zero,
    useOldImageOnUrlChange: false,
    filterQuality: FilterQuality.medium,
    fit: BoxFit.cover,
    placeholder: (_, _) => ColoredBox(color: design.muted),
    errorWidget: (_, _, _) => ColoredBox(
      color: design.muted,
      child: Center(
        child: PhotoDesignIcon('empty', size: 24, color: design.secondary),
      ),
    ),
  );
}
