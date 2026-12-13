import '../../../core/ui/cargo_design.dart';
import '../../../core/ui/app_skeleton.dart';
import 'package:flutter/material.dart';

import '../../../core/utils/locale_text.dart';

class StoreProductDetailSkeleton extends StatelessWidget {
  const StoreProductDetailSkeleton({super.key, this.postDelivery = false});

  final bool postDelivery;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final wide = constraints.maxWidth >= 660;
      final gallery = AppSkeleton(
        kind: SkeletonKind.bar,
        height: wide
            ? 410
            : constraints.maxWidth.clamp(200.0, 410.0).toDouble(),
        post: postDelivery,
      );
      final details = ExcludeSemantics(
        child: Column(
          children: [
            AppSkeleton(kind: SkeletonKind.summary, post: postDelivery),
            const SizedBox(height: 16),
            AppSkeleton(kind: SkeletonKind.detail, post: postDelivery),
            const SizedBox(height: 14),
            AppSkeleton(kind: SkeletonKind.bar, height: 44, post: postDelivery),
          ],
        ),
      );
      return wide
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: gallery),
                const SizedBox(width: 20),
                Expanded(child: details),
              ],
            )
          : Column(children: [gallery, const SizedBox(height: 12), details]);
    },
  );
}

/// Section-shaped placeholders; only the placeholder surface catches the light.
class OtcommerceProductLoading extends StatefulWidget {
  const OtcommerceProductLoading({
    super.key,
    this.title,
    this.cards = false,
    this.compact = false,
  });

  final String? title;
  final bool cards, compact;

  @override
  State<OtcommerceProductLoading> createState() => _ProductLoadingState();
}

class _ProductLoadingState extends State<OtcommerceProductLoading>
    with SingleTickerProviderStateMixin {
  late final _animation = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _animation.stop();
    } else if (!_animation.isAnimating) {
      _animation.repeat(count: 2);
    }
  }

  @override
  void dispose() {
    _animation.dispose();
    super.dispose();
  }

  Widget _bar(double width, double height) => FractionallySizedBox(
    alignment: Alignment.centerLeft,
    widthFactor: width,
    child: Container(
      height: height,
      decoration: BoxDecoration(
        color: CargoDesign(context).muted,
        borderRadius: BorderRadius.circular(8),
      ),
    ),
  );

  Widget _lines() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _bar(.75, widget.compact ? 10 : 14),
      if (!widget.compact) ...[
        const SizedBox(height: 12),
        _bar(1, 12),
        const SizedBox(height: 12),
        _bar(.55, 12),
      ],
    ],
  );

  @override
  Widget build(BuildContext context) => Semantics(
    label: [
      if (widget.title != null) widget.title!,
      tr(context, ru: 'Загружается', zh: '加载中'),
    ].join('. '),
    child: ExcludeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.title != null) ...[
            const SizedBox(height: 24),
            Text(
              widget.title!,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: CargoDesign(context).ink,
              ),
            ),
            const SizedBox(height: 12),
          ],
          AnimatedBuilder(
            animation: _animation,
            builder: (context, child) => ShaderMask(
              blendMode: BlendMode.srcATop,
              shaderCallback: (bounds) => LinearGradient(
                begin: Alignment(-3 + _animation.value * 6, 0),
                end: Alignment(-1 + _animation.value * 6, 0),
                colors: [
                  CargoDesign(context).muted,
                  CargoDesign(context).inset,
                  CargoDesign(context).muted,
                ],
              ).createShader(bounds),
              child: child,
            ),
            child: widget.cards
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (var i = 0; i < 2; i++) ...[
                        if (i > 0) const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            children: [
                              AspectRatio(
                                aspectRatio: 1,
                                child: _bar(1, double.infinity),
                              ),
                              const SizedBox(height: 12),
                              _lines(),
                            ],
                          ),
                        ),
                      ],
                    ],
                  )
                : _lines(),
          ),
        ],
      ),
    ),
  );
}
