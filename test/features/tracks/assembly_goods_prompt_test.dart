import 'package:twoalogisticcabineuser/src/app/theme/app_theme.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_colors.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_interface_style.dart';
import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'package:twoalogisticcabineuser/src/features/tracks/presentation/widgets/track_sheet_surface.dart';
import '../../helpers/pixso_render.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_keyboard_dismiss.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:twoalogisticcabineuser/src/core/network/api_client.dart';
import 'package:twoalogisticcabineuser/src/core/cache/stale_data_cache.dart';
import 'package:twoalogisticcabineuser/src/core/persistence/shared_preferences_provider.dart';
import 'package:twoalogisticcabineuser/src/features/auth/data/auth_provider.dart';
import 'package:twoalogisticcabineuser/src/features/clients/application/client_codes_controller.dart';
import 'package:twoalogisticcabineuser/src/features/tracks/presentation/tracks_screen.dart';
import 'package:twoalogisticcabineuser/src/features/tracks/presentation/widgets/client_track_compact_card.dart';
import 'package:twoalogisticcabineuser/src/features/training/data/assembly_training_session.dart';
import 'package:twoalogisticcabineuser/src/features/training/presentation/training_target.dart';

class _Auth extends AuthNotifier {
  @override
  AuthState build() => const AuthState(
    isLoggedIn: true,
    isLoading: false,
    clientId: assemblyTrainingClientId,
    userDomain: 'training.invalid',
  );
}

const _codes = ['YT7365102894', 'SF1532087641'];

enum _Case {
  unnamed,
  strict,
  stale,
  translated,
  belarus,
  general,
  priceChanged,
}

class _GoodsApi extends ApiClient {
  _GoodsApi(this.delegate, this.scenario);
  final ApiClient delegate;
  final _Case scenario;
  final attempts = <Map<String, dynamic>>[];
  final edits = <Map<String, dynamic>>[];

  Map<String, dynamic> get policy => {
    'requiresProductNameQuantity': true,
    'requiresProductPhoto': true,
    'requiresProductPrice': true,
    'allowsGoodsDescription': scenario == _Case.general,
    'hasExplicitProductRules': true,
  };

