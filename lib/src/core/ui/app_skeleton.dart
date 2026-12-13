import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../utils/locale_text.dart';
import 'cargo_design.dart';

enum SkeletonKind {
  list,
  row,
  tiles,
  summary,
  detail,
  article,
  form,
  chat,
  payment,
  product,
  bar,
}

/// A placeholder for the part of the page whose data is still missing.
/// The enclosing page owns the gutters, scrolling and any real headings.
class AppSkeleton extends StatefulWidget {
  const AppSkeleton({
    super.key,
    this.kind = SkeletonKind.list,
    this.count,
    this.height,
    this.label,
    this.post = false,
    this.framed = true,
  }) : assert(count == null || count > 0);

  final SkeletonKind kind;
  final int? count;
  final double? height;
  final String? label;
  final bool post;
  final bool framed;

  @override
  State<AppSkeleton> createState() => _AppSkeletonState();
}

class _AppSkeletonState extends State<AppSkeleton>
    with SingleTickerProviderStateMixin {
  late final _light = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  );
  bool? _motion;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final motion = !MediaQuery.disableAnimationsOf(context);
    if (_motion == motion) return;
    _motion = motion;
    // A slow/offline request should not keep repainting the screen indefinitely.
    if (motion) {
      _light.repeat(count: 2);
    } else {
      _light.reset();
    }
  }

  @override
  void dispose() {
    _light.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // PostPage supplies the postal AgentPalette through Theme.
    final d = CargoDesign(context);
    final kind = widget.kind;
    final count =
        widget.count ??
        switch (kind) {
          SkeletonKind.list || SkeletonKind.row || SkeletonKind.tiles => 3,
          _ => 1,
        };
    final blockHeight = switch (kind) {
      SkeletonKind.list => 100.0,
      SkeletonKind.row => 58.0,
      SkeletonKind.tiles => 92.0,
      SkeletonKind.detail => 208.0,
      SkeletonKind.summary => 128.0,
      SkeletonKind.article => 310.0,
      SkeletonKind.form => 264.0,
      SkeletonKind.chat => 304.0,
      SkeletonKind.payment => 300.0,
      SkeletonKind.product => 250.0,
      SkeletonKind.bar => 14.0,
    };
    final gap = kind == SkeletonKind.row ? 6.0 : 12.0;
    final height = widget.height ?? blockHeight * count + gap * (count - 1);
    return Semantics(
      container: true,
      label: widget.label ?? tr(context, ru: 'Загрузка', zh: '加载中'),
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size(MediaQuery.sizeOf(context).width, height),
          painter: _SkeletonPainter(
            light: _light,
            kind: kind,
            count: count,
            height: height,
            gap: gap,
            framed: widget.framed,
            radius: widget.post ? (d.bubble ? 21 : 11) : (d.bubble ? 24 : 15),
            surface: d.surface,
            border: d.border,
            fill: Color.alphaBlend(
              d.ink.withValues(alpha: widget.post ? .12 : .105),
              d.surface,
            ),
          ),
        ),
      ),
    );
  }
}

/// Paint a group in one pass. Only the bars catch the light, not the cards
/// or already loaded widgets around them.
class _SkeletonPainter extends CustomPainter {
  _SkeletonPainter({
    required this.light,
    required this.kind,
    required this.count,
    required this.height,
    required this.gap,
    required this.framed,
    required this.radius,
    required this.surface,
    required this.border,
    required this.fill,
  }) : super(repaint: light);

  final Animation<double> light;
  final SkeletonKind kind;
  final int count;
  final double height, gap, radius;
  final bool framed;
  final Color surface, border, fill;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final width = size.width;
    final extent = kind == SkeletonKind.bar || kind == SkeletonKind.product
        ? size.height
        : height;
    final h = (extent - (count - 1) * gap) / count;
    if (h <= 0) return;
    final shine = -2 + 4 * light.value;
    final paint = Paint()
      ..shader = LinearGradient(
        begin: Alignment(shine - .85, -.15),
        end: Alignment(shine + .85, .15),
        colors: [fill, Color.lerp(fill, surface, .72)!, fill],
      ).createShader(Offset.zero & size);
    final card = Paint()..color = surface;
    final edge = Paint()
      ..color = border
      ..style = PaintingStyle.stroke;
    void panel(Rect rect) {
      if (!framed || rect.shortestSide <= 1) return;
      final shape = RRect.fromRectAndRadius(
        rect.deflate(.5),
        Radius.circular(radius),
      );
      canvas.drawRRect(shape, card);
      canvas.drawRRect(shape, edge);
    }

