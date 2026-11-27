import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogisticcabineuser/src/core/ui/blurred_modal_bottom_sheet.dart';

void main() {
  for (final size in [const Size(320, 640), const Size(393, 852)]) {
    testWidgets('tall mobile sheet leaves extra top space at $size', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.view.viewPadding = const FakeViewPadding(top: 59, bottom: 34);
      tester.view.padding = const FakeViewPadding(top: 59, bottom: 34);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetViewPadding);
      addTearDown(tester.view.resetPadding);
      const surfaceKey = ValueKey('tall-content');
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => showBlurredModalBottomSheet<void>(
                  context: context,
                  isScrollControlled: true,
                  builder: (_) => const SizedBox(key: surfaceKey, height: 2000),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      final content = find.byKey(surfaceKey);
      expect(tester.getTopLeft(content).dy, greaterThanOrEqualTo(59 + 24));
      expect(
        tester.getTopLeft(content).dy,
        greaterThanOrEqualTo(size.height * .08 + 24 - .001),
      );
      expect(tester.getBottomRight(content).dy, closeTo(size.height, 0.01));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'scrolls to the screen edge and keeps the last action reachable',
    (tester) async {
      const systemNavigationInset = 48.0;
      const screenSize = Size(360, 800);
      const surfaceColor = Color(0xFFF1EFE9);

      tester.view.physicalSize = screenSize;
      tester.view.devicePixelRatio = 1;
      tester.view.padding = const FakeViewPadding(
        bottom: systemNavigationInset,
      );
      tester.view.viewPadding = const FakeViewPadding(
        bottom: systemNavigationInset,
      );
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPadding);
      addTearDown(tester.view.resetViewPadding);

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: FilledButton(
                  onPressed: () => showBlurredModalBottomSheet<void>(
                    context: context,
                    isScrollControlled: true,
                    backgroundColor: surfaceColor,
                    builder: (context) => SizedBox(
                      height: 240,
                      child: ListView(
                        padding: EdgeInsets.only(
                          bottom: MediaQuery.paddingOf(context).bottom,
                        ),
                        children: [
                          const SizedBox(height: 400),
                          TextButton(
                            onPressed: () => Navigator.of(context).pop(),
                            child: const Text('Нижнее действие'),
                          ),
                        ],
                      ),
                    ),
                  ),
                  child: const Text('Открыть'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Открыть'));
      await tester.pumpAndSettle();

      final list = find.byType(ListView);
      expect(tester.getRect(list).bottom, screenSize.height);
      await tester.drag(list, const Offset(0, -400));
      await tester.pumpAndSettle();
      final action = find.widgetWithText(TextButton, 'Нижнее действие');
      final actionBottom = tester.getBottomRight(action).dy;
      expect(actionBottom, lessThanOrEqualTo(800 - systemNavigationInset));
      final modalSurface = find.byWidgetPredicate(
        (widget) => widget is ColoredBox && widget.color == surfaceColor,
      );
      expect(modalSurface, findsOneWidget);
      expect(tester.getRect(modalSurface).bottom, screenSize.height);
      final roundedMobileSurface = find.byWidgetPredicate((widget) {
        if (widget is! ClipRRect) return false;
        final radius = widget.borderRadius;
        return radius is BorderRadius &&
            radius.topLeft == const Radius.circular(30) &&
            radius.topRight == const Radius.circular(30) &&
            radius.bottomLeft == Radius.zero &&
            radius.bottomRight == Radius.zero;
      });
      expect(roundedMobileSurface, findsOneWidget);
      await tester.tap(action);
      await tester.pumpAndSettle();
      expect(list, findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
