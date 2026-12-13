import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/ui/app_skeleton.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/ui/bubble_press_feedback.dart';
import '../../../core/ui/app_layout.dart';
import '../../../core/ui/app_toast.dart';
import '../../../core/utils/clipboard_helper.dart';
import '../../../core/utils/locale_text.dart';
import '../../post/presentation/post_design.dart';
import '../../profile/data/profile_provider.dart';
import '../../training/presentation/training_target.dart';
import '../data/current_cny_rate_provider.dart';
import 'warehouse_address_checker.dart';
import 'warehouse_address_copy_banner.dart';

part 'cargo_post_home.dart';

// These small icons scroll together at a fixed size. Let flutter_svg reuse
// their pixels at the device scale instead of replaying every path per frame.
CargoIcon _homeIcon(
  String name, {
  required double width,
  double? height,
  required Color color,
}) => CargoIcon(
  name,
  width: width,
  height: height,
  color: color,
  rasterize: true,
);

/// Width is measured after the shell reserves space for the current sidebar.
({double inset, int columns}) cargoHomeLayout(
  BuildContext context,
  double width,
) {
  if (!AppLayout.useSideNavigation(context)) {
    return (inset: width > 680 ? (width - 648) / 2 : 16.0, columns: 1);
  }
  final inset = AppLayout.useExpandedSideNavigation(context) ? 28.0 : 22.0;
  final columns = switch (width - 2 * inset) {
    >= 1120 => 3,
    >= 700 => 2,
    _ => 1,
  };
  return (inset: inset, columns: columns);
}

class CargoHomeSkeleton extends StatelessWidget {
  const CargoHomeSkeleton({super.key});

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final wide = AppLayout.useSideNavigation(context);
      final layout = cargoHomeLayout(context, constraints.maxWidth);
      const stages = AppSkeleton(kind: SkeletonKind.tiles, count: 2);
      const services = AppSkeleton(kind: SkeletonKind.summary, count: 2);
      return Padding(
        padding: EdgeInsets.symmetric(horizontal: layout.inset),
        child: ListView(
          physics: const NeverScrollableScrollPhysics(),
          padding: EdgeInsets.only(
            top: wide ? 15 : AppLayout.topBarTotalHeight(context) - 4,
          ),
          children: [
            const AppSkeleton(kind: SkeletonKind.row, count: 1, framed: false),
            const SizedBox(height: 12),
            const AppSkeleton(kind: SkeletonKind.tiles, count: 1, height: 70),
            const SizedBox(height: 16),
            if (layout.columns > 1)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 18,
                children: [
                  const Expanded(child: stages),
                  const Expanded(child: services),
                  if (layout.columns == 3)
                    const Expanded(child: AppSkeleton(kind: SkeletonKind.row)),
                ],
              )
            else ...[
              stages,
              const SizedBox(height: 16),
              services,
            ],
          ],
        ),
      );
    },
  );
}

class CargoHomeIdentity extends StatelessWidget {
  const CargoHomeIdentity({
    super.key,
    required this.name,
    required this.onProfile,
    this.postLayout = false,
  });

