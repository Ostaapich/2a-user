import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:twoalogisticcabineuser/src/features/photos/presentation/photo_viewer_screen.dart';
import 'package:twoalogisticcabineuser/src/core/ui/media_image_viewport.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/domain/otcommerce_product.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/presentation/otcommerce_product_gallery.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/presentation/otcommerce_product_identity.dart';

const _images = ['https://example.com/a.jpg', 'https://example.com/b.jpg'];
Widget _fakeImage(BuildContext context, String url) =>
    ColoredBox(color: url.endsWith('a.jpg') ? Colors.red : Colors.blue);

void main() {
  testWidgets(
    'gallery thumbnails, fullscreen swiping and shared zoom preserve selected photo',
    (tester) async {
      tester.view.physicalSize = const Size(440, 956);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: Padding(
                padding: const EdgeInsets.all(16),
                child: OtcommerceProductGallery(
                  imageUrls: _images,
                  imageBuilder: _fakeImage,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('1 / 2'), findsOneWidget);
      await tester.tap(
        find.byKey(const ValueKey('product-gallery-thumbnail-1')),
      );
      await tester.pumpAndSettle();
      expect(find.text('2 / 2'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('product-gallery-image-1')));
      await tester.pumpAndSettle();
      expect(find.byType(PhotoViewerScreen), findsOneWidget);
      expect(find.byType(MediaImageViewport), findsWidgets);
      await tester.drag(find.byType(PhotoViewerScreen), const Offset(650, 0));
      await tester.pumpAndSettle();
      expect(find.text('1 / 2'), findsOneWidget);
      await tester.tap(find.byTooltip('Закрыть просмотр'));
      await tester.pumpAndSettle();
      expect(find.byType(PhotoViewerScreen), findsNothing);
      expect(find.text('1 / 2'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('a model-selected image updates main gallery and thumbnails', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(440, 956);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    late StateSetter update;
    String? selected;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              update = setState;
              return OtcommerceProductGallery(
                imageUrls: _images,
                selectedImageUrl: selected,
                imageBuilder: _fakeImage,
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    update(() => selected = _images[1]);
    await tester.pumpAndSettle();
    expect(find.text('2 / 2'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('supplier video is created only after explicit play action', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(440, 956);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var opened = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: OtcommerceProductGallery(
            imageUrls: const [],
            videoUrls: const ['https://video.example/product.mp4'],
            videoBuilder: (_, url) {
              opened++;
              return Text('Playback: $url');
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(opened, 0);
    await tester.tap(find.byKey(const ValueKey('product-gallery-video')));
    await tester.pumpAndSettle();
    expect(opened, 1);
    expect(
      find.text('Playback: https://video.example/product.mp4'),
      findsOneWidget,
    );
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(opened, 1);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'full title expands and collapses instead of permanent truncation',
    (tester) async {
      final title = List.filled(30, 'Подробное название товара').join(' ');
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: SizedBox(
                width: 280,
                child: OtcommerceProductTitle(title: title),
              ),
            ),
          ),
        ),
      );
      final text = find.text(title);
      expect(tester.widget<Text>(text).maxLines, 3);
      await tester.tap(find.text('Полное название'));
      await tester.pump();
      expect(tester.widget<Text>(text).maxLines, isNull);
      await tester.ensureVisible(find.text('Свернуть название'));
      await tester.tap(find.text('Свернуть название'));
      await tester.pump();
      expect(tester.widget<Text>(text).maxLines, 3);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'verified article copies exactly and native share has safe clipboard fallback',
    (tester) async {
      String? copied;
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      });
      messenger.setMockMethodCallHandler(
        const MethodChannel('dev.fluttercommunity.plus/share'),
        (call) async => 'dev.fluttercommunity.plus/share/unavailable',
      );
      addTearDown(() {
        messenger.setMockMethodCallHandler(SystemChannels.platform, null);
        messenger.setMockMethodCallHandler(
          const MethodChannel('dev.fluttercommunity.plus/share'),
          null,
        );
      });
      final product = OtcommerceProduct.fromJson({
        'provider': 'poizon',
        'id': '123',
        'title': 'Nike',
        'externalUrl': 'https://dewu.com/product-detail.html?spuId=123',
      });
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                const OtcommerceProductArticle(article: 'DD0559-020'),
                OtcommerceProductShareButton(product: product),
              ],
            ),
          ),
        ),
      );
      await tester.tap(find.byTooltip('Скопировать артикул'));
      await tester.pumpAndSettle();
      expect(copied, 'DD0559-020');
      await tester.tap(find.byTooltip('Поделиться товаром'));
      await tester.pumpAndSettle();
      expect(copied, 'https://dewu.com/product-detail.html?spuId=123');
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));
    },
  );
}
