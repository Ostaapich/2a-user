import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:twoalogisticcabineuser/src/app/router.dart';
import 'package:twoalogisticcabineuser/src/core/network/api_client.dart';
import 'package:twoalogisticcabineuser/src/core/persistence/shared_preferences_provider.dart';
import 'package:twoalogisticcabineuser/src/features/auth/data/auth_provider.dart';
import 'package:twoalogisticcabineuser/src/features/clients/application/client_codes_controller.dart';
import 'package:twoalogisticcabineuser/src/features/clients/domain/client_codes_state.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/warehouse_entry.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/client_warehouse.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/warehouse_save.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/freight_album.dart';
import 'package:twoalogisticcabineuser/src/features/loyalty/data/client_loyalty_provider.dart';
import 'package:twoalogisticcabineuser/src/features/post/data/post_api.dart';
import 'package:twoalogisticcabineuser/src/features/profile/data/profile_provider.dart';
import 'package:twoalogisticcabineuser/src/features/profile/presentation/cargo_profile_ui.dart';
import 'package:twoalogisticcabineuser/src/features/profile/presentation/profile_screen.dart';

import 'package:twoalogisticcabineuser/src/features/korobysh/cabinet_game.dart'
    show CabinetGame;
import 'package:twoalogisticcabineuser/src/features/korobysh/game/warehouse_art.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/live_scene.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/progress.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/warehouse_game.dart'
    show WarehouseGame;
import '../helpers/pixso_render.dart';

class _Auth extends AuthNotifier {
  @override
  AuthState build() => const AuthState(
    isLoggedIn: true,
    isLoading: false,
    clientId: 1,
    clientData: {
      'agentId': 4,
      'codes': [
        {'id': 11, 'code': 'A'},
        {'id': 22, 'code': 'B'},
      ],
    },
  );

  void signOut() => state = const AuthState(isLoading: false);
}

class _Codes extends ClientCodesController {
  @override
  ClientCodesState build() =>
      const ClientCodesState(codes: ['A', 'B', 'C'], activeCode: 'A');

  void change(String code) =>
      state = AsyncData(build().copyWith(activeCode: code));
}

class _Api extends Fake implements ApiClient {
  int earningsReads = 0;
  final walletReads = <Map<String, dynamic>>[];
  int version = 0, gateReads = 0;
  final writes = <Map<String, dynamic>>[];
  bool gateOpen = false, stale = false;
  Map<String, dynamic> get book => {
    'version': version,
    'inviteCode': gateOpen ? 'private' : null,
    'cards': [],
    'listed': gateOpen,
    'day': gameDate(chinaDay(DateTime.now())),
    'players': [],
    'wallet': true,
  };
  @override
  Future<Response<T>> postOnce<T>(
    String path, {
    dynamic data,
    Options? options,
  }) async {
    expect(path, '/client/korobysh/visits');
    writes.add(data as Map<String, dynamic>);
    expect(data['clientCodeId'], 11);
    expect(data['version'], version);
    version++;
    gateOpen = data['action'] == 'open';
    final request = RequestOptions(path: path);
    if (stale || !gateOpen) {
      throw DioException(
        requestOptions: request,
        response: Response(
          requestOptions: request,
          statusCode: stale ? 409 : 502,
        ),
      );
    }
    return Response<T>(requestOptions: request, data: book as T);
  }

  final calls = <String>[];
  final requests = <Completer<Object>>[];

