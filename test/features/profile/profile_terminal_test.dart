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
import 'package:twoalogisticcabineuser/src/app/theme/app_theme.dart';
import 'package:twoalogisticcabineuser/src/core/network/api_client.dart';
import 'package:twoalogisticcabineuser/src/core/persistence/shared_preferences_provider.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_colors.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_interface_style.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_toast.dart';
import 'package:twoalogisticcabineuser/src/features/auth/data/auth_provider.dart';
import 'package:twoalogisticcabineuser/src/features/clients/application/client_codes_controller.dart';
import 'package:twoalogisticcabineuser/src/features/loyalty/data/client_loyalty_provider.dart';
import 'package:twoalogisticcabineuser/src/features/profile/data/profile_provider.dart';
import 'package:twoalogisticcabineuser/src/features/profile/presentation/cargo_profile_ui.dart';
import 'package:twoalogisticcabineuser/src/features/profile/presentation/profile_screen.dart';

import '../../helpers/keyboard_acceptance.dart';
import '../../helpers/pixso_render.dart';

const _old = {'id': 8, 'name': 'Южные ворота', 'nameZh': '南门'};
const _active = {'id': 12, 'name': 'Северный терминал', 'nameZh': '北方提货站'};
const _long = {
  'id': 13,
  'name': 'Международный грузовой терминал «Восточный», корпус 14, ворота 2',
  'nameZh': '国际物流中心东区货运提货站十四号楼二号门',
};
const _next = {'id': 15, 'name': 'Западный склад', 'nameZh': null};

class _Auth extends AuthNotifier {
  @override
  AuthState build() =>
      const AuthState(isLoggedIn: true, isLoading: false, clientId: 17);

  void switchClient() =>
      state = const AuthState(isLoggedIn: true, isLoading: false, clientId: 18);
}

class _Api extends ApiClient {
  _Api({this.options = const [_active, _long], this.current = _old});
  int client = 17;
  List<Map<String, Object?>>? options;
  Map<String, Object?>? current;
  String email = 'anna@example.test';
  String? updatedAt;
  String? patchVersion;
  final writes = <Map<String, dynamic>>[];
  bool conflict = false;
  int reads = 0;
  Completer<void>? hold;
  Completer<void>? holdRead;
  bool offline = false;

  @override
  Future<bool> hasTokenAsync() async => true;

  Response<T> _profile<T>(String path, {bool partial = false}) => Response<T>(
    statusCode: 200,
    requestOptions: RequestOptions(path: path),
    data:
        {
              'data': {
                'id': client,
                if (partial && patchVersion != null) 'updatedAt': patchVersion,
                'agent': {
                  'id': 7,
                  'name': 'Partner',
                  if (!partial) 'colorPrimary': '#425363',
                },
                if (!partial) ...{
                  if (updatedAt != null) 'updatedAt': updatedAt,
                  'balance': 73,
                  'codes': [
                    {'id': 4, 'code': '2A-DEMO'},
                  ],
                },
                'fullName': 'Анна Смирнова',
                'email': email,
                'terminal': options == null ? 'lyublino' : null,
                if (options != null) ...{
                  'terminalMarketId': current?['id'],
                  'terminalMarket': current,
                  'terminalMarkets': options,
                },
              },
            }
            as T,
  );

  @override
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    if (path != '/client/profile') throw StateError('Unexpected request $path');
    reads++;
    if (holdRead != null) await holdRead!.future;
    if (offline) {
      throw DioException.connectionError(
        requestOptions: RequestOptions(path: path),
        reason: 'offline',
      );
    }
    return _profile<T>(path);
  }

  @override
  Future<Response<T>> patch<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    if (path != '/client/profile') throw StateError('Unexpected request $path');
    final body = Map<String, dynamic>.from(data as Map);
    writes.add(body);
    if (hold != null) await hold!.future;
    if (conflict ||
        body['expectedUpdatedAt'] != null &&
            body['expectedUpdatedAt'] != updatedAt) {
      final code = conflict ? 'MARKET_UNAVAILABLE' : 'CLIENT_PROFILE_CHANGED';
      if (conflict) {
        conflict = false;
        this.options = [_next];
      }
      final request = RequestOptions(path: path);
      throw DioException.badResponse(
        statusCode: 409,
        requestOptions: request,
        response: Response(
          statusCode: 409,
          requestOptions: request,
          data: {'code': code, 'error': 'raw diagnostic'},
        ),
      );
    }
    if (body.containsKey('terminalMarketId')) {
      final id = body['terminalMarketId'];
      current = id == null
          ? null
          : this.options!.singleWhere((row) => row['id'] == id);
    }
    if (body['email'] case final String nextEmail) email = nextEmail;
    if (patchVersion != null) updatedAt = patchVersion;
    return _profile<T>(path, partial: true);
  }
}

