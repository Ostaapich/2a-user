import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/data/otcommerce_store_api.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/presentation/otcommerce_photo_crop_page.dart';

Future<XFile> splitPhoto(WidgetTester tester) async =>
    (await tester.runAsync(() async {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      canvas.drawRect(
        const Rect.fromLTWH(0, 0, 50, 100),
        Paint()..color = const Color(0xFFFF0000),
      );
      canvas.drawRect(
        const Rect.fromLTWH(50, 0, 50, 100),
        Paint()..color = const Color(0xFF0000FF),
      );
      final picture = recorder.endRecording();
      final image = await picture.toImage(100, 100);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      picture.dispose();
      return XFile.fromData(bytes!.buffer.asUint8List(), name: 'source.png');
    }))!;

Future<void> imageWork(WidgetTester tester) async {
  await tester.pump(const Duration(milliseconds: 300));
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 50)),
  );
  await tester.pumpAndSettle();
}

Future<void> openCrop(
  WidgetTester tester,
  XFile photo,
  ValueChanged<XFile?> result, {
  Size viewport = const Size(390, 844),
  double textScale = 1,
}) async {
  tester.view.physicalSize = viewport;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [otcommerceIdentityProvider.overrideWithValue('crop-test')],
      child: MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async => result(
                await Navigator.push<XFile>(
                  context,
                  MaterialPageRoute(
                    builder: (_) => OtcommercePhotoCropPage(source: photo),
                  ),
                ),
              ),
              child: const Text('Open crop'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Open crop'));
  await imageWork(tester);
}

void main() {
  test('crop moves inside source and preserves size', () {
    const crop = Rect.fromLTWH(.2, .3, .4, .5);
    final result = adjustOtcommercePhotoCrop(crop, const Offset(10, -10));
    expect(result.left, closeTo(.6, 1e-9));
    expect(result.top, 0);
    expect(result.width, closeTo(.4, 1e-9));
    expect(result.height, closeTo(.5, 1e-9));
  });

  test(
    'corners cannot cross or leave image even after viewport minimum changes',
    () {
      for (final corner in [
        Alignment.topLeft,
        Alignment.topRight,
        Alignment.bottomLeft,
        Alignment.bottomRight,
      ]) {
        for (final delta in [
          const Offset(-10, -10),
          const Offset(10, 10),
          const Offset(10, -10),
        ]) {
          final result = adjustOtcommercePhotoCrop(
            const Rect.fromLTRB(.85, .8, .95, .9),
            delta,
            corner: corner,
            minimum: const Size(.3, .4),
          );
          expect(result.left, greaterThanOrEqualTo(0));
          expect(result.top, greaterThanOrEqualTo(0));
          expect(result.right, lessThanOrEqualTo(1));
          expect(result.bottom, lessThanOrEqualTo(1));
          expect(result.width, greaterThanOrEqualTo(.099));
          expect(result.height, greaterThanOrEqualTo(.099));
        }
      }
    },
  );

  testWidgets(
    'confirmation exports only the selected pixels, cancellation exports nothing',
    (tester) async {
      final photo = await splitPhoto(tester);
      XFile? selected;
      var completed = false;
      await openCrop(tester, photo, (value) {
        selected = value;
        completed = true;
      });
      final area = tester.getRect(
        find.byKey(const ValueKey('photo-crop-area')),
      );
      await tester.dragFrom(
        area.topLeft + const Offset(4, 4),
        Offset(area.width * .72, 0),
      );
      await tester.pumpAndSettle();
      expect(completed, false);
      await tester.tap(find.byKey(const ValueKey('photo-crop-confirm')));
      await imageWork(tester);
      expect(completed, true);
      expect(selected, isNotNull);
      await tester.runAsync(() async {
        final codec = await ui.instantiateImageCodec(
          await selected!.readAsBytes(),
        );
        final frame = await codec.getNextFrame();
        codec.dispose();
        expect(frame.image.width, lessThan(50));
        expect(frame.image.height, 100);
        final pixels = await frame.image.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        );
        expect(pixels!.getUint8(0), 0); // Red half was excluded.
        expect(pixels.getUint8(2), 255);
        frame.image.dispose();
      });
      completed = false;
      selected = null;
      await tester.tap(find.text('Open crop'));
      await imageWork(tester);
      await tester.tap(find.byTooltip('Отмена'));
      await tester.pumpAndSettle();
      expect(completed, true);
      expect(selected, isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'full-photo reset restores source dimensions and controls fit small landscape',
    (tester) async {
      final photo = await splitPhoto(tester);
      XFile? selected;
      await openCrop(
        tester,
        photo,
        (value) => selected = value,
        viewport: const Size(568, 320),
        textScale: 1.5,
      );
      expect(tester.takeException(), isNull);
      final area = tester.getRect(
        find.byKey(const ValueKey('photo-crop-area')),
      );
      await tester.dragFrom(
        area.topLeft + const Offset(4, 4),
        Offset(area.width * .4, area.height * .2),
      );
      await tester.tap(find.text('Всё фото'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('photo-crop-confirm')).hitTestable(),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('photo-crop-confirm')));
      await imageWork(tester);
      await tester.runAsync(() async {
        final codec = await ui.instantiateImageCodec(
          await selected!.readAsBytes(),
        );
        final frame = await codec.getNextFrame();
        codec.dispose();
        expect(frame.image.width, 100);
        expect(frame.image.height, 100);
        frame.image.dispose();
      });
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    },
  );
}
