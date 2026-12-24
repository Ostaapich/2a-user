import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogisticcabineuser/src/core/network/api_client.dart';
import 'package:twoalogisticcabineuser/src/features/clients/application/client_codes_controller.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/client_warehouse.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/journey_parcel.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/live_scene.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/progress.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/warehouse_art.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/visits.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/visits_api.dart';

import '../../helpers/pixso_render.dart';

final _frame = GlobalKey();
const _player = '1234567890abcdef1234567890abcdef';
const _code = 'ABC123ABC123ABC123ABC123';
const _path = '/client/korobysh/visits';

List<Map<String, dynamic>> _dailyPlayers() => [
  for (var i = 0; i < 10; i++)
    {
      'id': i.toString().padLeft(32, '0'),
      'alias': (0xAC2100 + i * 0x7025).toRadixString(16).toUpperCase(),
      'helped': i == 0,
    },
];

Map<String, dynamic> _book({
  String? code,
  bool card = false,
  bool thanked = false,
}) => {
  'alias': 'AABBCC',
  'version': 5,
  'inviteCode': code,
  'day': '2026-12-15',
  'listed': code != null,
  'players': [
    {'id': _player, 'alias': 'BEEF12', 'helped': false},
  ],
  'cards': [
    if (card)
      {
        'id': 'in',
        'alias': 'BEEF12',
        'day': '2026-12-15',
        'incoming': true,
        'thanked': thanked,
        'canReturn': true,
      },
  ],
};
Map<String, dynamic> _hall({bool helped = false}) => {
  'alias': 'BEEF12',
  'visitToken': 'secret-token',
  'day': '2026-12-15',
  'helped': helped,
  'wear': [1, 8],
  'gear': [0, 1],
  'design': 3,
};

Map<String, dynamic> _rewardedHall() => {
  ..._hall(helped: true),
  'reward': {'coins': 2},
  'earnings': {
    'earnedToday': 2,
    'earnedMonth': 2,
    'earnedTotal': 2,
    'walletEarnedTotal': 2,
    'day': '2026-12-15',
    'tasks': [],
    'helped': 1,
  },
};

DioException _failure(int status) {
  final options = RequestOptions(path: _path);
  return DioException.badResponse(
    statusCode: status,
    requestOptions: options,
    response: Response(
      requestOptions: options,
      statusCode: status,
      data: {'message': 'never display'},
    ),
  );
}

class _Api extends Fake implements ApiClient, WalletGateway {
  String scope = 'player';
  Future<Map<String, dynamic>>? pendingBook;
  final calls = <Map<String, dynamic>>[];
  Map<String, dynamic> book = _book();
  FutureOr<Map<String, dynamic>> Function(String)? handle;
  int reads = 0;
  int? readError;
  int helped = 0;
  late GameProgress game;

  @override
  Future<WalletSnapshot> load({String? requestId}) async =>
      WalletSnapshot.fromJson({
        'balance': 0,
        'earnedTotal': 0,
        'walletEarnedTotal': 0,
        'version': 0,
        'enabled': false,
        'applied': false,
        'owned': [],
        'leaseEnd': null,
        'paidDay': null,
        'trips': 0,
        'day': '2026-12-15',
      });

  @override
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    expect(path, _path);
    expect(queryParameters, {'clientCodeId': 11});
    reads++;
    if (readError case final status?) throw _failure(status);
    final pending = pendingBook;
    pendingBook = null;
    return Response<T>(
      requestOptions: RequestOptions(path: path),
      data: (pending == null ? book : await pending) as T,
    );
  }

  @override
  Future<Response<T>> postOnce<T>(
    String path, {
    dynamic data,
    Options? options,
  }) async {
    expect(path, _path);
    calls.add(data as Map<String, dynamic>);
    expect(data['clientCodeId'], 11);
    final payload = await handle!(data['action'] as String);
    return Response<T>(
      requestOptions: RequestOptions(path: path),
      data: payload as T,
    );
  }
}

