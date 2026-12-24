import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../../core/ui/freight/freight_scene.dart';
import '../../core/utils/locale_text.dart';
import 'game/warehouse_art.dart';

/// A short, interruptible shot of the same night port as the Cargo → Post
/// transition. Nothing here controls navigation or waits for the shot to end.
class WarehouseArrival extends StatefulWidget {
  const WarehouseArrival({super.key});

  static const atlas = AssetImage('assets/korobysh/window.webp');

  @override
  State<WarehouseArrival> createState() => _WarehouseArrivalState();
}

class _WarehouseArrivalState extends State<WarehouseArrival>
    with SingleTickerProviderStateMixin {
  late final _time = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2800),
  );
  // Stay in the full-frame part of the mode transition, before its exit wipe.
  late final _drive = _time.drive(
    Tween(
      begin: FreightScene.coveredAt,
      end: .61,
    ).chain(CurveTween(curve: Curves.easeOutCubic)),
  );
  FreightScene? _road;
  String? _title;
  ImageStream? _stream;
  ImageInfo? _atlas;
  late final _listener = ImageStreamListener(
    (image, synchronous) {
      _atlas?.dispose();
      _atlas = image;
      if (!synchronous) setState(() {});
    },
    // The HUD portrait is also the fallback on a poor connection.
    onError: (Object error, StackTrace? trace) {
      debugPrint('Warehouse arrival: ${error.runtimeType}');
    },
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final title = tr(context, ru: 'КОРОБЫШ', zh: '小龙');
    if (_title != title) {
      _title = title;
      _road?.dispose();
      _road = FreightScene(progress: _drive, toPost: true, title: title);
    }
    if (MediaQuery.disableAnimationsOf(context)) {
      _time.value = 1;
    } else if (!_time.isAnimating && !_time.isCompleted) {
      _time.forward();
    }
    final stream = WarehouseArrival.atlas.resolve(
      createLocalImageConfiguration(context),
    );
    if (stream.key != _stream?.key) {
      _stream?.removeListener(_listener);
      _stream = stream..addListener(_listener);
    }
  }

  @override
  void dispose() {
    _stream?.removeListener(_listener);
    _atlas?.dispose();
    _road?.dispose();
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: LayoutBuilder(
      builder: (context, box) {
        final top = MediaQuery.paddingOf(context).top + 62;
        final maxDiameter = math.max(0.0, box.maxHeight * .49 - top);
        final diameter = math.min(
          math.min(box.maxWidth * .58, box.maxHeight * .30),
          maxDiameter * .92,
        );
        final center = math.max(box.maxHeight * .335, top + diameter * .54);
        return Stack(
          fit: StackFit.expand,
          children: [
            CustomPaint(key: const ValueKey('arrival-road'), painter: _road),
            if (diameter > 0)
              Center(
                child: Transform.translate(
                  offset: Offset(0, center - box.maxHeight * .5),
                  child: SizedBox.square(
                    dimension: diameter,
                    child: CustomPaint(
                      key: const ValueKey('arrival-dragon'),
                      painter: _Pilot(_time, _atlas?.image),
                      child: _atlas == null
                          ? Center(
                              child: WarehouseArt.hud(1, width: diameter * .78),
                            )
                          : null,
                    ),
                  ),
                ),
              ),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0x00070d19),
                    Color(0xef070d19),
                    Color(0xff070d19),
                  ],
                  stops: [.86, .92, 1],
                ),
              ),
            ),
            Align(
              alignment: const Alignment(0, .935),
              child: Semantics(
                liveRegion: true,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Text(
                      tr(context, ru: 'Открываем ворота…', zh: '正在打开仓库大门…'),
                      style: const TextStyle(
                        color: Color(0xffd9fff1),
                        fontWeight: FontWeight.w800,
                        fontSize: 18,
                        height: 1.15,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    ),
  );
}

/// Nine views of the actual 3D character rendered for the cabinet window.
class _Pilot extends CustomPainter {
  _Pilot(this.time, this.atlas) : super(repaint: time);

  final Animation<double> time;
  final ui.Image? atlas;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final t = time.value;
    final lift = Curves.easeOutBack.transform((t * 4).clamp(0.0, 1.0));
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(size.width / 200 * (.90 + lift * .10));
    const disc = Rect.fromLTRB(-95, -95, 95, 95);
    final paint = Paint();
    canvas.drawCircle(
      Offset.zero,
      95,
      paint
        ..shader = const RadialGradient(
          colors: [Color(0xff48cec1), Color(0xff126b72), Color(0xff0b3642)],
          stops: [.0, .76, 1],
        ).createShader(disc),
    );
    paint.shader = null;
    canvas.drawCircle(
      Offset.zero,
      95,
      paint
        ..color = const Color(0xff96f4d8)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    canvas.drawCircle(
      Offset.zero,
      102,
      paint
        ..color = const Color(0x70bcffea)
        ..strokeWidth = 1,
    );
    final angle = 2 * math.pi * Curves.easeOut.transform(t);
    for (var i = 0; i < 3; i++) {
      canvas.drawArc(
        disc.inflate(7),
        angle + i * math.pi * 2 / 3,
        .56,
        false,
        paint
          ..color = warehouseGold
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 4,
      );
    }
    final sprite = atlas;
    if (sprite != null) {
      canvas.save();
      canvas.clipPath(Path()..addOval(disc));
      final pose = 4 + 4 * (1 - t) * math.cos(2 * math.pi * (1.5 * t + .5));
      final target = Rect.fromCenter(
        center: Offset(0, 8 + 34 * (1 - lift) + 2 * math.sin(t * math.pi * 5)),
        width: 216,
        height: 192,
      );
      final brush = Paint()..filterQuality = FilterQuality.medium;
      void drawPose(int index, double opacity) {
        brush.color = const Color(0xffffffff).withValues(alpha: opacity);
        canvas.drawImageRect(
          sprite,
          Rect.fromLTWH(
            index % 4 * 320.0 + 1,
            321 + index ~/ 4 * 284.0,
            318,
            282,
          ),
          target,
          brush,
        );
      }

      final blend = pose % 1;
      if (blend < .02 || blend > .98) {
        drawPose(pose.round(), 1);
      } else {
        canvas.saveLayer(disc, Paint());
        drawPose(pose.floor(), 1 - blend);
        brush.blendMode = BlendMode.plus;
        drawPose(pose.ceil(), blend);
        canvas.restore();
      }
      canvas.restore();
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Pilot oldDelegate) =>
      oldDelegate.time != time || oldDelegate.atlas != atlas;
}
