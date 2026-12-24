import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogisticcabineuser/src/features/tracks/domain/track_item.dart';

import 'package:twoalogisticcabineuser/src/features/korobysh/game/progress.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/zones.dart';

void main() {
  final midnight = DateTime.utc(2026, 12, 13, 16);
  final before = midnight.subtract(const Duration(milliseconds: 1));
  TrackItem row(
    int id,
    String status, [
    Map<String, dynamic> fields = const {},
  ]) => TrackItem.fromJson({
    'id': id,
    'status': status,
    'clientCode': {'id': 1},
    'createdAt': midnight.toIso8601String(),
    'updatedAt': midnight.toIso8601String(),
    ...fields,
  });
  Map<Zone, List<TrackItem>> group(List<TrackItem> rows) =>
      groupTracks(rows, clientCodeId: 1, now: midnight);
  Map<Zone, List<TrackItem>> inventory(GameProgress game) => groupTracks(
    demoTracks(game.demoStartedAt),
    clientCodeId: 1,
    now: game.now,
  );
  String legacySave(GameProgress game) => jsonEncode(
    (jsonDecode(game.encode()) as Map<String, dynamic>)
      ..remove('demoStartedAt')
      ..remove('hapticsEnabled'),
  );

  test('Reload after a skipped day preserves the original arrivals', () {
    final game = GameProgress(clock: () => midnight);
    expect(inventory(game)[Zone.sorting]!.map((t) => t.id), [3, 4]);
    expect(game.hapticsEnabled, isTrue);
    game.hapticsEnabled = false;
    game.nextDay();
    expect(inventory(game)[Zone.sorting], isEmpty);
    final restored = GameProgress.decode(game.encode(), clock: () => midnight);
    expect(restored.demoStartedAt, midnight);
    expect(restored.now, midnight.add(const Duration(days: 1)));
    expect(inventory(restored)[Zone.sorting], isEmpty);
    expect(inventory(restored)[Zone.storage]!.map((t) => t.id), [
      3,
      4,
      5,
      6,
      7,
    ]);
    expect(restored.hapticsEnabled, isFalse);
  });

  test('Shanghai midnight rolls over both sorting and a paid ride', () {
    var time = before;
    DateTime clock() => time;
    final game = GameProgress(clock: clock);
    expect(game.paidDay, isNull);
    expect(game.send(), isFalse);
    expect(game.complete(Need.order), 15);
    expect(game.send(), isTrue);
    expect(game.coins, 0);
    final restored = GameProgress.decode(game.encode(), clock: clock);
    expect(restored.paidDay, game.day);
    expect(inventory(restored)[Zone.sorting], hasLength(2));
    time = midnight;
    expect(restored.paidDay, isNull);
    expect(inventory(restored)[Zone.sorting], isEmpty);
    final reopened = GameProgress.decode(restored.encode(), clock: clock);
    expect(reopened.demoStartedAt, before);
    expect(reopened.paidDay, isNull);
    expect(inventory(reopened)[Zone.sorting], isEmpty);
  });

  test('Old save recovers the start from untouched needs after midnight', () {
    final game = GameProgress(clock: () => before);
    game.complete(Need.food);
    final restored = GameProgress.decode(
      legacySave(game),
      clock: () => midnight,
    );
    expect(restored.demoStartedAt, before);
    expect(restored.coins, 15);
    expect(restored.hapticsEnabled, isTrue);
    expect(inventory(restored)[Zone.sorting], isEmpty);
  });

  test('Old save with all needs played never adds skipped days to start', () {
    final game = GameProgress(clock: () => midnight)..nextDay();
    for (final need in Need.values) {
      game.complete(need);
    }
    expect(game.send(), isTrue);
    final restored = GameProgress.decode(
      legacySave(game),
      clock: () => midnight,
    );
    expect(restored.demoStartedAt, midnight);
    expect(restored.paidDay, game.day);
    expect(restored.coins, 45);
    expect(inventory(restored)[Zone.sorting], isEmpty);
    restored.nextDay();
    expect(restored.paidDay, isNull);
  });

  test('Demo covers every zone and shares one packing assembly', () {
    final demo = demoTracks(midnight);
    final zones = group(demo);
    expect(zones.keys, orderedEquals(Zone.values));
    expect(zones.length, 7);
    expect(zones[Zone.photo]!.map((t) => t.id), [8, 9]);
    expect(zones.values, everyElement(isNotEmpty));
    expect(zones.values.expand((rows) => rows), unorderedEquals(demo));
    expect(zones[Zone.packing]!.map((t) => t.assembly?.id), [1, 1]);
    expect(zones[Zone.dispatch]!.single.assembly?.status, 'ready_to_ship');
    expect(demo.every((t) => t.productInfo?.name?.isNotEmpty == true), isTrue);
    expect(
      groupTracks(demo, clientCodeId: 2, now: midnight).values,
      everyElement(isEmpty),
    );
  });

  test('Filter code before deduplication, keeping the newest snapshot', () {
    final zones = group([
      row(1, 'in_assembly'),
      row(1, 'pending', {'updatedAt': before.toIso8601String()}),
      row(1, 'pending', {
        'clientCode': {'id': 2},
      }),
      row(2, 'pending', {'clientCode': null}),
      row(3, 'in_warehouse', {'id': null}),
      row(4, 'in_assembly'),
      row(4, 'shipped'),
    ]);
    expect(zones.values.expand((rows) => rows), hasLength(1));
    expect(zones[Zone.packing]!.single.id, 1);
  });

  test('Shanghai midnight, latest arrival and explicit cooldown fallback', () {
    Map<String, dynamic> event(DateTime at) => {
      'status': 'in_warehouse',
      'createdAt': at.toIso8601String(),
    };
    const cooldown = 'warehouse_arrival_cooldown';
    final zones = group([
      row(1, 'in_warehouse', {
        'statusHistory': [event(before), event(midnight), event(before)],
      }),
      row(2, 'in_warehouse', {
        'statusHistory': [event(before)],
        'assemblyBlockReason': cooldown,
      }),
      row(3, 'in_warehouse', {'assemblyBlockReason': cooldown}),
      row(4, 'in_warehouse'),
      row(5, 'in_warehouse', {'assemblyBlockReason': 'photo_request_cooldown'}),
    ]);
    expect(zones[Zone.sorting]!.map((t) => t.id), [1, 3]);
    expect(zones[Zone.storage]!.map((t) => t.id), [2, 4, 5]);
  });

  test('One physical place despite concurrent photo requests and returns', () {
    Map<String, dynamic> request(String type, String status) => {
      'id': 1,
      'reportType': type,
      'status': status,
      'createdAt': before.toIso8601String(),
    };
    final photos = {
      'photoRequests': [
        request('standard', 'at_warehouse'),
        request('custom', 'in_progress'),
      ],
      'assemblyBlockReason': 'warehouse_arrival_cooldown',
    };
    final zones = group([
      row(1, 'pending', photos),
      row(2, 'in_warehouse', photos),
      row(3, 'in_warehouse', {
        'photoRequests': [
          request('custom', 'completed'),
          request('legacy', 'assigned'),
        ],
      }),
      row(4, 'in_warehouse', {
        'photoRequests': [request('custom', 'cancelled')],
      }),
      row(5, 'in_warehouse', {
        ...photos,
        'assemblyBlockReason': 'return_requested',
      }),
      row(6, 'in_assembly', photos),
      row(7, 'in_warehouse', {'assemblyBlockReason': 'photo_request_pending'}),
    ]);
    expect(zones[Zone.receiving]!.single.id, 1);
    expect(zones[Zone.photo]!.map((t) => t.id), [2, 3, 7]);
    expect(zones[Zone.storage]!.single.id, 4);
    expect(zones[Zone.returns]!.single.id, 5);
    expect(zones[Zone.packing]!.single.id, 6);
    expect(zones[Zone.sorting], isEmpty);
  });

  test('Departed parcels and unknown statuses do not occupy the warehouse', () {
    for (final status in [
      'shipped',
      'arrived_terminal',
      'ready_for_pickup',
      'delivered',
      'returned',
      'unknown',
    ]) {
      final zones = group([
        row(1, status),
        row(2, 'in_assembly', {
          'assembly': {'id': 1, 'status': status},
        }),
      ]);
      expect(zones.values, everyElement(isEmpty), reason: status);
    }
  });
}
