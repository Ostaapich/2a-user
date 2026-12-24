import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import '../../helpers/keyboard_acceptance.dart';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogisticcabineuser/src/core/network/api_client.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/data/otcommerce_store_api.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/domain/otcommerce_product.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/presentation/otcommerce_product_loading.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/presentation/otcommerce_product_reviews.dart';

class _PendingReviews implements ApiClient {
  final response = Completer<Map<String, dynamic>>();
  @override
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async => Response<T>(
    requestOptions: RequestOptions(path: path),
    statusCode: 200,
    data: await response.future as T,
  );
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  setUpAll(loadKeyboardAcceptanceFonts);
  testWidgets(
    'reviews keep heading during slow request and replace skeleton on completion',
    (tester) async {
      final api = _PendingReviews();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            apiClientProvider.overrideWithValue(api),
            otcommerceIdentityProvider.overrideWithValue('loading-test-owner'),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: OtcommerceProductReviews(
                compact: true,
                request: (
                  provider: OtcommerceMarketplace.poizon,
                  itemId: '123',
                  language: 'ru',
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Отзывы покупателей'), findsOneWidget);
      expect(find.byType(OtcommerceProductLoading), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsNothing);
      api.response.complete({
        'available': true,
        'items': <dynamic>[],
        'total': 0,
        'hasMore': false,
      });
      await tester.pumpAndSettle();
      expect(find.byType(OtcommerceProductLoading), findsNothing);
      expect(find.text('Отзывы покупателей'), findsNothing);
      expect(find.text('Пока нет отзывов'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  for (final width in [320.0, 440.0]) {
    testWidgets('section placeholders fit $width and respect reduced motion', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 1100);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final boundary = GlobalKey();
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(fontFamily: 'Gilroy'),
          home: MediaQuery(
            data: MediaQueryData(
              size: Size(width, 1100),
              disableAnimations: true,
            ),
            child: RepaintBoundary(
              key: boundary,
              child: const Scaffold(
                backgroundColor: Color(0xFFF5F5F7),
                body: Padding(
                  padding: EdgeInsets.all(16),
                  child: SingleChildScrollView(
                    child: Column(
                      children: [
                        OtcommerceProductLoading(title: 'Отзывы покупателей'),
                        OtcommerceProductLoading(title: 'Продавец'),
                        OtcommerceProductLoading(title: 'Описание'),
                        OtcommerceProductLoading(
                          title: 'Похожие товары',
                          cards: true,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Похожие товары'), findsOneWidget);
      expect(tester.hasRunningAnimations, isFalse);
      expect(tester.takeException(), isNull);
      await tester.runAsync(() async {
        final render =
            boundary.currentContext!.findRenderObject()!
                as RenderRepaintBoundary;
        final image = await render.toImage();
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        await File(
          '/tmp/2a-product-loading-${width.toInt()}.png',
        ).writeAsBytes(data!.buffer.asUint8List());
        image.dispose();
      });
      await tester.pumpWidget(const SizedBox());
      expect(tester.takeException(), isNull);
    });
  }
}
