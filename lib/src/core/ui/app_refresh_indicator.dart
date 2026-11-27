import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../logging/client_log_service.dart';
import '../utils/locale_text.dart';
import 'agent_palette.dart';
import 'cargo_design.dart';

/// Positions the refresh badge below the floating header of the page.
class AppRefreshViewport extends InheritedWidget {
  const AppRefreshViewport({
    super.key,
    required this.top,
    this.contentGap = 57,
    required super.child,
  });

  final double top;
  final double contentGap;

  @override
  bool updateShouldNotify(AppRefreshViewport oldWidget) =>
      top != oldWidget.top || contentGap != oldWidget.contentGap;
}

class AppRefreshIndicator extends StatefulWidget {
  const AppRefreshIndicator({
    super.key,
    required this.onRefresh,
    required this.child,
    this.top,
    this.isRefreshSuccessful,
  });

  final RefreshCallback onRefresh;
  final Widget child;

  /// Use this when a local header is painted over the scroll view.
  final double? top;

  /// A screen may handle a failed request internally and still complete its future.
  final bool Function()? isRefreshSuccessful;

  @override
  State<AppRefreshIndicator> createState() => _AppRefreshIndicatorState();
}

enum _RefreshPhase { dragging, armed, refreshing, complete }

class _AppRefreshIndicatorState extends State<AppRefreshIndicator> {
  _RefreshPhase? _phase;
  double _dragDistance = 0;
  double _progress = 0;
  double _nativeOverscroll = 0;

  void _setPhase(_RefreshPhase? phase) {
    if (_phase == phase) return;
    setState(() {
      _phase = phase;
      if (phase == _RefreshPhase.dragging || phase == null) {
        _dragDistance = 0;
        _progress = 0;
        _nativeOverscroll = 0;
      }
    });
  }

  void _onStatusChange(RefreshIndicatorStatus? status) {
    _setPhase(switch (status) {
      RefreshIndicatorStatus.drag => _RefreshPhase.dragging,
      RefreshIndicatorStatus.armed => _RefreshPhase.armed,
      RefreshIndicatorStatus.snap ||
      RefreshIndicatorStatus.refresh => _RefreshPhase.refreshing,
      RefreshIndicatorStatus.canceled ||
      RefreshIndicatorStatus.done ||
      null => null,
    });
  }

  bool _onScroll(ScrollNotification notification) {
    final phase = _phase;
    if (phase == null || notification.depth != 0) return false;
    final metrics = notification.metrics;
    final direction = metrics.axisDirection;
    if (direction == AxisDirection.left || direction == AxisDirection.right) {
      return false;
    }

    final down = direction == AxisDirection.down;
    final overscroll = math.max(
      0.0,
      down
          ? metrics.minScrollExtent - metrics.pixels
          : metrics.pixels - metrics.maxScrollExtent,
    );
    var dragDistance = _dragDistance;
    if (phase == _RefreshPhase.dragging) {
      final delta = switch (notification) {
        ScrollUpdateNotification(dragDetails: _?, scrollDelta: final delta?) =>
          delta,
        OverscrollNotification(dragDetails: _?, overscroll: final delta) =>
          delta,
        _ => 0.0,
      };
      dragDistance = math.max(0.0, dragDistance + (down ? -delta : delta));
    }
    if (_nativeOverscroll != overscroll || dragDistance != _dragDistance) {
      setState(() {
        _nativeOverscroll = overscroll;
        _dragDistance = dragDistance;
        // Flutter arms the gesture after a sixth of the scroll viewport.
        _progress = (6 * dragDistance / math.max(1, metrics.viewportDimension))
            .clamp(0.0, 1.0);
      });
    }
    return false;
  }

