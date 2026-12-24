import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogisticcabineuser/src/core/network/api_client.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/earnings_api.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/progress.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/reward_sync.dart';

final _instant = DateTime.utc(2026, 12, 31, 15, 58);
final _day = chinaDay(_instant);

Map<String, dynamic> _summary(
  int earned, {
  int? month,
  int? total,
  List<String> tasks = const ['food'],
  int helped = 0,
}) => {
  'earnedTotal': total ?? month ?? earned,
  'earnedMonth': month ?? earned,
  'earnedToday': earned,
  'helped': helped,
  'day': gameDate(_day),
  'tasks': tasks,
};

class _Api extends Fake implements ApiClient {
  int posts = 0, reads = 0;
  bool wallet = false;
  @override
  Future<Response<T>> postOnce<T>(
    String path, {
    dynamic data,
    Options? options,
  }) async {
    posts++;
    expect(path, '/client/korobysh/earnings');
    expect(data, {
      'clientCodeId': 84,
      'task': 'food',
      'day': '2026-12-31',
      if (wallet) 'wallet': true,
    });
    throw TimeoutException('lost acknowledgement');
  }

  @override
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    reads++;
    expect(path, '/client/korobysh/earnings');
    expect(queryParameters, {'clientCodeId': 84});
    return Response<T>(
      requestOptions: RequestOptions(path: path),
      data:
          <String, dynamic>{
                ...(posts > 0 ? _summary(15) : _summary(0, tasks: [])),
                if (wallet) 'walletEarnedTotal': posts > 0 ? 15 : 0,
              }
              as T,
    );
  }
}

