import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:twoalogisticcabineuser/src/core/network/api_client.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/warehouse_art.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/warehouse_game.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/merch_api.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/merch_panel.dart';

import '../../helpers/pixso_render.dart';

const _path = '/client/korobysh/merch';
const _scope = 'opaque-player-scope';
final _frame = GlobalKey();

const _receipt = {
  'id': '05d40245-b35e-4293-9462-16128767b336',
  'prize': 'opener',
  'cost': 40,
  'status': 'pending',
  'createdAt': '2026-12-16T11:00:00Z',
  'processedAt': null,
};

class _Http extends Fake implements ApiClient {
  _Http(this.journal);

  final GiftJournal journal;
  final reads = <Map<String, dynamic>>[];
  final posts = <Map<String, dynamic>>[];
  final data = <String, dynamic>{
    'stamps': 85,
    'earnedStamps': 85,
    'version': 0,
    'merchEnabled': true,
    'shipmentCoinsEnabled': true,
    'requests': [],
    'applied': false,
  };
  Completer<void>? delayed, delayedRead;
  (int, String)? readError, rejection;
  DioExceptionType? transportError;
  bool loseResponse = false;
  bool offline = false;
  bool committed = true;
  bool current = true;
  String? last;
  Never _fail((int, String) issue) {
    final req = RequestOptions(path: _path);
    throw DioException(
      requestOptions: req,
      type: DioExceptionType.badResponse,
      response: Response(
        requestOptions: req,
        statusCode: issue.$1,
        data: {'code': issue.$2, 'message': 'private'},
      ),
    );
  }

  Response<T> _value<T>(String? requestId) => Response<T>(
    requestOptions: RequestOptions(path: _path),
    data: {...data, 'applied': requestId != null && requestId == last} as T,
  );

  @override
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    expect(path, _path);
    reads.add(queryParameters!);
    await delayedRead?.future;
    if (readError case final issue?) _fail(issue);
    if (transportError case final type?) {
      throw DioException(
        requestOptions: RequestOptions(path: path),
        type: type,
      );
    }
    if (offline) throw TimeoutException('private');
    return _value(queryParameters['requestId'] as String?);
  }

  @override
  Future<Response<T>> postOnce<T>(
    String path, {
    dynamic data,
    Options? options,
  }) async {
    expect(path, _path);
    final body = Map<String, dynamic>.from(data as Map);
    posts.add(body);
    expect(body, {'clientCodeId': 14, ...journal.read()!.toJson()});
    await delayed?.future;
    if (rejection case final issue?) _fail(issue);
    if (committed) {
      last = body['requestId'] as String;
      final prize = Gift.parse(body['prize']);
      this.data['version'] = 1;
      this.data['stamps'] = 85 - prize.cost;
      this.data['requests'] = [
        {..._receipt, 'prize': prize.name, 'cost': prize.cost},
      ];
    }
    if (loseResponse) throw TimeoutException('private');
    return _value(body['requestId'] as String);
  }
}

