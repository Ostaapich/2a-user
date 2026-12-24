import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogisticcabineuser/src/app/theme/app_theme.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_colors.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_interface_style.dart';
import 'package:twoalogisticcabineuser/src/features/home/presentation/korobysh_window.dart';

import '../../helpers/pixso_render.dart';

final _key = GlobalKey();

Future<void> _render(
  WidgetTester tester,
  StreamController<Offset> input, {
  double width = 390,
  bool reduced = false,
  bool active = true,
  bool zh = false,
  bool dark = false,
  bool tickers = true,
  double scale = 1,
}) async {
  final brand = BrandColors.fromHex(null, null, themePreset: 4);
  final theme = dark
      ? AppTheme.darkWithColors(brand, style: AppInterfaceStyle.bubble)
      : AppTheme.lightWithColors(brand);
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      locale: Locale(zh ? 'zh' : 'ru'),
      supportedLocales: const [Locale('ru'), Locale('zh')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: theme.copyWith(
        textTheme: theme.textTheme.apply(
          fontFamilyFallback: const ['WindowCJK'],
        ),
      ),
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: width,
            child: TickerMode(
              enabled: tickers,
              child: MediaQuery(
                data: MediaQueryData(
                  disableAnimations: reduced,
                  textScaler: TextScaler.linear(scale),
                ),
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    RepaintBoundary(
                      key: _key,
                      child: KorobyshWindow(
                        active: active,
                        watchTilt: () => input.stream,
                      ),
                    ),
                    const SizedBox(height: 1000),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<Uint8List?> _pixels(WidgetTester tester) => tester.runAsync(() async {
  final boundary =
      _key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final frame = await boundary.toImage();
  try {
    return (await frame.toByteData(
      format: ui.ImageByteFormat.rawRgba,
    ))!.buffer.asUint8List();
  } finally {
    frame.dispose();
  }
});

void main() {
  setUpAll(() async {
    await loadPixsoFonts();
    if (kIsWeb || !Platform.isMacOS) return;
    final file = File('/System/Library/Fonts/Hiragino Sans GB.ttc');
    if (file.existsSync()) {
      await (FontLoader(
        'WindowCJK',
      )..addFont(file.readAsBytes().then(ByteData.sublistView))).load();
    }
  });

  testWidgets(
    'Tilt, pointer and horizontal swipe change pixels but keep the play target fixed',
    (tester) async {
      final sensor = StreamController<Offset>.broadcast(sync: true);
      addTearDown(sensor.close);
      await _render(tester, sensor);
      await tester.runAsync(
        () => precacheImage(KorobyshWindow.atlas, _key.currentContext!),
      );
      await tester.pumpAndSettle();
      final game = find.byType(KorobyshWindow);
      final rect = tester.getRect(game);
      final label = tester.getRect(find.text('Играть'));
      final initial = await _pixels(tester);
      expect(initial, isNotNull);
      expect(find.bySemanticsLabel('Играть с Коробышем'), findsOneWidget);
      await savePixsoRender(tester, _key, 'window-front');
      for (final angle in [const Offset(-1, -1), const Offset(1, 1)]) {
        sensor.add(angle);
        await tester.pumpAndSettle();
        expect(tester.getRect(find.text('Играть')), label);
        expect(await _pixels(tester), isNot(equals(initial)));
        await savePixsoRender(
          tester,
          _key,
          angle.dx < 0 ? 'window-left' : 'window-right',
        );
      }
      sensor.add(Offset.zero);
      await tester.pumpAndSettle();
      expect(await _pixels(tester), equals(initial));
      final mouse = await tester.createGesture(
        kind: ui.PointerDeviceKind.mouse,
      );
      await mouse.addPointer(location: Offset.zero);
      await mouse.moveTo(rect.centerRight - const Offset(24, 0));
      await tester.pumpAndSettle();
      expect(await _pixels(tester), isNot(equals(initial)));
      await mouse.removePointer();
      await tester.pumpAndSettle();
      expect(await _pixels(tester), equals(initial));

      final touch = await tester.startGesture(rect.center);
      await touch.moveBy(const Offset(-48, 0));
      await touch.moveBy(const Offset(-80, 0));
      await tester.pumpAndSettle();
      expect(await _pixels(tester), isNot(equals(initial)));
      await touch.up();
      await tester.pumpAndSettle();
      expect(await _pixels(tester), equals(initial));
      expect(tester.binding.hasScheduledFrame, isFalse);
      expect(tester.takeException(), isNull);
    },
    skip: kIsWeb,
  );

  testWidgets(
    'Vertical drag scrolls, offscreen and paused windows unsubscribe then recalibrate',
    (tester) async {
      final sensor = StreamController<Offset>.broadcast(sync: true);
      addTearDown(sensor.close);
      await _render(tester, sensor);
      expect(sensor.hasListener, isTrue);
      await tester.drag(find.byType(KorobyshWindow), const Offset(0, -195));
      await tester.pumpAndSettle();
      expect(sensor.hasListener, isFalse);
      await tester.drag(find.byType(ListView), const Offset(0, 320));
      await tester.pumpAndSettle();
      expect(sensor.hasListener, isTrue);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();
      expect(sensor.hasListener, isFalse);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(sensor.hasListener, isTrue);
      await _render(tester, sensor, active: false);
      expect(sensor.hasListener, isFalse);
      await _render(tester, sensor, tickers: false);
      expect(sensor.hasListener, isFalse);
      await _render(tester, sensor);
      expect(sensor.hasListener, isTrue);
      sensor.addError(StateError('unavailable'));
      await tester.pumpAndSettle();
      expect(find.text('Играть'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  for (final zh in [false, true]) {
    testWidgets(
      'Compact at 180%, no motion or sensor with reduced animation, zh=$zh',
      (tester) async {
        final sensor = StreamController<Offset>.broadcast(sync: true);
        addTearDown(sensor.close);
        await _render(
          tester,
          sensor,
          width: 320,
          zh: zh,
          scale: 1.8,
          dark: true,
          reduced: true,
        );
        expect(sensor.hasListener, isFalse);
        // The browser test host doesn't serve the application's image bundle.
        if (!kIsWeb) {
          await tester.runAsync(
            () => precacheImage(KorobyshWindow.atlas, _key.currentContext!),
          );
        }
        await tester.pumpAndSettle();
        final start = tester.getRect(find.text(zh ? '开始游戏' : 'Играть'));
        expect(start.width, greaterThan(36));
        final mouse = await tester.createGesture(
          kind: ui.PointerDeviceKind.mouse,
        );
        final still = kIsWeb ? null : await _pixels(tester);
        await mouse.addPointer(location: Offset.zero);
        await mouse.moveTo(
          tester.getTopLeft(find.byType(KorobyshWindow)) + const Offset(12, 25),
        );
        await tester.pumpAndSettle();
        if (still != null) expect(await _pixels(tester), equals(still));
        await mouse.removePointer();
        await tester.pumpAndSettle();
        expect(tester.binding.hasScheduledFrame, isFalse);
        expect(tester.takeException(), isNull);
        await savePixsoRender(
          tester,
          _key,
          zh ? 'window-zh-320' : 'window-ru-320',
        );
      },
    );
  }
}
