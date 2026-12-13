import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_skeleton.dart';

Widget _page(Widget child, {bool reduced = false, String language = 'ru'}) =>
    Localizations(
      locale: Locale(language),
      delegates: const [DefaultWidgetsLocalizations.delegate],
      child: MediaQuery(
        data: MediaQueryData(
          size: const Size(1440, 900),
          disableAnimations: reduced,
        ),
        child: Align(alignment: Alignment.topLeft, child: child),
      ),
    );

void main() {
  testWidgets('skeleton respects local width, locale and reduced motion', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1440, 900);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    for (final width in [320.0, 768.0, 1440.0]) {
      for (final kind in SkeletonKind.values) {
        await tester.pumpWidget(
          _page(
            SizedBox(
              width: width,
              child: AppSkeleton(kind: kind),
            ),
            reduced: true,
            language: 'zh',
          ),
        );
        expect(tester.getSize(find.byType(AppSkeleton)).width, width);
        expect(find.bySemanticsLabel('加载中'), findsOneWidget);
        expect(tester.binding.transientCallbackCount, 0);
        expect(tester.takeException(), isNull);
      }
    }
    await tester.pumpWidget(_page(const AppSkeleton(), reduced: true));
    expect(find.bySemanticsLabel('Загрузка'), findsOneWidget);
  });

  testWidgets(
    'skeleton stops repainting on a slow response or disabled motion',
    (tester) async {
      const child = AppSkeleton(kind: SkeletonKind.chat);
      await tester.pumpWidget(_page(child));
      expect(tester.binding.transientCallbackCount, greaterThan(0));
      await tester.pumpWidget(_page(child, reduced: true));
      expect(tester.binding.transientCallbackCount, 0);
      await tester.pumpWidget(_page(child));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 3100));
      expect(tester.binding.transientCallbackCount, 0);
      expect(find.byType(AppSkeleton), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      expect(tester.takeException(), isNull);
    },
  );
}
