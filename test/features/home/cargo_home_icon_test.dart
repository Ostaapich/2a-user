import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogisticcabineuser/src/core/ui/cargo_design.dart';
import 'package:twoalogisticcabineuser/src/features/home/presentation/cargo_home_widgets.dart';

void main() {
  testWidgets(
    'only the home chevron opts into raster rendering on native Android',
    (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                CargoHomeIdentity(name: 'Анна', onProfile: () => taps++),
                const CargoIcon('chevron', width: 6.32, height: 10.69),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final icons = find.byType(CargoIcon);
      expect(icons, findsNWidgets(2));
      SvgPicture svg(Finder icon) => tester.widget<SvgPicture>(
        find.descendant(of: icon, matching: find.byType(SvgPicture)),
      );
      final home = svg(icons.first);
      final other = svg(icons.last);
      final android =
          !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
      expect(home.renderingStrategy.name, android ? 'raster' : 'picture');
      expect(other.renderingStrategy.name, 'picture');
      expect(tester.getSize(icons.first), tester.getSize(icons.last));
      await tester.tap(icons.first);
      await tester.pumpAndSettle();
      expect(taps, 1);
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.android,
      TargetPlatform.iOS,
    }),
  );
}
