import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/ui/app_skeleton.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/utils/image_compressor.dart';
import '../../../core/utils/locale_text.dart';
import '../data/otcommerce_store_api.dart';

/// Coordinates are fractions of the upright image, independent of screen size.
Rect adjustOtcommercePhotoCrop(
  Rect crop,
  Offset delta, {
  Alignment? corner,
  Size minimum = const Size(.1, .1),
}) {
  if (corner == null) {
    return Rect.fromLTWH(
      (crop.left + delta.dx).clamp(0, 1 - crop.width),
      (crop.top + delta.dy).clamp(0, 1 - crop.height),
      crop.width,
      crop.height,
    );
  }
  final minWidth = math.min(minimum.width, crop.width);
  final minHeight = math.min(minimum.height, crop.height);
  return Rect.fromLTRB(
    corner.x < 0
        ? (crop.left + delta.dx).clamp(0, crop.right - minWidth)
        : crop.left,
    corner.y < 0
        ? (crop.top + delta.dy).clamp(0, crop.bottom - minHeight)
        : crop.top,
    corner.x > 0
        ? (crop.right + delta.dx).clamp(crop.left + minWidth, 1)
        : crop.right,
    corner.y > 0
        ? (crop.bottom + delta.dy).clamp(crop.top + minHeight, 1)
        : crop.bottom,
  );
}

class OtcommercePhotoCropPage extends ConsumerStatefulWidget {
  const OtcommercePhotoCropPage({super.key, required this.source});
  final XFile source;

  @override
  ConsumerState<OtcommercePhotoCropPage> createState() => _PhotoCropState();
}

