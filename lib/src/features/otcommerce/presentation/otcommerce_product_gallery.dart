import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';

import '../../../core/ui/app_colors.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/ui/blurred_modal_bottom_sheet.dart';
import '../../../core/utils/locale_text.dart';
import '../../photos/domain/photo_item.dart';
import '../../photos/presentation/photo_report_video_player.dart';
import '../../photos/presentation/photo_viewer_screen.dart';
import 'otcommerce_cached_image.dart';

Future<int?> showOtcommerceImageGallery(
  BuildContext context, {
  required List<String> imageUrls,
  int initialIndex = 0,
  Widget Function(BuildContext, String)? imageBuilder,
}) async {
  final sourceIndexes = <int>[];
  final gallery = <PhotoItem>[];
  final now = DateTime.now();
  for (var index = 0; index < imageUrls.length; index++) {
    final url = imageUrls[index];
    final uri = Uri.tryParse(url);
    if (uri == null ||
        (uri.scheme != 'https' && uri.scheme != 'http') ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty) {
      continue;
    }
    final item = PhotoItem(url: url, date: now);
    if (item.isVideo) continue;
    sourceIndexes.add(index);
    gallery.add(item);
  }
  if (gallery.isEmpty) return null;
  var selected = sourceIndexes.indexOf(initialIndex);
  if (selected < 0) selected = 0;
  await Navigator.of(context, rootNavigator: true).push<void>(
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) => PhotoViewerScreen(
        item: gallery[selected],
        allPhotos: gallery,
        initialIndex: selected,
        useOriginalMediaUrls: true,
        imageBuilder: imageBuilder == null
            ? null
            : (context, item) => imageBuilder(context, item.url),
        onPageChanged: (index) => selected = index,
      ),
    ),
  );
  return sourceIndexes[selected];
}

class OtcommerceProductGallery extends StatefulWidget {
  // Keep square supplier photos at full width when there is room for the price.
  static double detailAspectRatio(
    BuildContext context,
    double width, {
    required bool wide,
  }) {
    if (wide) return 1.1;
    final limit = (MediaQuery.sizeOf(context).height * .48).clamp(210.0, 540.0);
    return width > limit ? width / limit : 1;
  }

  const OtcommerceProductGallery({
    super.key,
    required this.imageUrls,
    this.selectedImageUrl,
    this.imageBuilder,
    this.aspectRatio = 1.1,
    this.showThumbnails = true,
    this.cornerRadius = 16,
    this.showSingleCounter = true,
    this.videoUrls = const [],
    this.videoBuilder,
  });
  final double aspectRatio, cornerRadius;
  final bool showThumbnails, showSingleCounter;
  final List<String> videoUrls;
  final Widget Function(BuildContext, String)? videoBuilder;
  final List<String> imageUrls;
  final String? selectedImageUrl;
  final Widget Function(BuildContext, String)? imageBuilder;

  @override
  State<OtcommerceProductGallery> createState() => _ProductGalleryState();
}

class _ProductGalleryState extends State<OtcommerceProductGallery> {
  late int _index;
  late PageController _pages;
  int get _selectedIndex {
    final index = _images.indexOf(widget.selectedImageUrl ?? '');
    return index < 0 ? 0 : index;
  }

  @override
  void initState() {
    super.initState();
    _index = _selectedIndex;
    _pages = PageController(initialPage: _index, keepPage: false);
  }

  List<String> get _images => {
    ...widget.imageUrls,
    if (widget.selectedImageUrl?.isNotEmpty == true) widget.selectedImageUrl!,
  }.toList(growable: false);

  @override
  void didUpdateWidget(covariant OtcommerceProductGallery oldWidget) {
    super.didUpdateWidget(oldWidget);
    final selected = widget.selectedImageUrl;
    if (oldWidget.selectedImageUrl == selected &&
        (selected == null ||
            listEquals(oldWidget.imageUrls, widget.imageUrls)) &&
        _index < _images.length) {
      return;
    }
    // The variant may add a page beyond the old scroll extent. Starting
    // on that page keeps the counter and the visible photo in sync.
    _index = _selectedIndex;
    _pages.dispose();
    _pages = PageController(initialPage: _index, keepPage: false);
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
    final design = CargoDesign(context);
    return Column(
      children: [
        Stack(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(widget.cornerRadius),
              child: AspectRatio(
                aspectRatio: widget.aspectRatio,
                child: images.isEmpty
                    ? ColoredBox(
                        color: CargoDesign(context).inset,
                        child: Center(
                          child: Icon(
                            Icons.image_outlined,
                            color: context.appSecondaryInk,
                          ),
                        ),
                      )
                    : Stack(
                        children: [
                          Positioned.fill(
                            child: ColoredBox(color: design.surface),
                          ),
                          Positioned.fill(
                            child: PageView.builder(
                              key: ObjectKey(_pages),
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
                          if (widget.showSingleCounter || images.length > 1)
                            Positioned(
                              right: 10,
                              bottom: 10,
                              child: IgnorePointer(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 5,
                                  ),
                                  decoration: design.box(radius: 12),
                                  child: Text(
                                    '${_index + 1} / ${images.length}',
                                    style: design.text(12, FontWeight.w700),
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
                child: FilledButton.icon(
                  key: const ValueKey('product-gallery-video'),
                  style: design
                      .filled(height: 40)
                      .copyWith(
                        backgroundColor: const WidgetStatePropertyAll(
                          Color(0xFF1A1917),
                        ),
                        foregroundColor: const WidgetStatePropertyAll(
                          Colors.white,
                        ),
                        textStyle: WidgetStatePropertyAll(
                          design.text(13, FontWeight.w800),
                        ),
                      ),
                  icon: const Icon(Icons.play_arrow_outlined, size: 20),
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
                                        en: 'Video ${i + 1}',
                                        be: 'Відэа ${i + 1}',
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
                    color: context.appSurface(Colors.white),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      width: 1.5,
                      color: index == _index
                          ? context.brandPrimary
                          : context.appBorder(const Color(0xFFE3E7EE)),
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
