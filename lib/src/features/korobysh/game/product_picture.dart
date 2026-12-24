import 'package:flutter/widgets.dart';
import 'food.dart';
import 'game_cover.dart';
import 'progress.dart';

/// Shared by the catalog and the purchase dialog. Only one decode for 44 views.
class ProductPicture extends StatelessWidget {
  const ProductPicture({super.key, required this.item});
  final Goods item;
  static const atlas = AssetImage('assets/korobysh/catalog.webp');
  static const backgrounds = [
    Color(0xffd9f1eb),
    Color(0xffffead2),
    Color(0xffe6e7ff),
    Color(0xfffbe1dc),
  ];
  @override
  Widget build(BuildContext context) {
    final i = item.slotIndex;
    if (item.department == Department.games) return GameCover(index: i);
    final cell = switch (item.department) {
      Department.wear => i,
      Department.upgrades => 24 + i,
      Department.design => 34 + i,
      _ => null,
    };
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [const Color(0xfff9faf3), backgrounds[i % 4]],
        ),
      ),
      child: cell == null
          ? Padding(
              padding: const EdgeInsets.all(9),
              child: FoodPicture(item: FoodId.values[i]),
            )
          : LayoutBuilder(
              builder: (_, box) {
                final w = box.maxWidth, h = box.maxHeight;
                return Stack(
                  clipBehavior: Clip.hardEdge,
                  children: [
                    Positioned(
                      left: -w * (cell % 5),
                      top: -h * (cell ~/ 5),
                      width: w * 5,
                      height: h * 9,
                      child: Image(image: atlas, fit: BoxFit.fill),
                    ),
                  ],
                );
              },
            ),
    );
  }
}
