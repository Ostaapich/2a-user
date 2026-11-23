import 'package:flutter/material.dart';

import '../../../core/ui/app_colors.dart';
import '../../../core/ui/media_image_viewport.dart';
import '../../../core/ui/blurred_modal_bottom_sheet.dart';
import '../../../core/utils/locale_text.dart';
import '../../photos/presentation/photo_report_video_player.dart';
import 'otcommerce_cached_image.dart';

Future<int?> showOtcommerceImageGallery(
  BuildContext context, {
  required List<String> imageUrls,
  int initialIndex = 0,
  Widget Function(BuildContext, String)? imageBuilder,
}) {
  final selectedUrl = initialIndex >= 0 && initialIndex < imageUrls.length
      ? imageUrls[initialIndex]
      : null;
  final images = imageUrls
      .where((value) {
        final uri = Uri.tryParse(value);
        return uri != null &&
            (uri.scheme == 'https' || uri.scheme == 'http') &&
            uri.host.isNotEmpty &&
            uri.userInfo.isEmpty;
      })
      .toList(growable: false);
  if (images.isEmpty) return Future.value();
  final selected = images.indexOf(selectedUrl ?? '');
  return Navigator.of(context, rootNavigator: true).push<int>(
    MaterialPageRoute<int>(
      fullscreenDialog: true,
      builder: (_) => _ProductGalleryFullscreen(
        images: images,
        initialIndex: selected < 0 ? 0 : selected,
        imageBuilder: imageBuilder,
      ),
    ),
  );
}

class OtcommerceProductGallery extends StatefulWidget {
  const OtcommerceProductGallery({
    super.key,
    required this.imageUrls,
    this.selectedImageUrl,
    this.imageBuilder,
    this.aspectRatio = 1.1,
    this.showThumbnails = true,
    this.videoUrls = const [],
    this.videoBuilder,
  });
  final double aspectRatio;
  final bool showThumbnails;
  final List<String> videoUrls;
  final Widget Function(BuildContext, String)? videoBuilder;
  final List<String> imageUrls;
  final String? selectedImageUrl;
  final Widget Function(BuildContext, String)? imageBuilder;

  @override
  State<OtcommerceProductGallery> createState() => _ProductGalleryState();
}

class _ProductGalleryState extends State<OtcommerceProductGallery> {
  final _pages = PageController();
  int _index = 0;
  List<String> get _images => {
    ...widget.imageUrls,
    if (widget.selectedImageUrl?.isNotEmpty == true) widget.selectedImageUrl!,
  }.toList(growable: false);

