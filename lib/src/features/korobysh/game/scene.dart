import 'package:flutter/widgets.dart';
import 'zones.dart';
import 'warehouse_art.dart' show warehouseSky;

const background = Color(0xff11191d);
const panel = Color(0xff1c272c);
const ink = Color(0xfff4f1e9);
const muted = Color(0xffb1c2c5);
const brass = Color(0xffffbd70);
const jade = Color(0xff8ce2ca);
const hairline = Color(0x28ffffff);

// Projected locations of the desks in the warehouse render (see studio.py).
// Leave clearance for the dragon and separate touch areas on narrow phones.
const areas = {
  Zone.receiving: Rect.fromLTRB(.238, .515, .426, .746),
  Zone.sorting: Rect.fromLTRB(.328, .354, .472, .575),
  Zone.storage: Rect.fromLTRB(.42, .18, .746, .39),
  Zone.photo: Rect.fromLTRB(.742, .325, .946, .554),
  Zone.packing: Rect.fromLTRB(.655, .54, .862, .735),
  Zone.dispatch: Rect.fromLTRB(.561, .706, .79, .893),
  Zone.returns: Rect.fromLTRB(.453, .664, .568, .805),
};

class StageLight extends CustomPainter {
  const StageLight({this.blendHeader = false});
  final bool? blendHeader;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const RadialGradient(
          radius: .73,
          colors: [Color(0xfffff6e5), Color(0xffd6e6e2)],
        ).createShader(rect),
    );
    final pen = Paint()..color = const Color(0x22315752);
    for (double x = 12; x < size.width; x += 24) {
      for (double y = 12; y < size.height; y += 24) {
        canvas.drawCircle(Offset(x, y), .72, pen);
      }
    }
    if (blendHeader != true) return;
    // Fade the light and dots into the exact sky colour of the safe area.
    final top = Rect.fromLTWH(0, 0, size.width, size.height * .28);
    canvas.drawRect(
      top,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [warehouseSky, Color(0x00d6e6e2)],
        ).createShader(top),
    );
  }

  @override
  bool shouldRepaint(StageLight oldDelegate) =>
      oldDelegate.blendHeader != blendHeader;
}
