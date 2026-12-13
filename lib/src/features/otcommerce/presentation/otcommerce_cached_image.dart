import '../../../core/ui/cargo_design.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../../core/media/authenticated_media.dart';
import '../../../core/ui/app_cached_media_image.dart';
import '../../../core/ui/app_skeleton.dart';

/// Supplier images are public. Operational 2A images retain authenticated,
/// memory-only loading through the shared media component.
class OtcommerceCachedImage extends StatelessWidget {
  const OtcommerceCachedImage({
    super.key,
    required this.url,
    this.fit = BoxFit.contain,
    this.cacheWidth,
  });
  final String url;
  final BoxFit fit;
  final int? cacheWidth;

  @override
  Widget build(BuildContext context) => OtcommerceDeferredMedia(
    key: ValueKey(url),
    builder: (_) => authenticatedMediaPath(url) != null
        ? AppCachedMediaImage(url: url, fit: fit, memCacheWidth: cacheWidth)
        : CachedNetworkImage(
            imageUrl: url,
            fit: fit,
            memCacheWidth:
                cacheWidth ??
                (MediaQuery.sizeOf(context).width *
                        MediaQuery.devicePixelRatioOf(context))
                    .round()
                    .clamp(320, 1440),
            maxWidthDiskCache: cacheWidth ?? 1440,
            fadeInDuration: const Duration(milliseconds: 120),
            placeholder: (_, _) => const AspectRatio(
              aspectRatio: 1,
              child: ExcludeSemantics(
                child: AppSkeleton(kind: SkeletonKind.bar, framed: false),
              ),
            ),
            errorWidget: (_, _, _) => const _ImagePlaceholder(failed: true),
          ),
  );
}

/// Build the network image only near the viewport. Observe all scroll ancestors
/// so horizontal recommendation strips also react to the product-page scroll.
class OtcommerceDeferredMedia extends StatefulWidget {
  const OtcommerceDeferredMedia({
    super.key,
    required this.builder,
    this.placeholder = const _ImagePlaceholder(),
    this.preloadExtent = 160,
  });
  final WidgetBuilder builder;
  final Widget placeholder;
  final double preloadExtent;
  @override
  State<OtcommerceDeferredMedia> createState() => _DeferredMediaState();
}

class _DeferredMediaState extends State<OtcommerceDeferredMedia> {
  final _positions = <ScrollPosition>{};
  Animation<double>? _routeAnimation;
  bool _ready = false, _scheduled = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _detach();
    if (_ready) return;
    _routeAnimation = ModalRoute.of(context)?.animation;
    _routeAnimation?.addListener(_schedule);
    context.visitAncestorElements((element) {
      if (element is StatefulElement && element.state is ScrollableState) {
        _positions.add((element.state as ScrollableState).position);
      }
      return true;
    });
    for (final position in _positions) {
      position.addListener(_schedule);
    }
    _schedule();
  }

  void _detach() {
    _routeAnimation?.removeListener(_schedule);
    _routeAnimation = null;
    for (final position in _positions) {
      position.removeListener(_schedule);
    }
    _positions.clear();
  }

  void _schedule() {
    if (_ready || _scheduled) return;
    _scheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scheduled = false;
      if (!mounted || _ready) return;
      final box = context.findRenderObject();
      if (box is! RenderBox || !box.attached || !box.hasSize) return;
      final bounds = box.localToGlobal(Offset.zero) & box.size;
      var viewport = Offset.zero & MediaQuery.sizeOf(context);
      RenderObject? ancestor = box.parent;
      while (ancestor != null) {
        if (ancestor is RenderBox &&
            ancestor is RenderAbstractViewport &&
            ancestor.attached &&
            ancestor.hasSize) {
          viewport = viewport.intersect(
            ancestor.localToGlobal(Offset.zero) & ancestor.size,
          );
        }
        ancestor = ancestor.parent;
      }
      if (bounds.overlaps(viewport.inflate(widget.preloadExtent))) {
        _detach();
        setState(() => _ready = true);
      }
    });
  }

  @override
  void dispose() {
    _detach();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) _schedule();
    return _ready ? widget.builder(context) : widget.placeholder;
  }
}

class _ImagePlaceholder extends StatelessWidget {
  const _ImagePlaceholder({this.failed = false});
  final bool failed;
  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: 1,
    child: ColoredBox(
      color: CargoDesign(context).inset,
      child: Center(
        child: Icon(
          failed ? Icons.broken_image_outlined : Icons.image_outlined,
          color: CargoDesign(context).secondary,
        ),
      ),
    ),
  );
}