  final String name;
  final VoidCallback onProfile;
  final bool postLayout;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    if (postLayout) return _postHomeIdentity(context, name, onProfile);
    if (design.bubble) {
      return _BubbleHomeIdentity(name: name, onProfile: onProfile);
    }
    return Semantics(
      button: true,
      label: tr(context, ru: 'Открыть профиль', zh: '打开个人资料'),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth <= 320;
          final textInset = compact ? 11.0 : 15.0;
          final arrowInset = compact ? 24.68 : 33.68;
          return CustomPaint(
            painter: _StrictHomeParcel(
              outline: design.border,
              face: design.muted,
              roof:
                  design.palette?.assemblyTop ??
                  (design.dark ? design.border : design.inset),
              side:
                  design.palette?.assemblyEnd ??
                  (design.dark ? design.surface : design.border),
            ),
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                onTap: onProfile,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 90),
                  child: Stack(
                    children: [
                      Padding(
                        padding: EdgeInsets.fromLTRB(
                          textInset,
                          compact ? 15 : 16,
                          compact ? 41 : 45,
                          compact ? 10 : 6,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: compact ? 1 : 2,
                          children: [
                            Padding(
                              padding: EdgeInsets.only(right: compact ? 3 : 12),
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  minHeight: 20,
                                ),
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                    tr(context, ru: 'Добрый день', zh: '您好'),
                                    style: design
                                        .text(
                                          compact ? 13 : 14,
                                          FontWeight.w600,
                                          color: design.secondary,
                                          lineHeight: 19,
                                        )
                                        .copyWith(letterSpacing: 0),
                                  ),
                                ),
                              ),
                            ),
                            ConstrainedBox(
                              constraints: BoxConstraints(
                                minHeight: compact ? 44 : 46,
                              ),
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  name,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: design
                                      .text(
                                        compact ? 21 : 25,
                                        FontWeight.w800,
                                        lineHeight: compact ? 22 : 27,
                                      )
                                      .copyWith(letterSpacing: 0),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Positioned(
                        top: 44.65,
                        right: arrowInset,
                        child: _homeIcon(
                          'chevron',
                          color:
                              design.palette?.secondaryActionForeground ??
                              design.ink,
                          width: 6.32,
                          height: 10.69,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _StrictHomeParcel extends CustomPainter {
  const _StrictHomeParcel({
    required this.outline,
    required this.face,
    required this.roof,
    required this.side,
  });

  final Color outline;
  final Color face;
  final Color roof;
  final Color side;

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width;
    final height = size.height;
    final proportion = ((width - 288) / 120).clamp(0.0, 1.0);
    final roofDepth = 8 + 2 * proportion;
    final roofSlope = 12 + 5 * proportion;
    final sideWidth = 10 + 8 * proportion;
    final sideSlope = 8 + 2 * proportion;
    final paint = Paint();

    void polygon(Color color, List<Offset> points) {
      final path = Path()..addPolygon(points, true);
      canvas.drawPath(path, paint..color = color);
    }

    polygon(outline, [
      Offset(roofSlope, 0),
      Offset(width, 0),
      Offset(width, height - sideSlope),
      Offset(width - sideWidth, height),
      Offset(0, height),
      Offset(0, roofDepth),
    ]);
    canvas.drawRect(
      Rect.fromLTRB(1, roofDepth + 1, width - sideWidth - .5, height - 1),
      paint..color = face,
    );
    polygon(roof, [
      Offset(roofSlope + .6, 1),
      Offset(width - 2.5, 1),
      Offset(width - sideWidth - .3, roofDepth - .5),
      Offset(2.7, roofDepth - .5),
    ]);
    polygon(side, [
      Offset(width - 1, 1.4),
      Offset(width - 1, height - sideSlope - .5),
      Offset(width - sideWidth + .5, height - 1.4),
      Offset(width - sideWidth + .5, roofDepth + .7),
    ]);

    final ribs = (4 + 2 * proportion).round();
    final ribDepth = 2.3 + 2 * proportion;
    final firstRib = 32 + 5 * proportion;
    final lastRib = width - 43 - 8 * proportion;
    final ribSpacing = (lastRib - firstRib) / (ribs - 1);
    for (var i = 0; i < ribs; i++) {
      final x = firstRib + i * ribSpacing;
      polygon(face, [
        Offset(x + 7, 2.6),
        Offset(x + 9, 2.6),
        Offset(x + 2, 2.6 + ribDepth),
        Offset(x, 2.6 + ribDepth),
      ]);
    }

    final fasteners = proportion >= .5 ? 2 : 1;
    final fastenerTop = 16.4 + 2 * proportion;
    final fastenerBottom = height - 16.4 - 2 * proportion;
    final fastenerStart = width - 5.8 - 4.64 * proportion;
    for (var i = 0; i < fasteners; i++) {
      final x = fastenerStart + i * 4.86;
      polygon(roof, [
        Offset(x + 1, fastenerTop),
        Offset(x + 1, fastenerBottom - .6),
        Offset(x, fastenerBottom),
        Offset(x, fastenerTop + .6),
      ]);
    }
  }

  @override
  bool shouldRepaint(_StrictHomeParcel oldDelegate) =>
      outline != oldDelegate.outline ||
      face != oldDelegate.face ||
      roof != oldDelegate.roof ||
      side != oldDelegate.side;
}

class _BubbleHomeIdentity extends StatelessWidget {
  const _BubbleHomeIdentity({required this.name, required this.onProfile});

  final String name;
  final VoidCallback onProfile;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final letterSpacing = AppLayout.useSideNavigation(context) ? 0.0 : null;
    final radius = BorderRadius.circular(26);
    final onAccent = design.onAccent;
    return Semantics(
      button: true,
      label: tr(context, ru: 'Открыть профиль', zh: '打开个人资料'),
      child: design.withCardShadow(
        Material(
          color: design.brandSurface,
          borderRadius: radius,
          clipBehavior: Clip.antiAlias,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final compact = constraints.maxWidth <= 320;
              final arrowInset = compact ? 13.84 : 22.84;
              return Stack(
                children: [
                  Positioned.fill(
                    child: _BubbleHomeDecoration(
                      onAccent: onAccent,
                      accentDetail: design.decorativeAccent,
                    ),
                  ),
                  Positioned(
                    top: 36,
                    right: arrowInset,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: onAccent.withValues(alpha: .14),
                      ),
                      child: SizedBox.square(
                        dimension: 28,
                        child: Center(
                          child: _homeIcon(
                            'chevron',
                            width: 6.323,
                            height: 10.691,
                            color: onAccent,
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(onTap: onProfile),
                    ),
                  ),
                  IgnorePointer(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        compact ? 11 : 15,
                        compact ? 15 : 16,
                        arrowInset + 32,
                        compact ? 10 : 6,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        mainAxisSize: MainAxisSize.min,
                        spacing: compact ? 2 : 3,
                        children: [
                          Text(
                            tr(context, ru: 'Добрый день', zh: '您好'),
                            style: design
                                .text(
                                  compact ? 13 : 14,
                                  FontWeight.w600,
                                  color: onAccent,
                                  lineHeight: 19,
                                )
                                .copyWith(letterSpacing: letterSpacing),
                          ),
                          ConstrainedBox(
                            constraints: BoxConstraints(
                              minHeight: compact ? 44 : 46,
                            ),
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                name,
                                style: design
                                    .text(
                                      compact ? 21 : 25,
                                      FontWeight.w800,
                                      color: onAccent,
                                      lineHeight: compact ? 22 : 27,
                                    )
                                    .copyWith(letterSpacing: letterSpacing),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
        radius: 26,
      ),
    );
  }
}

const _heroCircles = [
  (size: 133.0, right: -28.0, top: -59.0, drift: Offset(-8, 6)),
  (size: 93.0, right: -20.0, top: 34.0, drift: Offset(-6, -5)),
  (size: 35.0, right: 69.0, top: 63.0, drift: Offset(4, -6)),
];

class _BubbleHomeDecoration extends StatefulWidget {
  const _BubbleHomeDecoration({
    required this.onAccent,
    required this.accentDetail,
  });

  final Color onAccent;
  final Color accentDetail;

  @override
  State<_BubbleHomeDecoration> createState() => _BubbleHomeDecorationState();
}

class _BubbleHomeDecorationState extends State<_BubbleHomeDecoration>
    with SingleTickerProviderStateMixin {
  late final _progress = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 850),
  );
  bool _entranceStarted = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final visible = TickerMode.valuesOf(context).enabled;
    if (reduceMotion || !visible) {
      if (reduceMotion) _entranceStarted = true;
      if (_progress.isAnimating) _progress.value = 1;
      return;
    }
    if (_entranceStarted) return;
    _entranceStarted = true;
    _progress.forward();
  }

  @override
  void dispose() {
    _progress.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = [
      widget.onAccent.withValues(alpha: .075),
      widget.accentDetail.withValues(alpha: .15),
      widget.onAccent.withValues(alpha: .085),
    ];
    return IgnorePointer(
      child: RepaintBoundary(
        child: Flow(
          clipBehavior: Clip.none,
          delegate: _BubbleHomeDecorationFlow(_progress),
          children: [
            for (final color in colors)
              DecoratedBox(
                decoration: BoxDecoration(shape: BoxShape.circle, color: color),
              ),
          ],
        ),
      ),
    );
  }
}

class _BubbleHomeDecorationFlow extends FlowDelegate {
  _BubbleHomeDecorationFlow(this.progress) : super(repaint: progress);

  final Animation<double> progress;

  @override
  BoxConstraints getConstraintsForChild(int i, BoxConstraints constraints) =>
      BoxConstraints.tightFor(
        width: _heroCircles[i].size,
        height: _heroCircles[i].size,
      );

  @override
  void paintChildren(FlowPaintingContext context) {
    // A finite excursion returns to the exact Pixso positions.
    final wave = Curves.easeInOut.transform(1 - (2 * progress.value - 1).abs());
    for (final (index, circle) in _heroCircles.indexed) {
      context.paintChild(
        index,
        transform: Matrix4.translationValues(
          context.size.width -
              circle.right -
              circle.size +
              circle.drift.dx * wave,
          circle.top + circle.drift.dy * wave,
          0,
        ),
      );
    }
  }

  @override
  bool shouldRepaint(_BubbleHomeDecorationFlow oldDelegate) =>
      oldDelegate.progress != progress;
}

class CargoHomeSectionError extends StatelessWidget {
  const CargoHomeSectionError({
    super.key,
    required this.message,
    required this.onRetry,
    this.retryLabel,
  });

  final String message;
  final VoidCallback onRetry;
  final String? retryLabel;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return Container(
      constraints: const BoxConstraints(minHeight: 58),
      padding: const EdgeInsets.only(left: 14, right: 6),
      decoration: design.box(color: design.inset, radius: 12, bubbleRadius: 20),
      child: Row(
        children: [
          Icon(Icons.sync_problem_rounded, size: 19, color: design.ink),
          const SizedBox(width: 10),
          Expanded(
            child: Text(message, style: design.text(14, FontWeight.w500)),
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 132),
            child: TextButton(
              onPressed: onRetry,
              style: TextButton.styleFrom(foregroundColor: design.ink),
              child: Text(
                retryLabel ?? tr(context, ru: 'Повторить', zh: '重试'),
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

typedef CargoStage = ({
  String title,
  String icon,
  int? count,
  VoidCallback onTap,
});

class CargoHomeStages extends StatelessWidget {
  const CargoHomeStages({
    super.key,
    required this.title,
    required this.stages,
    this.assembly = false,
    this.trackActions,
    this.postLayout = false,
  });

  final String title;
  final List<CargoStage> stages;
  final bool assembly;
  final CargoHomeTrackActions? trackActions;
  final bool postLayout;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    if (postLayout) {
      return _postHomeStages(context, title, stages, trackActions);
    }
    final wide = AppLayout.useSideNavigation(context);
    final heading = Text(
      title,
      style: design
          .text(21, FontWeight.w800, lineHeight: design.bubble ? 27 : 25)
          .copyWith(letterSpacing: design.bubble && !wide ? null : 0),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: assembly || (design.bubble && !wide) ? 7 : 8,
      children: [
        if (design.bubble)
          heading
        else
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 1),
            child: heading,
          ),
        LayoutBuilder(
          builder: (context, constraints) {
            final compact = constraints.maxWidth <= (assembly ? 340 : 320);
            final actions = trackActions;
            if (!assembly && actions != null) {
              return _HomeTrackCards(
                stages: stages,
                actions: actions,
                compact: compact,
              );
            }
            final labelHeight = assembly
                ? MediaQuery.textScalerOf(
                    context,
                  ).scale(22).clamp(22, double.infinity).toDouble()
                : null;
            final content = Stack(
              children: [
                if (labelHeight != null)
                  if (design.bubble)
                    Positioned(
                      left: 15,
                      right: 15,
                      top: 15 + labelHeight,
                      height: 1,
                      child: ColoredBox(color: design.divider),
                    )
                  else
                    Positioned(
                      left: 0,
                      right: 0,
                      top: 11 + labelHeight,
                      child: _HomeReceiptPerforation(
                        background: design.background,
                      ),
                    ),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final (index, stage) in stages.indexed)
                        Expanded(
                          child: Material(
                            type: MaterialType.transparency,
                            child: InkWell(
                              onTap: stage.count == null ? null : stage.onTap,
                              child: Stack(
                                fit: StackFit.passthrough,
                                children: [
                                  if (index > 0)
                                    Positioned(
                                      left: 0,
                                      top: labelHeight == null
                                          ? 10
                                          : (design.bubble ? 24 : 25) +
                                                labelHeight,
                                      bottom:
                                          labelHeight != null && !design.bubble
                                          ? 11
                                          : 10,
                                      width: 1,
                                      child: ColoredBox(color: design.divider),
                                    ),
                                  if (labelHeight != null)
                                    _AssemblySummary(
                                      stage: stage,
                                      compact: compact,
                                      labelHeight: labelHeight,
                                    )
                                  else
                                    _TrackSummary(
                                      stage: stage,
                                      compact: compact,
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            );
            if (assembly && !design.bubble) {
              return DecoratedBox(
                decoration: _homeReceiptDecoration(design),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: content,
                ),
              );
            }
            return Container(
              decoration: design.box(
                color: design.bubble ? design.surface : design.muted,
                radius: assembly ? 13 : 12,
                bubbleRadius: 25,
                raised: true,
              ),
              clipBehavior: Clip.antiAlias,
              child: content,
            );
          },
        ),
      ],
    );
  }
}

const _homeTrackCardGap = 10.0;

BoxDecoration _homeReceiptDecoration(CargoDesign design) => BoxDecoration(
  color: design.surface,
  border: Border.all(color: design.border, width: 1.25),
  borderRadius: BorderRadius.circular(16),
);

class _HomeReceiptPerforation extends StatelessWidget {
  const _HomeReceiptPerforation({required this.background});

  final Color background;

  @override
  Widget build(BuildContext context) => CargoPerforation(
    background: background,
    height: 10,
    strokeWidth: 1,
    cutoutOffset: -1,
  );
}

class _HomeTrackCards extends StatelessWidget {
  const _HomeTrackCards({
    required this.stages,
    required this.actions,
    required this.compact,
  });

  final List<CargoStage> stages;
  final CargoHomeTrackActions actions;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final radius = design.bubble ? 25.0 : 16.0;
    return Stack(
      children: [
        Positioned.fill(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: _homeTrackCardGap,
            children: [
              for (var i = 0; i < stages.length; i++)
                Expanded(
                  child: DecoratedBox(
                    decoration: design.bubble
                        ? design.box(radius: 25, raised: true)
                        : _homeReceiptDecoration(design),
                  ),
                ),
            ],
          ),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TrainingTarget(
              id: 'home.tracks',
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: _homeTrackCardGap,
                  children: [
                    for (final stage in stages)
                      Expanded(
                        child: Material(
                          type: MaterialType.transparency,
                          child: InkWell(
                            borderRadius: BorderRadius.vertical(
                              top: Radius.circular(radius),
                            ),
                            onTap: stage.count == null ? null : stage.onTap,
                            child: _TrackSummary(
                              stage: stage,
                              compact: compact,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            if (design.bubble)
              Padding(
                padding: const EdgeInsets.only(top: 2, bottom: 5),
                child: Row(
                  spacing: _homeTrackCardGap,
                  children: [
                    for (var i = 0; i < stages.length; i++)
                      Expanded(
                        child: Divider(
                          color: design.divider,
                          height: 1,
                          thickness: 1,
                          indent: 16,
                          endIndent: 16,
                        ),
                      ),
                  ],
                ),
              )
            else
              SizedBox(
                height: 9,
                child: Row(
                  spacing: _homeTrackCardGap,
                  children: [
                    for (var i = 0; i < stages.length; i++)
                      Expanded(
                        child: IgnorePointer(
                          child: Stack(
                            clipBehavior: Clip.none,
                            children: [
                              Positioned(
                                top: -3,
                                left: 0,
                                right: 0,
                                child: _HomeReceiptPerforation(
                                  background: design.background,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            actions,
            SizedBox(height: design.bubble ? 10 : 9),
          ],
        ),
      ],
    );
  }
}

class _TrackSummary extends StatelessWidget {
  const _TrackSummary({required this.stage, required this.compact});

  final CargoStage stage;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final count = stage.count;
    if (!design.bubble) {
      return ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 70),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(13, 10, 16.5, 2),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 2,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 23),
                child: Row(
                  spacing: 8,
                  children: [
                    _homeIcon(stage.icon, width: 16, color: design.ink),
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          stage.title,
                          maxLines: 1,
                          softWrap: false,
                          style: design
                              .text(
                                compact ? 14 : 15,
                                FontWeight.w700,
                                color: design.secondary,
                                lineHeight: compact ? 17 : 18,
                              )
                              .copyWith(letterSpacing: 0),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 33),
                child: Row(
                  children: [
                    Expanded(
                      child: _SummaryCount(count: count, color: design.ink),
                    ),
                    if (count != null)
                      _homeIcon(
                        'chevron',
                        width: 6.5,
                        height: 11,
                        color: design.secondary,
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 70),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 7, 2),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 3,
          children: [
            Row(
              spacing: 9,
              children: [
                _homeIcon(stage.icon, width: 15, height: 15, color: design.ink),
                Flexible(
                  child: Text(
                    stage.title,
                    style: design.text(
                      compact ? 14 : 15,
                      FontWeight.w700,
                      color: design.secondary,
                      lineHeight: 20,
                    ),
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(right: 9),
              child: Row(
                children: [
                  Expanded(
                    child: _SummaryCount(count: count, color: design.ink),
                  ),
                  if (count != null)
                    _homeIcon('chevron', width: 6, color: design.ink),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AssemblySummary extends StatelessWidget {
  const _AssemblySummary({
    required this.stage,
    required this.compact,
    required this.labelHeight,
  });

  final CargoStage stage;
  final bool compact;
  final double labelHeight;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final icon = _homeIcon(
      design.bubble
          ? stage.icon
          : switch (stage.icon) {
              'homeAssemblyWarehouse' => 'warehouse',
              'homeAssemblyTruck' => 'truck',
              'homeAssemblyArrived' => 'arrived',
              _ => stage.icon,
            },
      width: 15,
      height: design.bubble ? 15 : null,
      color: design.ink,
    );
    final title = FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Text(
        stage.title,
        maxLines: 1,
        softWrap: false,
        style: design
            .text(
              compact ? 13.2 : 14.8,
              FontWeight.w700,
              color: design.secondary,
              lineHeight: design.bubble ? 22 : 20,
            )
            .copyWith(letterSpacing: design.bubble ? null : 0),
      ),
    );
    return Padding(
      padding: design.bubble
          ? EdgeInsets.fromLTRB(compact ? 10 : 15, 10, compact ? 9 : 12, 8)
          : EdgeInsets.fromLTRB(compact ? 8 : 13, 9, 6, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: labelHeight,
            child: compact
                ? title
                : Row(
                    spacing: 6,
                    children: [
                      icon,
                      Expanded(child: title),
                    ],
                  ),
          ),
          SizedBox(height: design.bubble ? 12 : 14),
          Padding(
            padding: EdgeInsets.only(
              right: design.bubble ? 0 : (compact ? 3.5 : 7.5),
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: design.bubble ? 34 : 35),
              child: Row(
                children: [
                  Expanded(
                    child: _SummaryCount(
                      count: stage.count,
                      color: design.ink,
                      assembly: true,
                      compact: compact,
                    ),
                  ),
                  if (stage.count != null)
                    _homeIcon(
                      'chevron',
                      width: 6.5,
                      height: 11,
                      color: design.ink,
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryCount extends StatelessWidget {
  const _SummaryCount({
    required this.count,
    required this.color,
    this.assembly = false,
    this.compact = false,
  });

  final int? count;
  final Color color;
  final bool assembly;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final value = count;
    if (value == null) {
      return Align(
        alignment: Alignment.centerLeft,
        child: Container(
          width: 35,
          height: 12,
          margin: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            color: design.border,
            borderRadius: BorderRadius.circular(4),
          ),
        ),
      );
    }
    final label = Text(
      NumberFormat.decimalPattern(
        Localizations.localeOf(context).toLanguageTag(),
      ).format(value),
      textAlign: TextAlign.start,
      style: design
          .text(
            assembly ? (compact ? 27 : 29) : 28,
            assembly && design.bubble ? FontWeight.w800 : FontWeight.w900,
            color: color,
            lineHeight: assembly ? (design.bubble ? 34 : 35) : 33,
          )
          .copyWith(letterSpacing: design.bubble ? null : 0),
    );
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: label,
    );
  }
}

class CargoHomeTrackActions extends StatelessWidget {
  const CargoHomeTrackActions({
    super.key,
    required this.onAddTrack,
    required this.onCreateAssembly,
  });

  final VoidCallback onAddTrack;
  final VoidCallback? onCreateAssembly;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth <= 320;
        final bubbleTablet =
            design.bubble &&
            constraints.maxWidth <= 360 &&
            AppLayout.useSideNavigation(context);
        const height = 44.0;
        final heading = design
            .text(
              compact ? (design.bubble ? 12.5 : 13) : 14,
              FontWeight.w800,
              lineHeight: compact ? (design.bubble ? 16 : 15) : 17,
            )
            .copyWith(letterSpacing: design.bubble ? null : 0);
        Widget label(String icon, String title, Color color) => Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: design.bubble ? (compact ? 6 : 8) : 6,
          children: [
            if (!compact) _homeIcon(icon, width: 15, height: 15, color: color),
            Flexible(child: Text(title, textAlign: TextAlign.center)),
          ],
        );
        final padding = WidgetStatePropertyAll(
          EdgeInsets.symmetric(
            horizontal: compact ? 7 : (bubbleTablet ? 6 : 10),
            vertical: 8,
          ),
        );
        Widget buttonSlot(Widget button, {bool enabled = true}) => Expanded(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: design.bubble ? 12 : 8),
            child: design.bubble
                ? BubblePressFeedback(enabled: enabled, child: button)
                : button,
          ),
        );
        return Row(
          spacing: _homeTrackCardGap,
          children: [
            buttonSlot(
              OutlinedButton(
                onPressed: onAddTrack,
                style: design
                    .outline(height: height, radius: 12)
                    .copyWith(
                      visualDensity: VisualDensity.standard,
                      textStyle: WidgetStatePropertyAll(heading),
                      padding: padding,
                    ),
                child: label(
                  'homeAddTrack',
                  tr(context, ru: 'Добавить трек', zh: '添加运单'),
                  design.ink,
                ),
              ),
            ),
            buttonSlot(
              FilledButton(
                onPressed: onCreateAssembly,
                style: design
                    .filled(height: height)
                    .copyWith(
                      visualDensity: VisualDensity.standard,
                      textStyle: WidgetStatePropertyAll(heading),
                      padding: padding,
                      backgroundColor: WidgetStatePropertyAll(
                        onCreateAssembly == null ? design.muted : design.accent,
                      ),
                      foregroundColor: WidgetStatePropertyAll(
                        onCreateAssembly == null
                            ? design.secondary
                            : design.onAccent,
                      ),
                    ),
                child: label(
                  'homeCreateAssembly',
                  tr(context, ru: 'Создать сборку', zh: '创建合箱'),
                  onCreateAssembly == null ? design.secondary : design.onAccent,
                ),
              ),
              enabled: onCreateAssembly != null,
            ),
          ],
        );
      },
    );
  }
}

class CargoHomeAction extends StatelessWidget {
  const CargoHomeAction({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onTap,
    required this.fill,
    required this.iconFill,
  });

  final String title;
  final String subtitle;
  final String icon;
  final VoidCallback onTap;
  final Color fill;
  final Color iconFill;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth <= 320;
        final tablet =
            !compact &&
            constraints.maxWidth <= 360 &&
            AppLayout.useSideNavigation(context);
        final height = compact
            ? 54.0
            : tablet
            ? 45.0
            : 52.0;
        final badge = compact
            ? 30.0
            : tablet
            ? 28.0
            : 32.0;
        final radius = design.corners(13, 24);
        return Material(
          color: fill,
          shape: RoundedRectangleBorder(
            borderRadius: radius,
            side: BorderSide(color: design.border),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            borderRadius: radius,
            onTap: onTap,
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: height),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: tablet || compact ? 10 : 12,
                  vertical: compact ? 6 : 7,
                ),
                child: Row(
                  spacing: compact || tablet ? 9 : 11,
                  children: [
                    Container(
                      width: badge,
                      height: badge,
                      decoration: BoxDecoration(
                        color: iconFill,
                        borderRadius: design.corners(9, badge / 2),
                      ),
                      alignment: Alignment.center,
                      child: _homeIcon(
                        icon,
                        width: tablet || compact ? 18 : 19,
                        color: design.onAccent,
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: compact ? 0 : 1,
                        children: [
                          Text(
                            title,
                            style: design.text(
                              compact
                                  ? 14
                                  : tablet
                                  ? 13.5
                                  : 15.5,
                              FontWeight.w800,
                              lineHeight: compact
                                  ? 18
                                  : tablet
                                  ? 17
                                  : 19,
                            ),
                          ),
                          Text(
                            subtitle,
                            style: design.text(
                              compact
                                  ? 11
                                  : tablet
                                  ? 11
                                  : 12.5,
                              FontWeight.w600,
                              color: design.secondary,
                              lineHeight: compact
                                  ? 12
                                  : tablet
                                  ? 14
                                  : 16,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: EdgeInsets.only(right: compact ? 0 : 6),
                      child: _homeIcon(
                        'homeServiceNext',
                        width: compact ? 16 : 13,
                        height: compact ? 16 : 13,
                        color: design.ink,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class CargoWarehouseLabel extends StatelessWidget {
  const CargoWarehouseLabel({
    super.key,
    required this.agent,
    required this.clientCode,
    required this.highlightCopy,
  });

  final AgentInfo agent;
  final String clientCode;
  final bool highlightCopy;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final address = (agent.warehouseAddress ?? '')
        .replaceFirst(RegExp(r'\s*\(不要隐藏代码\s*[^)]*\)\s*$'), '')
        .trim();
    final phone = agent.warehousePhone?.trim() ?? '';
    final marking = '(不要隐藏代码 $clientCode)';
    return LayoutBuilder(
      builder: (context, constraints) => constraints.maxWidth <= 320
          ? _compactLabel(context, design, address, marking, phone)
          : _receiptLabel(context, design, address, marking, phone),
    );
  }

  Widget _receiptLabel(
    BuildContext context,
    CargoDesign design,
    String address,
    String marking,
    String phone,
  ) {
    final completeAddress = '$address$marking';

    final decoration = design.box(bubbleRadius: 25, raised: true);
    final inset = design.bubble ? 13.0 : 14.0;
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, constraints) => Row(
            children: [
              SizedBox(width: inset),
              Container(
                width: 32,
                height: 34,
                decoration: BoxDecoration(
                  color: design.muted,
                  borderRadius: design.corners(8, 12),
                ),
                child: Center(
                  child: _homeIcon(
                    'warehouseLabel',
                    width: 18,
                    color: design.ink,
                  ),
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    tr(context, ru: 'Адрес склада в Китае', zh: '中国仓库地址'),
                    style: _homeText(
                      design,
                      constraints.maxWidth < 350 ? 15.5 : 18,
                      constraints.maxWidth < 350
                          ? FontWeight.w800
                          : FontWeight.w900,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              SizedBox(
                width: ((constraints.maxWidth + 2) / 3).clamp(94.0, 136.0),
                child: Padding(
                  padding: design.bubble
                      ? const EdgeInsets.only(top: 7, right: 9)
                      : EdgeInsets.zero,
                  child: _codeBadge(context, design, compact: false),
                ),
              ),
            ],
          ),
        ),
        CargoPerforation(
          background: design.background,
          height: 21,
          lineInset: inset,
          strokeWidth: design.bubble ? 0 : 1,
          cutoutOffset: design.bubble ? 0 : -1,
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(inset, 0, inset, 9),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (address.isNotEmpty) ...[
                Container(
                  constraints: const BoxConstraints(minHeight: 52),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 13,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: design.inset,
                    borderRadius: design.corners(8, 18),
                  ),
                  child: Text.rich(
                    TextSpan(
                      text: address,
                      children: [
                        TextSpan(
                          text: design.bubble ? marking : '\n$marking',
                          style: _homeText(
                            design,
                            13,
                            FontWeight.w500,
                            color: design.secondary,
                            lineHeight: design.bubble ? null : 16,
                          ),
                        ),
                      ],
                    ),
                    style: _homeText(
                      design,
                      14.5,
                      FontWeight.w500,
                      lineHeight: design.bubble ? null : 18,
                    ),
                  ),
                ),
                const SizedBox(height: 9),
                _addressActions(context, design, completeAddress, phone),
              ],
              if (phone.isNotEmpty) ...[
                const SizedBox(height: 10),
                Divider(height: 1, thickness: 1, color: design.divider),
                if (!design.bubble) const SizedBox(height: 2),
                Row(
                  children: [
                    SizedBox(width: design.bubble ? 5 : 6),
                    _homeIcon('warehousePhone', width: 15, color: design.ink),
                    SizedBox(width: design.bubble ? 10 : 11),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: design.bubble ? 0 : 2,
                        children: [
                          Text(
                            tr(context, ru: 'Телефон склада', zh: '仓库电话'),
                            style: _homeText(
                              design,
                              11.5,
                              FontWeight.w700,
                              color: design.secondary,
                              lineHeight: design.bubble ? null : 14,
                            ),
                          ),
                          Text(
                            phone,
                            style: _homeText(
                              design,
                              14,
                              FontWeight.w800,
                              lineHeight: design.bubble ? null : 17,
                            ),
                          ),
                        ],
                      ),
                    ),
                    _copyPhoneButton(context, design, phone, compact: false),
                  ],
                ),
              ],
            ],
          ),
        ),
      ],
    );
    if (design.bubble) {
      return Container(
        decoration: decoration,
        clipBehavior: Clip.antiAlias,
        child: content,
      );
    }
    return DecoratedBox(
      decoration: decoration.copyWith(
        border: Border.all(color: design.border, width: 1.25),
      ),
      child: ClipRRect(borderRadius: BorderRadius.circular(16), child: content),
    );
  }

  Widget _compactLabel(
    BuildContext context,
    CargoDesign design,
    String address,
    String marking,
    String phone,
  ) {
    final phoneLabel = Text(
      tr(context, ru: 'Телефон склада', zh: '仓库电话'),
      style: _homeText(
        design,
        11,
        FontWeight.w600,
        color: design.secondary,
        lineHeight: design.bubble ? null : 14,
      ),
    );
    final phoneNumber = Text(
      phone,
      style: _homeText(design, 14, FontWeight.w700),
    );
    final phoneActionsTogether = !design.bubble && address.isNotEmpty;
    return Container(
      decoration: design.box(
        color: design.bubble ? design.surface : design.inset,
        radius: 15,
        bubbleRadius: 24,
        raised: true,
      ),
      padding: const EdgeInsets.fromLTRB(11, 10, 11, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            spacing: 8,
            children: [
              _homeIcon(
                'homeAssemblyWarehouse',
                width: 15,
                height: 15,
                color: design.ink,
              ),
              Expanded(
                child: Text(
                  tr(context, ru: 'Адрес склада в Китае', zh: '中国仓库地址'),
                  style: _homeText(design, 15, FontWeight.w800, lineHeight: 19),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Divider(height: 1, color: design.divider),
          const SizedBox(height: 3),
          Align(
            alignment: Alignment.centerRight,
            child: SizedBox(
              width: 110,
              child: _codeBadge(context, design, compact: true),
            ),
          ),
          if (address.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              address,
              style: _homeText(design, 13, FontWeight.w700, lineHeight: 17),
            ),
            SizedBox(height: design.bubble ? 6 : 21),
            Text(
              marking,
              style: _homeText(
                design,
                12,
                FontWeight.w600,
                lineHeight: 16,
                color: design.secondary,
              ),
            ),
            const SizedBox(height: 9),
            _addressActions(
              context,
              design,
              '$address$marking',
              phone,
              compact: true,
            ),
          ],
          if (phone.isNotEmpty) ...[
            const SizedBox(height: 9),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              runSpacing: 2,
              spacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (phoneActionsTogether) ...[
                  phoneLabel,
                  phoneNumber,
                ] else ...[
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [phoneLabel, phoneNumber],
                  ),
                  _copyPhoneButton(context, design, phone, compact: true),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _codeBadge(
    BuildContext context,
    CargoDesign design, {
    required bool compact,
  }) {
    return Container(
      constraints: BoxConstraints(
        minHeight: compact ? 47 : (design.bubble ? 58 : 66),
      ),
      padding: !compact && !design.bubble
          ? const EdgeInsets.fromLTRB(13, 12, 13, 10)
          : EdgeInsets.symmetric(
              horizontal: compact ? 9 : 12,
              vertical: compact ? 5 : 10,
            ),
      decoration: BoxDecoration(
        color: design.accent,
        borderRadius: design.bubble
            ? BorderRadius.circular(16)
            : compact
            ? BorderRadius.circular(9)
            : const BorderRadius.only(bottomLeft: Radius.circular(13)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            tr(context, ru: 'Код клиента', zh: '客户代码'),
            style: _homeText(
              design,
              compact ? 11 : 12,
              FontWeight.w700,
              color: design.onAccent,
              lineHeight: design.bubble ? null : (compact ? 14 : 15),
            ),
          ),
          if (!design.bubble) const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              clientCode,
              maxLines: 1,
              softWrap: false,
              style: _homeText(
                design,
                compact ? 16 : (design.bubble ? 21 : 22),
                design.bubble || compact ? FontWeight.w800 : FontWeight.w900,
                color: design.onAccent,
                lineHeight: design.bubble ? null : (compact ? 20 : 27),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _copyPhoneButton(
    BuildContext context,
    CargoDesign design,
    String phone, {
    required bool compact,
  }) {
    final label = Text(tr(context, ru: 'Скопировать', zh: '复制'));
    final actionInk = design.palette?.secondaryActionForeground;
    return TrainingTarget(
      id: 'warehouse.copy-phone',
      child: compact
          ? OutlinedButton(
              style: design
                  .outline(
                    fill: design.inset,
                    foreground: actionInk,
                    radius: design.bubble ? 10 : 11,
                  )
                  .copyWith(
                    visualDensity: design.bubble
                        ? null
                        : VisualDensity.standard,
                    textStyle: design.bubble
                        ? null
                        : WidgetStatePropertyAll(
                            _homeText(
                              design,
                              12.5,
                              FontWeight.w800,
                              lineHeight: 16,
                            ),
                          ),
                  ),
              onPressed: () => _copy(context, phone),
              child: label,
            )
          : TextButton(
              style: TextButton.styleFrom(
                visualDensity: design.bubble ? null : VisualDensity.standard,
                foregroundColor: actionInk ?? design.ink,
                minimumSize: const Size(0, 44),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                textStyle: _homeText(
                  design,
                  13.5,
                  FontWeight.w800,
                  lineHeight: 17,
                ),
              ),
              onPressed: () => _copy(context, phone),
              child: label,
            ),
    );
  }

  Widget _addressActions(
    BuildContext context,
    CargoDesign design,
    String address,
    String phone, {
    bool compact = false,
  }) {
    final copyLabel = design.bubble
        ? tr(context, ru: 'Скопировать адрес', zh: '复制地址')
        : tr(context, ru: 'Скопировать адрес с кодом', zh: '复制地址和代码');
    final checkLabel = design.bubble
        ? tr(context, ru: 'Проверить', zh: '核对')
        : tr(context, ru: 'Проверить адрес', zh: '核对地址');
    final emphasis = compact || highlightCopy;
    final strictCompact = compact && !design.bubble;
    final actionInk = design.palette?.secondaryActionForeground;
    final labelStyle = _homeText(
      design,
      design.bubble ? 13.5 : (compact ? 14 : 13.4),
      FontWeight.w800,
      lineHeight: design.bubble ? null : 17,
    );
    final copyStyle =
        (emphasis
                ? design.filled(
                    height: 44,
                    radius: design.bubble ? 12 : (compact ? 11 : 10),
                  )
                : design.outline(
                    fill: design.muted,
                    foreground: actionInk,
                    radius: 10,
                  ))
            .copyWith(
              visualDensity: design.bubble ? null : VisualDensity.standard,
              textStyle: WidgetStatePropertyAll(labelStyle),
              padding: WidgetStatePropertyAll(
                EdgeInsets.symmetric(horizontal: 7, vertical: emphasis ? 8 : 6),
              ),
            );
    final checkStyle = design
        .outline(
          fill: strictCompact ? design.inset : null,
          foreground: actionInk,
          radius: strictCompact ? 11 : 10,
        )
        .copyWith(
          visualDensity: design.bubble ? null : VisualDensity.standard,
          padding: WidgetStatePropertyAll(
            EdgeInsets.symmetric(
              horizontal: design.bubble && !compact ? 13 : 8,
              vertical: 6,
            ),
          ),
          textStyle: design.bubble
              ? null
              : WidgetStatePropertyAll(
                  strictCompact
                      ? _homeText(design, 12.5, FontWeight.w800, lineHeight: 16)
                      : _homeText(
                          design,
                          13.5,
                          FontWeight.w700,
                          lineHeight: 17,
                        ),
                ),
        );

    final copyButton = TrainingTarget(
      id: 'warehouse.copy-address',
      child: OutlinedButton(
        style: copyStyle,
        onPressed: () => _copy(context, address, address: true),
        child: strictCompact
            ? Text(copyLabel, textAlign: TextAlign.center)
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _homeIcon(
                    'copy',
                    width: 14,
                    color: emphasis ? design.onAccent : actionInk ?? design.ink,
                  ),
                  const SizedBox(width: 6),
                  Flexible(child: Text(copyLabel, textAlign: TextAlign.center)),
                ],
              ),
      ),
    );
    final checkButton = TrainingTarget(
      id: 'warehouse.check',
      child: OutlinedButton(
        style: checkStyle,
        onPressed: () => showWarehouseAddressChecker(
          context,
          expected: WarehouseAddressCheckData(
            clientCode: clientCode,
            address: address,
            phone: phone,
          ),
        ),
        child: Text(checkLabel, textAlign: TextAlign.center),
      ),
    );

    if (strictCompact) {
      return Column(
        spacing: 10,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          copyButton,
          IntrinsicHeight(
            child: Row(
              spacing: 8,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: checkButton),
                if (phone.isNotEmpty)
                  Expanded(
                    child: _copyPhoneButton(
                      context,
                      design,
                      phone,
                      compact: true,
                    ),
                  ),
              ],
            ),
          ),
        ],
      );
    }

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          Expanded(flex: design.bubble ? 2 : 17, child: copyButton),
          Expanded(flex: design.bubble ? 1 : 10, child: checkButton),
        ],
      ),
    );
  }

  Future<void> _copy(
    BuildContext context,
    String value, {
    bool address = false,
  }) async {
    final copied = await AppClipboard.copyText(value);
    if (!context.mounted) return;
    if (!copied) {
      AppToast.showCargo(
        context,
        tr(context, ru: 'Не удалось скопировать', zh: '复制失败'),
        message: tr(context, ru: 'Попробуйте ещё раз.', zh: '请重试。'),
        isError: true,
      );
    } else if (address) {
      await showWarehouseAddressCopyBanner(context);
    } else {
      AppToast.showCargo(
        context,
        tr(context, ru: 'Телефон склада скопирован', zh: '已复制仓库电话'),
      );
    }
  }
}

class CargoHomeRates extends StatelessWidget {
  const CargoHomeRates({
    super.key,
    required this.rate,
    required this.onRetry,
    this.postLayout = false,
  });
  final bool postLayout;
  final AsyncValue<CurrentCnyRate?> rate;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final data = rate.value;
    final quotes = [
      (tr(context, ru: 'Юань', zh: '人民币'), '¥', data?.rubPerCny),
      (tr(context, ru: 'Доллар', zh: '美元'), '\$', data?.rubPerUsd),
    ];
    if (postLayout) return _postHomeRates(context, quotes);
    if (!design.bubble) return _strictRates(context, quotes);

    final rates = Container(
      decoration: design.box(radius: 15, bubbleRadius: 22, raised: true),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth <= 320;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (design.bubble) ...[
                Padding(
                  padding: const EdgeInsets.only(top: 8, bottom: 4),
                  child: Row(
                    children: [
                      for (final (label, _, _) in quotes)
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.only(left: 15),
                            child: ExcludeSemantics(
                              child: Text(
                                label,
                                style: design.text(
                                  13,
                                  FontWeight.w600,
                                  color: design.secondary,
                                  lineHeight: 20,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                Divider(
                  height: 1,
                  thickness: 1,
                  indent: 15,
                  endIndent: 15,
                  color: design.divider,
                ),
              ],
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (index, (label, symbol, amount))
                        in quotes.indexed) ...[
                      if (index > 0)
                        VerticalDivider(
                          width: 1,
                          color: design.divider,
                          indent: design.bubble ? 5 : 13,
                          endIndent: design.bubble ? 8 : 13,
                        ),
                      Expanded(
                        child: _quote(context, label, symbol, amount, compact),
                      ),
                    ],
                  ],
                ),
              ),
              if (rate.hasError) _retryRates(context),
            ],
          );
        },
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 7,
      children: [
        Text(
          tr(context, ru: 'Курс валют', zh: '汇率'),
          style: design.text(21, FontWeight.w800, lineHeight: 27),
        ),
        rates,
      ],
    );
  }

  Widget _strictRates(
    BuildContext context,
    List<(String, String, double?)> quotes,
  ) {
    final design = CargoDesign(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 7,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 27),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(
              tr(context, ru: 'Курс валют', zh: '汇率'),
              style: design
                  .text(21, FontWeight.w800, lineHeight: 25)
                  .copyWith(letterSpacing: 0),
            ),
          ),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            color: design.surface,
            border: Border.all(color: design.border, width: 1.25),
            borderRadius: BorderRadius.circular(16),
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final compact = constraints.maxWidth <= 320;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      for (final (label, _, _) in quotes)
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(14, 0, 11, 0),
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(minHeight: 20),
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: ExcludeSemantics(
                                  child: Text(
                                    label,
                                    style: design
                                        .text(
                                          compact ? 13 : 12,
                                          FontWeight.w600,
                                          color: design.secondary,
                                          lineHeight: 15,
                                        )
                                        .copyWith(letterSpacing: 0),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  SizedBox(
                    height: 11,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Positioned(
                          top: 2,
                          left: 0,
                          right: 0,
                          child: CargoPerforation(
                            background: design.background,
                            height: 10,
                            strokeWidth: 1,
                            cutoutOffset: -1,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Stack(
                    children: [
                      Row(
                        children: [
                          for (final (label, symbol, amount) in quotes)
                            Expanded(
                              child: _quote(
                                context,
                                label,
                                symbol,
                                amount,
                                compact,
                              ),
                            ),
                        ],
                      ),
                      Positioned.fill(
                        top: 2,
                        bottom: 2,
                        child: IgnorePointer(
                          child: Align(
                            alignment: const Alignment(0, -1),
                            child: Transform.translate(
                              offset: const Offset(.5, 0),
                              child: ColoredBox(
                                color: design.divider,
                                child: const SizedBox(width: 1, height: 26),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 7),
                  if (rate.hasError) _retryRates(context),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _retryRates(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(6, 0, 6, 4),
    child: TextButton(
      onPressed: onRetry,
      child: Text(tr(context, ru: 'Повторить загрузку курсов', zh: '重新加载汇率')),
    ),
  );

  Widget _quote(
    BuildContext context,
    String currency,
    String symbol,
    double? value,
    bool compact,
  ) {
    final design = CargoDesign(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final number = value == null
        ? null
        : NumberFormat.decimalPatternDigits(
            locale: locale,
            decimalDigits: 2,
          ).format(value);
    final date = rate.value?.date;
    final amountStyle = design.text(
      postLayout
          ? 17
          : compact
          ? 20
          : 21,
      FontWeight.w800,
      lineHeight: postLayout
          ? 20
          : design.bubble
          ? 30
          : (compact ? 24 : 26),
    );
    final amount = rate.isLoading && !rate.hasValue
        ? const Align(
            alignment: Alignment.centerLeft,
            child: SizedBox(
              width: 102,
              child: AppSkeleton(kind: SkeletonKind.bar),
            ),
          )
        : FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              number == null ? '$symbol —' : '1 $symbol = $number ₽',
              style: design.bubble
                  ? amountStyle
                  : amountStyle.copyWith(letterSpacing: 0),
            ),
          );
    return Semantics(
      label: currency,
      value: date != null && number != null
          ? DateFormat.yMd(locale).format(date)
          : tr(
              context,
              ru: rate.isLoading ? 'Обновляем курс' : 'Курс недоступен',
              zh: rate.isLoading ? '正在更新汇率' : '汇率不可用',
            ),
      child: postLayout
          ? amount
          : ConstrainedBox(
              constraints: BoxConstraints(minHeight: design.bubble ? 39 : 30),
              child: Padding(
                padding: design.bubble
                    ? const EdgeInsets.fromLTRB(15, 3, 8, 6)
                    : const EdgeInsets.fromLTRB(14, 0, 11, 0),
                child: amount,
              ),
            ),
    );
  }
}

class CargoHomeServices extends StatelessWidget {
  const CargoHomeServices({
    super.key,
    required this.onSelfBuyout,
    required this.onTariffs,
    this.wideLayout = false,
  });

  final VoidCallback? onSelfBuyout;
  final VoidCallback onTariffs;
  final bool wideLayout;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final showDetails = design.bubble && !wideLayout;
    Widget tile(
      String title,
      VoidCallback onTap, {
      String? icon,
      String? subtitle,
    }) => Expanded(
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: showDetails ? 68 : 51),
          child: Padding(
            padding: showDetails
                ? const EdgeInsets.symmetric(horizontal: 12, vertical: 9)
                : const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 6,
              children: [
                Row(
                  spacing: 7,
                  children: [
                    if (icon != null)
                      _homeIcon(icon, width: 15, color: design.ink),
                    Expanded(
                      child: Text(
                        title,
                        style: _homeText(
                          design,
                          showDetails ? 14.5 : 14,
                          FontWeight.w800,
                          lineHeight: showDetails ? 18 : 17,
                        ),
                      ),
                    ),
                    if (showDetails)
                      _homeIcon('chevron', width: 6, color: design.ink)
                    else
                      SizedBox(
                        width: 13,
                        height: 13,
                        child: Center(
                          child: _homeIcon(
                            'chevron',
                            width: 4,
                            height: 8,
                            color: design.secondary,
                          ),
                        ),
                      ),
                  ],
                ),
                if (subtitle != null)
                  Text(
                    subtitle,
                    style: _homeText(
                      design,
                      11.5,
                      FontWeight.w600,
                      color: design.secondary,
                      lineHeight: 14,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    return Material(
      color: design.surface,
      shape: RoundedRectangleBorder(
        borderRadius: design.corners(13, wideLayout ? 25.5 : 18),
        side: BorderSide(color: design.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (onSelfBuyout case final openSelfBuyout?) ...[
              tile(
                tr(context, ru: 'Самовыкуп', zh: '自助采购'),
                openSelfBuyout,
                icon: showDetails ? 'selfBuyout' : null,
                subtitle: showDetails
                    ? tr(
                        context,
                        ru: 'Помощь с Alipay и WeChat',
                        zh: '协助使用 Alipay 和微信',
                      )
                    : null,
              ),
              VerticalDivider(
                width: 1,
                color: design.divider,
                indent: 10,
                endIndent: 9,
              ),
            ],
            tile(
              tr(context, ru: 'Тарифы', zh: '运费'),
              onTariffs,
              icon: showDetails ? 'tariffs' : null,
              subtitle: showDetails
                  ? tr(context, ru: 'Цены и калькулятор', zh: '价格与运费计算器')
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}

class CargoHomeUpdate {
  const CargoHomeUpdate({
    required this.icon,
    required this.title,
    required this.detail,
    required this.date,
    required this.buildTrigger,
  });
  final String icon;
  final String title;
  final String detail;
  final DateTime date;
  final Widget Function(Widget Function(VoidCallback) buildRow) buildTrigger;
}

class CargoHomeUpdates extends StatelessWidget {
  const CargoHomeUpdates({
    super.key,
    required this.updates,
    required this.onNotifications,
  });

  final List<CargoHomeUpdate> updates;
  final VoidCallback onNotifications;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final wide = AppLayout.useSideNavigation(context);
      final scale = wide ? (constraints.maxWidth / 408).clamp(.84, 1.0) : 1.0;
      return _buildUpdates(context, wide: wide, scale: scale);
    },
  );

  Widget _buildUpdates(
    BuildContext context, {
    required bool wide,
    required double scale,
  }) {
    final design = CargoDesign(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final mobileBubble = design.bubble && !wide;
    TextStyle type(
      double size,
      FontWeight weight, {
      required double lineHeight,
      Color? color,
    }) => _homeText(
      design,
      size * scale,
      weight,
      lineHeight: lineHeight * scale,
      color: color,
    ).copyWith(letterSpacing: wide ? 0 : null);

    final viewAllStyle = design.outline(
      foreground: design.bubble
          ? null
          : design.palette?.secondaryActionForeground,
      radius: (mobileBubble ? 10 : 11) * scale,
      height: 44 * scale,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          tr(context, ru: 'Последние обновления', zh: '最新动态'),
          style: type(19, FontWeight.w800, lineHeight: 24),
        ),
        SizedBox(height: 11 * scale),
        Stack(
          children: [
            if (updates.length > 1)
              Positioned(
                top: 25 * scale,
                bottom: 25 * scale,
                left: 15 * scale,
                width: scale,
                child: ColoredBox(color: design.border),
              ),
            Column(
              children: [
                for (final (index, update) in updates.indexed) ...[
                  if (index > 0)
                    Divider(
                      indent: 44 * scale,
                      color: design.divider,
                      height: scale,
                    ),
                  update.buildTrigger(
                    (onTap) => InkWell(
                      onTap: onTap,
                      child: ConstrainedBox(
                        constraints: BoxConstraints(minHeight: 53 * scale),
                        child: Padding(
                          padding: EdgeInsets.symmetric(vertical: 6 * scale),
                          child: Row(
                            children: [
                              Container(
                                width: (mobileBubble ? 30 : 29) * scale,
                                height: (mobileBubble ? 30 : 29) * scale,
                                margin: mobileBubble
                                    ? null
                                    : EdgeInsets.only(left: scale),
                                decoration: design.box(
                                  color: design.muted,
                                  radius: 9 * scale,
                                  bubbleRadius: wide
                                      ? (scale < 1 ? 9 * scale : 14.5)
                                      : 15,
                                ),
                                child: Center(
                                  child: _homeIcon(
                                    update.icon,
                                    width: 15 * scale,
                                    color: design.ink,
                                  ),
                                ),
                              ),
                              SizedBox(width: 14 * scale),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      update.title,
                                      style: type(
                                        14.5,
                                        FontWeight.w800,
                                        lineHeight: 18,
                                      ),
                                    ),
                                    SizedBox(height: 3 * scale),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            update.detail,
                                            style: type(
                                              12.5,
                                              FontWeight.w600,
                                              color: design.secondary,
                                              lineHeight: 16,
                                            ),
                                          ),
                                        ),
                                        SizedBox(width: 6 * scale),
                                        Text(
                                          DateFormat(
                                            'd MMM, HH:mm',
                                            locale,
                                          ).format(update.date.toLocal()),
                                          style: type(
                                            11.5,
                                            FontWeight.w600,
                                            color: design.secondary,
                                            lineHeight: 14,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              Padding(
                                padding: EdgeInsets.only(
                                  left: 16 * scale,
                                  right: 5 * scale,
                                ),
                                child: _homeIcon(
                                  'chevron',
                                  width: 6 * scale,
                                  color: design.ink,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
        SizedBox(height: 10 * scale),
        OutlinedButton(
          onPressed: onNotifications,
          style: wide
              ? viewAllStyle.copyWith(
                  textStyle: WidgetStatePropertyAll(
                    type(14, FontWeight.w800, lineHeight: 17),
                  ),
                )
              : viewAllStyle,
          child: Text(tr(context, ru: 'Все уведомления', zh: '所有通知')),
        ),
      ],
    );
  }
}

TextStyle _homeText(
  CargoDesign design,
  double size,
  FontWeight weight, {
  Color? color,
  double? lineHeight,
}) => design
    .text(size, weight, color: color, lineHeight: lineHeight)
    .copyWith(letterSpacing: design.bubble ? null : 0);
