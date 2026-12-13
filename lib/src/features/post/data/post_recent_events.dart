import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/data/auth_provider.dart';
import 'post_api.dart';

final postAccountProvider = Provider.autoDispose((ref) {
  return ref.watch(
    authProvider.select((auth) {
      final id = auth.clientId;
      if (!auth.isLoggedIn || auth.isLoading || id == null || id <= 0) {
        return null;
      }
      return (id, auth.userDomain);
    }),
  );
});

final postRecentEventsProvider = FutureProvider.autoDispose((ref) async {
  if (ref.watch(postAccountProvider) == null) return const <PostRecentEvent>[];
  final api = ref.watch(postApiProvider);
  final (tracks, shipments) = await (
    api.page('tracks'),
    api.page('shipments'),
  ).wait;
  return postRecentEvents(tracks, shipments);
});

class PostRecentEvent {
  const PostRecentEvent({
    required this.isTrack,
    required this.reference,
    required this.state,
    required this.occurredAt,
    required this.shipmentId,
  });

  final bool isTrack;
  final String reference;
  final String? state;
  final DateTime? occurredAt;
  final String? shipmentId;
}

// The two lists come ordered by creation time. Only show a timestamp if
// the server supplies it for the state being displayed.
List<PostRecentEvent> postRecentEvents(
  PostRecord tracks,
  PostRecord shipments,
) {
  final events = <({DateTime? order, PostRecentEvent event})>[];
  DateTime? time(Object? raw) =>
      raw is String ? DateTime.tryParse(raw)?.toLocal() : null;
  for (final (isTrack, page) in [(true, tracks), (false, shipments)]) {
    for (final row in postRows(page['items'])) {
      final reference = row[isTrack ? 'trackNumber' : 'reference'];
      if (reference is! String || reference.trim().isEmpty) continue;
      final created = time(row['createdAt']);
      final received = time(row['receivedAt']);
      final shipmentState = row['state']?.toString();
      final state = isTrack
          ? (received != null ? 'received' : 'added')
          : switch (shipmentState) {
              'preparing' when row['packedAt'] != null => 'packed',
              'invoiced' when row['paid'] == true => 'paid',
              'invoiced' when row['invoiceStatus'] == 'payment_review' =>
                'payment_review',
              _ => shipmentState,
            };
      final date = isTrack
          ? received ?? created
          : switch (state) {
              'preparing' => created,
              'packed' => time(row['packedAt']),
              _ => null,
            };
      events.add((
        order: date ?? time(row['packedAt']) ?? created,
        event: PostRecentEvent(
          isTrack: isTrack,
          reference: reference,
          state: state,
          occurredAt: date,
          shipmentId: isTrack ? null : row['id']?.toString(),
        ),
      ));
    }
  }
  events.sort(
    (a, b) => (b.order?.millisecondsSinceEpoch ?? 0).compareTo(
      a.order?.millisecondsSinceEpoch ?? 0,
    ),
  );
  return [for (final row in events) row.event];
}
