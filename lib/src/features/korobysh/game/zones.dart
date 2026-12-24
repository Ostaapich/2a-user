import 'package:twoalogisticcabineuser/src/features/tracks/domain/track_item.dart';

import 'progress.dart' show chinaDay;

enum Zone { receiving, sorting, storage, photo, packing, dispatch, returns }

/// A projection of the current owner's tracks. A page is not a warehouse total.
/// Rows without an identity (including box-only assembly headers) are excluded.
Map<Zone, List<TrackItem>> groupTracks(
  Iterable<TrackItem> tracks, {
  required int clientCodeId,
  required DateTime now,
}) {
  final zones = {for (final zone in Zone.values) zone: <TrackItem>[]};
  final latest = <int, TrackItem>{};
  for (final track in tracks) {
    final id = track.id;
    if (track.clientCodeId != clientCodeId || id == null) continue;
    final existing = latest[id];
    if (existing == null || !track.updatedAt.isBefore(existing.updatedAt)) {
      latest[id] = track;
    }
  }

  final today = chinaDay(now);
  for (final track in latest.values) {
    final zone = _zoneFor(track, today);
    if (zone != null) zones[zone]!.add(track);
  }
  return zones;
}

Zone? _zoneFor(TrackItem track, int today) {
  final status = track.statusCode;
  if (status == 'return_requested') return Zone.returns;
  if (track.isPending) return Zone.receiving;
  if (status != 'in_warehouse' && status != 'in_assembly') return null;
  if (track.assemblyBlockReason == 'return_requested') return Zone.returns;

  final assembly = track.assembly;
  if (assembly != null) {
    return switch (assembly.status) {
      'new' || 'in_warehouse' || 'in_assembly' => Zone.packing,
      'ready_to_ship' => Zone.dispatch,
      _ => null,
    };
  }
  if (status == 'in_assembly' || track.groupId != null) return Zone.packing;

  // Requests can precede delivery. Only accepted parcels go to these desks.
  if (track.photoRequests.any((request) => request.isActive) ||
      track.assemblyBlockReason == 'photo_request_pending') {
    return Zone.photo;
  }

  // The timeline can be truncated. Prefer a timestamp over a cached cooldown
  // so the scene can roll over at midnight without a new response.
  DateTime? arrival;
  for (final event in track.statusHistory) {
    final at = event.createdAt;
    if (event.statusCode != 'in_warehouse' || at == null) continue;
    if (arrival == null || at.isAfter(arrival)) arrival = at;
  }
  final arrivedToday = arrival != null
      ? chinaDay(arrival) == today
      : track.assemblyBlockReason == 'warehouse_arrival_cooldown';
  return arrivedToday ? Zone.sorting : Zone.storage;
}

/// Rebuild the original inventory using the saved start, even after a day skip.
List<TrackItem> demoTracks(DateTime demoStartedAt) {
  final start = demoStartedAt.toUtc();
  final yesterday = start.subtract(const Duration(days: 1));
  final created = yesterday.subtract(const Duration(days: 3)).toIso8601String();
  TrackItem parcel(
    int id,
    String name, {
    String status = 'in_warehouse',
    bool today = false,
    String? report,
    int? assembly,
  }) {
    return TrackItem.fromJson({
      'id': id,
      'clientCode': {'id': 1, 'code': 'KR'},
      'trackNumber': 'KR-${1000 + id}',
      'status': status,
      'createdAt': created,
      'updatedAt': start.toIso8601String(),
      'productInfo': [
        {'name': name, 'quantity': 1},
      ],
      if (status != 'pending')
        'statusHistory': [
          {
            'status': 'in_warehouse',
            'createdAt': (today ? start : yesterday).toIso8601String(),
          },
        ],
      if (report != null)
        'photoRequests': [
          {
            'id': id,
            'reportType': report,
            'status': 'in_progress',
            'createdAt': yesterday.toIso8601String(),
          },
        ],
      if (assembly != null) ...{
        'assemblyId': assembly,
        'assembly': {
          'id': assembly,
          'number': 'A$assembly',
          'status': assembly == 1 ? 'in_assembly' : 'ready_to_ship',
        },
      },
    });
  }

  return [
    parcel(1, 'Tea set', status: 'pending'),
    parcel(2, 'Rain boots', status: 'pending'),
    parcel(3, 'Kite', today: true),
    parcel(4, 'Watercolours', today: true),
    parcel(5, 'Backpack'),
    parcel(6, 'Notebook'),
    parcel(7, 'Travel mug'),
    parcel(8, 'Headphones', report: 'custom'),
    parcel(9, 'Porcelain vase', report: 'standard'),
    parcel(10, 'Sleeping bag', status: 'in_assembly', assembly: 1),
    parcel(11, 'Camping lamp', status: 'in_assembly', assembly: 1),
    parcel(12, 'Telescope', status: 'in_assembly', assembly: 2),
    parcel(13, 'Sneakers', status: 'return_requested'),
  ];
}

DateTime? latestArrival(Iterable<TrackItem> tracks, int clientCodeId) {
  DateTime? latest;
  for (final track in tracks) {
    if (track.clientCodeId != clientCodeId || track.id == null) continue;
    for (final event in track.statusHistory) {
      final stamp = event.createdAt;
      if (event.statusCode == 'in_warehouse' &&
          stamp != null &&
          (latest == null || stamp.isAfter(latest))) {
        latest = stamp;
      }
    }
  }
  return latest;
}