  @override
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    if (path == '/client/korobysh/wallet') {
      walletReads.add(queryParameters!);
      final applied = queryParameters.containsKey('requestId');
      return Response<T>(
        requestOptions: RequestOptions(path: path),
        data:
            <String, dynamic>{
                  'version': applied ? 1 : 0,
                  'enabled': false,
                  'balance': 0,
                  'owned': [],
                  'day': gameDate(chinaDay(DateTime.now())),
                  'earnedTotal': 0,
                  'walletEarnedTotal': 0,
                  'leaseEnd': null,
                  'paidDay': null,
                  'trips': 0,
                  'applied': applied,
                  'gateOpen': gateOpen,
                  'gateVersion': version,
                }
                as T,
      );
    }
    if (path == '/client/korobysh/earnings') {
      earningsReads++;
      return Response<T>(
        requestOptions: RequestOptions(path: path),
        statusCode: 200,
        data:
            <String, dynamic>{
                  'day': gameDate(chinaDay(DateTime.now())),
                  'earnedToday': 0,
                  'earnedMonth': 0,
                  'earnedTotal': 0,
                  'walletEarnedTotal': 0,
                  'tasks': [],
                  'helped': 0,
                }
                as T,
      );
    }
    calls.add(path);
    final request = Completer<Object>();
    requests.add(request);
    if (path == '/client/korobysh/visits') {
      expect(queryParameters, {'clientCodeId': 11});
      gateReads++;
      request.complete(book);
    }
    return Response<T>(
      requestOptions: RequestOptions(path: path),
      statusCode: 200,
      data: await request.future as T,
    );
  }

  void respond(List<Map<String, dynamic>> rows) =>
      requests.last.complete({'data': rows, 'total': rows.length});
}

class _Storage extends Fake implements SharedPreferences {
  final values = <String, String>{};
  bool acceptWrites = true;
  @override
  String? getString(String key) => values[key];

  @override
  Future<bool> setString(String key, String value) async {
    values[key] = value;
    return acceptWrites;
  }
}

const _localizations = GlobalMaterialLocalizations.delegates;