Future<void> _reveal(WidgetTester tester, Finder finder) async {
  if (finder.evaluate().isEmpty) {
    await tester.scrollUntilVisible(
      finder,
      300,
      scrollable: find.byType(Scrollable).first,
    );
  }
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await _reveal(tester, finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _open(
  WidgetTester tester,
  _Api api, {
  bool zh = false,
  Size size = const Size(320, 568),
  double textScale = 1,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
  final game = api.game = GameProgress()
    ..complete(Need.food)
    ..buy(Goods.scarf)
    ..serverRewards = true;
  if (api.book['wallet'] == true) {
    game.wallet = api;
    await game.refreshWallet();
    expect(game.visibleCoins, 0);
  }
  await tester.pumpWidget(
    RepaintBoundary(
      key: _frame,
      child: ProviderScope(
        overrides: [
          warehouseScopeProvider.overrideWith((_) => api.scope),
          activeClientCodeIdProvider.overrideWithValue(11),
          apiClientProvider.overrideWithValue(api),
        ],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          locale: Locale(zh ? 'zh' : 'ru'),
          supportedLocales: const [Locale('ru'), Locale('zh')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: Builder(
            builder: (ctx) => Scaffold(
              body: TextButton(
                onPressed: () => showWarehouseVisits(
                  ctx,
                  game: game,
                  helped: () {
                    api.helped++;
                    game.recordGuestHelp();
                  },
                ),
                child: const Text('launch'),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.runAsync(() async {
    await precacheImage(WarehouseArt.hudSheet, _frame.currentContext!);
    await precacheImage(WarehouseArt.zoneSheet, _frame.currentContext!);
  });
  await _tap(tester, find.text('launch'));
}

Future<void> _enter(WidgetTester tester) async {
  expect(find.byType(TextField), findsNothing);
  await _tap(tester, find.byKey(const ValueKey('visit-$_player')));
}

Future<void> _startHelp(WidgetTester tester, _Api api) async {
  await _open(tester, api);
  await _enter(tester);
  await _tap(tester, find.byKey(const ValueKey('visit-dock')));
  final help = find.byKey(const ValueKey('visit-help'));
  await tester.ensureVisible(help);
  await tester.tap(help);
  await tester.pump();
  expect(api.calls.last['action'], 'help');
}

void main() {
  setUpAll(() async {
    await loadPixsoFonts();
    if (kIsWeb || !Platform.isMacOS) return;
    for (final (family, filename) in const [
      ('STHeiti', 'Hiragino Sans GB.ttc'),
      ('PingFang SC', 'STHeiti Medium.ttc'),
    ]) {
      final cjk = File('/System/Library/Fonts/$filename');
      if (!cjk.existsSync()) continue;
      final face = FontLoader(family);
      face.addFont(cjk.readAsBytes().then(ByteData.sublistView));
      await face.load();
    }
  });
  Finder key(String name) => find.byKey(ValueKey(name));
  Future<void> sortBoxes(WidgetTester tester, int seed) async {
    final rows = JourneyParcel.practice(seed).sortingRows;
    await _tap(tester, key('lesson-cell-${rows.first % 9}'));
    for (final row in rows) {
      await _tap(tester, key('lesson-cell-${row - 1}'));
    }
  }

  testWidgets(
    'Fictional visit sorts three parcels without help, refresh or payout',
    (tester) async {
      final api = _Api();
      api.book['players'] = [];
      await _open(tester, api, zh: true, textScale: 1.25);
      final before = api.game.encode();
      await tester.runAsync(() async {
        await precacheImage(
          const AssetImage('assets/korobysh/professions.png'),
          _frame.currentContext!,
        );
      });
      await _tap(tester, key('visit-demo'));
      await savePixsoRender(tester, _frame, 'visit-demo-zh-320');
      await sortBoxes(tester, 0);
      await _tap(tester, key('demo-return'));
      expect(api.calls, isEmpty);
      expect(api.reads, 1);
      expect(api.game.encode(), before);
      expect(api.helped, 0);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'Real sorting is optional, never sends on the last box and reconciles a lost reply',
    (tester) async {
      final api = _Api();
      api.book['sorting'] = true;
      api.handle = (action) => switch (action) {
        'visit' => _hall(),
        'check' => _rewardedHall(),
        'help' => throw _failure(503),
        _ => throw StateError(action),
      };
      await _open(tester, api, size: const Size(390, 844));
      await _enter(tester);
      await _tap(tester, key('visit-dock'));
      expect(key('visit-help'), findsOneWidget);
      await tester.runAsync(() async {
        await precacheImage(modelPreview('visit'), _frame.currentContext!);
      });
      await _tap(tester, key('visit-sort'));
      expect(key('visit-help'), findsNothing);
      await savePixsoRender(tester, _frame, 'visit-sort-ru');
      await sortBoxes(tester, 15 + 0xBEEF12);
      expect(api.calls.length, 1);
      expect(api.helped, 0);
      await _reveal(tester, key('visit-help'));
      await tester.tap(key('visit-help'));
      await tester.tap(key('visit-help'));
      await tester.pumpAndSettle();
      expect(api.calls.map((c) => c['action']), ['visit', 'help', 'check']);
      expect(api.calls[1]['sorted'], true);
      expect(api.helped, 1);
      expect(key('visit-help'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('Card variants preserve ordinary and legacy visits', (
    tester,
  ) async {
    final api = _Api();
    api.book = _book(card: true);
    api.book['cards'][0]['sorted'] = true;
    api.handle = (action) => action == 'visit' ? _hall() : _rewardedHall();
    await _open(tester, api);
    await _reveal(tester, find.textContaining('Все три коробки'));
    await _enter(tester);
    await _tap(tester, key('visit-dock'));
    expect(key('visit-sort'), findsNothing);
    await _tap(tester, key('visit-help'));
    expect(api.calls.last.containsKey('sorted'), false);
    expect(api.helped, 1);
  });

  testWidgets('RU empty board keeps real neighbours separate from the demo', (
    tester,
  ) async {
    final api = _Api();
    api.book['players'] = [];
    await _open(tester, api, size: const Size(500, 815));
    expect(find.byType(TextField), findsNothing);
    expect(find.byKey(const ValueKey('visit-open')), findsNothing);
    await savePixsoRender(tester, _frame, 'visits-empty-ru');
    expect(find.textContaining('Линь'), findsNothing);
    expect(find.byKey(const ValueKey('visit-next')), findsNothing);
    await _tap(tester, find.byKey(const ValueKey('refresh-neighbours')));
    expect(api.reads, 2);
    await _tap(tester, find.byType(BackButton));
    expect(find.text('launch'), findsOneWidget);
    expect(api.calls, isEmpty);
    expect(tester.takeException(), isNull);
  });

  for (final zh in [false, true]) {
    testWidgets(
      zh
          ? 'ZH small phone with large text supports thanks and a return visit'
          : 'RU daily board supports thanks and a return visit',
      (tester) async {
        Map<String, dynamic> book({bool thanked = false}) =>
            _book(code: _code, card: true, thanked: thanked)
              ..['players'] = _dailyPlayers();
        final api = _Api()..book = book();
        api.handle = (action) => switch (action) {
          'thank' => api.book = book(thanked: true),
          'return' => _hall(),
          _ => throw StateError(action),
        };
        await _open(
          tester,
          api,
          zh: zh,
          size: zh ? const Size(320, 568) : const Size(500, 815),
          textScale: zh ? 1.4 : 1,
        );
        final locale = zh ? 'zh-large' : 'ru';
        expect(find.text('1 / 10'), findsOneWidget);
        expect(find.text(_code), findsNothing);
        await savePixsoRender(tester, _frame, 'visits-open-$locale');
        final thank = find.text(zh ? '发送感谢' : 'Поблагодарить');
        await _reveal(tester, thank);
        await savePixsoRender(tester, _frame, 'visits-card-$locale');
        await _tap(tester, thank);
        expect(
          find.text(zh ? '你已发送感谢' : 'Вы поблагодарили друга'),
          findsOneWidget,
        );
        expect(thank, findsNothing);
        await _tap(tester, find.text(zh ? '回访' : 'Навестить в ответ'));
        expect(find.byType(LiveScene), findsOneWidget);
        await _tap(tester, find.text(zh ? '回到我的仓库' : 'Вернуться к себе'));
        expect(find.text('launch'), findsOneWidget);
        expect(api.calls.map((call) => call['action']), ['thank', 'return']);
        expect(api.calls.every((call) => call['cardId'] == 'in'), isTrue);
        expect(tester.takeException(), isNull);
      },
    );
  }

  for (final zh in [false, true]) {
    testWidgets('Visit rewards respect shipment coins arriving late ($zh)', (
      tester,
    ) async {
      final api = _Api();
      await _open(tester, api, zh: zh, size: const Size(390, 844));
      final game = api.game;
      void update(int shipments, int month) {
        game.reconcile(
          GameEarnings.fromJson({
            'day': gameDate(game.day),
            'earnedToday': 0,
            'shipmentCoinsToday': shipments,
            'earnedMonth': month,
            'earnedTotal': month,
            'tasks': [],
            'helped': 0,
          }),
        );
      }

      expect(find.text(' +2'), findsOneWidget);
      update(79, 79);
      await tester.pumpAndSettle();
      expect(find.text(' +1'), findsOneWidget);
      expect(find.text(' +2'), findsNothing);
      expect(
        find.textContaining(zh ? '还差 1 枚金币' : 'осталась 1 монета'),
        findsOneWidget,
      );
      api.handle = (action) => switch (action) {
        'visit' => _hall(),
        'help' => {
          ..._hall(helped: true),
          'reward': {'coins': 1},
          'earnings': {
            'day': gameDate(game.day),
            'earnedToday': 1,
            'shipmentCoinsToday': 79,
            'earnedMonth': 80,
            'earnedTotal': 80,
            'tasks': [],
            'helped': 1,
          },
        },
        _ => throw StateError(action),
      };
      await _enter(tester);
      await _tap(tester, find.byKey(const ValueKey('visit-dock')));
      await _tap(tester, find.byKey(const ValueKey('visit-help')));
      expect(
        find.textContaining(zh ? '获得 1 枚金币' : '+1 монета'),
        findsOneWidget,
      );
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.text(' +1'), findsNothing);
      expect(
        find.textContaining(zh ? '每日金币上限' : 'Лимит за день'),
        findsOneWidget,
      );
      update(80, 2000);
      await tester.pumpAndSettle();
      expect(
        find.textContaining(zh ? '本月金币上限' : 'Лимит за месяц'),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('visit-next')), findsOneWidget);
      await _tap(tester, find.byType(BackButton));
      expect(api.calls.map((call) => call['action']), ['visit', 'help']);
    });
  }

  testWidgets(
    'Daily board shows ten real neighbours and opens the last on a small phone',
    (tester) async {
      final api = _Api();
      api.book['players'] = _dailyPlayers();
      api.handle = (action) => _hall();
      await _open(tester, api);
      expect(find.text('1 / 10'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
      await savePixsoRender(tester, _frame, 'daily-neighbours');
      expect(find.textContaining('AC210'), findsNothing);
      final last = find.byKey(ValueKey('visit-${'9'.padLeft(32, '0')}'));
      await _tap(tester, last);
      expect(api.calls.single['playerId'], '9'.padLeft(32, '0'));
      await _tap(tester, find.text('Вернуться к себе'));
    },
  );
  test(
    'helping a player earns a lasting badge without minting local rewards',
    () {
      final game = GameProgress()
        ..recordGuestHelp()
        ..recordGuestHelp();
      final restored = GameProgress.decode(game.encode());
      expect(restored.milestones, {Milestone.helper});
      expect(restored.coins, 0);
      expect(restored.kg, 0);
    },
  );

  test('guest hall projects only the visible cosmetic slots', () {
    final room = GuestHall.fromJson({
      ..._hall(),
      'coins': 10000,
      'owned': ['mango'],
      'kg': 50,
    });
    expect(room.appearance.coins, 0);
    expect(room.appearance.milestones, isEmpty);
    expect(room.appearance.kg, 0);
    expect(room.appearance.owns(Goods.mango), isFalse);
    expect(room.appearance.activeIn(Department.wear), [1, 8]);
    expect(room.appearance.activeIn(Department.upgrades), [0, 1]);
    expect(room.appearance.activeIn(Department.design), [3]);
    expect(
      () => GuestHall.fromJson({..._hall(), 'alias': 'agent contact'}),
      throwsFormatException,
    );
  });

  testWidgets('a lost thank response refreshes the book without resending', (
    tester,
  ) async {
    final api = _Api()..book = _book(card: true);
    api.handle = (action) {
      api.book = _book(card: true, thanked: true);
      throw _failure(502);
    };
    await _open(tester, api);
    await _tap(tester, find.text('Поблагодарить'));
    expect(api.calls.single, {
      'clientCodeId': 11,
      'action': 'thank',
      'cardId': 'in',
    });
    expect(api.reads, 2);
    expect(find.text('Вы поблагодарили друга'), findsOneWidget);
    expect(find.text('Поблагодарить'), findsNothing);
    expect(find.textContaining('never display'), findsNothing);
  });

  testWidgets(
    'guest unloads once even after double tap and lost response, revoked guest returns home',
    (tester) async {
      final api = _Api();
      api.book['wallet'] = true;
      var checks = 0;
      api.handle = (action) {
        if (action == 'visit') return _hall();
        if (action == 'help') throw _failure(502);
        if (action == 'check' && ++checks == 1) {
          return _rewardedHall();
        }
        throw _failure(410);
      };
      await _open(tester, api);
      await _enter(tester);
      expect(api.calls.single, {
        'clientCodeId': 11,
        'action': 'visit',
        'playerId': _player,
      });
      expect(
        tester.widget<LiveScene>(find.byType(LiveScene)).game.uses(Goods.cap),
        isTrue,
      );
      await _tap(tester, find.byKey(const ValueKey('visit-dock')));
      final help = find.byKey(const ValueKey('visit-help'));
      await tester.ensureVisible(help);
      await tester.tap(help);
      await tester.tap(help);
      await tester.pumpAndSettle();
      expect(api.helped, 1);
      expect(api.game.coins, 2);
      expect(find.textContaining("+2 монеты"), findsOneWidget);
      expect(api.calls.map((call) => call['action']), [
        'visit',
        'help',
        'check',
      ]);
      expect(api.calls[1]['wallet'], isTrue);
      expect(api.calls.last.containsKey('wallet'), isFalse);
      expect(api.calls.last['visitToken'], 'secret-token');
      expect(find.textContaining('Открытка доставлена'), findsOneWidget);
      await tester.pump(const Duration(seconds: 25));
      await tester.pumpAndSettle();
      expect(checks, 2);
      expect(find.byType(LiveScene), findsNothing);
      expect(find.text('launch'), findsOneWidget);
      expect(find.textContaining('Ворота закрыты'), findsOneWidget);
      expect(find.textContaining('never display'), findsNothing);
    },
  );

  for (final lost in [false, true]) {
    testWidgets('help settles after returning home, response lost: $lost', (
      tester,
    ) async {
      final response = Completer<Map<String, dynamic>>();
      final api = _Api();
      api.book['wallet'] = true;
      api.handle = (action) => switch (action) {
        'visit' => response.isCompleted ? _rewardedHall() : _hall(),
        'help' => response.future,
        'check' => _rewardedHall(),
        _ => throw StateError(action),
      };
      await _startHelp(tester, api);
      final back = find.text('Вернуться к себе');
      await tester.ensureVisible(back);
      await tester.tap(back);
      await tester.pumpAndSettle();
      expect(find.text('launch'), findsOneWidget);
      expect(api.game.milestones, isNot(contains(Milestone.helper)));
      if (lost) {
        response.completeError(_failure(502));
      } else {
        response.complete(_rewardedHall());
      }
      await tester.pumpAndSettle();
      expect(api.calls.map((c) => c['action']), [
        'visit',
        'help',
        if (lost) 'check',
      ]);
      expect(api.game.visibleCoins, 2);
      expect(api.game.milestones, contains(Milestone.helper));
      await _tap(tester, find.text('launch'));
      await _enter(tester);
      await _tap(tester, find.text('Вернуться к себе'));
      expect(api.helped, 1);
      expect(api.game.visibleCoins, 2);
    });
  }

  testWidgets('late guest reward cannot cross a client change', (tester) async {
    final response = Completer<Map<String, dynamic>>();
    final api = _Api()
      ..handle = (action) => action == 'visit' ? _hall() : response.future;
    await _startHelp(tester, api);
    final back = find.text('Вернуться к себе');
    await tester.ensureVisible(back);
    await tester.tap(back);
    await tester.pumpAndSettle();
    api.scope = 'another-player';
    ProviderScope.containerOf(
      tester.element(find.text('launch')),
      listen: false,
    ).invalidate(warehouseScopeProvider);
    response.complete(_rewardedHall());
    await tester.pumpAndSettle();
    expect(api.helped, 0);
    expect(api.game.coins, 0);
    expect(api.game.milestones, isNot(contains(Milestone.helper)));
  });

  testWidgets('late help refreshes a stale board after tapping back', (
    tester,
  ) async {
    final response = Completer<Map<String, dynamic>>();
    final stale = Completer<Map<String, dynamic>>();
    final api = _Api()
      ..handle = (action) => action == 'visit' ? _hall() : response.future;
    await _startHelp(tester, api);
    api.pendingBook = stale.future;
    await tester.tap(find.byType(BackButton));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(api.reads, 2);
    api.book['players'][0]['helped'] = true;
    response.complete(_rewardedHall());
    await tester.pump();
    stale.complete(_book());
    await tester.pumpAndSettle();
    expect(find.text('1 / 1'), findsOneWidget);
    expect(api.helped, 1);
    expect(api.game.coins, 2);
    await _tap(tester, find.byType(BackButton));
  });

  testWidgets('resume check and delayed response confirm only once', (
    tester,
  ) async {
    final response = Completer<Map<String, dynamic>>();
    final api = _Api()
      ..handle = (action) => switch (action) {
        'visit' => _hall(),
        'help' => response.future,
        'check' => _rewardedHall(),
        _ => throw StateError(action),
      };
    await _startHelp(tester, api);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(api.helped, 1);
    response.complete(_rewardedHall());
    await tester.pumpAndSettle();
    expect(api.helped, 1);
    expect(api.game.coins, 2);
    expect(find.byKey(const ValueKey('visit-help')), findsNothing);
    await _tap(tester, find.text('Вернуться к себе'));
  });

  for (final checkFirst in [true, false]) {
    testWidgets(
      'Visit rewards respect a late unload when resume check predates it ($checkFirst)',
      (tester) async {
        final response = Completer<Map<String, dynamic>>();
        final check = Completer<Map<String, dynamic>>();
        final api = _Api()
          ..handle = (action) => switch (action) {
            'visit' => _hall(),
            'help' => response.future,
            'check' => check.future,
            _ => throw StateError(action),
          };
        await _startHelp(tester, api);
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.inactive,
        );
        await tester.pump();
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pump();
        if (checkFirst) {
          check.complete(_hall());
          await tester.pumpAndSettle();
          final help = find.byKey(const ValueKey('visit-help'));
          await tester.ensureVisible(help);
          await tester.tap(help);
          await tester.pump();
          expect(api.calls.where((c) => c['action'] == 'help'), hasLength(1));
          response.complete(_rewardedHall());
        } else {
          response.complete(_rewardedHall());
          await tester.pump();
          expect(find.byType(LiveScene), findsNothing);
          check.complete(_hall());
        }
        await tester.pumpAndSettle();
        expect(api.helped, 1);
        expect(api.game.coins, 2);
        expect(find.byKey(const ValueKey('visit-help')), findsNothing);
        expect(find.textContaining('+2 монеты'), findsOneWidget);
        await _tap(tester, find.text('Вернуться к себе'));
      },
    );
  }

  testWidgets('ZH offline mode offers recovery without fictitious neighbours', (
    tester,
  ) async {
    final api = _Api()..readError = 503;
    await _open(tester, api, zh: true);
    expect(find.byType(TextField), findsNothing);
    expect(api.calls, isEmpty);
    expect(find.textContaining('小林'), findsNothing);
    api.readError = null;
    await _tap(tester, find.text('刷新'));
    expect(find.text('今日邻居'), findsOneWidget);
  });

  testWidgets('guestbook can thank, visit back and block a player', (
    tester,
  ) async {
    final api = _Api()..book = _book(card: true);
    api.handle = (action) => switch (action) {
      'thank' => api.book = _book(card: true, thanked: true),
      'return' => _hall(),
      'block' => api.book = _book(),
      _ => throw StateError(action),
    };
    await _open(tester, api);
    await _tap(tester, find.text('Поблагодарить'));
    expect(find.text('Вы поблагодарили друга'), findsOneWidget);
    await _tap(tester, find.text('Навестить в ответ'));
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await _tap(tester, find.byTooltip('Заблокировать игрока'));
    await _tap(tester, find.text('Заблокировать'));
    expect(api.calls.map((call) => call['action']), [
      'thank',
      'return',
      'block',
    ]);
    expect(api.calls.every((call) => call['cardId'] == 'in'), isTrue);
    expect(find.byTooltip('Заблокировать игрока'), findsNothing);
  });

  testWidgets('after backgrounding the hall stays hidden until re-authorized', (
    tester,
  ) async {
    final check = Completer<Map<String, dynamic>>();
    final api = _Api()
      ..handle = (action) => action == 'visit' ? _hall() : check.future;
    await _open(tester, api);
    await _enter(tester);
    expect(find.byType(LiveScene), findsOneWidget);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump();
    expect(find.byType(LiveScene), findsNothing);
    await tester.pump(const Duration(minutes: 1));
    expect(api.calls.length, 1);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(find.byType(LiveScene), findsNothing);
    expect(api.calls.last['action'], 'check');
    check.complete(_hall());
    await tester.pumpAndSettle();
    expect(find.byType(LiveScene), findsOneWidget);
    await _tap(tester, find.text('Вернуться к себе'));
    expect(find.text('launch'), findsOneWidget);
    await tester.pump(const Duration(minutes: 1));
    expect(api.calls.length, 2);
  });

  testWidgets(
    'a neighbour who closes their gate disappears after a failed visit',
    (tester) async {
      final api = _Api();
      api.handle = (action) {
        api.book['players'] = [];
        throw _failure(410);
      };
      await _open(tester, api);
      await _enter(tester);
      expect(api.calls.single['action'], 'visit');
      expect(api.reads, 2);
      expect(find.byKey(const ValueKey('visit-$_player')), findsNothing);
      expect(find.textContaining('Ворота закрыты'), findsOneWidget);
      expect(find.byType(LiveScene), findsNothing);
    },
  );
}