void main() {
  test('Shipment allowance resets at midnight and still obeys the month', () {
    var now = DateTime.utc(2026, 12, 19, 15, 59);
    final game = GameProgress(clock: () => now)..serverRewards = true;
    void sync(int shipments, int month) {
      game.reconcile(
        GameEarnings.fromJson({
          ..._summary(0, tasks: [], month: month),
          'day': gameDate(chinaDay(now)),
          'shipmentCoinsToday': shipments,
        }),
      );
    }

    sync(79, 1998);
    expect(game.remainingCoins, 1);
    sync(80, 1999);
    expect(game.remainingCoins, 0);
    now = now.add(const Duration(minutes: 1));
    expect(game.remainingCoins, 1);
    sync(1, 2000);
    expect(game.remainingCoins, 0);
    now = _instant.add(const Duration(minutes: 2));
    expect(game.remainingCoins, 80);
  });

  test('shipment credits use the same daily and monthly allowance', () {
    final summary = _summary(15, month: 2000)..['shipmentCoinsToday'] = 65;
    final data = GameEarnings.fromJson(summary);
    expect(data.earnedToday, 80);
    expect(data.earnedMonth, 2000);
    for (final bad in [-1, 66, '65']) {
      expect(
        () => GameEarnings.fromJson({...summary, 'shipmentCoinsToday': bad}),
        throwsFormatException,
      );
    }
    expect(
      () => GameEarnings.fromJson({...summary, 'earnedMonth': 79}),
      throwsFormatException,
    );
    expect(GameEarnings.fromJson(_summary(15)).earnedToday, 15);
  });
  test('Only the selected warehouse history restores the neighbour badge', () {
    final game = GameProgress(clock: () => _instant)..serverRewards = true;
    final otherCode = _summary(2, helped: 1, tasks: [], total: 0);
    game.reconcile(GameEarnings.fromJson(otherCode));
    expect(game.milestones, isNot(contains(Milestone.helper)));
    game.reconcile(GameEarnings.fromJson({...otherCode, 'hasHelped': false}));
    expect(game.milestones, isNot(contains(Milestone.helper)));
    game.reconcile(
      GameEarnings.fromJson({..._summary(0, tasks: []), 'hasHelped': true}),
    );
    expect(game.milestones, contains(Milestone.helper));
    expect(game.coins, 0);
    expect(
      GameProgress.decode(game.encode()).milestones,
      contains(Milestone.helper),
    );
  });

  for (final skew in [-1, 1]) {
    test(
      'Queue uses the server day with a device offset of $skew days',
      () async {
        final game = GameProgress(
          clock: () => _instant.add(Duration(days: skew)),
        )..serverRewards = true;
        final initial = GameEarnings.fromJson(_summary(0, tasks: []));
        game.reconcile(initial);
        game.complete(Need.food);
        expect(game.day, _day);
        game.reconcile(initial);
        expect(game.pendingTasks, [Need.food]);
        final calls = <int>[];
        final sync = RewardSync(
          load: () async => initial,
          claim: (task, day) async {
            calls.add(day);
            return GameEarnings.fromJson(_summary(15));
          },
        );
        await sync.run(
          game,
          refresh: false,
          current: () => true,
          update: (_) {},
        );
        expect(calls, [_day]);
        expect(game.pendingRewards, isFalse);
        expect(game.earnedToday, 15);
        expect(game.due(Need.food), isFalse);
        game.complete(Need.food);
        expect(game.xp, 10);
      },
    );
  }

  test(
    'A task finished while the first server read is in flight gets its date once',
    () async {
      final game = GameProgress(
        clock: () => _instant.subtract(const Duration(days: 1)),
      )..serverRewards = true;
      final initial = Completer<GameEarnings>();
      final claims = <int>[];
      final sync = RewardSync(
        load: () => initial.future,
        claim: (task, day) async {
          claims.add(day);
          return GameEarnings.fromJson(_summary(15));
        },
      );
      final run = sync.run(
        game,
        refresh: true,
        current: () => true,
        update: (_) {},
      );
      game.complete(Need.food);
      initial.complete(GameEarnings.fromJson(_summary(0, tasks: [])));
      await run;
      expect(claims, [_day]);
      expect(game.earnedToday, 15);
      expect(game.xp, 10);
    },
  );

  test(
    'Shanghai midnight during a claim does not reissue yesterday’s action',
    () async {
      final initial = GameEarnings.fromJson(
        _summary(0, tasks: [], month: 1999),
      );
      final game = GameProgress(clock: () => _instant)
        ..serverRewards = true
        ..reconcile(initial)
        ..complete(Need.fun);
      final dates = <int>[];
      final sync = RewardSync(
        load: () async => initial,
        claim: (task, day) async {
          dates.add(day);
          return GameEarnings.fromJson({
            ..._summary(0, tasks: [], total: 1999),
            'day': '2027-01-01',
          });
        },
      );
      await sync.run(game, refresh: false, current: () => true, update: (_) {});
      expect(dates, [_day]);
      expect(game.day, _day + 1);
      expect(game.pendingRewards, isFalse);
      expect(game.remainingMonth, 2000);
      expect(game.due(Need.fun), isTrue);
      game.complete(Need.fun);
      expect(game.pendingTasks, [Need.fun]);
    },
  );

  test(
    'Wallet-enabled task uses the version advertised by the server',
    () async {
      final api = _Api()..wallet = true;
      final summary = await EarningsApi(api, 84).claim(Need.food, _day);
      expect(summary.walletEarnedTotal, 15);
      expect([api.posts, api.reads], [1, 2]);
    },
  );
  test('Last coin, replay, spending and Shanghai month rollover', () {
    var now = _instant;
    final game = GameProgress(clock: () => now)..serverRewards = true;
    game.reconcile(GameEarnings.fromJson(_summary(0, month: 1999, tasks: [])));
    expect(game.remainingMonth, 1);
    expect(game.complete(Need.food), 0);
    final last = GameEarnings.fromJson(_summary(1, month: 2000));
    expect(game.reconcile(last), 1);
    expect(game.reconcile(last), 0);
    expect(game.buy(Goods.scarf), isTrue);
    expect(game.remainingMonth, 0);
    expect(game.exchange(), false);
    game.complete(Need.fun);
    expect(
      game.reconcile(
        GameEarnings.fromJson(_summary(1, month: 2000, tasks: ['food', 'fun'])),
      ),
      0,
    );
    expect(game.pendingRewards, false);
    expect(game.coins, 1985);
    final restored = GameProgress.decode(game.encode(), clock: () => now)
      ..serverRewards = true;
    expect(restored.reconcile(last), 0);
    expect(restored.coins, 1985);
    expect(restored.remainingMonth, 0);
    now = now.add(const Duration(minutes: 2));
    expect(restored.remainingMonth, 2000);
    expect(restored.earnedToday, 0);
    expect(restored.due(Need.food), true);
    expect(
      () => GameEarnings.fromJson(_summary(2, month: 2001)),
      throwsFormatException,
    );
  });
  test(
    'A lost acknowledgement triggers one read even on duplicate submit',
    () async {
      final api = _Api();
      final remote = EarningsApi(api, 84);
      final sync = RewardSync(load: remote.load, claim: remote.claim);
      final game = GameProgress(clock: () => _instant)
        ..serverRewards = true
        ..complete(Need.food)
        ..complete(Need.food);
      final changes = <int>[];
      Future<void> run() => sync.run(
        game,
        refresh: false,
        current: () => true,
        update: changes.add,
      );
      await Future.wait([run(), run()]);
      expect([api.posts, api.reads], [1, 2]);
      expect(changes, [15]);
      expect(game.pendingRewards, false);
      expect(game.coins, 15);
      expect(game.xp, 10);
    },
  );
  test(
    'A pending result survives reload, is scoped, and never charges twice',
    () async {
      final before = GameProgress(clock: () => _instant)
        ..serverRewards = true
        ..complete(Need.food);
      final game = GameProgress.decode(before.encode(), clock: () => _instant)
        ..serverRewards = true;
      final pending = Completer<GameEarnings>();
      final answer = GameEarnings.fromJson(_summary(17, helped: 1));
      final sync = RewardSync(
        load: () async => answer,
        claim: (_, _) => pending.future,
      );
      var same = true;
      final amounts = <int>[];
      final sent = sync.run(
        game,
        refresh: false,
        current: () => same,
        update: amounts.add,
      );
      same = false;
      pending.complete(answer);
      await sent;
      expect(amounts, isEmpty);
      expect(game.pendingRewards, true);
      await sync.run(
        game,
        refresh: true,
        current: () => true,
        update: amounts.add,
      );
      expect(amounts, [17]);
      expect(game.pendingRewards, false);
      expect(game.reconcile(GameEarnings.fromJson(_summary(15))), 0);
      expect(game.earnedToday, 17);
    },
  );
  test(
    'Tasting does not perform the food task. Equipment and clothes react on change',
    () {
      final game = GameProgress(clock: () => _instant)..serverRewards = true;
      game.reconcile(GameEarnings.fromJson(_summary(0, month: 100, tasks: [])));
      final hunger = game.level(Need.food);
      expect(game.buy(Goods.mango), true);
      expect(game.level(Need.food), hunger + 10);
      expect(game.due(Need.food), true);
      expect(game.reaction?['kind'], 'food');
      expect(game.buy(Goods.mango), false);
      expect(game.level(Need.food), hunger + 10);
      game.buy(Goods.scarf);
      expect(game.reaction?['kind'], 'wear');
      game.toggle(Goods.scarf);
      expect(game.reaction?['slot'], -1);
      game.buy(Goods.scanner);
      expect(game.reaction?['kind'], 'upgrades');
      game.complete(Need.food);
      expect(game.reaction?['kind'], 'meal');
      expect(game.reaction?['slot'], Goods.mango.slotIndex);
      expect(game.level(Need.food), 100);
    },
  );
}
