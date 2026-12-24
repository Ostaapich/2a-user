import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_client.dart';
import '../auth/data/auth_provider.dart';
import '../clients/application/client_codes_controller.dart';
import '../tracks/domain/track_item.dart';

class WarehouseInventory {
  const WarehouseInventory({
    required this.scope,
    required this.clientCodeId,
    required this.tracks,
  });

  final String scope;
  final int clientCodeId;
  final List<TrackItem> tracks;
}

/// Opaque, stable local save namespace. No token, email, parcel number or
/// human-readable account identifier is stored in the preferences key.
final warehouseScopeProvider = Provider.autoDispose<String?>((ref) {
  final account = ref.watch(
    authProvider.select(
      (a) => (
        signedIn: a.isLoggedIn && !a.isLoading,
        clientId: a.clientId,
        domain: a.userDomain?.trim().toLowerCase(),
        agentId: a.clientData?['agentId'],
      ),
    ),
  );
  if (!account.signedIn || (account.clientId ?? 0) <= 0) return null;
  final id = ref.watch(activeClientCodeIdProvider);
  if (id == null || id <= 0) return null;
  final identity = [account.domain, account.agentId, account.clientId, id];
  return sha256.convert(utf8.encode(jsonEncode(identity))).toString();
});

/// The normal switcher can include PIN codes cached locally and asks for
/// counts for each of them. Only offer codes resolved by the current session.
final warehouseAvailableCodesProvider = Provider.autoDispose<List<String>>((
  ref,
) {
  final session = ref.watch(authProvider);
  final codes = session.clientData?['codes'];
  if (!session.isLoggedIn ||
      session.isLoading ||
      (session.clientId ?? 0) <= 0 ||
      codes is! List) {
    return const [];
  }
  final known = <String>{
    for (final row in codes)
      if (row case {'code': final String code, 'id': int id} when id > 0)
        code.toUpperCase(),
  };
  final cached = ref.watch(clientCodesControllerProvider).asData?.value.codes;
  return [
    for (final code in cached ?? const <String>[])
      if (code.trim().isNotEmpty && known.contains(code.toUpperCase())) code,
  ];
});

/// The directory's normal (ungrouped) response includes the assembly, photo
/// requests, product data and status history for every track. Request only
/// statuses that can occupy a station. Never take a partial snapshot from UI.
final warehouseTracksProvider = FutureProvider.autoDispose<WarehouseInventory?>(
  (ref) async {
    final scope = ref.watch(warehouseScopeProvider);
    if (scope == null) return null;
    final code = ref.watch(activeClientCodeProvider)?.trim();
    final id = ref.watch(activeClientCodeIdProvider);
    if (code == null || code.isEmpty || id == null) return null;
    final auth = ref.read(authProvider.notifier);
    final account = ref.read(authProvider);
    final client = account.clientId;
    final agentId = account.clientData?['agentId'];
    final generation = auth.clientSessionGeneration;
    final api = ref.watch(apiClientProvider);
    Future<Response<dynamic>>? pending;
    ref.onDispose(() {
      if (pending case final request?) ApiClient.cancelSupersededGet(request);
    });
    final tracks = <TrackItem>[];
    final seen = <int>{};
    int? total;
    do {
      final offset = tracks.length;
      pending = api.get<dynamic>(
        '/tracks',
        queryParameters: {
          'clientCode': code,
          'statuses': 'pending,in_warehouse,in_assembly,return_requested',
          'sortBy': 'createdAt',
          'skip': offset,
          'take': 200,
        },
      );
      final response = await pending;
      pending = null;
      if (!ref.mounted ||
          !auth.isCurrentClientSession(client, generation) ||
          ref.read(warehouseScopeProvider) != scope) {
        return null;
      }
      final body = response.data;
      if (body is! Map || body['data'] is! List || body['total'] is! int) {
        throw const FormatException('warehouse_invalid_page');
      }
      final rows = body['data'] as List;
      total ??= body['total'] as int;
      final next = offset + rows.length;
      if (total != body['total'] ||
          (body['skip'] != null && body['skip'] != offset) ||
          (body['nextSkip'] != null && body['nextSkip'] != next) ||
          (body['hasMore'] != null && body['hasMore'] != (next < total)) ||
          next > total ||
          (rows.isEmpty && next < total)) {
        throw const FormatException('warehouse_incomplete_page');
      }
      for (final row in rows) {
        if (row is! Map<String, dynamic> ||
            row['status'] is! String ||
            (row['status'] as String).isEmpty ||
            (row['assemblyId'] != null && row['assembly'] == null)) {
          throw const FormatException('warehouse_invalid_track');
        }
        final TrackItem track;
        try {
          track = TrackItem.fromJson(row);
        } on TypeError {
          throw const FormatException('warehouse_invalid_track');
        }
        // The API also authorizes legacy parcels through their code owner.
        // A transferred code can have an older direct track.clientId.
        final trackId = track.id;
        if (trackId == null ||
            trackId <= 0 ||
            !seen.add(trackId) ||
            track.clientCodeId != id ||
            (track.clientCode != null && track.clientCode != code) ||
            (row['clientCodeId'] != null && row['clientCodeId'] != id) ||
            (agentId != null &&
                row['agentId'] != null &&
                row['agentId'] != agentId)) {
          throw const FormatException('warehouse_invalid_identity');
        }
        tracks.add(track);
      }
    } while (tracks.length < total);
    return WarehouseInventory(
      scope: scope,
      clientCodeId: id,
      tracks: List.unmodifiable(tracks),
    );
  },
  retry: (_, _) => null,
);