    void bar(double x, double y, double w, double height, [double r = 6]) {
      if (w <= 0 || height <= 0) return;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, y, w, height),
          Radius.circular(r),
        ),
        paint,
      );
    }

    canvas.save();
    canvas.clipRect(Offset.zero & size);
    for (var i = 0; i < count; i++) {
      if (i * (h + gap) >= size.height) break;
      final p = framed ? math.min(14.0, width * .08) : 0.0;
      final w = width - 2 * p;
      final rect = Rect.fromLTWH(0, 0, width, h);
      switch (kind) {
        case SkeletonKind.bar:
          bar(0, 0, width, h);
        case SkeletonKind.row:
        case SkeletonKind.list:
          panel(rect);
          final compact = kind == SkeletonKind.row;
          final icon = math.min(w * .2, compact ? 34.0 : 48.0);
          final x = p + icon + 12;
          final textWidth = width - x - p;
          bar(p, (h - icon) / 2, icon, icon, 10);
          bar(x, h * .23, textWidth * (i.isEven ? .52 : .38), 12);
          bar(x, h * .58, textWidth * (i.isEven ? .34 : .56), 9);
          if (!compact) bar(p + w * .78, h * .22, w * .22, 20, 10);
        case SkeletonKind.tiles:
          final cell = (width - gap) / 2;
          for (final x in [0.0, cell + gap]) {
            panel(Rect.fromLTWH(x, 0, cell, h));
            bar(x + p, h * .2, (cell - p * 2) * .74, math.min(11.0, h * .16));
            bar(x + p, h * .53, (cell - p * 2) * .36, math.min(21.0, h * .25));
          }
        case SkeletonKind.summary:
        case SkeletonKind.detail:
        case SkeletonKind.form:
          panel(rect);
          final form = kind == SkeletonKind.form;
          bar(p, h * .09, w * .54, 16);
          final summary = kind == SkeletonKind.summary;
          for (
            var j = 0;
            j <
                (form
                    ? 3
                    : summary
                    ? 2
                    : 4);
            j++
          ) {
            final y = summary
                ? h * (.44 + j * .28)
                : h * (.26 + j * (form ? .24 : .18));
            if (form) {
              bar(p, y, w, h * .16, 10);
            } else {
              bar(p, y, w * (j.isEven ? .38 : .27), 11);
              bar(p + .7 * w, y, w * .3, 12);
            }
          }
        case SkeletonKind.product:
          panel(rect);
          bar(p, p, w, h * .54 - p, 10);
          bar(p, h * .61, w * .83, 12);
          bar(p, h * .72, w * .58, 10);
          bar(p, h * .84, w * .35, 18);
        case SkeletonKind.article:
          panel(rect);
          bar(p, h * .08, w * .72, 19);
          bar(p, h * .2, w * .29, 10);
          for (var j = 0; j < 6; j++) {
            bar(p, h * (.33 + j * .1), w * [1.0, .95, .63][j % 3], 12);
          }
        case SkeletonKind.chat:
          for (var j = 0; j < 3; j++) {
            final bubble = width * [0.63, .49, .73][j];
            final x = j.isOdd ? width - bubble : 0.0;
            final y = j * h / 3;
            panel(Rect.fromLTWH(x, y, bubble, h * .28));
            bar(x + p, y + h * .07, (bubble - 2 * p) * .82, 12);
            bar(x + p, y + h * .16, (bubble - 2 * p) * .49, 10);
          }
        case SkeletonKind.payment:
          panel(rect);
          final side = math.min(w, h * .53);
          bar((width - side) / 2, h * .08, side, side, 14);
          bar(p + .23 * w, h * .69, w * .54, 15);
          bar(p + .13 * w, h * .83, w * .74, 11);
      }
      canvas.translate(0, h + gap);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SkeletonPainter old) =>
      kind != old.kind ||
      count != old.count ||
      height != old.height ||
      framed != old.framed ||
      radius != old.radius ||
      surface != old.surface ||
      border != old.border ||
      fill != old.fill ||
      light != old.light;
}
