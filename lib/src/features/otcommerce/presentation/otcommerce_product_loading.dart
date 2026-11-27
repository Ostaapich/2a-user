import 'package:twoalogisticcabineuser/src/core/ui/app_colors.dart';
import 'package:flutter/material.dart';

import '../../../core/utils/locale_text.dart';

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
      _animation.repeat();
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
        color: context.appBorder(const Color(0xFFE9E9ED)),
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
                color: context.appForeground(const Color(0xFF202024)),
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
                  context.appBorder(const Color(0xFFE9E9ED)),
                  context.appInset(const Color(0xFFF8F8FA)),
                  context.appBorder(const Color(0xFFE9E9ED)),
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
