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

enum _Case { unnamed, strict, stale, translated }

class _GoodsApi extends ApiClient {
  _GoodsApi(this.delegate, this.scenario);
  final ApiClient delegate;
  final _Case scenario;
  final attempts = <Map<String, dynamic>>[];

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
    } else if (path == '/packagings') {
      (data['packagings'].first as Map)['name'] = 'Коробка';
    } else if (path == '/tracks') {
      for (final row in data['data'] as List) {
        final index = assemblyTrainingTrackIds.indexOf(row['id']);
        if (index < 0 || index > 1) continue;
        row['code'] = _codes[index];
        row['note'] = null;
        row['productInfo'] = [
          {
            'name': index == 0
                ? 'Футболки'
                : scenario == _Case.stale || scenario == _Case.strict
                ? 'Носки'
                : '  ',
            'quantity': 2,
            if (index == 0 || scenario != _Case.strict)
              'imageUrl': '/test/image.jpg',
          },
        ];
      }
    }
    return response;
  }

  @override
  Future<Response<T>> post<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    if (path == '/assemblies') {
      attempts.add(Map<String, dynamic>.from(data as Map));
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
    return delegate.post<T>(
      path,
      data: data,
      queryParameters: queryParameters,
      options: options,
    );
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
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: ThemeData(
              fontFamily: 'Gilroy',
              fontFamilyFallback: const ['Test Chinese'],
              platform: TargetPlatform.iOS,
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
        expect(
          find.textContaining('фотография каждого товара'),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.bySubtype<TrackSheetSurface>(),
            matching: find.textContaining(_codes[1]),
          ),
          findsOneWidget,
        );
        await capture('03-strict');
        await tester.tap(find.text('К трекам'));
        await tester.pumpAndSettle();
        expect(api.attempts, isEmpty);
        expect(find.bySubtype<TrackSheetSurface>(), findsNothing);
        return;
      }

      Future<void> review() async {
        await tapTarget('assembly.wizard.next.0');
        await tapTarget('assembly.places.single_if_possible');
        await tapTarget('assembly.wizard.next.1');
        await tapTarget('assembly.packaging');
        await tapTarget('assembly.wizard.next.2');
      }

      if (scenario == _Case.stale) {
        expect(find.text('Описание товаров'), findsNothing);
        await review();
        await tapTarget('assembly.review');
        expect(api.attempts.single.containsKey('goodsDescription'), isFalse);
        expect(find.text('technical message'), findsNothing);
      } else {
        await capture(zh ? '04-zh' : '01-description');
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