Future<ProviderContainer> _open(
  WidgetTester tester,
  _Api api, {
  bool zh = false,
  Size size = const Size(320, 568),
  GlobalKey? screen,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  final preferences = await SharedPreferences.getInstance();
  final images = [
    for (final id in ['dragon', 'warehouse', 'visit', 'helped'])
      AssetImage('assets/korobysh/$id.png'),
    WarehouseArt.zoneSheet,
    WarehouseArt.hudSheet,
  ];
  final router = GoRouter(
    initialLocation: '/profile',
    routes: [
      GoRoute(
        path: '/profile',
        builder: (_, _) => const Scaffold(body: ProfileScreen()),
        routes: [
          GoRoute(
            path: WarehouseEntry.segment,
            builder: (_, _) => const WarehouseEntry(),
          ),
        ],
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        apiClientProvider.overrideWithValue(api),
        authProvider.overrideWith(_Auth.new),
        sharedPreferencesProvider.overrideWithValue(preferences),
        clientCodesControllerProvider.overrideWith(_Codes.new),
        clientProfileProvider.overrideWith(
          (_) async => ClientProfile.fromJson({'id': 1, 'fullName': 'Test'}),
        ),
        clientLoyaltyProvider.overrideWith((_) async => null),
        postOverviewProvider.overrideWith((_) async => {}),
      ],
      child: MaterialApp.router(
        builder: (_, child) => RepaintBoundary(key: screen, child: child),
        locale: Locale(zh ? 'zh' : 'ru'),
        supportedLocales: const [Locale('ru'), Locale('zh')],
        localizationsDelegates: _localizations,
        routerConfig: router,
      ),
    ),
  );
  await tester.pumpAndSettle();
  final context = tester.element(find.byType(Scaffold));
  final scope = ProviderScope.containerOf(context);
  await tester.runAsync(() async {
    for (final image in images) {
      await precacheImage(image, context);
    }
  });
  expect(api.calls, isEmpty);
  final row = find.text(zh ? '我的仓库' : 'Мой склад');
  await tester.ensureVisible(row);
  await tester.pumpAndSettle();
  await tester.tap(row);
  await tester.pumpAndSettle();
  expect(api.calls, ['/tracks']);
  expect(find.byType(WarehouseGame), findsNothing);
  expect(find.byType(CargoProfileSkeleton), findsNothing);
  expect(find.byType(AppBar), findsNothing);
  expect(_key('header-level'), findsOneWidget);
  expect(_key('header-coins'), findsOneWidget);
  return scope;
}

Future<void> _tap(WidgetTester tester, Finder control) async {
  await tester.ensureVisible(control);
  await tester.pumpAndSettle();
  await tester.tap(control);
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
}

Finder _key(String value) => find.byKey(ValueKey(value));

Map<String, dynamic> _parcel(int id) => {
  'id': id,
  'clientCode': {'id': 11, 'code': 'A'},
  'trackNumber': 'SF12345678901234567890-$id',
  'status': 'pending',
  if (id != 2)
    'productInfo': [
      {'name': 'Фонарь №$id'},
    ],
};

void main() {
  setUpAll(() async {
    await loadPixsoFonts();
    if (kIsWeb || !Platform.isMacOS) return;
    final cjk = File('/System/Library/Fonts/STHeiti Medium.ttc');
    if (cjk.existsSync()) {
      final face = FontLoader('STHeiti');
      face.addFont(cjk.readAsBytes().then(ByteData.sublistView));
      await face.load();
    }
  });

  test('failed backup cannot unlock writes even when cached', () async {
    const key = 'warehouse.game.v1.test';
    final storage = _Storage()..acceptWrites = false;
    final save = WarehouseSave(storage, 'test');
    storage.values[key] = '{"xp":75}';
    await expectLater(save.restore(), throwsStateError);
    await expectLater(save.restore(), throwsStateError);
    expect(storage.values[key], '{"xp":75}');
    storage.acceptWrites = true;
    final game = await save.restore();
    expect(game.xp, 75);
    await save.save(game.encode());
    expect(storage.values['warehouse.game.backup.v1.test'], '{"xp":75}');
    expect((await save.restore()).xp, 75);
  });

  test(
    'unreadable wallet or buy without item cannot become a new exchange',
    () async {
      const key = 'warehouse.game.v1.test';
      final storage = _Storage();
      final save = WarehouseSave(storage, 'test');
      final broken =
          jsonDecode(GameProgress().encode()) as Map<String, dynamic>;
      broken['wallet'] = {
        'version': 0,
        'balance': 1000,
        'credited': 1000,
        'pending': {
          'requestId': '3f414986-89a2-4ed2-918c-0d48b03717e7',
          'action': 'buy',
          'version': 0,
        },
      };
      for (final raw in ['{"wallet":', jsonEncode(broken), '{"wallet":"?"}']) {
        storage.values[key] = raw;
        await expectLater(
          save.restore(),
          throwsA(isA<UnreadableWarehouseSave>()),
        );
        expect(storage.values, {key: raw});
      }
    },
  );

  testWidgets(
    'a missing need retains progress and reconciles the original debit',
    (tester) async {
      final api = _Api();
      final scope = await _open(tester, api);
      api.respond([_parcel(1)]);
      await tester.pumpAndSettle();
      final preferences = scope.read(sharedPreferencesProvider);
      final key = preferences.getKeys().singleWhere(
        (k) => k.startsWith('warehouse.game.v1.'),
      );
      final data =
          jsonDecode(preferences.getString(key)!) as Map<String, dynamic>;
      (data['last'] as Map).remove('food');
      data['xp'] = 45;
      data['hapticsEnabled'] = false;
      const requestId = '3f414986-89a2-4ed2-918c-0d48b03717e7';
      data['wallet'] = {
        'version': 0,
        'balance': 1000,
        'credited': 1000,
        'pending': {'requestId': requestId, 'action': 'exchange', 'version': 0},
      };
      final broken = jsonEncode(data);
      final codes =
          scope.read(clientCodesControllerProvider.notifier) as _Codes;
      codes.change('B');
      await tester.pumpAndSettle();
      api.respond([]);
      await tester.pumpAndSettle();
      expect(await preferences.setString(key, broken), isTrue);
      codes.change('A');
      await tester.pumpAndSettle();
      api.respond([_parcel(1)]);
      await tester.pumpAndSettle();
      final view = tester.widget<WarehouseGame>(find.byType(WarehouseGame));
      expect(view.localError, isFalse);
      expect(view.save, isNotNull);
      expect(view.game.saveWallet, isNotNull);
      expect(view.game.xp, 45);
      expect(view.game.hapticsEnabled, isFalse);
      expect(api.walletReads.last, {
        'clientCodeId': 11,
        'requestId': requestId,
      });
      expect(view.game.pendingWallet, isFalse);
      expect(view.game.walletVersion, 1);
      expect(api.writes, isEmpty);
      expect(
        preferences.getString(key.replaceFirst('.v1.', '.backup.v1.')),
        broken,
      );
      final restored = GameProgress.decode(preferences.getString(key)!);
      expect(restored.pendingWallet, isFalse);
      expect(restored.xp, 45);
    },
  );

  for (final zh in [false, true]) {
    testWidgets(
      'backup retry opens the original account without another fetch, zh=$zh',
      (tester) async {
        final api = _Api();
        final storage = _Storage()..acceptWrites = false;
        final scope = ProviderContainer(
          overrides: [
            apiClientProvider.overrideWithValue(api),
            authProvider.overrideWith(_Auth.new),
            sharedPreferencesProvider.overrideWithValue(storage),
            clientCodesControllerProvider.overrideWith(_Codes.new),
          ],
        );
        addTearDown(scope.dispose);
        final key = 'warehouse.game.v1.${scope.read(warehouseScopeProvider)}';
        storage.values[key] = '{"xp":42}';
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: scope,
            child: MaterialApp(
              locale: Locale(zh ? 'zh' : 'ru'),
              supportedLocales: const [Locale('ru'), Locale('zh')],
              localizationsDelegates: _localizations,
              home: const CabinetGame(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        api.respond([_parcel(1)]);
        await tester.pumpAndSettle();
        expect(
          find.text(zh ? '无法访问游戏存储' : 'Хранилище игры недоступно'),
          findsOneWidget,
        );
        expect(storage.getString(key), '{"xp":42}');
        expect(api.walletReads, isEmpty);
        expect(api.earningsReads, 0);
        expect(find.byType(WarehouseGame), findsNothing);
        storage.acceptWrites = true;
        await _tap(tester, find.text(zh ? '重试' : 'Повторить'));
        expect(api.calls, ['/tracks']);
        expect(api.walletReads, [
          {'clientCodeId': 11},
        ]);
        expect(
          tester.widget<WarehouseGame>(find.byType(WarehouseGame)).game.xp,
          42,
        );
        expect(GameProgress.decode(storage.getString(key)!).xp, 42);
      },
    );

    testWidgets(
      'cached client code without ID offers authorized codes only, zh=$zh',
      (tester) async {
        final api = _Api();
        final scope = await _open(tester, api, zh: zh);
        api.respond([_parcel(1)]);
        await tester.pumpAndSettle();
        final codes =
            scope.read(clientCodesControllerProvider.notifier) as _Codes;
        codes.change('C');
        await tester.pumpAndSettle();
        expect(scope.read(activeClientCodeProvider), 'C');
        expect(scope.read(activeClientCodeIdProvider), isNull);
        expect(
          find.text(zh ? '所选客户编号不可用' : 'Выбранный код недоступен'),
          findsOneWidget,
        );
        expect(find.text('C'), findsNothing);
        expect(find.text('A'), findsOneWidget);
        expect(find.byType(WarehouseGame), findsNothing);
        expect(api.calls, ['/tracks']);
        expect(api.walletReads, [
          {'clientCodeId': 11},
        ]);
        await _tap(tester, find.text('B'));
        api.respond([]);
        await tester.pumpAndSettle();
        expect(scope.read(activeClientCodeIdProvider), 22);
        expect(find.byType(WarehouseGame), findsOneWidget);
        expect(api.walletReads.last, {'clientCodeId': 22});
        expect(api.calls, ['/tracks', '/tracks']);
      },
    );
  }

  for (final size in const [Size(320, 568), Size(390, 844), Size(500, 815)]) {
    for (final zh in [false, true]) {
      final frame =
          'cabinet-warehouse-${size.width.toInt()}-${zh ? 'zh' : 'ru'}';
      testWidgets('Mobile warehouse, header actions and navigation $frame', (
        tester,
      ) async {
        final screen = GlobalKey();
        final api = _Api();
        await _open(tester, api, zh: zh, size: size, screen: screen);
        api.respond([
          {..._parcel(2), 'trackNumber': 'TEST0K'},
          for (var id = 3; id <= 8; id++)
            {..._parcel(id), 'status': 'in_warehouse'},
        ]);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await savePixsoRender(tester, screen, frame);
        expect(find.byTooltip(zh ? '刷新仓库' : 'Обновить склад'), findsNothing);
        expect(_key('motion'), findsNothing);
        expect(find.text('3D'), findsNothing);
        expect(find.text(zh ? '我的仓库' : 'Мой склад'), findsOneWidget);
        final dock = tester.getRect(_key('warehouse-dock'));
        expect(dock.height, lessThanOrEqualTo(56));
        expect(dock.bottom, lessThanOrEqualTo(size.height));
        final destinations = {
          'page-warehouse': zh ? '仓库' : 'Склад',
          'page-companion': zh ? '小龙' : 'Коробыш',
          'page-store': zh ? '商店' : 'Магазин',
          'travel': zh ? '去做客' : 'В гости',
        };
        for (final entry in destinations.entries) {
          final item = _key(entry.key);
          expect(item.hitTestable(), findsOneWidget);
          final hit = tester.getRect(item);
          expect(hit.shortestSide, greaterThanOrEqualTo(44));
          expect(dock.contains(hit.center), isTrue);
          expect(
            tester.getSemantics(item),
            isSemantics(
              isButton: true,
              isSelected: entry.key == 'page-warehouse',
              label: entry.value,
              hasTapAction: true,
            ),
          );
        }
        await _tap(tester, _key('header-level'));
        expect(find.text(zh ? '成就' : 'Достижения'), findsOneWidget);
        expect(_key('cargo-goals'), findsOneWidget);
        expect(api.calls, ['/tracks']);
        await _tap(tester, find.byTooltip(zh ? '关闭' : 'Закрыть'));
        await _tap(tester, _key('header-coins'));
        expect(_key('dept-wear'), findsOneWidget);
        expect(
          tester.getSemantics(_key('page-store')),
          isSemantics(isSelected: true),
        );
        await _tap(tester, _key('page-warehouse'));
        await _tap(tester, _key('tab-storage'));
        expect(
          tester.getSemantics(_key('tab-storage')),
          isSemantics(
            isButton: true,
            isSelected: true,
            label: zh ? '存储，6 件包裹' : 'Хранение, посылок 6',
            hasTapAction: true,
          ),
        );
        expect(find.text('Фонарь №3'), findsOneWidget);
        await _tap(tester, _key('pin-receiving'));
        expect(find.text('Фонарь №3'), findsNothing);
        expect(
          find.textContaining('TEST0K', findRichText: true),
          findsOneWidget,
        );
      });
    }
  }

  for (final stale in [false, true]) {
    testWidgets(
      stale
          ? 'Conflicting gate version reloads the latest status without retry'
          : 'Gate controls change the scene and reconcile a lost close response',
      (tester) async {
        final api = _Api()..stale = stale;
        final screen = GlobalKey();
        await _open(
          tester,
          api,
          screen: screen,
          size: stale ? const Size(320, 568) : const Size(500, 815),
        );
        api.respond([]);
        await tester.pumpAndSettle();
        bool? door() =>
            tester.widget<LiveScene>(find.byType(LiveScene)).gateOpen;
        expect(door(), false);
        await _tap(tester, _key('gate'));
        expect(find.text('Общие ворота'), findsOneWidget);
        expect(api.gateReads, 1);
        final open = _key('visit-open');
        await tester.ensureVisible(open);
        await tester.pumpAndSettle();
        if (!stale) await savePixsoRender(tester, screen, 'gate-closed-ru');
        await tester.tap(open);
        await tester.tap(open);
        await tester.pumpAndSettle();
        expect(door(), true);
        expect(api.writes.single, {
          'clientCodeId': 11,
          'version': 0,
          'action': 'open',
          'gear': [],
          'wear': [],
          'design': -1,
        });
        expect(api.gateReads, stale ? 2 : 1);
        expect(find.text('private'), findsNothing);
        if (stale) return;
        await savePixsoRender(tester, screen, 'gate-open-ru');
        await _tap(tester, _key('gate-travel'));
        expect(find.text('Соседи на сегодня'), findsOneWidget);
        expect(_key('visit-close'), findsNothing);
        await _tap(tester, find.byType(BackButton));
        await _tap(tester, _key('visit-close'));
        await _tap(tester, find.text('Отмена'));
        expect(api.writes.length, 1);
        await _tap(tester, _key('visit-close'));
        await _tap(tester, find.text('Закрыть'));
        expect(api.writes.last, {
          'clientCodeId': 11,
          'version': 1,
          'action': 'close',
        });
        expect(api.writes.length, 2);
        expect(api.gateReads, 3);
        expect(door(), false);
        expect(_key('visit-open'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('Lesson handles back and isolates client codes without writes', (
    tester,
  ) async {
    final api = _Api();
    final scope = await _open(tester, api);
    api.respond([]);
    await tester.pumpAndSettle();
    await _tap(tester, _key('journey-start'));
    await _tap(tester, _key('lesson-manager'));
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(_key('journey-open'), findsOneWidget);
    await _tap(tester, _key('journey-open'));
    expect(_key('lesson-black'), findsOneWidget);
    final codes = scope.read(clientCodesControllerProvider.notifier) as _Codes;
    codes.change('B');
    await tester.pumpAndSettle();
    api.respond([]);
    await tester.pumpAndSettle();
    expect(_key('journey-start'), findsOneWidget);
    codes.change('A');
    await tester.pumpAndSettle();
    api.respond([]);
    await tester.pumpAndSettle();
    await _tap(tester, _key('journey-open'));
    expect(_key('lesson-black'), findsOneWidget);
    expect(api.writes, isEmpty);
  });

  testWidgets('A short screen scrolls zones and follows taps on the scene', (
    tester,
  ) async {
    final api = _Api();
    await _open(tester, api);
    api.respond([
      {..._parcel(2), 'trackNumber': 'TEST0K'},
    ]);
    await tester.pumpAndSettle();
    expect(find.text('TEST0K').hitTestable(), findsOneWidget);
    expect(_key('tab-gate').hitTestable(), findsNothing);
    await tester.drag(_key('tab-storage'), const Offset(-465, 0));
    await tester.pumpAndSettle();
    expect(_key('tab-gate').hitTestable(), findsOneWidget);
    await tester.tap(_key('tab-gate'));
    await tester.pumpAndSettle();
    expect(find.text('Общие ворота'), findsOneWidget);
    await tester.tap(_key('pin-receiving'));
    await tester.pumpAndSettle();
    expect(_key('tab-receiving').hitTestable(), findsOneWidget);
    expect(find.text('TEST0K').hitTestable(), findsOneWidget);
    expect(api.calls, ['/tracks', '/client/korobysh/visits']);
  });

  testWidgets('Mouse can move the horizontal strip and pull to refresh', (
    tester,
  ) async {
    final api = _Api();
    await _open(tester, api);
    api.respond([_parcel(2)]);
    await tester.pumpAndSettle();
    await tester.drag(
      _key('tab-storage'),
      const Offset(-465, 0),
      kind: PointerDeviceKind.mouse,
    );
    await tester.pumpAndSettle();
    expect(_key('tab-gate').hitTestable(), findsOneWidget);
    await tester.drag(
      find.byType(RefreshIndicator),
      const Offset(0, 220),
      kind: PointerDeviceKind.mouse,
    );
    await tester.pumpAndSettle();
    expect(api.calls, ['/tracks', '/tracks']);
    api.respond([]);
    await tester.pumpAndSettle();
    expect(find.text('Сейчас здесь нет посылок.'), findsOneWidget);
  });

  for (final zh in [false, true]) {
    testWidgets('Warehouse parcel copies the full track after retry (zh=$zh)', (
      tester,
    ) async {
      final api = _Api();
      await _open(tester, api, zh: zh);
      final parcel = _parcel(1);
      final code = parcel['trackNumber'] as String;
      api.respond([parcel]);
      await tester.pumpAndSettle();

      final messenger = tester.binding.defaultBinaryMessenger;
      final attempts = <String>[];
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          attempts.add(call.arguments['text'] as String);
          if (attempts.length == 1) {
            throw PlatformException(code: 'clipboard_unavailable');
          }
        }
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      final button = find.widgetWithText(TextButton, code);
      expect(
        tester.getSemantics(button).label,
        contains(zh ? '复制运单号' : 'Скопировать трек-номер'),
      );
      await _tap(tester, button);
      expect(
        find.text(
          zh
              ? '未能复制运单号，请重试。'
              : 'Не удалось скопировать номер. Попробуйте ещё раз.',
        ),
        findsOneWidget,
      );
      await _tap(tester, button);
      expect(
        find.text(zh ? '运单号已复制' : 'Трек-номер скопирован'),
        findsOneWidget,
      );
      expect(attempts, [code, code]);
      expect(api.calls, ['/tracks']);
    });
  }

  testWidgets('Safe areas, large type and long products keep the dock usable', (
    tester,
  ) async {
    const size = Size(390, 844);
    const insets = FakeViewPadding(top: 47, bottom: 34);
    final screen = GlobalKey();
    final api = _Api();
    await _open(tester, api, size: size, screen: screen);
    tester.view.padding = insets;
    tester.view.viewPadding = insets;
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    api.respond([
      {
        ..._parcel(1),
        'productInfo': [
          {
            'name':
                'Набор фонарей для мастерской с дополнительными аккумуляторами и держателями',
          },
        ],
      },
    ]);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(
      tester.getTopLeft(_key('header-level')).dy,
      greaterThanOrEqualTo(insets.top),
    );
    final dock = tester.getRect(_key('warehouse-dock'));
    expect(dock.bottom, lessThanOrEqualTo(size.height - insets.bottom));
    await savePixsoRender(tester, screen, 'cabinet-warehouse-large-type');
    await _tap(tester, _key('tab-gate'));
    expect(find.text('Общие ворота'), findsOneWidget);
    await _tap(tester, _key('page-companion'));
    expect(_key('growth'), findsOneWidget);
  });

  testWidgets(
    'The client router guards the warehouse link and keeps profile underneath',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final container = ProviderContainer.test(
        overrides: [authProvider.overrideWith(_Auth.new)],
      );
      final router = container.read(routerProvider);
      addTearDown(router.dispose);
      await tester.pumpWidget(const SizedBox.shrink());
      final context = tester.element(find.byType(SizedBox));
      final route = router.configuration.findMatch(
        Uri.parse(WarehouseEntry.path),
      );
      expect(route.isError, isFalse);
      expect(route.matches.map((match) => match.matchedLocation), [
        '/profile',
        WarehouseEntry.path,
      ]);
      for (final path in [WarehouseEntry.path, '/login']) {
        final result = await router.configuration.applyTopLegacyRedirect(
          context,
          route,
          redirectHistory: [],
        );
        expect(result.uri.path, path);
        if (path == WarehouseEntry.path) {
          (container.read(authProvider.notifier) as _Auth).signOut();
        }
      }
    },
  );
  testWidgets(
    'Profile opens the live warehouse, isolates saves and dismisses the album on code change',
    (tester) async {
      final api = _Api();
      final scope = await _open(tester, api);
      api.respond([for (var id = 1; id <= 17; id++) _parcel(id)]);
      await tester.pumpAndSettle();
      expect(find.text('Фонарь №1'), findsOneWidget);
      expect(find.text('Посылка'), findsOneWidget);
      expect(find.text('Чайный сервиз'), findsNothing);
      expect(find.text('Фонарь №17'), findsNothing);
      await _tap(tester, find.text('Показать ещё'));
      expect(find.text('Фонарь №17'), findsOneWidget);
      await _tap(tester, _key('travel'));
      expect(api.calls.last, '/client/korobysh/visits');
      expect(_key('visit-code'), findsNothing);
      expect(api.earningsReads, 1);
      expect(find.textContaining('Линь'), findsNothing);
      expect(find.text('У соседей пока закрыто'), findsOneWidget);
      await _tap(tester, find.byType(BackButton));
      await _tap(tester, _key('page-companion'));
      await _tap(tester, _key('haptics'));
      final preferences = scope.read(sharedPreferencesProvider);
      final saved = preferences.getKeys().singleWhere(
        (k) => k.startsWith('warehouse.game.v1.'),
      );
      expect(preferences.getString(saved), isNot(contains('Фонарь')));
      expect(preferences.getString(saved), isNot(contains('SF1234')));
      expect(preferences.getString(saved), contains('"hapticsEnabled":false'));
      await _tap(tester, _key('growth'));
      expect(api.calls, ['/tracks', '/client/korobysh/visits']);
      await _tap(tester, _key('cargo-goals'));
      expect(api.calls.last, '/client/korobysh/stats');
      expect(find.byType(FreightAlbum), findsNothing);
      api.requests.last.complete({
        'clientCodeId': 11,
        'shippedGrams': 12500,
        'shipments': 1,
        'tracks': 17,
        'received': 0,
        'photos': 0,
      });
      await tester.pumpAndSettle();
      expect(find.text('Код клиента · A'), findsOneWidget);
      expect(find.byType(FreightAlbum), findsOneWidget);
      (scope.read(clientCodesControllerProvider.notifier) as _Codes).change(
        'B',
      );
      await tester.pumpAndSettle();
      expect(find.byType(Dialog), findsNothing);
      expect(find.byType(FreightAlbum), findsNothing);
      expect(find.byType(WarehouseGame), findsNothing);
      expect(api.calls, [
        '/tracks',
        '/client/korobysh/visits',
        '/client/korobysh/stats',
        '/tracks',
      ]);
      api.respond([]);
      await tester.pumpAndSettle();
      expect(find.text('Сейчас здесь нет посылок.'), findsOneWidget);
      expect(find.text('Фонарь №1'), findsNothing);
      expect(find.text('Чайный сервиз'), findsNothing);
      await _tap(tester, _key('page-companion'));
      expect(tester.widget<SwitchListTile>(_key('haptics')).value, isTrue);
      (scope.read(authProvider.notifier) as _Auth).signOut();
      await tester.pumpAndSettle();
      expect(find.byType(WarehouseGame), findsNothing);
      expect(find.text('Код клиента не выбран'), findsOneWidget);
    },
  );
  testWidgets(
    'Chinese warehouse retries an incomplete page and refreshes on pull',
    (tester) async {
      final api = _Api();
      await _open(tester, api, zh: true);
      api.requests.single.complete({
        'data': [_parcel(1)],
        'total': 0,
      });
      await tester.pumpAndSettle();
      expect(find.text('未能加载全部仓库数据'), findsOneWidget);
      expect(find.byType(WarehouseGame), findsNothing);
      await _tap(tester, find.text('重试'));
      api.respond([_parcel(1)]);
      await tester.pumpAndSettle();
      expect(find.text('我的仓库'), findsOneWidget);
      expect(find.text('Фонарь №1'), findsOneWidget);
      expect(find.byIcon(Icons.translate_rounded), findsNothing);
      await tester.drag(find.byType(RefreshIndicator), const Offset(0, 220));
      await tester.pumpAndSettle();
      expect(find.text('Фонарь №1'), findsNothing);
      api.respond([]);
      await tester.pumpAndSettle();
      expect(find.text('此区域暂无包裹。'), findsOneWidget);
      expect(api.calls, ['/tracks', '/tracks', '/tracks']);
      await _tap(tester, find.byType(BackButton));
      expect(find.byType(CabinetGame), findsNothing);
      expect(find.byType(ProfileScreen), findsOneWidget);
    },
  );
}
