import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/utils/locale_text.dart';
import '../data/post_api.dart';

typedef _Office = ({String code, String address, Offset location});

Future<String?> selectPostOfficeOnMap(
  BuildContext context,
  List<PostRecord> rows,
) {
  final offices = <_Office>[];
  for (final row in rows) {
    final place = postRecord(row['location']);
    if (place case {
      'latitude': final num lat,
      'longitude': final num lon,
      'address': final String address,
    }) {
      final code = row['code'];
      if (code is String &&
          lat.isFinite &&
          lon.isFinite &&
          lat.abs() <= 85 &&
          lon.abs() <= 180) {
        offices.add((
          code: code,
          address: address,
          location: _project(lon.toDouble(), lat.toDouble()),
        ));
      }
    }
  }
  if (offices.isEmpty) return Future.value();
  return showDialog<String>(
    context: context,
    builder: (_) => _PickupMap(offices: offices),
  );
}

Offset _project(double longitude, double latitude) {
  final sin = math.sin(latitude * math.pi / 180);
  return Offset(
    (longitude + 180) / 360,
    .5 - math.log((1 + sin) / (1 - sin)) / (4 * math.pi),
  );
}

class _PickupMap extends StatefulWidget {
  const _PickupMap({required this.offices});
  final List<_Office> offices;

  @override
  State<_PickupMap> createState() => _PickupMapState();
}

class _PickupMapState extends State<_PickupMap> {
  static const _tileSize = 256.0;
  static const _template = String.fromEnvironment(
    'POST_MAP_TILES',
    defaultValue: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
  );
  late Offset _center;
  late int _zoom;
  bool _positioned = false;
  _Office? _selected;

  void _fit(BoxConstraints constraints) {
    final points = widget.offices.map((point) => point.location);
    final x = points.map((point) => point.dx);
    final y = points.map((point) => point.dy);
    final left = x.reduce(math.min);
    final right = x.reduce(math.max);
    final top = y.reduce(math.min);
    final bottom = y.reduce(math.max);
    _center = Offset((left + right) / 2, (top + bottom) / 2);
    final scale = math.min(
      (constraints.maxWidth - 40) / math.max(right - left, .00001),
      (constraints.maxHeight - 40) / math.max(bottom - top, .00001),
    );
    _zoom = (math.log(math.max(scale, _tileSize) / _tileSize) / math.ln2)
        .floor()
        .clamp(3, 15);
    _positioned = true;
  }

  @override
  Widget build(BuildContext context) {
    final selected = _selected;
    return AlertDialog(
      scrollable: true,
      title: Text(tr(context, ru: 'Пункты выдачи СДЭК', zh: 'СДЭК 自提点')),
      content: SizedBox(
        width: 560,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: 270,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  if (!_positioned) _fit(constraints);
                  final tiles = 1 << _zoom;
                  final span = tiles * _tileSize;
                  final viewport = Size(
                    constraints.maxWidth,
                    constraints.maxHeight,
                  );
                  final origin =
                      _center * span -
                      Offset(viewport.width / 2, viewport.height / 2);
                  final startX = (origin.dx / _tileSize).floor();
                  final endX = ((origin.dx + viewport.width) / _tileSize)
                      .floor();
                  final startY = math.max(0, (origin.dy / _tileSize).floor());
                  final endY = math.min(
                    tiles - 1,
                    ((origin.dy + viewport.height) / _tileSize).floor(),
                  );
                  final visible = Offset.zero & viewport;
                  return ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: GestureDetector(
                      onPanUpdate: (event) {
                        final next = _center - event.delta / span;
                        setState(
                          () => _center = Offset(
                            next.dx.clamp(0, 1),
                            next.dy.clamp(0, 1),
                          ),
                        );
                      },
                      child: Stack(
                        children: [
                          Positioned.fill(
                            child: ColoredBox(
                              color: Theme.of(
                                context,
                              ).colorScheme.surfaceContainerHighest,
                            ),
                          ),
                          for (var x = startX; x <= endX; x++)
                            for (var y = startY; y <= endY; y++)
                              Positioned(
                                left: x * _tileSize - origin.dx,
                                top: y * _tileSize - origin.dy,
                                width: _tileSize,
                                height: _tileSize,
                                child: _tile(
                                  _template
                                      .replaceAll('{z}', '$_zoom')
                                      .replaceAll('{x}', '${x % tiles}')
                                      .replaceAll('{y}', '$y'),
                                ),
                              ),
                          for (final point in widget.offices)
                            if (point.location * span - origin case final offset
                                when visible.contains(offset))
                              Positioned(
                                left: offset.dx - 22,
                                top: offset.dy - 42,
                                child: IconButton(
                                  tooltip: point.address,
                                  style: IconButton.styleFrom(
                                    foregroundColor:
                                        selected?.code == point.code
                                        ? Colors.deepOrange
                                        : Colors.green.shade800,
                                    backgroundColor: Colors.white,
                                  ),
                                  onPressed: () =>
                                      setState(() => _selected = point),
                                  icon: const Icon(Icons.location_on),
                                ),
                              ),
                          Positioned(
                            right: 6,
                            top: 6,
                            child: Column(
                              children: [
                                IconButton.filledTonal(
                                  onPressed: _zoom >= 18
                                      ? null
                                      : () => setState(() => _zoom++),
                                  icon: const Icon(Icons.add),
                                  tooltip: tr(
                                    context,
                                    ru: 'Приблизить',
                                    zh: '放大',
                                  ),
                                ),
                                IconButton.filledTonal(
                                  onPressed: _zoom <= 3
                                      ? null
                                      : () => setState(() => _zoom--),
                                  icon: const Icon(Icons.remove),
                                  tooltip: tr(
                                    context,
                                    ru: 'Отдалить',
                                    zh: '缩小',
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Positioned(
                            right: 6,
                            bottom: 0,
                            child: TextButton(
                              style: TextButton.styleFrom(
                                backgroundColor: Theme.of(
                                  context,
                                ).colorScheme.surface,
                              ),
                              onPressed: () => launchUrl(
                                Uri.https(
                                  'www.openstreetmap.org',
                                  '/copyright',
                                ),
                                mode: LaunchMode.externalApplication,
                              ),
                              child: const Text('© OpenStreetMap'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 12),
            Text(
              selected?.address ??
                  tr(
                    context,
                    ru: 'Нажмите на пункт выдачи на карте',
                    zh: '点击地图上的自提点',
                  ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(tr(context, ru: 'К списку', zh: '返回列表')),
        ),
        FilledButton(
          onPressed: selected == null
              ? null
              : () => Navigator.pop(context, selected.code),
          child: Text(tr(context, ru: 'Выбрать ПВЗ', zh: '选择自提点')),
        ),
      ],
    );
  }

  Widget _tile(String url) {
    if (kIsWeb) {
      return Image.network(
        url,
        fit: BoxFit.cover,
        webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
        errorBuilder: (_, _, _) => const SizedBox.expand(),
      );
    }
    return CachedNetworkImage(
      imageUrl: url,
      fit: BoxFit.cover,
      httpHeaders: const {'User-Agent': '2A-POST (+https://2a-logistic.ru)'},
      fadeInDuration: Duration.zero,
      errorWidget: (_, _, _) => const SizedBox.expand(),
    );
  }
}
