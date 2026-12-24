import 'package:flutter/material.dart';

/// One decoded sheet per family. Painting only a cell keeps each button small.
class WarehouseArt extends StatelessWidget {
  const WarehouseArt.hud(this.index, {super.key, required this.width})
    : _isZone = false;
  const WarehouseArt.zone(this.index, {super.key, required this.width})
    : _isZone = true;

  static const hudSheet = AssetImage('assets/korobysh/hud.webp');
  static const zoneSheet = AssetImage('assets/korobysh/zones.webp');
  final int index;
  final double width;
  final bool _isZone;

  @override
  Widget build(BuildContext context) {
    final columns = _isZone ? 4 : 6;
    final height = _isZone ? width / 1.35 : width;
    return SizedBox(
      width: width,
      height: height,
      child: ClipRect(
        child: OverflowBox(
          alignment: Alignment.topLeft,
          minWidth: width * columns,
          maxWidth: width * columns,
          minHeight: height * (_isZone ? 2 : 1),
          maxHeight: height * (_isZone ? 2 : 1),
          child: Transform.translate(
            offset: Offset(
              -width * (index % columns),
              -height * (index ~/ columns),
            ),
            child: Image(
              image: _isZone ? zoneSheet : hudSheet,
              fit: BoxFit.fill,
              filterQuality: FilterQuality.medium,
              excludeFromSemantics: true,
            ),
          ),
        ),
      ),
    );
  }
}

const warehouseInk = Color(0xff103e38);
const warehouseJade = Color(0xff146755);
const warehouseGold = Color(0xffffc567);
const warehousePaper = Color(0xfff4f8f4);
const warehouseSky = Color(0xffd6e6e2);

Duration warehouseMotion(BuildContext context, [int ms = 210]) =>
    MediaQuery.disableAnimationsOf(context)
    ? Duration.zero
    : Duration(milliseconds: ms);

class DragonRoleArt extends StatelessWidget {
  const DragonRoleArt(this.index, this.width, {super.key});
  final int index;
  final double width;
  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: width,
    child: ClipRect(
      child: OverflowBox(
        alignment: Alignment.centerLeft,
        minWidth: width * 7,
        maxWidth: width * 7,
        child: Transform.translate(
          offset: Offset(-index * width, 0),
          child: Image.asset(
            'assets/korobysh/professions.png',
            width: width * 7,
            height: width,
            excludeFromSemantics: true,
            filterQuality: FilterQuality.medium,
          ),
        ),
      ),
    ),
  );
}