  Future<void> _refresh() async {
    final isSuccessful = widget.isRefreshSuccessful;
    try {
      await widget.onRefresh();
      if (!mounted || isSuccessful?.call() == false) return;
      _setPhase(_RefreshPhase.complete);
      await Future<void>.delayed(const Duration(milliseconds: 380));
    } catch (error) {
      ClientLogService.instance.add(
        type: 'pull_to_refresh_error',
        level: 'warning',
        message: 'Не удалось обновить экран свайпом',
        data: {'errorType': error.runtimeType.toString()},
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final scope = context
        .dependOnInheritedWidgetOfExactType<AppRefreshViewport>();
    final top = widget.top ?? scope?.top ?? 6.0;
    final gap = scope?.contentGap ?? 57.0;
    final phase = _phase;
    final visible =
        phase != null && (phase != _RefreshPhase.dragging || _dragDistance > 1);
    final pulling =
        phase == _RefreshPhase.dragging || phase == _RefreshPhase.armed;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final position = switch (phase) {
      _RefreshPhase.dragging => math.max(0.0, top - 12 + 14 * _progress),
      _RefreshPhase.armed => top + 2,
      _RefreshPhase.complete => math.max(0.0, top - 3),
      _ => top,
    };
    final contentShift = switch (phase) {
      _RefreshPhase.dragging => (gap + 5) * (1 - math.pow(1 - _progress, 2.5)),
      _RefreshPhase.armed => gap + 5,
      _RefreshPhase.refreshing => gap,
      _RefreshPhase.complete => gap - 5,
      null => 0.0,
    };

    return ClipRect(
      child: Stack(
        children: [
          TweenAnimationBuilder<double>(
            tween: Tween(end: math.max(0.0, contentShift - _nativeOverscroll)),
            duration: pulling || reduceMotion
                ? Duration.zero
                : const Duration(milliseconds: 150),
            curve: Curves.easeOutCubic,
            builder: (_, inset, child) =>
                Transform.translate(offset: Offset(0, inset), child: child),
            child: NotificationListener<ScrollNotification>(
              onNotification: _onScroll,
              child: RefreshIndicator.noSpinner(
                onRefresh: _refresh,
                onStatusChange: _onStatusChange,
                child: widget.child,
              ),
            ),
          ),
          if (visible)
            Positioned(
              top: position,
              left: 0,
              right: 0,
              child: IgnorePointer(
                child: Align(
                  alignment: Alignment.topCenter,
                  child: _RefreshBadge(phase: phase, progress: _progress),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The loading badge used during a refresh or while the next page arrives.
class AppParcelLoadingIndicator extends StatelessWidget {
  const AppParcelLoadingIndicator({super.key});

  @override
  Widget build(BuildContext context) => _RefreshBadge(
    phase: _RefreshPhase.refreshing,
    progress: 1,
    semanticLabel: tr(context, ru: 'Загружаем ещё', zh: '正在加载更多'),
  );
}

class _RefreshBadge extends StatefulWidget {
  const _RefreshBadge({
    required this.phase,
    required this.progress,
    this.semanticLabel,
  });

  final _RefreshPhase phase;
  final double progress;
  final String? semanticLabel;

  @override
  State<_RefreshBadge> createState() => _RefreshBadgeState();
}

class _RefreshBadgeState extends State<_RefreshBadge>
    with SingleTickerProviderStateMixin {
  late final AnimationController _motion = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1050),
  );

  void _updateMotion() {
    final animate =
        widget.phase == _RefreshPhase.refreshing &&
        !MediaQuery.disableAnimationsOf(context);
    if (animate && !_motion.isAnimating) {
      _motion.repeat();
    } else if (!animate && _motion.isAnimating) {
      _motion.reset();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _updateMotion();
  }

  @override
  void didUpdateWidget(covariant _RefreshBadge oldWidget) {
    super.didUpdateWidget(oldWidget);
    _updateMotion();
  }

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final phase = widget.phase;
    final done = phase == _RefreshPhase.complete;
    final iconLeft = switch (phase) {
      _RefreshPhase.dragging => 11 + 50 * widget.progress,
      _RefreshPhase.armed => 61.0,
      _RefreshPhase.refreshing => 33.0,
      _RefreshPhase.complete => 32.5,
    };
    final label =
        widget.semanticLabel ??
        switch (phase) {
          _RefreshPhase.dragging => tr(
            context,
            ru: 'Потяните для обновления',
            zh: '下拉刷新',
          ),
          _RefreshPhase.armed => tr(
            context,
            ru: 'Отпустите для обновления',
            zh: '松开刷新',
          ),
          _RefreshPhase.refreshing => tr(context, ru: 'Обновляем', zh: '正在刷新'),
          _RefreshPhase.complete => tr(context, ru: 'Готово', zh: '刷新完成'),
        };
    return Semantics(
      label: label,
      liveRegion: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: design.surface,
          border: Border.all(color: design.border),
          borderRadius: BorderRadius.circular(17),
          boxShadow: const [
            BoxShadow(
              color: Color(0x24000000),
              blurRadius: 6,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: SizedBox(
          width: 88,
          height: 46,
          child: Stack(
            children: [
              Positioned(
                left: iconLeft,
                top: 5,
                child: SvgPicture.asset(
                  done
                      ? 'assets/images/refreshComplete.svg'
                      : 'assets/images/refreshParcel.svg',
                  width: done ? 23 : 22,
                  height: 23,
                  colorMapper: _RefreshIconColors(
                    design.dark,
                    design.strongAccent,
                    design.palette,
                  ),
                  excludeFromSemantics: true,
                ),
              ),
              Positioned(
                left: 12,
                top: 32,
                child: CustomPaint(
                  size: const Size(64, 8),
                  painter: _RefreshRoutePainter(
                    phase: phase,
                    progress: widget.progress,
                    motion: _motion,
                    line: design.border,
                    surface: design.surface,
                    ink: design.ink,
                    secondary: design.dark
                        ? const Color(0xFFCEC7BB)
                        : design.secondary,
                    accent: design.accent,
                    strongAccent: design.strongAccent,
                    success: design.dark
                        ? const Color(0xFF9ED8BB)
                        : const Color(0xFF206148),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RefreshIconColors extends ColorMapper {
  const _RefreshIconColors(this.dark, this.tape, this.palette);

  final bool dark;
  final Color tape;
  final AgentPalette? palette;

  @override
  Color substitute(
    String? id,
    String elementName,
    String attributeName,
    Color color,
  ) => switch (color.toARGB32()) {
    0xFFFF5F02 => tape,
    0xFFF5F2EB when palette != null => palette!.inset,
    0xFFE7E4DA when palette != null => palette!.muted,
    0xFF292822 when palette != null => palette!.ink,
    0xFFF5F2EB when dark => const Color(0xFF2D2A25),
    0xFFE7E4DA when dark => const Color(0xFF332F29),
    0xFF292822 when dark => const Color(0xFFF7F3EC),
    0xFFDEF1E5 when dark => const Color(0xFF244638),
    0xFF206148 when dark => const Color(0xFF9ED8BB),
    _ => color,
  };

  @override
  bool operator ==(Object other) =>
      other is _RefreshIconColors &&
      dark == other.dark &&
      tape == other.tape &&
      palette == other.palette;

  @override
  int get hashCode => Object.hash(dark, tape, palette);
}

class _RefreshRoutePainter extends CustomPainter {
  _RefreshRoutePainter({
    required this.phase,
    required this.progress,
    required this.motion,
    required this.line,
    required this.surface,
    required this.ink,
    required this.secondary,
    required this.accent,
    required this.strongAccent,
    required this.success,
  }) : super(repaint: motion);

  final _RefreshPhase phase;
  final double progress;
  final Animation<double> motion;
  final Color line, surface, ink, secondary, accent, strongAccent, success;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    void dash(double left, double width, double height, Color color) {
      if (width <= 0) return;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(left, 4 - height / 2, width, height),
          Radius.circular(height / 2),
        ),
        paint..color = color,
      );
    }

    dash(4, 56, 2, line);
    final refreshing = phase == _RefreshPhase.refreshing;
    final done = phase == _RefreshPhase.complete;
    final armed = phase == _RefreshPhase.armed;
    if (refreshing) {
      for (final (start, width, color) in [
        (5.0, 7.0, ink),
        (16.0, 13.0, accent),
        (33.0, 21.0, strongAccent),
      ]) {
        final offset = (start - 4 + 56 * motion.value) % 56;
        dash(4 + offset, math.min(width, 56 - offset), 2.5, color);
        if (offset + width > 56) dash(4, offset + width - 56, 2.5, color);
      }
    } else {
      dash(4, done || armed ? 56 : 56 * progress, 2.5, done ? success : accent);
    }

    for (final x in [4.0, 60.0]) {
      final reached = !refreshing && (x == 4 || armed);
      final border = done ? success : (reached ? ink : secondary);
      final fill = done ? success : (reached ? accent : surface);
      final center = Offset(x, 4);
      canvas.drawCircle(center, 3, paint..color = border);
      canvas.drawCircle(center, 1.85, paint..color = fill);
    }
  }

  @override
  bool shouldRepaint(_RefreshRoutePainter oldDelegate) =>
      phase != oldDelegate.phase ||
      progress != oldDelegate.progress ||
      line != oldDelegate.line ||
      surface != oldDelegate.surface ||
      ink != oldDelegate.ink ||
      secondary != oldDelegate.secondary ||
      accent != oldDelegate.accent ||
      strongAccent != oldDelegate.strongAccent ||
      success != oldDelegate.success;
}