class _PhotoCropState extends ConsumerState<OtcommercePhotoCropPage> {
  static const _corners = [
    Alignment.topLeft,
    Alignment.topRight,
    Alignment.bottomLeft,
    Alignment.bottomRight,
  ];
  ui.Image? _image;
  Rect _crop = const Rect.fromLTWH(0, 0, 1, 1);
  Alignment? _corner;
  bool _dragging = false, _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _decode();
  }

  Future<void> _decode() async {
    try {
      final bytes = await widget.source.readAsBytes();
      if (!mounted) return;
      if (bytes.isEmpty || bytes.length > 5 * 1024 * 1024) {
        throw const FormatException('photo_size');
      }
      final codec = await ui.instantiateImageCodec(bytes);
      if (!mounted) {
        codec.dispose();
        return;
      }
      final ui.FrameInfo frame;
      try {
        frame = await codec.getNextFrame();
      } finally {
        codec.dispose();
      }
      if (!mounted) {
        frame.image.dispose();
        return;
      }
      setState(() => _image = frame.image);
    } catch (_) {
      if (!mounted) return;
      setState(
        () => _error = tr(
          context,
          ru: 'Не удалось открыть фото. Выберите другой снимок.',
          zh: '无法打开照片，请选择其他照片。',
        ),
      );
    }
  }

  @override
  void dispose() {
    _image?.dispose();
    super.dispose();
  }

  void _start(DragStartDetails details, Size size) {
    if (_saving) return;
    final rect = Rect.fromLTRB(
      _crop.left * size.width,
      _crop.top * size.height,
      _crop.right * size.width,
      _crop.bottom * size.height,
    );
    Alignment? nearest;
    var distance = 32.0;
    for (final corner in _corners) {
      final candidate =
          (corner.withinRect(rect) - details.localPosition).distance;
      if (candidate <= distance) {
        distance = candidate;
        nearest = corner;
      }
    }
    _corner = nearest;
    _dragging = nearest != null || rect.contains(details.localPosition);
  }

  void _update(DragUpdateDetails details, Size size) {
    if (!_dragging || _saving) return;
    setState(
      () => _crop = adjustOtcommercePhotoCrop(
        _crop,
        Offset(details.delta.dx / size.width, details.delta.dy / size.height),
        corner: _corner,
        minimum: Size(
          math.min(64 / size.width, 1),
          math.min(64 / size.height, 1),
        ),
      ),
    );
  }

  void _resizeAccessible(double amount) {
    if (_saving) return;
    final next = _crop
        .inflate(amount)
        .intersect(const Rect.fromLTWH(0, 0, 1, 1));
    if (next.width >= .1 && next.height >= .1) setState(() => _crop = next);
  }

  void _moveAccessible(Offset delta) {
    if (!_saving) {
      setState(() => _crop = adjustOtcommercePhotoCrop(_crop, delta));
    }
  }

  Future<void> _confirm() async {
    final image = _image;
    if (image == null || _saving) return;
    final identity = ref.read(otcommerceIdentityProvider);
    setState(() {
      _saving = true;
      _error = null;
    });
    ui.Image? output;
    ui.Picture? picture;
    try {
      final source = Rect.fromLTRB(
        (_crop.left * image.width).floorToDouble(),
        (_crop.top * image.height).floorToDouble(),
        (_crop.right * image.width).ceilToDouble().clamp(
          1,
          image.width.toDouble(),
        ),
        (_crop.bottom * image.height).ceilToDouble().clamp(
          1,
          image.height.toDouble(),
        ),
      );
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      final destination = Rect.fromLTWH(0, 0, source.width, source.height);
      canvas.drawRect(destination, Paint()..color = Colors.white);
      canvas.drawImageRect(
        image,
        source,
        destination,
        Paint()..filterQuality = FilterQuality.high,
      );
      picture = recorder.endRecording();
      output = await picture.toImage(
        source.width.toInt(),
        source.height.toInt(),
      );
      if (!mounted) return;
      final data = await output.toByteData(format: ui.ImageByteFormat.png);
      if (!mounted) return;
      if (data == null) throw const FormatException('photo_encode');
      final prepared = await ImageCompressor.compressForUpload(
        data.buffer.asUint8List(),
        sourceName: 'crop.png',
        maxSide: 2048,
        quality: 90,
        preferredFormat: CompressFormat.jpeg,
        forceTranscode: true,
      );
      if (!mounted) return;
      if (identity != ref.read(otcommerceIdentityProvider) ||
          ModalRoute.of(context)?.isCurrent != true) {
        return;
      }
      if (prepared.bytes.length > 5 * 1024 * 1024) {
        throw const FormatException('photo_size');
      }
      Navigator.pop(
        context,
        XFile.fromData(
          prepared.bytes,
          name: 'photo-crop.${prepared.extension}',
          path: 'photo-crop.${prepared.extension}',
          mimeType: prepared.mimeType,
        ),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = tr(
          context,
          ru: 'Не удалось подготовить фото. Попробуйте ещё раз.',
          zh: '照片处理失败，请重试。',
        );
      });
    } finally {
      output?.dispose();
      picture?.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(otcommerceIdentityProvider, (previous, next) {
      if (previous != next &&
          mounted &&
          ModalRoute.of(context)?.isCurrent == true) {
        Navigator.pop(context);
      }
    });
    final image = _image;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: const Color(0xFF1A1917),
        appBar: AppBar(
          backgroundColor: const Color(0xFF1A1917),
          foregroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          leading: IconButton(
            tooltip: tr(context, ru: 'Отмена', zh: '取消'),
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.arrow_back_rounded),
          ),
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                tr(context, ru: 'Выберите товар', zh: '选择商品'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                tr(context, ru: 'Поиск по фото', zh: '以图搜图'),
                style: const TextStyle(color: Colors.white70, fontSize: 13),
              ),
            ],
          ),
        ),
        body: SafeArea(
          top: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 672),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
                child: Column(
                  children: [
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: image == null
                            ? Center(
                                child: _error == null
                                    ? const AspectRatio(
                                        aspectRatio: 1,
                                        child: Opacity(
                                          opacity: .25,
                                          child: AppSkeleton(
                                            kind: SkeletonKind.bar,
                                            framed: false,
                                          ),
                                        ),
                                      )
                                    : const Icon(
                                        Icons.broken_image_outlined,
                                        color: Colors.white54,
                                        size: 48,
                                      ),
                              )
                            : LayoutBuilder(
                                builder: (context, constraints) {
                                  final fitted = applyBoxFit(
                                    BoxFit.contain,
                                    Size(
                                      image.width.toDouble(),
                                      image.height.toDouble(),
                                    ),
                                    constraints.biggest,
                                  ).destination;
                                  return Center(
                                    child: SizedBox(
                                      width: fitted.width,
                                      height: fitted.height,
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(12),
                                        child: Semantics(
                                          label: tr(
                                            context,
                                            ru: 'Область поиска. Перемещайте рамку и её углы.',
                                            zh: '搜索区域。拖动边框及四角调整。',
                                          ),
                                          onIncrease: () =>
                                              _resizeAccessible(.05),
                                          onDecrease: () =>
                                              _resizeAccessible(-.05),
                                          customSemanticsActions: {
                                            CustomSemanticsAction(
                                              label: tr(
                                                context,
                                                ru: 'Сдвинуть влево',
                                                zh: '向左移动',
                                              ),
                                            ): () => _moveAccessible(
                                              const Offset(-.05, 0),
                                            ),
                                            CustomSemanticsAction(
                                              label: tr(
                                                context,
                                                ru: 'Сдвинуть вправо',
                                                zh: '向右移动',
                                              ),
                                            ): () => _moveAccessible(
                                              const Offset(.05, 0),
                                            ),
                                            CustomSemanticsAction(
                                              label: tr(
                                                context,
                                                ru: 'Сдвинуть вверх',
                                                zh: '向上移动',
                                              ),
                                            ): () => _moveAccessible(
                                              const Offset(0, -.05),
                                            ),
                                            CustomSemanticsAction(
                                              label: tr(
                                                context,
                                                ru: 'Сдвинуть вниз',
                                                zh: '向下移动',
                                              ),
                                            ): () => _moveAccessible(
                                              const Offset(0, .05),
                                            ),
                                          },
                                          child: GestureDetector(
                                            key: const ValueKey(
                                              'photo-crop-area',
                                            ),
                                            behavior: HitTestBehavior.opaque,
                                            onPanStart: (d) =>
                                                _start(d, fitted),
                                            onPanUpdate: (d) =>
                                                _update(d, fitted),
                                            onPanEnd: (_) => _dragging = false,
                                            onPanCancel: () =>
                                                _dragging = false,
                                            child: Stack(
                                              fit: StackFit.expand,
                                              children: [
                                                RawImage(
                                                  image: image,
                                                  fit: BoxFit.fill,
                                                ),
                                                CustomPaint(
                                                  painter: _CropFramePainter(
                                                    _crop,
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
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text(
                        tr(
                          context,
                          ru: 'Оставьте в рамке только нужный предмет',
                          zh: '将需要的商品放在框内',
                        ),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 13,
                        ),
                      ),
                    ),
                    if (_error != null)
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 8,
                        ),
                        child: Text(
                          _error!,
                          style: const TextStyle(color: Colors.white),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 5),
                      child: SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          key: const ValueKey('photo-crop-confirm'),
                          onPressed: image == null || _saving ? null : _confirm,
                          style: CargoDesign(context).filled(height: 44),
                          child: _saving
                              ? const SizedBox.square(
                                  dimension: 22,
                                  child: CircularProgressIndicator(
                                    color: Colors.white,
                                    strokeWidth: 2,
                                  ),
                                )
                              : Text(
                                  tr(context, ru: 'Найти товары', zh: '搜索商品'),
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: image == null || _saving
                          ? null
                          : () => setState(
                              () => _crop = const Rect.fromLTWH(0, 0, 1, 1),
                            ),
                      child: Text(
                        tr(context, ru: 'Всё фото', zh: '整张照片'),
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CropFramePainter extends CustomPainter {
  const _CropFramePainter(this.crop);
  final Rect crop;
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTRB(
      crop.left * size.width,
      crop.top * size.height,
      crop.right * size.width,
      crop.bottom * size.height,
    );
    final shade = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addRect(rect);
    canvas.drawPath(
      shade,
      Paint()..color = Colors.black.withValues(alpha: .60),
    );
    canvas.drawRect(
      rect.deflate(.5),
      Paint()
        ..color = Colors.white70
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
    final paint = Paint()
      ..color = Colors.white
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    const length = 22.0;
    for (final corner in [
      Alignment.topLeft,
      Alignment.topRight,
      Alignment.bottomLeft,
      Alignment.bottomRight,
    ]) {
      final point = corner.withinRect(rect.deflate(2));
      canvas.drawLine(point, point + Offset(-corner.x * length, 0), paint);
      canvas.drawLine(point, point + Offset(0, -corner.y * length), paint);
    }
  }

  @override
  bool shouldRepaint(_CropFramePainter oldDelegate) => oldDelegate.crop != crop;
}
