import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:twoalogisticcabineuser/src/core/network/api_client.dart';
import 'package:twoalogisticcabineuser/src/core/persistence/shared_preferences_provider.dart';
import 'package:twoalogisticcabineuser/src/core/ui/freight/freight_scene.dart';
import 'package:twoalogisticcabineuser/src/features/clients/application/client_codes_controller.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/client_warehouse.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/journey_parcel.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/journey_ui.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/progress.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/warehouse_art.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/warehouse_game.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/warehouse_entry.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/warehouse_arrival.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/warehouse_opening.dart';

import '../../helpers/pixso_render.dart';

class _Offline extends Fake implements ApiClient {
  final reads = <String>[];
  @override
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    reads.add(path);
    throw DioException(requestOptions: RequestOptions(path: path));
  }
}

double _roadTime(WidgetTester tester) {
  final road = tester.widget<CustomPaint>(
    find.byKey(const ValueKey('arrival-road')),
  );
  return (road.painter! as FreightScene).progress.value;
}

void main() {
  setUpAll(() async {
    await loadPixsoFonts();
    if (kIsWeb) return;
    const path = String.fromEnvironment('KOROBYSH_TEST_ZH_FONT');
    final file = File(
      path.isEmpty ? '/System/Library/Fonts/STHeiti Medium.ttc' : path,
    );
    if (await file.exists()) {
      final font = FontLoader('PingFang SC');
      font.addFont(file.readAsBytes().then(ByteData.sublistView));
      await font.load();
    }
  });

  testWidgets('The same arrival plays across deferred and account loading', (
    tester,
  ) async {
    final loaded = ValueNotifier(false);
    addTearDown(loaded.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: ValueListenableBuilder(
          valueListenable: loaded,
          builder: (_, ready, _) => ready
              ? const Center(child: WarehouseOpening(level: 1, progress: 0))
              : const WarehouseOpening(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    final previous = _roadTime(tester);
    expect(previous, greaterThan(FreightScene.coveredAt));
    loaded.value = true;
    await tester.pump();
    expect(_roadTime(tester), previous);
    await tester.pump(const Duration(milliseconds: 250));
    expect(_roadTime(tester), greaterThan(previous));
    await tester.pumpWidget(const SizedBox.shrink());
    expect(tester.takeException(), isNull);
  });
  testWidgets('Reduced motion displays one still frame and no active ticker', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: WarehouseOpening(),
        ),
      ),
    );
    final time = _roadTime(tester);
    expect(time, greaterThan(FreightScene.coveredAt));
    await tester.pump(const Duration(milliseconds: 500));
    expect(_roadTime(tester), time);
    expect(tester.binding.transientCallbackCount, 0);
    expect(find.byKey(const ValueKey('arrival-dragon')), findsOneWidget);
  });
  testWidgets('An unreadable save never offers practice or skips recovery', (
    tester,
  ) async {
    const key = 'warehouse.game.v1.test';
    SharedPreferences.setMockInitialValues({key: '{'});
    final preferences = await SharedPreferences.getInstance();
    final pending = Completer<WarehouseInventory?>();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(preferences),
          warehouseScopeProvider.overrideWithValue('test'),
          warehouseTracksProvider.overrideWith((_) => pending.future),
        ],
        child: const MaterialApp(home: WarehouseEntry()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Не удалось проверить сохранение'), findsOneWidget);
    expect(find.text('Потренироваться'), findsNothing);
    pending.complete(null);
    await tester.pumpAndSettle();
    expect(preferences.getString(key), '{');
    expect(find.byType(LessonBoard), findsNothing);
  });
  testWidgets(
    'A new scope closes the drill. Inventory completion keeps a drill in progress',
    (tester) async {
      final old = Completer<WarehouseInventory?>();
      final next = Completer<WarehouseInventory?>();
      final api = _Offline();
      var code = 'first';
      SharedPreferences.setMockInitialValues({});
      final preferences = await SharedPreferences.getInstance();
      final container = ProviderContainer.test(
        retry: (_, _) => null,
        overrides: [
          sharedPreferencesProvider.overrideWithValue(preferences),
          activeClientCodeProvider.overrideWithValue('TEST'),
          apiClientProvider.overrideWithValue(api),
          warehouseScopeProvider.overrideWith((_) => code),
          warehouseTracksProvider.overrideWith(
            (ref) => ref.watch(warehouseScopeProvider) == 'first'
                ? old.future
                : next.future,
          ),
        ],
      );
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(home: WarehouseEntry()),
        ),
      );
      await tester.pumpAndSettle();
      final launch = find.text('Потренироваться');
      await tester.tap(launch);
      await tester.pumpAndSettle();
      expect(find.byType(LessonBoard), findsOneWidget);
      code = 'second';
      container.invalidate(warehouseScopeProvider);
      await tester.pumpAndSettle();
      old.complete(
        const WarehouseInventory(scope: 'first', clientCodeId: 1, tracks: []),
      );
      await tester.pumpAndSettle();
      expect(find.byType(LessonBoard), findsNothing);
      await tester.tap(launch);
      await tester.pumpAndSettle();
      final board = find.byType(LessonBoard);
      final lesson = tester.state(board);
      next.complete(
        const WarehouseInventory(scope: 'second', clientCodeId: 2, tracks: []),
      );
      await tester.pumpAndSettle();
      expect(tester.state(board), same(lesson));
      expect(find.text('Склад открыт'), findsOneWidget);
      expect(api.reads, isEmpty);
      expect(preferences.getKeys(), isEmpty);
      await tester.tap(find.byTooltip('Вернуться на склад'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));
      final room = tester.widget<WarehouseGame>(find.byType(WarehouseGame));
      expect(room.cabinet!.clientCodeId, 2);
      expect(room.game.journey.started, false);
      expect(api.reads, contains('/client/korobysh/wallet'));
      await tester.pumpWidget(const SizedBox.shrink());
      expect(tester.takeException(), isNull);
    },
  );
  for (final zh in [false, true]) {
    for (final size in const [Size(320, 520), Size(440, 956)]) {
      final variant = '${zh ? "zh" : "ru"}-${size.width.toInt()}';
      testWidgets('Opening the game from frame one, retry and back $variant', (
        tester,
      ) async {
        final small = size.width == 320;
        final insets = small
            ? const FakeViewPadding(top: 20)
            : const FakeViewPadding(top: 62, bottom: 34);
        tester.view
          ..devicePixelRatio = 1
          ..physicalSize = size
          ..padding = insets
          ..viewPadding = insets;
        addTearDown(tester.view.reset);
        tester.platformDispatcher.textScaleFactorTestValue = small ? 1.3 : 1;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final saved =
            jsonDecode(GameProgress().encode()) as Map<String, dynamic>;
        saved['xp'] = 235;
        SharedPreferences.setMockInitialValues({
          'warehouse.game.v1.test': jsonEncode(saved),
        });
        final preferences = await SharedPreferences.getInstance();
        final requests = <Completer<WarehouseInventory?>>[];
        final screen = GlobalKey();
        await tester.pumpWidget(
          ProviderScope(
            retry: (_, _) => null,
            overrides: [
              sharedPreferencesProvider.overrideWithValue(preferences),
              warehouseScopeProvider.overrideWithValue('test'),
              warehouseTracksProvider.overrideWith((_) {
                final request = Completer<WarehouseInventory?>();
                requests.add(request);
                return request.future;
              }),
            ],
            child: MaterialApp(
              builder: (_, child) => RepaintBoundary(key: screen, child: child),
              locale: Locale(zh ? 'zh' : 'ru'),
              supportedLocales: const [Locale('ru'), Locale('zh')],
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              home: const Scaffold(body: Text('profile')),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final context = tester.element(find.text('profile'));
        const preview = AssetImage('assets/korobysh/warehouse.png');
        await tester.runAsync(() async {
          await precacheImage(WarehouseArt.hudSheet, context);
          await precacheImage(WarehouseArrival.atlas, context);
          await precacheImage(preview, context);
        });
        Navigator.of(
          tester.element(find.text('profile')),
        ).push(MaterialPageRoute<void>(builder: (_) => const WarehouseEntry()));
        await tester.pump();
        // MaterialPageRoute initially lays the page out offstage for hero
        // geometry. Inspect that first widget tree before the incoming slide.
        expect(
          find.byType(WarehouseOpening, skipOffstage: false),
          findsOneWidget,
        );
        expect(find.text('…', skipOffstage: false), findsNWidgets(2));
        final practice = find.text(zh ? '开始练习' : 'Потренироваться');
        expect(practice, findsNothing);
        await tester.pump(const Duration(milliseconds: 16));
        final coins = find.byKey(const ValueKey('header-coins'));
        final level = find.byKey(const ValueKey('header-level'));
        expect(find.byType(WarehouseOpening), findsOneWidget);
        expect(find.byType(AppBar), findsNothing);
        expect(find.text(zh ? '我的仓库' : 'Мой склад'), findsOneWidget);
        expect(find.byType(WarehouseArrival), findsOneWidget);
        expect(tester.widget<InkWell>(coins).onTap, isNull);
        expect(tester.widget<InkWell>(level).onTap, isNull);
        final first = _roadTime(tester);
        await tester.pump(const Duration(milliseconds: 480));
        await tester.pump(const Duration(milliseconds: 32));
        expect(_roadTime(tester), greaterThan(first));
        final dragon = tester.getRect(
          find.byKey(const ValueKey('arrival-dragon')),
        );
        expect(dragon.top, greaterThan(tester.getBottomLeft(coins).dy));
        expect(
          find.text(zh ? '正在打开仓库大门…' : 'Открываем ворота…'),
          findsOneWidget,
        );
        await savePixsoRender(tester, screen, 'drive-$variant');
        await tester.pumpAndSettle();
        expect(requests, hasLength(1));
        expect(find.text(zh ? '3 级' : 'Ур. 3'), findsOneWidget);
        expect(
          find.descendant(of: coins, matching: find.text('…')),
          findsOneWidget,
        );
        expect(tester.getTopLeft(coins).dy, greaterThanOrEqualTo(insets.top));
        expect(tester.takeException(), isNull);
        await savePixsoRender(tester, screen, 'opening-$variant');
        await tester.tap(practice);
        await tester.pumpAndSettle();
        final board = find.byType(LessonBoard);
        expect(tester.widget<LessonBoard>(board).practice, true);
        await savePixsoRender(tester, screen, 'warmup-$variant');
        final index = JourneyParcel.practice(0).storageIndex;
        final cell = find.byKey(ValueKey('lesson-cell-$index'));
        await tester.ensureVisible(cell);
        await tester.tap(cell);
        await tester.pumpAndSettle();
        final replay = find.byKey(const ValueKey('lesson-again'));
        await tester.ensureVisible(replay);
        await tester.tap(replay);
        await tester.pumpAndSettle();
        expect(tester.widget<LessonBoard>(board).replayIndex, 1);
        expect(
          preferences.getString('warehouse.game.v1.test'),
          jsonEncode(saved),
        );
        expect(requests, hasLength(1));
        requests.single.completeError(const FormatException('private payload'));
        await tester.pumpAndSettle();
        expect(board, findsOneWidget);
        expect(find.textContaining('private payload'), findsNothing);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(board, findsNothing);
        expect(practice, findsNothing);
        expect(find.byType(WarehouseArrival), findsNothing);
        expect(find.image(preview), findsOneWidget);
        final retry = find.text(zh ? '重试' : 'Повторить');
        expect(find.textContaining('private payload'), findsNothing);
        expect(find.byType(AppBar), findsNothing);
        expect(retry.hitTestable(), findsOneWidget);
        await savePixsoRender(tester, screen, 'retry-$variant');
        await tester.tap(retry);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 64));
        expect(requests, hasLength(2));
        expect(retry, findsNothing);
        expect(find.text(zh ? '3 级' : 'Ур. 3'), findsOneWidget);
        await tester.tap(find.byType(BackButton));
        await tester.pumpAndSettle();
        requests.last.complete(null);
        await tester.pumpAndSettle();
        expect(find.text('profile'), findsOneWidget);
        expect(find.byType(WarehouseOpening), findsNothing);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
