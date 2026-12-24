import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogisticcabineuser/src/core/network/api_client.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/game_panel.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/product_picture.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/progress.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/warehouse_art.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/warehouse_game.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/warehouse_header.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/wallet_panel.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/wallet_api.dart';

import '../../helpers/pixso_render.dart';

const _path = '/client/korobysh/wallet';
DateTime _now() => DateTime.utc(2026, 12, 15, 1);

class _Api extends Fake implements ApiClient {
  final state = <String, dynamic>{
    'balance': 1015,
    'earnedTotal': 2500,
    'walletEarnedTotal': 1015,
    'version': 0,
    'enabled': true,
    'owned': <String>[],
    'leaseEnd': null,
    'paidDay': null,
    'trips': 0,
    'day': '2026-12-15',
    'gateOpen': true,
    'gateVersion': 4,
  };
  final posts = <Map<String, dynamic>>[], reads = <Map<String, dynamic>>[];
  final gates = <(bool, int)>[];
  int exchanges = 0;
  String? lastRequest, saved;
  bool loseResponse = false, offline = false;
  bool delayCommit = false;
  Completer<void>? delayedRead;
  (int, String)? readError, rejection;

  GameProgress attach([GameProgress? previous]) =>
      (previous ?? GameProgress(clock: _now))
        ..serverRewards = true
        ..wallet = WalletApi(
          this,
          84,
          onExchange: () => exchanges++,
          onGate: (open, version) => gates.add((open, version)),
        )
        ..saveWallet = (data) async {
          saved = data;
        };

  Never fail((int, String) error) {
    final request = RequestOptions(path: _path);
    throw DioException(
      requestOptions: request,
      response: Response(
        requestOptions: request,
        statusCode: error.$1,
        data: {'code': error.$2},
      ),
    );
  }

  Response<T> reply<T>(String? id) => Response<T>(
    requestOptions: RequestOptions(path: _path),
    data: {...state, 'applied': id != null && lastRequest == id} as T,
  );
  @override
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    reads.add(queryParameters!);
    expect(path, _path);
    await delayedRead?.future;
    if (readError case final error?) fail(error);
    if (offline) throw TimeoutException('offline');
    return reply<T>(queryParameters['requestId'] as String?);
  }

  @override
  Future<Response<T>> postOnce<T>(
    String path, {
    dynamic data,
    Options? options,
  }) async {
    posts.add(Map<String, dynamic>.from(data as Map));
    expect(path, _path);
    expect(saved, contains(data['requestId']));
    if (delayCommit) throw TimeoutException('before server lock');
    if (rejection case final error?) fail(error);
    final item = data['item'];
    var cost = 1000;
    if (item == 'rent') {
      cost = 100;
      state['leaseEnd'] = '2026-12-22';
    } else if (item == 'dispatch') {
      cost = 15;
      state['trips'] = 1;
      state['paidDay'] = state['day'];
    } else if (item != null) {
      cost = Goods.values.byName(item as String).price;
      (state['owned'] as List<String>).add(item);
    }
    state['balance'] = (state['balance'] as int) - cost;
    state['version'] = (state['version'] as int) + 1;
    lastRequest = data['requestId'] as String;
    if (loseResponse) throw TimeoutException('reply dropped');
    return reply<T>(lastRequest);
  }
}

GameEarnings _summary(int gross, int credited) => GameEarnings.fromJson({
  'day': '2026-12-15',
  'earnedTotal': gross,
  'walletEarnedTotal': credited,
  'tasks': ['food'],
  'helped': 0,
  'earnedToday': 15,
  'earnedMonth': 15,
});