  @override
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    final response = await delegate.get<T>(
      path,
      queryParameters: queryParameters,
      options: options,
    );
    final data = response.data as Map;
    if (path == '/tariffs') {
      final row = data['tariffs'].first as Map;
      row['name'] = 'Авто · Стандарт';
      row['nameZh'] = '标准汽运';
      row['requiresCompleteProductInfo'] = scenario == _Case.strict;
      if (scenario == _Case.belarus || scenario == _Case.general) {
        row.addAll(policy);
        row['name'] = scenario == _Case.general
            ? 'Авто · Стандарт'
            : 'Беларусь';
      }
    } else if (path == '/packagings') {
      (data['packagings'].first as Map)['name'] = 'Коробка';
    } else if (path == '/tracks') {
      for (final row in data['data'] as List) {
        final index = assemblyTrainingTrackIds.indexOf(row['id']);
        if (index < 0 || index > 1) continue;
        row['code'] = _codes[index];
        row['note'] = null;
        row['productInfo'] = [
          if (index == 1 && scenario == _Case.belarus)
            {
              'id': 910504,
              'name': 'Джинсы',
              'quantity': 2,
              'priceCny': '110',
              'imageUrl': '/test/a.jpg',
            },
          {
            'id': 910501 + index,
            if (index == 0 || edits.isNotEmpty) 'priceCny': '50',
            'name': index == 0
                ? 'Футболки'
                : scenario == _Case.stale ||
                      scenario == _Case.strict ||
                      scenario == _Case.belarus ||
                      scenario == _Case.priceChanged
                ? 'Носки'
                : '  ',
            'quantity': 3,
            if (index == 0 ||
                (scenario != _Case.strict && scenario != _Case.general))
              'imageUrl': '/test/image.jpg',
          },
        ];
      }
    }
    return response;
  }

  @override
  Future<Response<T>> put<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    expect(path, '/tracks/910102');
    final product = Map<String, dynamic>.from(data['productInfo'] as Map);
    edits.add(product);
    return Response<T>(
      requestOptions: RequestOptions(path: path),
      statusCode: 200,
      data:
          {
                'data': {
                  'productInfo': [
                    if (scenario == _Case.belarus)
                      {
                        'id': 910504,
                        'name': 'Джинсы',
                        'quantity': 2,
                        'priceCny': '110',
                        'imageUrl': '/test/a.jpg',
                      },
                    {...product, 'imageUrl': '/test/image.jpg'},
                  ],
                },
              }
              as T,
    );
  }

  @override
  Future<Response<T>> postOnce<T>(
    String path, {
    dynamic data,
    Options? options,
  }) async {
    if (path == '/assemblies') {
      attempts.add(Map<String, dynamic>.from(data as Map));
      if (scenario == _Case.priceChanged && attempts.length == 1) {
        return Response<T>(
          requestOptions: RequestOptions(path: path),
          statusCode: 400,
          data:
              {
                    'code': 'TRACK_PRODUCT_PRICE_REQUIRED',
                    'details': {
                      ...policy,
                      'missingTrackIds': [910102],
                    },
                  }
                  as T,
        );
      }
      // The training API has a fixed unnamed track and does not handle edits.
      // Validate this fixture against our saved item instead of that snapshot.
      if (scenario == _Case.belarus || scenario == _Case.priceChanged) {
        expect(edits.single['priceCny'], '50');
        expect(data['trackIds'], containsAll([910101, 910102]));
        expect(data['goodsDescription'], isNull);
        return Response<T>(
          requestOptions: RequestOptions(path: path),
          statusCode: 201,
          data:
              {
                    'id': 501,
                    'number': 'RB-501',
                    'status': 'new',
                    'statusName': 'Новая',
                    'createdAt': '2026-01-01T00:00:00Z',
                    'updatedAt': '2026-01-01T00:00:00Z',
                  }
                  as T,
        );
      }
      if (scenario == _Case.stale && attempts.length == 1) {
        final request = RequestOptions(path: path);
        throw DioException.badResponse(
          statusCode: 400,
          requestOptions: request,
          response: Response(
            requestOptions: request,
            statusCode: 400,
            data: {
              'code': 'ASSEMBLY_PRODUCT_INFO_REQUIRED',
              'message': 'technical message',
              'details': {
                'missingTrackIds': [assemblyTrainingTrackIds[1]],
              },
            },
          ),
        );
      }
    }
    return delegate.postOnce<T>(path, data: data, options: options);
  }
}