  @override
  void didUpdateWidget(covariant OtcommerceProductGallery oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedImageUrl != widget.selectedImageUrl) {
      final index = _images.indexOf(widget.selectedImageUrl ?? '');
      if (index >= 0) {
        _index = index;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _pages.hasClients) _pages.jumpToPage(index);
        });
      }
    }
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  Widget _image(BuildContext context, String url) =>
      widget.imageBuilder?.call(context, url) ??
      OtcommerceCachedImage(url: url);

  @override
  Widget build(BuildContext context) {
    final images = _images;
    return Column(
      children: [
        Stack(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: AspectRatio(
                aspectRatio: widget.aspectRatio,
                child: images.isEmpty
                    ? const ColoredBox(
                        color: Color(0xFFF2F2F7),
                        child: Center(
                          child: Icon(
                            Icons.image_outlined,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      )
                    : Stack(
                        children: [
                          Positioned.fill(
                            child: PageView.builder(
                              controller: _pages,
                              itemCount: images.length,
                              onPageChanged: (index) =>
                                  setState(() => _index = index),
                              itemBuilder: (context, index) => GestureDetector(
                                key: ValueKey('product-gallery-image-$index'),
                                onTap: () async {
                                  final selected =
                                      await showOtcommerceImageGallery(
                                        context,
                                        imageUrls: images,
                                        initialIndex: index,
                                        imageBuilder: widget.imageBuilder,
                                      );
                                  if (!mounted) return;
                                  if (selected != null && _pages.hasClients) {
                                    _pages.jumpToPage(selected);
                                  }
                                },
                                child: _image(context, images[index]),
                              ),
                            ),
                          ),
                          Positioned(
                            right: 10,
                            bottom: 10,
                            child: IgnorePointer(
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: .45),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  '${_index + 1} / ${images.length}',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
              ),
            ),
            if (widget.videoUrls.isNotEmpty)
              Positioned(
                left: 10,
                bottom: 10,
                child: FilledButton.tonalIcon(
                  key: const ValueKey('product-gallery-video'),
                  icon: const Icon(Icons.play_circle_outline_rounded),
                  label: Text(tr(context, ru: 'Видео', zh: '视频')),
                  onPressed: () async {
                    var selected = widget.videoUrls.first;
                    if (widget.videoUrls.length > 1) {
                      final value = await showBlurredModalBottomSheet<String>(
                        context: context,
                        builder: (sheet) => SafeArea(
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              maxHeight: MediaQuery.sizeOf(sheet).height * .7,
                            ),
                            child: ListView(
                              shrinkWrap: true,
                              children: [
                                for (
                                  var i = 0;
                                  i < widget.videoUrls.length;
                                  i++
                                )
                                  ListTile(
                                    leading: const Icon(
                                      Icons.play_circle_outline,
                                    ),
                                    title: Text(
                                      tr(
                                        context,
                                        ru: 'Видео ${i + 1}',
                                        zh: '视频 ${i + 1}',
                                      ),
                                    ),
                                    onTap: () => Navigator.pop(
                                      sheet,
                                      widget.videoUrls[i],
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      );
                      if (!context.mounted || value == null) return;
                      selected = value;
                    }
                    if (!context.mounted) return;
                    await Navigator.of(context, rootNavigator: true).push<void>(
                      MaterialPageRoute(
                        builder: (videoContext) => Scaffold(
                          backgroundColor: Colors.black,
                          appBar: AppBar(
                            backgroundColor: Colors.black,
                            foregroundColor: Colors.white,
                            title: Text(
                              tr(videoContext, ru: 'Видео товара', zh: '商品视频'),
                            ),
                          ),
                          body:
                              widget.videoBuilder?.call(
                                videoContext,
                                selected,
                              ) ??
                              PhotoReportVideoPlayer(
                                url: selected,
                                active: true,
                              ),
                        ),
                      ),
                    );
                    if (!context.mounted) return;
                  },
                ),
              ),
          ],
        ),
        if (widget.showThumbnails && images.length > 1) ...[
          const SizedBox(height: 10),
          SizedBox(
            height: 54,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: images.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, index) => InkWell(
                key: ValueKey('product-gallery-thumbnail-$index'),
                onTap: () => _pages.animateToPage(
                  index,
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOut,
                ),
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  width: 54,
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      width: 1.5,
                      color: index == _index
                          ? context.brandPrimary
                          : const Color(0xFFE3E7EE),
                    ),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: _image(context, images[index]),
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _ProductGalleryFullscreen extends StatefulWidget {
  const _ProductGalleryFullscreen({
    required this.images,
    required this.initialIndex,
    this.imageBuilder,
  });
  final List<String> images;
  final int initialIndex;
  final Widget Function(BuildContext, String)? imageBuilder;
  @override
  State<_ProductGalleryFullscreen> createState() => _FullscreenState();
}

class _FullscreenState extends State<_ProductGalleryFullscreen> {
  late final _pages = PageController(initialPage: widget.initialIndex);
  late int _index = widget.initialIndex;
  bool _zoomed = false;
  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.white,
    appBar: AppBar(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      foregroundColor: AppColors.textPrimary,
      leading: IconButton(
        tooltip: tr(context, ru: 'Закрыть фото', zh: '关闭图片'),
        onPressed: () => Navigator.of(context).pop(_index),
        icon: const Icon(Icons.close_rounded),
      ),
      title: Text('${_index + 1} / ${widget.images.length}'),
    ),
    body: PageView.builder(
      key: const ValueKey('product-fullscreen-gallery'),
      controller: _pages,
      physics: _zoomed
          ? const NeverScrollableScrollPhysics()
          : const PageScrollPhysics(),
      itemCount: widget.images.length,
      onPageChanged: (index) => setState(() {
        _index = index;
        _zoomed = false;
      }),
      itemBuilder: (context, index) => MediaImageViewport(
        imageKey: widget.images[index],
        active: index == _index,
        onDismiss: () => Navigator.of(context).pop(_index),
        onInteractionBlockedChanged: (blocked) {
          if (mounted && index == _index) setState(() => _zoomed = blocked);
        },
        child:
            widget.imageBuilder?.call(context, widget.images[index]) ??
            OtcommerceCachedImage(url: widget.images[index], cacheWidth: 3072),
      ),
    ),
  );
}
