import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:go_router/go_router.dart';

import '../../../core/ui/cargo_design.dart';
import '../../../core/utils/locale_text.dart';
import '../../korobysh/warehouse_entry.dart';
import 'korobysh_tilt_io.dart'
    if (dart.library.js_interop) 'korobysh_tilt_web.dart';

/// A view through the warehouse hatch. Only the small texture is needed until
/// the user actually opens WarehouseEntry and loads the deferred game.
class KorobyshWindow extends StatefulWidget {
  const KorobyshWindow({
    super.key,
    this.active = true,
    this.watchTilt = watchKorobyshTilt,
  });

  static const atlas = AssetImage('assets/korobysh/window.webp');
  final bool active;
  final Stream<Offset> Function() watchTilt;

  static double heightFor(double width) =>
      (width * .33).clamp(110, 148).roundToDouble();

  @override
  State<KorobyshWindow> createState() => _KorobyshWindowState();
}

class _KorobyshWindowState extends State<KorobyshWindow>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  final _view = ValueNotifier(Offset.zero);
  late final Ticker _ticker = createTicker(_tick);
  StreamSubscription<Offset>? _tilt;
  Offset _target = Offset.zero;
  Offset _sensor = Offset.zero;
  Duration _lastFrame = Duration.zero;
  ScrollPosition? _scroll;
  bool _inView = false;
  bool _checkPending = false;
  bool _motion = false;
  bool _pointing = false;
  bool _opening = false;
  bool _entered = false;
  bool _enabled = false;
  bool _resumed =
      WidgetsBinding.instance.lifecycleState == null ||
      WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scroll = Scrollable.maybeOf(context)?.position;
    if (_scroll != scroll) {
      _scroll?.removeListener(_checkVisibility);
      _scroll = scroll?..addListener(_checkVisibility);
    }
    _motion =
        !MediaQuery.disableAnimationsOf(context) &&
        TickerMode.valuesOf(context).enabled &&
        ModalRoute.isCurrentOf(context) != false;
    _checkVisibility();
    _sync();
  }

  @override
  void didUpdateWidget(KorobyshWindow oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _resumed = state == AppLifecycleState.resumed;
    _sync();
  }

  void _checkVisibility() {
    if (_checkPending) return;
    _checkPending = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkPending = false;
      if (!mounted) return;
      final box = context.findRenderObject() as RenderBox?;
      if (box == null || !box.attached || !box.hasSize) return;
      final viewport = RenderAbstractViewport.maybeOf(box);
      _inView =
          viewport == null ||
          viewport.paintBounds.overlaps(
            box.localToGlobal(Offset.zero, ancestor: viewport) & box.size,
          );
      _sync();
    });
  }

  void _sync() {
    final active = _motion && _resumed && _inView && widget.active && !_opening;
    if (_enabled == active) return;
    _enabled = active;
    if (!active) {
      unawaited(_tilt?.cancel());
      _tilt = null;
      _ticker.stop();
      _pointing = false;
      _sensor = _target = _view.value = Offset.zero;
      return;
    }
    if (!_entered) {
      _entered = true;
      _view.value = const Offset(-.78, .55);
      _look(Offset.zero);
    }
    _tilt = widget.watchTilt().listen(
      (value) {
        _sensor = value;
        if (!_pointing) _look(value);
      },
      onError: (Object _) {
        // Browsers and devices without motion access still support drag and tap.
        _sensor = Offset.zero;
        if (!_pointing) _look(_sensor);
      },
      cancelOnError: true,
    );
  }

  void _look(Offset target) {
    if (!_enabled) return;
    _target = target;
    if (!_ticker.isActive && (_view.value - target).distanceSquared > .00001) {
      _lastFrame = Duration.zero;
      _ticker.start();
    }
  }

  void _tick(Duration elapsed) {
    final dt = (elapsed - _lastFrame).inMicroseconds / 1000000;
    _lastFrame = elapsed;
    if ((_target - _view.value).distanceSquared <= .00001) {
      _view.value = _target;
      _ticker.stop();
      return;
    }
    _view.value = Offset.lerp(_view.value, _target, 1 - math.exp(-dt * 13))!;
  }

  void _point(Offset position, Size size) {
    if (!_enabled) return;
    _pointing = true;
    _look(
      Offset(
        (2 * position.dx / size.width - 1).clamp(-1, 1),
        (2 * position.dy / size.height - 1).clamp(-1, 1),
      ),
    );
  }

  void _release() {
    _pointing = false;
    _look(_sensor);
  }

  Future<void> _open() async {
    if (_opening) return;
    _opening = true;
    _sync();
    try {
      await context.push<void>(WarehouseEntry.path);
    } finally {
      if (mounted) {
        _opening = false;
        _sync();
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _scroll?.removeListener(_checkVisibility);
    unawaited(_tilt?.cancel());
    _ticker.dispose();
    _view.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final title = tr(context, ru: 'Коробыш', zh: '小龙');
    final play = tr(context, ru: 'Играть', zh: '开始游戏');
    final corners = design.corners(14, 28);
    return Semantics(
      button: true,
      label: tr(context, ru: 'Играть с Коробышем', zh: '和小龙一起玩'),
      onTap: _open,
      excludeSemantics: true,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final w = constraints.maxWidth;
          final size = Size(w, KorobyshWindow.heightFor(w));
          final inset = (w * .05).clamp(16.0, 32.0);
          final big = w >= 520;
          return MouseRegion(
            cursor: SystemMouseCursors.click,
            onHover: (e) => _point(e.localPosition, size),
            onExit: (_) => _release(),
            child: GestureDetector(
              excludeFromSemantics: true,
              onHorizontalDragUpdate: (d) => _point(d.localPosition, size),
              onHorizontalDragEnd: (_) => _release(),
              onHorizontalDragCancel: _release,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: corners,
                  boxShadow: design.cardShadows,
                ),
                child: ClipRRect(
                  borderRadius: corners,
                  child: SizedBox.fromSize(
                    size: size,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        RepaintBoundary(
                          child: _Scene(view: _view, corners: corners),
                        ),
                        Positioned(
                          left: inset,
                          top: 10,
                          bottom: 10,
                          width: w * .44,
                          child: FittedBox(
                            alignment: Alignment.centerLeft,
                            fit: BoxFit.scaleDown,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              spacing: big ? 12 : 8,
                              children: [
                                Text(
                                  title,
                                  maxLines: 1,
                                  style: design.text(
                                    big ? 31 : 25,
                                    FontWeight.w900,
                                    color: Colors.white,
                                    lineHeight: big ? 34 : 28,
                                  ),
                                ),
                                DecoratedBox(
                                  decoration: BoxDecoration(
                                    gradient: const LinearGradient(
                                      begin: Alignment.topCenter,
                                      end: Alignment.bottomCenter,
                                      colors: [
                                        Color(0xffffe5a1),
                                        Color(0xffffbf52),
                                      ],
                                    ),
                                    borderRadius: design.corners(10, 24),
                                    boxShadow: const [
                                      BoxShadow(
                                        color: Color(0xffab631f),
                                        offset: Offset(0, 2),
                                      ),
                                    ],
                                  ),
                                  child: Padding(
                                    padding: EdgeInsets.fromLTRB(
                                      big ? 15 : 12,
                                      7,
                                      big ? 19 : 15,
                                      7,
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      spacing: 5,
                                      children: [
                                        const Icon(
                                          Icons.play_arrow_rounded,
                                          color: Color(0xff103e38),
                                          size: 20,
                                        ),
                                        Text(
                                          play,
                                          style: design.text(
                                            big ? 16 : 15,
                                            FontWeight.w800,
                                            color: const Color(0xff103e38),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        Material(
                          type: MaterialType.transparency,
                          child: InkWell(
                            onTap: _open,
                            borderRadius: corners,
                            focusColor: Colors.white24,
                            hoverColor: Colors.transparent,
                          ),
                        ),
                      ],
                    ),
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

class _Scene extends StatefulWidget {
  const _Scene({required this.view, required this.corners});
  final ValueNotifier<Offset> view;
  final BorderRadius corners;

  @override
  State<_Scene> createState() => _SceneState();
}

class _SceneState extends State<_Scene> {
  ImageStream? _stream;
  ImageInfo? _image;
  late final _listener = ImageStreamListener(
    (image, sync) {
      _image?.dispose();
      if (sync) {
        _image = image;
      } else {
        setState(() => _image = image);
      }
    },
    onError: (Object error, StackTrace? trace) {
      // Keep the button usable even if this web asset has failed to download.
      debugPrint('Korobysh window: ${error.runtimeType}');
    },
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final stream = KorobyshWindow.atlas.resolve(
      createLocalImageConfiguration(context),
    );
    if (_stream?.key == stream.key) return;
    _stream?.removeListener(_listener);
    _stream = stream..addListener(_listener);
  }

  @override
  void dispose() {
    _stream?.removeListener(_listener);
    _image?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _WindowPainter(widget.view, widget.corners, _image?.image),
  );
}

class _WindowPainter extends CustomPainter {
  _WindowPainter(this.view, this.corners, this.atlas) : super(repaint: view);

  final ValueNotifier<Offset> view;
  final BorderRadius corners;
  final ui.Image? atlas;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final w = size.width, h = size.height;
    final x = view.value.dx, y = view.value.dy;
    final center = w * .72;
    final texture = atlas;
    final paint = Paint()..filterQuality = FilterQuality.low;
    canvas.drawRect(rect, Paint()..color = const Color(0xff153e40));

    // Shift the range of the view in depth, leaving the frame and lettering fixed.
    if (texture != null) {
      final width = math.max(5.1 * h, 1.57 * w);
      final height = width / 4;
      final aisle = Rect.fromCenter(
        center: Offset(center + 23 * x, h * .5 + 10 * y),
        width: width,
        height: height,
      );
      canvas.drawImageRect(
        texture,
        const Rect.fromLTWH(1, 1, 1278, 318),
        aisle,
        paint,
      );
      canvas.drawRect(rect, Paint()..color = const Color(0x61063840));
      final hero = Rect.fromCenter(
        center: Offset(center + 10 * x, h * .516 + 4 * y),
        width: h * 1.18,
        height: h * 1.056,
      );
      final frame = 4 + 4 * x;
      void drawPose(int i, double opacity) {
        paint.color = Colors.white.withValues(alpha: opacity);
        canvas.drawImageRect(
          texture,
          Rect.fromLTWH(
            (i % 4) * 320.0 + 1,
            320 + (i ~/ 4) * 284.0 + 1,
            318,
            282,
          ),
          hero,
          paint,
        );
      }

      final blend = frame % 1;
      if (blend < .015 || blend > .985) {
        drawPose(frame.round(), 1);
      } else {
        // Cross-fade premultiplied colors without leaving a second silhouette.
        canvas.saveLayer(hero, Paint());
        drawPose(frame.floor(), 1 - blend);
        paint.blendMode = BlendMode.plus;
        drawPose(frame.ceil(), blend);
        canvas.restore();
        paint.blendMode = BlendMode.srcOver;
      }
      paint.color = Colors.white;
      final spread = math.min(w * .72, h * 3.4);
      final parcelHeight = spread / 3;
      canvas.drawImageRect(
        texture,
        const Rect.fromLTWH(321, 889, 958, 318),
        Rect.fromCenter(
          center: Offset(center - 5 * x, h * 1.06 - parcelHeight / 2 - 3 * y),
          width: spread,
          height: parcelHeight,
        ),
        paint,
      );
    }
    final bg = Paint()
      ..shader = const LinearGradient(
        colors: [
          Color(0xff0b3435),
          Color(0xf60c3839),
          Color(0xbe124040),
          Color(0x00103c40),
        ],
        stops: [0, .23, .38, .565],
      ).createShader(rect);
    canvas.drawRect(rect, bg);
    // A reflection slides on the glass in the opposite direction.
    final glint = w * .49 - 16 * x;
    canvas.drawRect(
      rect,
      Paint()
        ..shader =
            LinearGradient(
              begin: Alignment(-.12, -1),
              end: Alignment(.12, 1),
              colors: const [
                Color(0x00ffffff),
                Color(0x24ffffff),
                Color(0x09ffffff),
                Color(0x00ffffff),
              ],
              stops: const [0, .44, .46, 1],
            ).createShader(
              Rect.fromCenter(
                center: Offset(glint, h / 2),
                width: h * 2,
                height: h * .14,
              ),
            ),
    );
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: [0, .1, .88, 1],
          colors: [
            Color(0x5900171f),
            Color(0x0000171f),
            Color(0x0000171f),
            Color(0x6b00171f),
          ],
        ).createShader(rect),
    );
    final lip = corners.toRRect(rect).deflate(1.5);
    canvas.drawRRect(
      lip,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = const Color(0x99091e24),
    );
    canvas.drawRRect(
      lip.deflate(1.8),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = .9
        ..color = const Color(0x60e4fff6),
    );
  }

  @override
  bool shouldRepaint(_WindowPainter old) =>
      old.atlas != atlas || old.corners != corners || old.view != view;
}