void main() {
  setUpAll(() async {
    await loadPixsoFonts();
    if (kIsWeb) return;
    final font = Platform.environment['ASSEMBLY_ZH_FONT'];
    if (font != null) {
      final bytes = await File(font).readAsBytes();
      await (FontLoader(
        'Test Chinese',
      )..addFont(Future.value(ByteData.sublistView(bytes)))).load();
    }
  });
  for (final scenario in _Case.values) {
    testWidgets('Assembly product prompt ${scenario.name}', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final zh = scenario == _Case.translated;
      await initializeDateFormatting(zh ? 'zh' : 'ru');
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = zh
          ? const Size(320, 690)
          : const Size(390, 844);
      addTearDown(tester.view.reset);
      final registry = TrainingTargetRegistry();
      final sandbox = AssemblyTrainingSession(registry: registry);
      addTearDown(sandbox.dispose);
      final api = _GoodsApi(
        sandbox.container.read(apiClientProvider),
        scenario,
      );
      final container = ProviderContainer(
        overrides: [
          apiClientProvider.overrideWithValue(api),
          authProvider.overrideWith(_Auth.new),
          activeClientCodeProvider.overrideWithValue(
            assemblyTrainingClientCode,
          ),
          activeClientCodeIdProvider.overrideWithValue(
            assemblyTrainingClientCodeId,
          ),
          staleDataCacheEnabledProvider.overrideWithValue(false),
          sharedPreferencesProvider.overrideWithValue(prefs),
          trainingTargetRegistryProvider.overrideWithValue(registry),
        ],
      );
      addTearDown(container.dispose);

      final key = GlobalKey();
      final cargo = AppTheme.lightWithColors(
        BrandColors.fromHex(null, null, themePreset: 6),
        style: zh || scenario == _Case.general
            ? AppInterfaceStyle.bubble
            : AppInterfaceStyle.strict,
      );
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: cargo.copyWith(
              platform: TargetPlatform.iOS,
              textTheme: cargo.textTheme.apply(
                fontFamilyFallback: const ['Test Chinese'],
              ),
            ),
            locale: Locale(zh ? 'zh' : 'ru'),
            supportedLocales: const [Locale('ru'), Locale('zh')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            builder: (context, child) => RepaintBoundary(
              key: key,
              child: MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(padding: const EdgeInsets.only(top: 35, bottom: 18)),
                child: AppKeyboardDismissRegion(child: child!),
              ),
            ),
            home: const Scaffold(body: TracksScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      Future<void> capture(String name) => savePixsoRender(
        tester,
        key,
        name,
        environmentKey: 'ASSEMBLY_RENDER_DIR',
      );
      Future<void> tapTarget(String id) async {
        var targetContext = registry.contextFor(id);
        if (targetContext == null) {
          final target = find.byWidgetPredicate(
            (widget) => widget is TrainingTarget && widget.id == id,
          );
          final surface = find.bySubtype<TrackSheetSurface>().last;
          await tester.scrollUntilVisible(
            target,
            180,
            scrollable: find
                .descendant(of: surface, matching: find.byType(Scrollable))
                .first,
          );
          await tester.pumpAndSettle();
          targetContext = registry.contextFor(id);
        }
        expect(targetContext, isNotNull, reason: id);
        final finder = find.byWidget(
          targetContext!.widget,
          skipOffstage: false,
        );
        await tester.ensureVisible(finder);
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }

      for (final code in _codes) {
        final card = find.byWidgetPredicate(
          (widget) =>
              widget is ClientTrackCompactCard && widget.trackNumber == code,
        );
        final checkbox = find.descendant(
          of: card,
          matching: find.byKey(const ValueKey('client-track-selection')),
        );
        await tester.ensureVisible(checkbox);
        await tester.tap(checkbox);
        await tester.pumpAndSettle();
      }
      await tapTarget('assembly.submit');

      if (scenario == _Case.strict) {
        expect(find.text('Описание товаров'), findsNothing);
        expect(find.textContaining('Не хватает фото'), findsOneWidget);
        expect(
          find.descendant(
            of: find.bySubtype<TrackSheetSurface>(),
            matching: find.textContaining(_codes[1]),
          ),
          findsOneWidget,
        );
        await capture('03-strict');
        await tester.tap(find.text('Заполнить данные'));
        await tester.pumpAndSettle();
        expect(api.attempts, isEmpty);
        expect(find.text('Сохранить'), findsOneWidget);
        await tester.tap(find.text('Отмена'));
        await tester.pumpAndSettle();
        expect(find.text('Заполнить данные'), findsOneWidget);
        return;
      }

      Future<void> review() async {
        await tapTarget('assembly.wizard.next.0');
        await tapTarget('assembly.places.single_if_possible');
        await tapTarget('assembly.wizard.next.1');
        await tapTarget('assembly.packaging');
        await tapTarget('assembly.wizard.next.2');
      }

      if (scenario == _Case.belarus || scenario == _Case.priceChanged) {
        if (scenario == _Case.priceChanged) {
          await review();
          await tapTarget('assembly.review');
        }
        expect(find.text('Описание товаров'), findsNothing);
        expect(find.textContaining('Не хватает цены за штуку'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('assembly-product-910101-0')),
          findsNothing,
        );
        if (scenario == _Case.belarus) {
          expect(
            find.byKey(const ValueKey('assembly-product-910102-1')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey('assembly-product-910102-0')),
            findsNothing,
          );
          await capture('06-belarus');
        }
        await tester.tap(find.text('Заполнить данные'));
        await tester.pumpAndSettle();
        if (scenario == _Case.belarus) await capture('07-price');
        await tester.tap(find.text('Сохранить'));
        await tester.pumpAndSettle();
        expect(find.text('Укажите цену за штуку'), findsOneWidget);
        expect(api.edits, isEmpty);
        await tester.enterText(
          find.byKey(const ValueKey('track-product-price-cny')),
          '50,00',
        );
        await tester.tap(find.text('Сохранить'));
        await tester.pumpAndSettle();
        expect(api.edits.single, {
          'id': 910502,
          'name': 'Носки',
          'quantity': 3,
          'priceCny': '50',
        });
        expect(find.text('Заполнить данные'), findsNothing);
        if (scenario == _Case.priceChanged) {
          expect(find.text('К проверке сборки'), findsOneWidget);
          await tapTarget('assembly.wizard.next.0');
        } else {
          await review();
        }
        expect(find.text('По данным треков'), findsOneWidget);
        await tapTarget('assembly.review');
        expect(api.attempts.last.containsKey('goodsDescription'), isFalse);
        expect(api.attempts, hasLength(scenario == _Case.priceChanged ? 2 : 1));
        expect(find.text('Проверьте сборку'), findsNothing);
        expect(tester.takeException(), isNull);
        await tester.pump(const Duration(seconds: 4));
        return;
      }
      if (scenario == _Case.stale) {
        expect(find.text('Описание товаров'), findsNothing);
        await review();
        await tapTarget('assembly.review');
        expect(api.attempts.single.containsKey('goodsDescription'), isFalse);
        expect(find.text('technical message'), findsNothing);
      } else {
        await capture(
          zh
              ? '04-zh'
              : scenario == _Case.general
              ? '08-list'
              : '01-description',
        );
        expect(api.attempts, isEmpty);
        await tester.tap(find.text(zh ? '填写商品描述' : 'Описать товары'));
        await tester.pumpAndSettle();
      }
      final field = find.descendant(
        of: find.byWidgetPredicate(
          (w) => w is TrainingTarget && w.id == 'assembly.goods-description',
        ),
        matching: find.byType(TextField),
      );
      expect(tester.widget<TextField>(field).focusNode?.hasFocus, isTrue);
      expect(
        find.descendant(
          of: find.bySubtype<TrackSheetSurface>(),
          matching: find.textContaining(_codes[1]),
        ),
        findsOneWidget,
      );
      await tester.enterText(field, '  ');
      await tester.pumpAndSettle();
      expect(find.text(zh ? '填写商品描述' : 'Описать товары'), findsOneWidget);
      tester.view.viewInsets = const FakeViewPadding(bottom: 275);
      await tester.pumpAndSettle();
      expect(
        tester.getBottomLeft(field).dy,
        lessThanOrEqualTo(tester.view.physicalSize.height - 275),
      );
      await tester.enterText(field, 'Футболки и носки  ');
      tester.view.resetViewInsets();
      tester.testTextInput.hide();
      await tester.pumpAndSettle();
      if (scenario == _Case.unnamed) {
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pumpAndSettle();
        await capture('02-filled');
      }
      if (scenario == _Case.stale) {
        expect(find.text('К проверке сборки'), findsOneWidget);
        await capture('05-recovery');
        await tapTarget('assembly.wizard.next.0');
        expect(api.attempts, hasLength(1));
      } else {
        await review();
      }
      expect(find.text('Футболки и носки'), findsOneWidget);
      if (scenario == _Case.unnamed) await capture('02-review');
      await tapTarget('assembly.review');
      expect(api.attempts.last['goodsDescription'], 'Футболки и носки');
      expect(api.attempts, hasLength(scenario == _Case.stale ? 2 : 1));
      expect(sandbox.assemblyCreated, isTrue);
      expect(tester.takeException(), isNull);
      await tester.pump(const Duration(seconds: 4));
    });
  }
}
