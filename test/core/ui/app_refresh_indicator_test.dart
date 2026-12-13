import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_refresh_indicator.dart';

Finder _badge(String label) => find.byWidgetPredicate(
  (widget) => widget is Semantics && widget.properties.label == label,
);

Future<void> _mount(
  WidgetTester tester, {
  required Future<void> Function() onRefresh,
  double top = 68,
  double gap = 57,
  ScrollPhysics physics = const ClampingScrollPhysics(),
  bool dark = false,
  bool Function()? isRefreshSuccessful,
}) async {
  tester.view.physicalSize = const Size(440, 956);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: dark ? ThemeData.dark() : ThemeData.light(),
      locale: Locale(dark ? 'zh' : 'ru'),
      supportedLocales: const [Locale('ru'), Locale('zh')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: Scaffold(
        body: AppRefreshViewport(
          top: top,
          contentGap: gap,
          child: AppRefreshIndicator(
            onRefresh: onRefresh,
            isRefreshSuccessful: isRefreshSuccessful,
            child: ListView(
              physics: AlwaysScrollableScrollPhysics(parent: physics),
              padding: const EdgeInsets.only(top: 69),
              children: const [SizedBox(height: 70, child: Text('Gallery'))],
            ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('closing a page during overscroll releases the animation once', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AppRefreshIndicator(
            onRefresh: () async {},
            child: StretchingOverscrollIndicator(
              axisDirection: AxisDirection.down,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: const [SizedBox(height: 1200)],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.fling(find.byType(ListView), const Offset(0, 300), 1000);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('pagination uses the same 88 × 46 badge', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: Center(child: AppParcelLoadingIndicator())),
      ),
    );
    expect(tester.getSize(_badge('Загружаем ещё')), const Size(88, 46));
    expect(find.byType(CircularProgressIndicator), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('pull, release, refresh and completion use Pixso geometry', (
    tester,
  ) async {
    var loads = 0;
    final work = Completer<void>();
    await _mount(
      tester,
      onRefresh: () {
        loads++;
        return work.future;
      },
    );
    final content = find.text('Gallery');
    final start = tester.getTopLeft(content);
    final gesture = await tester.startGesture(const Offset(220, 180));
    await gesture.moveBy(const Offset(0, 60));
    await tester.pump();
    expect(_badge('Потяните для обновления'), findsOneWidget);
    expect(loads, 0);
    await gesture.moveBy(const Offset(0, 210));
    await tester.pump();
    expect(
      tester.getRect(_badge('Отпустите для обновления')),
      const Rect.fromLTWH(176, 70, 88, 46),
    );
    await gesture.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 220));
    await tester.pump();
    expect(loads, 1);
    expect(
      tester.getRect(_badge('Обновляем')),
      const Rect.fromLTWH(176, 68, 88, 46),
    );
    expect(tester.getTopLeft(content).dy, start.dy + 57);
    expect(find.byType(RefreshProgressIndicator), findsNothing);
    await tester.drag(find.byType(ListView), const Offset(0, 270));
    await tester.pump();
    expect(loads, 1);
    work.complete();
    await tester.pump();
    expect(
      tester.getRect(_badge('Готово')),
      const Rect.fromLTWH(176, 65, 88, 46),
    );
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(_badge('Готово'), findsNothing);
    expect(tester.getTopLeft(content), start);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a short pull returns without refreshing', (tester) async {
    var loads = 0;
    await _mount(tester, onRefresh: () async => loads++);
    await tester.drag(find.byType(ListView), const Offset(0, 74));
    await tester.pumpAndSettle();
    expect(loads, 0);
    expect(_badge('Потяните для обновления'), findsNothing);
    expect(_badge('Готово'), findsNothing);
  });

  testWidgets(
    'bouncing scroll, dark palette and failure keep the badge accurate',
    (tester) async {
      final work = Completer<void>();
      await _mount(
        tester,
        top: 67,
        gap: 61,
        physics: const BouncingScrollPhysics(),
        dark: true,
        onRefresh: () => work.future,
        isRefreshSuccessful: () => false,
      );
      final gesture = await tester.startGesture(const Offset(220, 120));
      await gesture.moveBy(const Offset(0, 470));
      await tester.pump();
      expect(_badge('松开刷新'), findsOneWidget);
      await gesture.up();
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 120));
      }
      final badge = _badge('正在刷新');
      expect(tester.getRect(badge), const Rect.fromLTWH(176, 67, 88, 46));
      final rectangle = find.descendant(
        of: badge,
        matching: find.byType(DecoratedBox),
      );
      final decoration =
          tester.widget<DecoratedBox>(rectangle.first).decoration
              as BoxDecoration;
      expect(decoration.color, const Color(0xFF262420));
      work.complete();
      await tester.pumpAndSettle();
      expect(_badge('刷新完成'), findsNothing);
      expect(_badge('正在刷新'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
