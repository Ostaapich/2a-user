import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/live_scene.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/warehouse_viewport.dart';
import '../../helpers/pixso_render.dart';
import '../../prototypes/korobysh_test.dart'
    show control, open, setLanguage, tap;

Future<void> _pinch(WidgetTester tester, {bool inward = false}) async {
  final focus = tester.getCenter(find.byType(LiveScene));
  Offset point(double sign, double t) =>
      focus + Offset(sign * (29 + 94 * (inward ? 1 - t : t)), 0);
  final left = await tester.startGesture(point(-1, 0));
  final right = await tester.startGesture(point(1, 0));
  for (var i = 1; i <= 10; i++) {
    await left.moveTo(point(-1, i / 10));
    await right.moveTo(point(1, i / 10));
    await tester.pump(const Duration(milliseconds: 22));
  }
  await tester.pump(const Duration(milliseconds: 180));
  await right.up();
  await left.up();
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadPixsoFonts);
  testWidgets(
    'Camera bridge sends only the latest frame and restores a zoomed scene',
    (tester) async {
      final camera = WarehouseCamera(const Size(400, 200));
      addTearDown(camera.dispose);
      final calls = <List>[];
      final blocked = Completer<void>();
      Widget link() => WarehouseCameraLink(
        camera: camera,
        send: (payload) async {
          calls.add(jsonDecode(payload)['viewport'] as List);
          await blocked.future;
        },
      );
      void view(double x, double y) {
        camera.value = Matrix4.identity()
          ..translateByDouble(x, y, 0, 1)
          ..scaleByDouble(2, 2, 2, 1);
      }

      await tester.pumpWidget(link());
      view(-50, -50);
      view(-100, -100);
      await tester.pump();
      expect(calls, [
        [2, -.25, -.5],
      ]);
      view(-400, 0);
      await tester.pump();
      view(-200, -200);
      await tester.pump();
      expect(calls, hasLength(1));
      blocked.complete();
      await tester.pumpAndSettle();
      expect(calls.last, [2, -.5, -1]);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(link());
      await tester.pumpAndSettle();
      expect(calls, hasLength(3));
      expect(calls.last, [2, -.5, -1]);
      camera.value = Matrix4.identity();
      await tester.pumpAndSettle();
      expect(calls.last, [1, 0, 0]);
    },
  );
  for (final (lang, size) in [
    ('ru', const Size(440, 956)),
    ('zh', const Size(320, 568)),
  ]) {
    testWidgets('Pinch, pan and open the correct zone at $size in $lang', (
      tester,
    ) async {
      await open(tester, size);
      if (lang == 'zh') await setLanguage(tester, lang);
      LiveScene scene() => tester.widget<LiveScene>(find.byType(LiveScene));
      final camera = scene().camera!;
      final view = tester.getRect(find.byType(LiveScene));
      final initialPin = tester.getRect(control('pin-storage'));
      expect(control('warehouse-fit'), findsNothing);
      final zone = scene().zone;
      final greetings = scene().greetings;
      await _pinch(tester);
      expect(camera.value.storage[0], inInclusiveRange(1.5, 3));
      expect(scene().zone, zone);
      expect(scene().greetings, greetings);
      expect(
        find.byTooltip(lang == 'zh' ? '查看仓库全景' : 'Показать весь склад'),
        findsOneWidget,
      );
      expect(tester.getRect(find.byType(LiveScene)), view);
      final offset = camera.value.storage[12];
      await tester.dragFrom(
        view.center,
        Offset(-size.width * .19, view.height * .33),
      );
      await tester.pumpAndSettle();
      final m = camera.value.storage;
      expect(m[12], lessThan(offset));
      expect(m[12], inInclusiveRange((1 - m[0]) * view.width - .01, 0.01));
      expect(m[13], inInclusiveRange((1 - m[0]) * view.height - .01, 0.01));
      expect(scene().zone, zone);
      final target =
          MatrixUtils.transformPoint(
            camera.value,
            initialPin.center - view.topLeft,
          ) +
          view.topLeft;
      expect(view.contains(target), isTrue);
      await tester.tapAt(target);
      await tester.pumpAndSettle();
      expect(scene().zone, 'storage');
      expect(scene().camera, same(camera));
      expect(camera.value.storage[0], greaterThan(1));
      await tap(tester, 'warehouse-fit');
      expect(camera.value.isIdentity(), isTrue);
      final original = tester.getRect(control('pin-storage'));
      final restored = tester.getRect(find.byType(LiveScene));
      expect(
        (original.center.dx - restored.left) / restored.width,
        closeTo((initialPin.center.dx - view.left) / view.width, .001),
      );
      expect(control('warehouse-fit'), findsNothing);
      await _pinch(tester);
      await _pinch(tester, inward: true);
      expect(camera.value.storage[0], closeTo(1, .001));
      expect(find.byType(LiveScene), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets(
    'The moving dragon uses the same zoom and a lesson owns its own camera',
    (tester) async {
      await open(tester, const Size(390, 844));
      LiveScene scene() => tester.widget<LiveScene>(find.byType(LiveScene));
      await _pinch(tester);
      final rect = tester.getRect(find.byType(LiveScene));
      final point = Offset(rect.width * .55, rect.height * .45);
      scene().onHit(const Rect.fromLTRB(.50, .4, .60, .5));
      await tester.pump();
      final greetings = scene().greetings;
      await tester.tapAt(
        rect.topLeft + MatrixUtils.transformPoint(scene().camera!.value, point),
      );
      await tester.pumpAndSettle();
      expect(scene().greetings, greetings + 1);
      await tap(tester, 'page-warehouse');
      await tap(tester, 'journey-open');
      expect(scene().lesson, isNotNull);
      expect(control('warehouse-fit'), findsNothing);
      expect(scene().camera!.value.isIdentity(), isTrue);
      await _pinch(tester);
      expect(scene().camera!.value.isIdentity(), isTrue);
      await tap(tester, 'journey-close');
      expect(scene().lesson, isNull);
      expect(control('warehouse-fit'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