final _sheet = find.byType(CargoProfileSheet);
Finder _inside(String value) =>
    find.descendant(of: _sheet, matching: find.text(value));
Future<void> _tap(WidgetTester tester, Finder finder) async {
  if (finder.hitTestable().evaluate().isEmpty) {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
  }
  expect(finder.hitTestable(), findsOneWidget);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<GlobalKey> _pump(
  WidgetTester tester,
  _Api api, {
  bool zh = false,
  bool small = false,
  Map<String, dynamic>? cached,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = small
      ? const Size(320, 568)
      : const Size(440, 956);
  addTearDown(tester.view.reset);
  addTearDown(AppToast.hide);
  if (small) {
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  }
  SharedPreferences.setMockInitialValues({
    if (cached != null) 'client_profile_cache_v1': jsonEncode(cached),
  });
  final settings = await SharedPreferences.getInstance();
  final key = GlobalKey();
  final theme = AppTheme.lightWithColors(
    BrandColors.defaultColors,
    style: zh ? AppInterfaceStyle.bubble : AppInterfaceStyle.strict,
  );
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        authProvider.overrideWith(_Auth.new),
        apiClientProvider.overrideWithValue(api),
        sharedPreferencesProvider.overrideWithValue(settings),
        activeClientCodeProvider.overrideWithValue('2A-DEMO'),
        clientLoyaltyProvider.overrideWith((ref) async => null),
      ],
      child: RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          locale: Locale(zh ? 'zh' : 'ru'),
          supportedLocales: const [Locale('ru'), Locale('zh')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          theme: theme.copyWith(
            textTheme: theme.textTheme.apply(
              fontFamilyFallback: const ['TerminalCJK'],
            ),
          ),
          home: const Scaffold(body: ProfileScreen()),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return key;
}

void main() {
  setUpAll(() async {
    await loadPixsoFonts();
    final path = kIsWeb
        ? ''
        : Platform.environment['PROFILE_TEST_ZH_FONT'] ?? '';
    if (path.isNotEmpty) {
      final font = FontLoader('TerminalCJK');
      font.addFont(File(path).readAsBytes().then(ByteData.sublistView));
      await font.load();
    }
  });

  testWidgets('unavailable current terminal survives an unrelated edit', (
    tester,
  ) async {
    final api = _Api(options: []);
    final key = await _pump(tester, api);
    expect(find.text('Южные ворота'), findsOneWidget);
    await _tap(tester, find.text('Изменить'));
    expect(_inside('Южные ворота'), findsOneWidget);
    expect(_inside('Люблино'), findsNothing);
    expect(_inside('19 километр'), findsNothing);
    await savePixsoRender(tester, key, 'empty-preserved-ru');
    await tester.enterText(find.byType(TextField).last, 'new@example.test');
    await _tap(tester, _inside('Сохранить'));
    expect(api.writes.single, {'email': 'new@example.test'});
    expect(find.text('Южные ворота'), findsOneWidget);
    expect(find.text('new@example.test'), findsOneWidget);
  });
  testWidgets('market id changes and clears once, even on a double tap', (
    tester,
  ) async {
    final api = _Api()..hold = Completer<void>();
    final key = await _pump(tester, api);
    await _tap(tester, find.text('Изменить'));
    await _tap(tester, _inside('Северный терминал'));
    await savePixsoRender(tester, key, 'selected-ru');
    final button = _inside('Сохранить');
    await tester.tap(button);
    await tester.tap(button);
    await tester.pump();
    expect(api.writes.single['terminalMarketId'], 12);
    expect(api.writes.single.containsKey('terminal'), isFalse);
    api.hold!.complete();
    await tester.pumpAndSettle();
    expect(_sheet, findsNothing);
    expect(find.text('Северный терминал'), findsOneWidget);
    AppToast.hide();
    await tester.pumpAndSettle();
    await _tap(tester, find.text('Изменить'));
    await _tap(tester, _inside('Не выбрано'));
    await _tap(tester, _inside('Сохранить'));
    expect(api.writes.last, {'terminalMarketId': null});
  });
  testWidgets('profile without a directory keeps legacy terminal choices', (
    tester,
  ) async {
    final api = _Api(options: null);
    await _pump(tester, api);
    expect(find.text('Люблино'), findsOneWidget);
    await _tap(tester, find.text('Изменить'));
    await _tap(tester, _inside('19 километр'));
    await _tap(tester, _inside('Сохранить'));
    expect(api.writes.single['terminal'], 'km19');
    expect(api.writes.single.containsKey('terminalMarketId'), isFalse);
  });
  for (final zh in [false, true]) {
    final language = zh ? 'zh' : 'ru';
    testWidgets(
      '409 keeps the opening version and draft through terminal reload $language',
      (tester) async {
        final api = _Api()
          ..updatedAt = '2026-01-01T08:00:00.123456+08:00'
          ..conflict = true;
        await _pump(tester, api, zh: zh);
        final edit = find.text(zh ? '编辑' : 'Изменить');
        final save = _inside(zh ? '保存' : 'Сохранить');
        await _tap(tester, edit);
        await tester.enterText(
          find.byType(TextField).last,
          'draft@example.test',
        );
        await _tap(tester, _inside(zh ? '北方提货站' : 'Северный терминал'));
        api.updatedAt = '2026-01-01T00:00:01.000Z';
        await _tap(tester, save);
        expect(api.writes.single, {
          'email': 'draft@example.test',
          'terminalMarketId': 12,
          'expectedUpdatedAt': '2026-01-01T00:00:00.123Z',
        });
        api
          ..updatedAt = '2026-01-01T00:00:02.000Z'
          ..email = 'staff@example.test';
        await _tap(tester, save);
        expect(api.writes.last, {
          'email': 'draft@example.test',
          'expectedUpdatedAt': '2026-01-01T00:00:00.123Z',
        });
        expect(api.reads, 3);
        expect(_inside('draft@example.test'), findsOneWidget);
        expect(find.textContaining('raw diagnostic'), findsNothing);
        expect(
          find
              .textContaining(zh ? '请重新打开' : 'Откройте форму заново')
              .hitTestable(),
          findsOneWidget,
        );
        await _tap(tester, _inside(zh ? '取消' : 'Отмена'));
        await _tap(tester, find.text(zh ? '放弃更改' : 'Отменить изменения'));
        expect(find.text('staff@example.test'), findsOneWidget);
        await _tap(tester, edit);
        expect(_inside('staff@example.test'), findsOneWidget);
        await tester.enterText(
          find.byType(TextField).last,
          'checked@example.test',
        );
        await _tap(tester, save);
        expect(api.writes.last, {
          'email': 'checked@example.test',
          'expectedUpdatedAt': '2026-01-01T00:00:02.000Z',
        });
        expect(_sheet, findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
    testWidgets(
      '409 refreshes unavailable markets and preserves draft $language',
      (tester) async {
        final api = _Api()..conflict = true;
        final key = await _pump(tester, api, zh: zh);
        expect(find.text(zh ? '南门' : 'Южные ворота'), findsOneWidget);
        await _tap(tester, find.text(zh ? '编辑' : 'Изменить'));
        await tester.enterText(find.byType(TextField).first, 'Анна Иванова');
        await tester.enterText(
          find.byType(TextField).last,
          'draft@example.test',
        );
        final selected = _inside(zh ? '北方提货站' : 'Северный терминал');
        await _tap(tester, selected);
        final save = _inside(zh ? '保存' : 'Сохранить');
        await _tap(tester, save);
        expect(api.reads, 2);
        expect(api.writes.single['terminalMarketId'], 12);
        expect(
          _inside(
            zh ? '此提货站已不可用' : 'Этот терминал больше недоступен',
          ).hitTestable(),
          findsOneWidget,
        );
        expect(find.textContaining('raw diagnostic'), findsNothing);
        expect(selected, findsNothing);
        expect(_inside('Западный склад'), findsOneWidget);
        expect(_inside('Анна Иванова'), findsOneWidget);
        expect(_inside('draft@example.test'), findsOneWidget);
        await savePixsoRender(tester, key, 'refresh-$language');
        await _tap(tester, _inside('Западный склад'));
        await _tap(tester, save);
        expect(api.writes.last, {
          'fullName': 'Анна Иванова',
          'email': 'draft@example.test',
          'terminalMarketId': 15,
        });
        expect(_sheet, findsNothing);
        expect(find.text('Западный склад'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('long terminal and keyboard at 320, 130% $language', (
      tester,
    ) async {
      final api = _Api(current: null);
      final key = await _pump(tester, api, zh: zh, small: true);
      await _tap(tester, find.text(zh ? '编辑' : 'Изменить'));
      final title = zh ? _long['nameZh'] as String : _long['name'] as String;
      final save = _inside(zh ? '保存' : 'Сохранить');
      await tester.tap(find.byType(TextField).first);
      await tester.pump();
      tester.view.viewInsets = const FakeViewPadding(bottom: 220);
      await tester.pumpAndSettle();
      expectFocusedCaretAboveIme(tester, find.byType(EditableText).first);
      await tester.ensureVisible(find.byType(TextField).last);
      await tester.pumpAndSettle();
      await tester.tap(find.byType(TextField).last);
      await tester.pumpAndSettle();
      expectFocusedCaretAboveIme(tester, find.byType(EditableText).last);
      expect(save.hitTestable(), findsOneWidget);
      expect(tester.getBottomLeft(save).dy, lessThan(348));
      await savePixsoRender(tester, key, 'keyboard-$language');
      await _tap(tester, _inside(title));
      expect(tester.testTextInput.isVisible, isFalse);
      tester.view.viewInsets = FakeViewPadding.zero;
      await tester.pumpAndSettle();
      await tester.ensureVisible(_inside(title));
      await tester.pumpAndSettle();
      await savePixsoRender(tester, key, 'long-$language');
      await _tap(tester, save);
      expect(api.writes.single['terminalMarketId'], 13);
      expect(find.text(title), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('an empty directory never exposes legacy choices', (
    tester,
  ) async {
    final api = _Api(current: null, options: []);
    await _pump(tester, api, zh: true);
    await _tap(tester, find.text('编辑'));
    expect(_inside('暂无可选提货站。'), findsOneWidget);
    expect(_inside('柳布利诺'), findsNothing);
    expect(_inside('19 公里'), findsNothing);
    await _tap(tester, _inside('保存'));
    expect(api.writes, isEmpty);
    expect(_sheet, findsNothing);
  });

  testWidgets(
    'reverting to the same market clears the dirty flag and skips terminal fields',
    (tester) async {
      final api = _Api(current: _active);
      await _pump(tester, api);
      await _tap(tester, find.text('Изменить'));
      await _tap(tester, _inside('Не выбрано'));
      await _tap(tester, _inside('Отмена'));
      expect(find.text('Отменить изменения?'), findsOneWidget);
      await _tap(tester, find.text('Остаться'));
      await _tap(tester, _inside('Северный терминал'));
      await _tap(tester, _inside('Сохранить'));
      expect(api.writes, isEmpty);
      expect(_sheet, findsNothing);
    },
  );

  testWidgets(
    'switching client while editing closes the previous terminal form',
    (tester) async {
      final api = _Api();
      await _pump(tester, api);
      await _tap(tester, find.text('Изменить'));
      await _tap(tester, _inside('Северный терминал'));
      final scope = ProviderScope.containerOf(tester.element(_sheet));
      api
        ..client = 18
        ..current = _next
        ..options = [_next];
      (scope.read(authProvider.notifier) as _Auth).switchClient();
      await tester.pumpAndSettle();
      expect(_sheet, findsNothing);
      expect(api.reads, 2);
      expect(scope.read(clientProfileProvider).value?.id, 18);
      expect(scope.read(clientProfileProvider).value?.terminalMarket?.id, 15);
      expect(find.text('Южные ворота'), findsNothing);
      expect(find.text('Западный склад'), findsOneWidget);
      await _tap(tester, find.text('Изменить'));
      expect(_inside('Северный терминал'), findsNothing);
      expect(_inside('Западный склад'), findsOneWidget);
      expect(api.writes, isEmpty);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'a cached form receives the latest directory without clearing the draft',
    (tester) async {
      final api = _Api()..holdRead = Completer<void>();
      await _pump(
        tester,
        api,
        cached: {
          'id': 17,
          'agent': {'id': 7, 'name': 'Partner'},
          'fullName': 'Анна Смирнова',
          'email': api.email,
          'terminalMarkets': [_next],
        },
      );
      await _tap(tester, find.text('Изменить'));
      expect(_inside('Западный склад'), findsOneWidget);
      await tester.enterText(find.byType(TextField).last, 'draft@example.test');
      api.holdRead!.complete();
      await tester.pumpAndSettle();
      expect(_inside('Северный терминал'), findsOneWidget);
      expect(_inside('Западный склад'), findsNothing);
      expect(_inside('draft@example.test'), findsOneWidget);
      await _tap(tester, _inside('Сохранить'));
      expect(api.writes.single, {'email': 'draft@example.test'});
    },
  );

  testWidgets(
    'a lost GET after PATCH retains the new version for the next edit',
    (tester) async {
      final api = _Api()
        ..updatedAt = '2026-01-01T00:00:00.000Z'
        ..patchVersion = '2026-01-01T00:00:01.000Z';
      await _pump(tester, api);
      await _tap(tester, find.text('Изменить'));
      await _tap(tester, _inside('Северный терминал'));
      api.offline = true;
      await _tap(tester, _inside('Сохранить'));
      expect(_sheet, findsNothing);
      expect(api.reads, 2);
      await _tap(tester, find.text('Изменить'));
      await tester.enterText(find.byType(TextField).last, 'draft@example.test');
      api
        ..offline = false
        ..updatedAt = '2026-01-01T00:00:02.000Z'
        ..email = 'staff@example.test';
      await _tap(tester, _inside('Сохранить'));
      expect(api.writes.last, {
        'email': 'draft@example.test',
        'expectedUpdatedAt': '2026-01-01T00:00:01.000Z',
      });
      expect(api.writes, hasLength(2));
      expect(api.email, 'staff@example.test');
      expect(_inside('draft@example.test'), findsOneWidget);
      expect(find.textContaining('Откройте форму заново'), findsOneWidget);
    },
  );
  testWidgets(
    'a successful partial PATCH survives the next GET failing offline',
    (tester) async {
      final api = _Api()..updatedAt = '2026-01-01T00:00:00.000Z';
      await _pump(tester, api);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(ProfileScreen)),
      );
      await _tap(tester, find.text('Изменить'));
      await _tap(tester, _inside('Северный терминал'));
      api.offline = true;
      await _tap(tester, _inside('Сохранить'));
      expect(_sheet, findsNothing);
      expect(api.reads, 2);
      expect(find.text('Северный терминал'), findsOneWidget);
      final cached = container.read(clientProfileProvider).value!;
      expect(cached.updatedAt, isNull);
      expect(cached.terminalMarketId, 12);
      expect(cached.balance, 73);
      expect(cached.codes.single.code, '2A-DEMO');
      expect(cached.agent?.colorPrimary, '#425363');
    },
  );
}