Future<void> _open(
  WidgetTester tester,
  _Http api, {
  bool zh = false,
  bool settle = true,
  Size size = const Size(320, 568),
  double scale = 1,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    RepaintBoundary(
      key: _frame,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: warehouseTheme(),
        locale: Locale(zh ? 'zh' : 'ru'),
        supportedLocales: const [Locale('ru'), Locale('zh')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(scale),
            disableAnimations: true,
          ),
          child: child!,
        ),
        home: Scaffold(
          backgroundColor: warehousePaper,
          body: ListView(
            padding: const EdgeInsets.all(14),
            children: [
              MerchPanel(
                key: UniqueKey(),
                api: MerchApi(api, 14),
                clientCode: 'TEST-1',
                isCurrent: () => api.current,
                journal: api.journal,
              ),
            ],
          ),
        ),
      ),
    ),
  );
  if (settle) await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, String label) async {
  final target = find.text(label).first;
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() async {
    await loadPixsoFonts();
    // The test engine has no system fonts. Bind the supplied CJK test font
    // to warehouseTheme's first fallback to avoid the mock Ahem glyphs.
    const path = String.fromEnvironment('KOROBYSH_TEST_ZH_FONT');
    if (!kIsWeb && path.isNotEmpty) {
      final bytes = await File(path).readAsBytes();
      await (FontLoader(
        'PingFang SC',
      )..addFont(Future.value(ByteData.sublistView(bytes)))).load();
    }
  });
  late _Http api;
  late SharedPreferences prefs;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    api = _Http(GiftJournal(prefs, _scope));
  });

  test('cost, version, order and balance must be complete and consistent', () {
    expect(Gift.values.map((g) => g.cost), [40, 60, 80]);
    for (final data in [
      null,
      {},
      {...api.data, 'version': -1},
      {...api.data, 'stamps': 95},
      {...api.data, 'merchEnabled': null},
      {
        ...api.data,
        'version': 1,
        'requests': [
          {..._receipt, 'cost': 60},
        ],
      },
      {
        ...api.data,
        'version': 1,
        'requests': [
          {..._receipt, 'status': 'unknown'},
        ],
      },
    ]) {
      expect(() => MerchSnapshot.parse(data), throwsFormatException);
    }
    expect(
      () => GiftOrder.parse({
        'requestId': 'bad',
        'version': 0,
        'prize': 'opener',
      }),
      throwsFormatException,
    );
  });

  test(
    'the journal isolates player scopes and does not replace pending requests',
    () async {
      final order = GiftOrder(Gift.keychain, 42);
      await api.journal.record(order);
      final other = GiftJournal(prefs, 'someone-else');
      expect(other.read(), isNull);
      final restored = GiftJournal(prefs, _scope);
      expect(restored.read()!.toJson(), order.toJson());
      await expectLater(
        restored.record(GiftOrder(Gift.cap, 42)),
        throwsA(isA<GiftStorageError>()),
      );
      await restored.finish(GiftOrder(Gift.cap, 42));
      expect(restored.read()!.requestId, order.requestId);
      await restored.finish(order);
      expect(restored.read(), isNull);
    },
  );

  testWidgets(
    'opt-in rewards only show a loading card for an existing request',
    (tester) async {
      api.data['merchEnabled'] = false;
      api.data['shipmentCoinsEnabled'] = false;
      final loading = find.textContaining('Проверяем награды');
      api.delayedRead = Completer<void>();
      await _open(tester, api, settle: false);
      expect(api.reads, hasLength(1));
      expect(loading, findsNothing);
      api.delayedRead!.complete();
      await tester.pumpAndSettle();
      expect(loading, findsNothing);
      expect(find.byType(FilledButton), findsNothing);
      final order = GiftOrder(Gift.opener, 0);
      await api.journal.record(order);
      api.delayedRead = Completer<void>();
      await _open(tester, api, settle: false);
      expect(loading, findsOneWidget);
      api.delayedRead!.complete();
      await tester.pumpAndSettle();
      expect(loading, findsNothing);
      expect(api.reads.last['requestId'], order.requestId);
      expect(api.journal.read()!.requestId, order.requestId);
      expect(api.posts, isEmpty);
    },
  );

  testWidgets('legacy 404 and a disabled program do not advertise gifts', (
    tester,
  ) async {
    api.readError = (404, 'not_found');
    await _open(tester, api);
    expect(find.byType(FilledButton), findsNothing);
    expect(find.text('Подарки за марки'), findsNothing);
    api.readError = null;
    api.data['merchEnabled'] = false;
    await _open(tester, api);
    expect(find.text('Подарки за марки'), findsNothing);
    expect(find.textContaining('80 в день'), findsOneWidget);
    api.data['shipmentCoinsEnabled'] = false;
    await _open(tester, api);
    expect(find.textContaining('80 в день'), findsNothing);
    expect(api.posts, isEmpty);
  });

  testWidgets(
    'pending gift survives old API and is reconciled without another POST',
    (tester) async {
      final order = GiftOrder(Gift.opener, 0);
      await api.journal.record(order);
      api.readError = (404, 'not_found');
      await _open(tester, api, scale: 1.4);
      expect(
        find.textContaining('Сервис наград временно недоступен'),
        findsOneWidget,
      );
      expect(find.textContaining('подключение'), findsNothing);
      expect(find.text('Повторить заявку'), findsNothing);
      expect(api.journal.read()!.requestId, order.requestId);
      api.readError = null;
      api.last = order.requestId;
      api.data.addAll({
        'version': 1,
        'stamps': 45,
        'requests': [_receipt],
      });
      await _tap(tester, 'Проверить результат');
      expect(api.reads.map((r) => r['requestId']), [
        order.requestId,
        order.requestId,
      ]);
      expect(api.journal.read(), isNull);
      expect(find.textContaining('Заявка зарегистрирована'), findsOneWidget);
      expect(api.posts, isEmpty);
    },
  );

  for (final zh in [false, true]) {
    testWidgets(
      'rewards distinguish service, timeout, format and network errors (zh=$zh)',
      (tester) async {
        Future<void> check(String message) async {
          await _open(tester, api, zh: zh);
          expect(find.textContaining(message), findsOneWidget);
          expect(find.textContaining('Wi-Fi'), findsNothing);
          expect(find.textContaining('private'), findsNothing);
          expect(find.text(zh ? '刷新' : 'Обновить данные'), findsOneWidget);
        }

        api.readError = (503, 'merch_unavailable');
        await check(
          zh ? '发货奖励暂不可用' : 'Награды за отправки временно недоступны',
        );
        api.readError = null;
        final timeout = zh ? '奖励服务响应超时' : 'Сервис наград не ответил вовремя';
        api.offline = true;
        await check(timeout);
        api.offline = false;
        api.transportError = DioExceptionType.connectionTimeout;
        await check(timeout);
        api.transportError = DioExceptionType.connectionError;
        await _open(tester, api, zh: zh);
        expect(find.textContaining('Wi-Fi'), findsOneWidget);
        api.transportError = null;
        api.data['earnedStamps'] = -1;
        await check(zh ? '无法读取奖励信息' : 'Не удалось прочитать данные о наградах');
        expect(api.posts, isEmpty);
      },
    );
  }

  testWidgets(
    'disabled gift program keeps its history and returned stamps visible',
    (tester) async {
      api.data.addAll({
        'merchEnabled': false,
        'version': 1,
        'requests': [
          {
            ..._receipt,
            'status': 'cancelled',
            'processedAt': '2026-12-16T12:00:00Z',
          },
        ],
      });
      await _open(tester, api);
      expect(find.textContaining('возвращено 40'), findsOneWidget);
      expect(find.textContaining('приостановил'), findsOneWidget);
      expect(find.text('Кепка'), findsNothing);
    },
  );

  testWidgets('a locked gift and a cancelled review never create an order', (
    tester,
  ) async {
    api.data['stamps'] = 40;
    await _open(tester, api);
    await _tap(tester, 'Кепка');
    expect(find.text('Подтвердить заявку'), findsNothing);
    await _tap(tester, 'Открывашка');
    await _tap(tester, 'Назад');
    expect(api.journal.read(), isNull);
    expect(api.posts, isEmpty);
  });

  for (final zh in [true, false]) {
    testWidgets('mobile review and one submission ${zh ? 'ZH large' : 'RU'}', (
      tester,
    ) async {
      api.delayed = Completer<void>();
      await _open(tester, api, zh: zh, scale: zh ? 1.4 : 1);
      expect(api.reads.single, {'clientCodeId': 14});
      await savePixsoRender(tester, _frame, zh ? 'merch-zh' : 'merch-ru');
      await _tap(tester, zh ? '钥匙扣' : 'Брелок');
      expect(api.posts, isEmpty);
      expect(find.textContaining('TEST-1'), findsWidgets);
      await savePixsoRender(tester, _frame, zh ? 'review-zh' : 'review-ru');
      final confirm = find.text(zh ? '确认申请' : 'Подтвердить заявку');
      await tester.ensureVisible(confirm);
      await tester.pumpAndSettle();
      await tester.tap(confirm);
      await tester.tap(confirm);
      await tester.pump();
      expect(api.posts, hasLength(1));
      expect(api.posts.single['prize'], 'keychain');
      expect(api.posts.single['version'], 0);
      expect(api.journal.read()!.requestId, api.posts.single['requestId']);
      api.delayed!.complete();
      await tester.pumpAndSettle();
      expect(find.text('25'), findsOneWidget);
      expect(
        find.textContaining(zh ? '待处理' : 'На рассмотрении'),
        findsOneWidget,
      );
      expect(api.journal.read(), isNull);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('lost response reconciles by UUID without a second purchase', (
    tester,
  ) async {
    api.loseResponse = true;
    await _open(tester, api);
    await _tap(tester, 'Кепка');
    await _tap(tester, 'Подтвердить заявку');
    expect(api.reads.last, {
      'clientCodeId': 14,
      'requestId': api.posts.single['requestId'],
    });
    expect(api.journal.read(), isNull);
    expect(find.text('5'), findsOneWidget);
    expect(find.textContaining('Заявка зарегистрирована'), findsOneWidget);
  });

  testWidgets(
    'pending survives navigation and offline reads, retry keeps the exact original UUID and body',
    (tester) async {
      api.committed = false;
      api.loseResponse = true;
      await _open(tester, api);
      await _tap(tester, 'Брелок');
      api.offline = true;
      await _tap(tester, 'Подтвердить заявку');
      final first = api.posts.single;
      expect(api.journal.read()!.requestId, first['requestId']);
      expect(find.textContaining('private'), findsNothing);
      expect(find.textContaining('не ответил вовремя'), findsOneWidget);
      expect(find.text('Проверить результат'), findsOneWidget);
      api.offline = false;
      api.committed = true;
      api.loseResponse = false;
      await _open(tester, api);
      expect(api.reads.last['requestId'], first['requestId']);
      expect(api.posts, hasLength(1));
      await _tap(tester, 'Повторить заявку');
      expect(api.posts, [first, first]);
      expect(api.journal.read(), isNull);
    },
  );

  testWidgets(
    'switching the active code during a write leaves recovery to the original player',
    (tester) async {
      api.delayed = Completer<void>();
      await _open(tester, api);
      await _tap(tester, 'Открывашка');
      await tester.tap(find.text('Подтвердить заявку'));
      await tester.pump();
      api.current = false;
      api.delayed!.complete();
      await tester.pumpAndSettle();
      expect(find.text('Подарки за марки'), findsNothing);
      expect(api.journal.read(), isNotNull);
      api.current = true;
      await _open(tester, api);
      expect(api.journal.read(), isNull);
      expect(api.posts, hasLength(1));
    },
  );

  testWidgets(
    'rejection refreshes balance and leaves the merch history alone',
    (tester) async {
      api.rejection = (409, 'merch_disabled');
      await _open(tester, api);
      await _tap(tester, 'Брелок');
      api.data['merchEnabled'] = false;
      await _tap(tester, 'Подтвердить заявку');
      expect(api.journal.read(), isNull);
      expect(api.posts, hasLength(1));
      expect(find.textContaining('приостановил'), findsOneWidget);
      expect(find.text('Кепка'), findsNothing);
    },
  );

  testWidgets(
    'bad storage, expired session and a removed client code all block submissions',
    (tester) async {
      api.readError = (401, 'unauthorized');
      await _open(tester, api);
      expect(find.textContaining('Сессия'), findsOneWidget);
      api.readError = (404, 'client_code_not_found');
      await _open(tester, api);
      expect(find.textContaining('код недоступен'), findsOneWidget);
      await prefs.setString('warehouse.gift.v1.$_scope', 'garbage');
      await _open(tester, api);
      expect(find.textContaining('сохранение заявки'), findsOneWidget);
      expect(find.textContaining('garbage'), findsNothing);
      expect(api.posts, isEmpty);
    },
  );
}