void main() {
  test(
    'Early GET keeps the receipt until the delayed exchange commits',
    () async {
      final api = _Api()..delayCommit = true;
      api.state.addAll({'balance': 2000, 'walletEarnedTotal': 2000});
      final game = api.attach();
      await game.refreshWallet();
      expect(await game.spendWallet(version: 0), isFalse);
      final id = api.posts.single['requestId'] as String;
      expect(api.saved, contains(id));
      expect(game.pendingOrder?.requestId, id);
      expect(game.walletFailure, WalletFault.unconfirmed);
      expect(game.visibleCoins, isNull);
      expect(await game.spendWallet(version: 0, item: 'mango'), isFalse);
      final next = api.attach(GameProgress.decode(api.saved!, clock: _now));
      expect(next.canRetryWallet, isFalse);
      await next.refreshWallet();
      expect(next.canRetryWallet, isTrue);
      expect(next.pendingOrder?.requestId, id);
      api.lastRequest = id;
      api.state.addAll({'version': 1, 'balance': 1000});
      await next.refreshWallet();
      expect(api.reads.last['requestId'], id);
      expect(next.recoveredExchange, isTrue);
      expect(next.visibleCoins, 1000);
      expect(next.pendingWallet, isFalse);
      expect(api.saved, isNot(contains(id)));
      next.acknowledgeExchange();
      await next.refreshWallet();
      expect(next.recoveredExchange, isFalse);
      expect(api.exchanges, 1);
      expect(api.posts, hasLength(1));
    },
  );

  test(
    'Manual retry rechecks and reuses one command even on a double tap',
    () async {
      final api = _Api()..delayCommit = true;
      final game = api.attach();
      await game.refreshWallet();
      await game.spendWallet(version: 0);
      final order = game.pendingOrder!;
      api.delayCommit = false;
      expect(
        await Future.wait([game.retryWallet(order), game.retryWallet(order)]),
        [true, false],
      );
      expect(api.reads.last['requestId'], order.requestId);
      expect(api.posts, [api.posts.first, api.posts.first]);
      expect(game.visibleCoins, 15);
      expect(api.exchanges, 1);
      expect(await game.retryWallet(order), isFalse);
    },
  );

  test(
    'An intervening debit rules out a late commit of the old version',
    () async {
      final api = _Api()..delayCommit = true;
      final game = api.attach();
      await game.refreshWallet();
      await game.spendWallet(version: 0);
      final order = game.pendingOrder!;
      api.state.addAll({'version': 1, 'balance': 1000});
      expect(await game.retryWallet(order), isFalse);
      expect(game.pendingWallet, isFalse);
      expect(game.walletFailure, WalletFault.changed);
      expect(game.visibleCoins, 1000);
      expect(api.exchanges, 0);
      expect(api.posts, hasLength(1));
    },
  );

  test('A saved purchase without an item can never become an exchange', () {
    final order = WalletOrder(_Api().attach().wallet!.requestId(), 0, 'mango');
    expect(
      () => WalletOrder.fromJson(order.toJson()..remove('item')),
      throwsFormatException,
    );
    expect(
      () => WalletOrder.fromJson(order.toJson()..['action'] = 'exchange'),
      throwsFormatException,
    );
  });

  testWidgets(
    'No invented balance before wallet recovery, including after a credit',
    (tester) async {
      final api = _Api()..offline = true;
      final game = api.attach();
      await game.refreshWallet();
      game.reconcile(_summary(2500, 1015));
      expect(game.reconcile(_summary(2515, 1030)), 15);
      expect(game.visibleCoins, isNull);
      Future<void> render() => tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: WarehouseHeader(
              game: game,
              title: 'Склад',
              onStore: () {},
              onExit: null,
              freightAlbum: null,
            ),
          ),
        ),
      );
      await render();
      expect(find.text('…'), findsOneWidget);
      expect(find.text('0'), findsNothing);
      api.offline = false;
      api.state.addAll({
        'balance': 25,
        'walletEarnedTotal': 1030,
        'earnedTotal': 2515,
      });
      await game.refreshWallet();
      await render();
      expect(find.text('25'), findsOneWidget);
      expect(game.visibleCoins, 25);
      expect(api.posts, isEmpty);
    },
  );

  testWidgets(
    'Closing a loading review still refreshes the wallet without accessing disposed state',
    (tester) async {
      final api = _Api()..delayedRead = Completer<void>();
      final game = api.attach();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, refresh) =>
                  WalletEntry(game: game, changed: () => refresh(() {})),
            ),
          ),
        ),
      );
      await tester.tap(find.byKey(const ValueKey('wallet-entry')));
      await tester.pumpAndSettle();
      expect(game.walletBusy, isTrue);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.close_rounded), findsNothing);
      api.delayedRead!.complete();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(api.posts, isEmpty);
      expect(game.walletReady, isTrue);
      await tester.tap(find.byKey(const ValueKey('wallet-entry')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('wallet-confirm')), findsOneWidget);
    },
  );

  for (final buy in [true, false]) {
    testWidgets(
      'Unresolved ${buy ? 'purchase' : 'exchange'} has a separate explicit retry',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(320, 520);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        final api = _Api()..delayCommit = true;
        final game = api.attach();
        await game.refreshWallet();
        await game.spendWallet(version: 0, item: buy ? 'mango' : null);
        await tester.pumpWidget(
          MaterialApp(
            locale: Locale(buy ? 'ru' : 'zh'),
            supportedLocales: const [Locale('ru'), Locale('zh')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: Scaffold(
              body: WalletEntry(game: game, changed: () {}),
            ),
          ),
        );
        await tester.tap(find.byKey(const ValueKey('wallet-entry')));
        await tester.pumpAndSettle();
        expect(find.text(buy ? 'Проверка покупки' : '金币兑换'), findsOneWidget);
        if (buy) expect(find.text('1 бонусный кг'), findsNothing);
        final check = find.byKey(const ValueKey('wallet-confirm'));
        await tester.ensureVisible(check);
        await tester.tap(check);
        await tester.pumpAndSettle();
        expect(api.posts, hasLength(1));
        final repeat = find.byKey(const ValueKey('wallet-repeat'));
        await tester.ensureVisible(repeat);
        api.delayCommit = false;
        await tester.tap(repeat);
        await tester.pumpAndSettle();
        expect(
          find.text(buy ? 'Покупка подтверждена' : '已到账 1 奖励公斤'),
          findsOneWidget,
        );
        expect(api.posts, [api.posts.first, api.posts.first]);
        expect(api.exchanges, buy ? 0 : 1);
        expect(game.uses(Goods.mango), buy);
        expect(tester.takeException(), isNull);
      },
    );
  }

  test(
    'Only server coins fund purchases or exchange, while old clothes survive',
    () async {
      final api = _Api();
      final legacy = GameProgress(clock: _now)
        ..complete(Need.food)
        ..buy(Goods.scarf);
      final data = jsonDecode(legacy.encode()) as Map<String, dynamic>;
      data['coins'] = 9000;
      final game = api.attach(
        GameProgress.decode(jsonEncode(data), clock: _now),
      );
      expect(game.reconcile(_summary(2500, 1015)), 0);
      expect(game.buy(Goods.mango), isFalse);
      await game.refreshWallet();
      expect(game.coins, 1015);
      expect(game.uses(Goods.scarf), isTrue);
      expect(api.reads.single, {'clientCodeId': 84});
      expect(await game.spendWallet(version: 0, item: 'mango'), isTrue);
      expect(game.coins, 1000);
      expect(game.uses(Goods.mango), isTrue);
      expect(game.reaction?['kind'], 'food');
      expect(api.posts.single, {
        'clientCodeId': 84,
        'requestId': api.lastRequest,
        'action': 'buy',
        'item': 'mango',
        'version': 0,
      });
      expect(await game.spendWallet(version: 0), isFalse);
      expect(game.walletFailure, WalletFault.changed);
      expect(
        await Future.wait([
          game.spendWallet(version: 1),
          game.spendWallet(version: 1),
        ]),
        [true, false],
      );
      expect(api.exchanges, 1);
      expect(api.gates, [(true, 4), (true, 4), (true, 4)]);
      expect(api.posts.last, {
        'clientCodeId': 84,
        'requestId': api.lastRequest,
        'version': 1,
        'action': 'exchange',
      });
      expect(api.lastRequest, matches(RegExp(r'^[a-f0-9-]{36}$')));
      expect(game.coins, 0);
      expect(await game.spendWallet(version: 2), isFalse);
      expect(api.posts.length, 2);
    },
  );
  test(
    'Earnings race uses only credits from this session, never local history',
    () async {
      final api = _Api();
      final game = api.attach();
      await game.refreshWallet();
      expect(game.reconcile(_summary(2520, 1015)), 0);
      expect(game.reconcile(_summary(2535, 1030)), 15);
      await game.refreshWallet();
      expect(game.coins, 1030);
      expect(game.reconcile(_summary(2535, 1030)), 0);
      final data = jsonDecode(game.encode()) as Map<String, dynamic>;
      (data['wallet'] as Map)['credited'] = 5500;
      final restored = api.attach(
        GameProgress.decode(jsonEncode(data), clock: _now),
      );
      await restored.refreshWallet();
      expect(restored.coins, 1015);
      expect(() => _summary(1, 2), throwsFormatException);
    },
  );
  test(
    'A lost POST reply triggers one GET for the same UUID, never another debit',
    () async {
      final api = _Api()..loseResponse = true;
      final game = api.attach();
      await game.refreshWallet();
      expect(await game.spendWallet(version: 0), isTrue);
      expect(api.reads.last, {
        'clientCodeId': 84,
        'requestId': api.lastRequest,
      });
      expect(game.coins, 15);
      expect(api.exchanges, 1);
      expect(api.posts.length, 1);
      expect(game.pendingWallet, isFalse);
    },
  );
  test(
    'Offline receipt persists across restart, verification unlocks purchases',
    () async {
      final api = _Api()..loseResponse = true;
      final game = api.attach();
      await game.refreshWallet();
      api.offline = true;
      expect(await game.spendWallet(version: 0), isFalse);
      expect(game.pendingWallet, isTrue);
      expect(game.walletFailure, WalletFault.unconfirmed);
      expect(await game.spendWallet(version: 0, item: 'mango'), isFalse);
      final restored = api.attach(GameProgress.decode(api.saved!, clock: _now));
      expect(restored.pendingWallet, isTrue);
      api.offline = false;
      await restored.refreshWallet();
      expect(api.reads.last, {
        'clientCodeId': 84,
        'requestId': api.lastRequest,
      });
      expect(restored.recoveredExchange, isTrue);
      expect(restored.walletReady, isTrue);
      expect(restored.coins, 15);
      await restored.refreshWallet();
      expect(api.posts.length, 1);
      expect(api.exchanges, 1);
    },
  );
  test(
    'Missing code is forbidden, only missing route allows legacy play',
    () async {
      final api = _Api()..readError = (404, 'client_code_not_found');
      final game = api.attach();
      await game.refreshWallet();
      expect(game.walletFailure, WalletFault.forbidden);
      expect(game.usesWallet, isTrue);
      api.readError = (404, '');
      await game.refreshWallet();
      expect(game.usesWallet, isFalse);
      expect(await game.spendWallet(version: 0), isFalse);
      api.readError = null;
      await game.refreshWallet();
      api.readError = (404, '');
      await game.refreshWallet();
      expect(game.usesWallet, isTrue);
      expect(game.walletReady, isFalse);
    },
  );
  test(
    'Persist before sending and reconcile disabled exchange on conflict',
    () async {
      final api = _Api();
      final game = api.attach();
      await game.refreshWallet();
      game.saveWallet = (_) => throw StateError('disk full');
      expect(await game.spendWallet(version: 0), isFalse);
      expect(game.walletFailure, WalletFault.saveFailed);
      expect(api.posts, isEmpty);
      api.attach(game);
      api.state['enabled'] = false;
      api.rejection = (409, 'exchange_disabled');
      expect(await game.spendWallet(version: 0), isFalse);
      expect(game.walletFailure, WalletFault.disabled);
      expect(game.walletEnabled, isFalse);
      expect(await game.spendWallet(version: 0), isFalse);
      expect(api.posts.length, 1);
      expect(api.exchanges, 0);
      expect(game.coins, 1015);
    },
  );
  test(
    'Server lease is exclusive, carrier costs one trip and neither depends on exchange',
    () async {
      final api = _Api();
      api.state['enabled'] = false;
      final game = api.attach();
      await game.refreshWallet();
      expect(await game.spendWallet(version: 0, item: 'rent'), isTrue);
      expect(await game.spendWallet(version: 1, item: 'dispatch'), isTrue);
      expect(game.daysLeft, 7);
      expect(game.paid, isTrue);
      expect(game.demoTrips, 1);
      expect(game.coins, 900);
      expect(api.exchanges, 0);
      for (var i = 0; i < 7; i++) {
        game.nextDay();
      }
      expect(game.paid, isFalse);
      expect(game.daysLeft, 0);
    },
  );

  for (final store in [true, false]) {
    testWidgets(
      store
          ? 'Store requires explicit exchange confirmation'
          : 'Companion shows agent-disabled exchange in Chinese',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = store
            ? const Size(390, 780)
            : const Size(320, 520);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        await tester.runAsync(loadPixsoFonts);
        final api = _Api();
        api.state['enabled'] = store;
        final game = api.attach();
        await game.refreshWallet();
        final key = GlobalKey();
        await tester.pumpWidget(
          RepaintBoundary(
            key: key,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: warehouseTheme(),
              locale: Locale(store ? 'ru' : 'zh'),
              supportedLocales: const [Locale('ru'), Locale('zh')],
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              home: Scaffold(
                backgroundColor: warehousePaper,
                body: SingleChildScrollView(
                  padding: const EdgeInsets.all(12),
                  child: StatefulBuilder(
                    builder: (context, refresh) => GamePanel(
                      game: game,
                      mode: store ? PageMode.store : PageMode.companion,
                      showPortrait: true,
                      changed: () => refresh(() {}),
                      dragon: const SizedBox.shrink(),
                      openGames: () {},
                      initialDepartment: Department.food,
                      onPlay: (_) {},
                      onDeparture: () {},
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final context = tester.element(find.byType(GamePanel));
        await tester.runAsync(() async {
          for (final image in [
            WarehouseArt.hudSheet,
            WarehouseArt.zoneSheet,
            ProductPicture.atlas,
          ]) {
            await precacheImage(image, context);
          }
        });
        await tester.pumpAndSettle();
        if (store) await savePixsoRender(tester, key, 'wallet-entry');
        await tester.tap(find.byKey(const ValueKey('wallet-entry')));
        await tester.pumpAndSettle();
        expect(api.posts, isEmpty);
        final confirm = find.byKey(const ValueKey('wallet-confirm'));
        if (store) {
          expect(find.text('Обменять 1 000 монет'), findsOneWidget);
          await savePixsoRender(tester, key, 'wallet-review');
        } else {
          expect(find.text('重新核对'), findsOneWidget);
        }
        await tester.tap(confirm);
        await tester.pumpAndSettle();
        if (store) {
          expect(find.text('Зачислен 1 бонусный кг'), findsOneWidget);
          expect(api.exchanges, 1);
          await savePixsoRender(tester, key, 'wallet-success');
          await tester.tap(confirm);
          await tester.pumpAndSettle();
          expect(find.text('15 монет'), findsWidgets);
          await tester.tap(find.byKey(const ValueKey('goods-mango')));
          await tester.pumpAndSettle();
          await tester.tap(
            find.descendant(
              of: find.byType(Dialog),
              matching: find.text('Купить'),
            ),
          );
          await tester.pumpAndSettle();
          expect(game.coins, 0);
          expect(game.uses(Goods.mango), isTrue);
          expect(api.posts.length, 2);
        } else {
          expect(api.posts, isEmpty);
          expect(api.exchanges, 0);
        }
        expect(tester.takeException(), isNull);
      },
    );
  }
}
