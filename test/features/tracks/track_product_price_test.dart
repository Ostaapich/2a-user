import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:mocktail/mocktail.dart';
import 'package:twoalogisticcabineuser/src/app/theme/app_theme.dart';
import 'package:twoalogisticcabineuser/src/core/network/api_client.dart';
import 'package:twoalogisticcabineuser/src/core/ui/agent_palette.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_colors.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_interface_style.dart';
import 'package:twoalogisticcabineuser/src/features/auth/data/auth_provider.dart';
import 'package:twoalogisticcabineuser/src/features/clients/application/client_codes_controller.dart';
import 'package:twoalogisticcabineuser/src/features/tracks/data/tracks_provider.dart';
import 'package:twoalogisticcabineuser/src/features/tracks/domain/product_price.dart';
import 'package:twoalogisticcabineuser/src/features/tracks/domain/track_item.dart';
import 'package:twoalogisticcabineuser/src/features/tracks/presentation/tracks_screen.dart';
import '../../helpers/pixso_render.dart';

class _Api extends Mock implements ApiClient {}

class _Auth extends AuthNotifier {
  @override
  AuthState build() => const AuthState(
    isLoggedIn: true,
    isLoading: false,
    clientId: 42,
    userDomain: 'training.invalid',
  );
}

const _path = '/tracks/42';
const _first = {'id': 8, 'name': 'Шарф', 'quantity': 2, 'priceCny': '21'};
const _second = {'id': 9, 'name': 'Футболка', 'quantity': 3};
Map<String, dynamic> _track({String? price}) => {
  'id': 42,
  'trackNumber': 'QA-RB-42',
  'statusName': 'На складе',
  'status': 'in_warehouse',
  'createdAt': '2026-11-10T00:00:00Z',
  'updatedAt': '2026-11-10T00:00:00Z',
  'productInfo': [
    _first,
    {..._second, 'priceCny': price},
  ],
};

Response<dynamic> _response(String? price) => Response(
  requestOptions: RequestOptions(path: _path),
  statusCode: 200,
  data: {'data': _track(price: price)},
);

