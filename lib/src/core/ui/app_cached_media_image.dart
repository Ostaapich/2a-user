import 'package:cached_network_image/cached_network_image.dart'
    show
        ImageWidgetBuilder,
        PlaceholderWidgetBuilder,
        LoadingErrorWidgetBuilder;
import 'package:twoalogisticcabineuser/src/core/media/authenticated_media.dart';
import 'package:flutter/material.dart';

import '../network/api_config.dart';
import 'app_skeleton.dart';

enum AppMediaImageVariant { thumbnail, full }

/// Единая загрузка медиа для карточек/превью.
///
/// Превью используют уменьшенную копию, а при недоступности thumbnail
/// автоматически загружают оригинал (включая работу со старым backend).
class AppCachedMediaImage extends StatelessWidget {
  const AppCachedMediaImage({
    super.key,
    required this.url,
    this.variant = AppMediaImageVariant.thumbnail,
    this.thumbnailSize = 360,
    this.fit,
    this.coverDecode,
    this.memCacheWidth,
    this.memCacheHeight,
    this.maxWidthDiskCache,
    this.maxHeightDiskCache,
    this.fadeInDuration = Duration.zero,
    this.fadeOutDuration = Duration.zero,
    this.useOldImageOnUrlChange = false,
    this.filterQuality = FilterQuality.low,
    this.imageBuilder,
    this.placeholder,
    this.errorWidget,
  });

  final String url;
  final AppMediaImageVariant variant;
  final int thumbnailSize;
  final BoxFit? fit;
  final MediaCoverDecode? coverDecode;
  final int? memCacheWidth;
  final int? memCacheHeight;
  final int? maxWidthDiskCache;
  final int? maxHeightDiskCache;
  final Duration fadeInDuration;
  final Duration fadeOutDuration;
  final bool useOldImageOnUrlChange;
  final FilterQuality filterQuality;
  final ImageWidgetBuilder? imageBuilder;
  final PlaceholderWidgetBuilder? placeholder;
  final LoadingErrorWidgetBuilder? errorWidget;

  @override
  Widget build(BuildContext context) {
    final imageUrl = switch (variant) {
      AppMediaImageVariant.thumbnail => ApiConfig.getMediaThumbnailUrl(
        url,
        size: thumbnailSize,
        preserveAspectRatio: true,
      ),
      AppMediaImageVariant.full => ApiConfig.getMediaUrl(url),
    };
    final originalUrl = ApiConfig.getMediaUrl(url);
    return _image(
      imageUrl,
      fallbackUrl: imageUrl == originalUrl ? null : originalUrl,
    );
  }

  Widget _image(String imageUrl, {String? fallbackUrl}) {
    final fallbackErrorWidget = errorWidget ?? _defaultErrorWidget;

    return AuthenticatedCachedImage(
      imageUrl: imageUrl,
      fit: fit,
      coverDecode: coverDecode,
      memCacheWidth: memCacheWidth,
      memCacheHeight: memCacheHeight,
      maxWidthDiskCache: maxWidthDiskCache,
      maxHeightDiskCache: maxHeightDiskCache,
      fadeInDuration: fadeInDuration,
      fadeOutDuration: fadeOutDuration,
      filterQuality: filterQuality,
      imageBuilder: imageBuilder,
      placeholder: placeholder ?? _defaultPlaceholder,
      errorWidget: (context, url, error) {
        if (fallbackUrl != null) return _image(fallbackUrl);
        debugPrint('[AppCachedMediaImage] failed: $url — $error');
        return fallbackErrorWidget(context, url, error);
      },
    );
  }

  static Widget _defaultPlaceholder(BuildContext context, String url) {
    return const ExcludeSemantics(
      child: AppSkeleton(kind: SkeletonKind.bar, height: 96),
    );
  }

  static Widget _defaultErrorWidget(
    BuildContext context,
    String url,
    Object error,
  ) {
    return Container(
      color: Colors.black.withValues(alpha: 0.06),
      child: const Center(child: Icon(Icons.broken_image_outlined)),
    );
  }
}