void main() {
  setUpAll(() async {
    await loadPixsoFonts();
    if (kIsWeb) return;
    final font = Platform.environment['ASSEMBLY_ZH_FONT'];
    if (font == null) return;
    final bytes = await File(font).readAsBytes();
    await (FontLoader(
      'Test Chinese',
    )..addFont(Future.value(ByteData.sublistView(bytes)))).load();
  });

  test('positive unit price keeps decimal precision and rejects overflow', () {
    for (final value in [
      null,
      '',
      '0',
      '-2',
      '000.00',
      '2,345',
      '1.2,4',
      '1e2',
      'NaN',
      '10000000000',
    ]) {
      expect(normalizedProductPriceCny(value), isNull, reason: value);
    }
    for (final entry in {
      '50,00': '50',
      '050,10': '50.1',
      '0,01': '0.01',
      '9999999999.99': '9999999999.99',
    }.entries) {
      expect(normalizedProductPriceCny(entry.key), entry.value);
    }
    expect(ProductInfo.fromJson(_second).priceCny, isNull);
    expect(ProductInfo.fromJson({'price_cny': '2.70'}).priceCny, '2.7');
    expect(ProductInfo.fromJson({'priceCny': 50}).priceCny, '50');
  });

  test(
    'lost response checks the saved price by item id without a second PUT',
    () async {
      final api = _Api();
      final container = ProviderContainer(
        overrides: [apiClientProvider.overrideWithValue(api)],
      );
      addTearDown(container.dispose);
      const payload = {
        'productInfo': {..._second, 'priceCny': '50'},
      };
      when(() => api.put(_path, data: payload)).thenThrow(
        DioException(
          requestOptions: RequestOptions(path: _path),
          type: DioExceptionType.receiveTimeout,
        ),
      );
      when(() => api.get(_path)).thenAnswer((_) async => _response('50.00'));
      final rows = await container
          .read(tracksApiServiceProvider)
          .updateProductInfo(
            trackId: 42,
            productInfoId: 9,
            productName: 'Футболка',
            quantity: 3,
            priceCny: '50,00',
          );
      expect(rows?.map((p) => p.priceCny), ['21', '50']);
      verify(() => api.put(_path, data: payload)).called(1);
      verify(() => api.get(_path)).called(1);
    },
  );

  test(
    'a successful status without the requested price does not confirm a write',
    () async {
      final api = _Api();
      final container = ProviderContainer(
        overrides: [apiClientProvider.overrideWithValue(api)],
      );
      addTearDown(container.dispose);
      when(
        () => api.put(_path, data: any(named: 'data')),
      ).thenAnswer((_) async => _response(null));
      final rows = await container
          .read(tracksApiServiceProvider)
          .updateProductInfo(
            trackId: 42,
            productInfoId: 9,
            productName: 'Футболка',
            quantity: 3,
            priceCny: '50',
          );
      expect(rows, isNull);
    },
  );

  test(
    'selected image and a price-only edit target the same position',
    () async {
      final api = _Api();
      final container = ProviderContainer(
        overrides: [apiClientProvider.overrideWithValue(api)],
      );
      addTearDown(container.dispose);
      final service = container.read(tracksApiServiceProvider);
      const imagePath = '$_path/product-info-image';
      const url = '/test/product-9.png';
      when(() => api.post(imagePath, data: any(named: 'data'))).thenAnswer((
        invocation,
      ) async {
        final body = invocation.namedArguments[#data] as FormData;
        expect(Map.fromEntries(body.fields), {'productInfoId': '9'});
        expect(body.files.single.key, 'file');
        return Response<dynamic>(
          requestOptions: RequestOptions(path: imagePath),
          statusCode: 200,
          data: {'url': url},
        );
      });
      final uploaded = await service.uploadProductInfoImageFromBytes(
        42,
        Uint8List.fromList([1, 2, 3]),
        'shirt.png',
        productInfoId: 9,
      );
      expect(uploaded, url);
      const product = {
        'id': 9,
        'name': '',
        'quantity': 3,
        'priceCny': '50',
        'imageUrl': url,
      };
      const payload = {'productInfo': product};
      when(() => api.put(_path, data: payload)).thenAnswer(
        (_) async => Response<dynamic>(
          requestOptions: RequestOptions(path: _path),
          statusCode: 200,
          data: {
            'data': {
              'productInfo': [_first, product],
            },
          },
        ),
      );
      final rows = await service.updateProductInfo(
        trackId: 42,
        productInfoId: 9,
        productName: '',
        quantity: 3,
        priceCny: '50',
        imageUrl: uploaded,
      );
      expect(rows?.last.imageUrl, url);
      expect(rows?.last.priceCny, '50');
      verify(() => api.put(_path, data: payload)).called(1);
    },
  );

  for (final zh in [false, true]) {
    testWidgets(
      'edit second product, double tap and clear only its unit price (zh=$zh)',
      (tester) async {
        await initializeDateFormatting('ru');
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = zh
            ? const Size(320, 690)
            : const Size(390, 844);
        addTearDown(tester.view.reset);
        final api = _Api();
        const put = {
          'productInfo': {..._second, 'priceCny': '50.25'},
        };
        const clear = {
          'productInfo': {..._second, 'priceCny': null},
        };
        final saved = Completer<Response<dynamic>>();
        when(() => api.put(_path, data: put)).thenAnswer((_) => saved.future);
        when(
          () => api.put(_path, data: clear),
        ).thenAnswer((_) async => _response(null));
        const returnPath = '/client/tracks/42/return';
        when(
          () => api.get(returnPath, options: any(named: 'options')),
        ).thenAnswer(
          (_) async => Response<dynamic>(
            requestOptions: RequestOptions(path: returnPath),
            statusCode: 404,
          ),
        );
        final key = GlobalKey();
        final brand = BrandColors.fromHex(
          null,
          null,
          themePreset: AgentPalette.defaultPreset,
        );
        final theme = zh
            ? AppTheme.darkWithColors(brand, style: AppInterfaceStyle.bubble)
            : AppTheme.lightWithColors(brand);
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              apiClientProvider.overrideWithValue(api),
              authProvider.overrideWith(_Auth.new),
              activeClientCodeProvider.overrideWithValue('2A-TEST'),
              trackStatusesProvider.overrideWith((_) async => []),
              assemblyStatusesProvider.overrideWith((_) async => []),
            ],
            child: MaterialApp(
              theme: theme.copyWith(
                textTheme: theme.textTheme.apply(
                  fontFamilyFallback: const ['Test Chinese'],
                ),
              ),
              locale: Locale(zh ? 'zh' : 'ru'),
              supportedLocales: const [Locale('ru'), Locale('zh')],
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              builder: (_, child) => RepaintBoundary(key: key, child: child!),
              home: Scaffold(
                body: TracksScreen.embedded(
                  tracks: [TrackItem.fromJson(_track())],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        Future<void> tap(Finder finder) async {
          await tester.ensureVisible(finder);
          await tester.tap(finder);
          await tester.pumpAndSettle();
        }

        await tap(find.byKey(const ValueKey('client-track-indicator-0')));
        final edit = find.byKey(const ValueKey('edit-track-product-1'));
        final price = find.byKey(const ValueKey('track-product-price-cny'));
        final save = find.text(zh ? '保存' : 'Сохранить');
        await tap(edit);
        expect(find.text(zh ? '单价（元）' : 'Цена за штуку, ¥'), findsOneWidget);
        expect(find.text('Футболка').hitTestable(), findsOneWidget);
        expect(
          tester.widget<TextField>(price).keyboardType,
          const TextInputType.numberWithOptions(decimal: true),
        );
        await tester.enterText(price, 'сомнительно');
        expect(tester.widget<TextField>(price).controller!.text, isEmpty);
        await tester.enterText(price, '0');
        await tap(save);
        expect(price, findsOneWidget);
        verifyNever(() => api.put(_path, data: any(named: 'data')));
        await tester.enterText(price, zh ? '50.25' : '50,25');
        await tester.pumpAndSettle();
        await savePixsoRender(
          tester,
          key,
          zh ? 'product-price-zh' : 'product-price-ru',
        );
        await tester.tap(save);
        await tester.tap(save);
        saved.complete(_response('50.25'));
        await tester.pumpAndSettle();
        verify(() => api.put(_path, data: put)).called(1);
        final rendered = find.text(zh ? '单价 ¥50.25' : '50,25 ¥ за штуку');
        expect(rendered, findsOneWidget);
        expect(find.text(zh ? '单价 ¥21' : '21 ¥ за штуку'), findsOneWidget);
        await tap(edit);
        expect(
          tester.widget<TextField>(price).controller!.text,
          zh ? '50.25' : '50,25',
        );
        await tester.enterText(price, '');
        await tap(save);
        verify(() => api.put(_path, data: clear)).called(1);
        expect(rendered, findsNothing);
        expect(find.text(zh ? '单价 ¥21' : '21 ¥ за штуку'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.pump(const Duration(seconds: 4));
      },
    );
  }
}
