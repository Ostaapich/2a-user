import '../domain/forwarding_policy.dart';
import '../../../core/services/analytics_service.dart';
import 'dart:async';
import 'dart:convert';
import 'package:uuid/uuid.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/models/cargo_market.dart';
import '../domain/tariff_product_rules.dart';
import '../../../core/services/demo_mode_provider.dart';

const trackWarehouseArrivalCooldownCode = 'TRACK_WAREHOUSE_ARRIVAL_COOLDOWN';
const packagingRemovalTargetsUnsupportedCode =
    'PACKAGING_REMOVAL_TARGETS_UNSUPPORTED';

class AssemblyCreateResult {
  const AssemblyCreateResult._({
    this.assembly,
    this.assemblies = const [],
    this.outcomeUnknown = false,
    this.errorCode,
    this.message,
    this.blockedTrackIds = const {},
    this.productRules,
    this.returnRequestedTrackIds = const {},
  });

  final List<Assembly> assemblies;
  final bool outcomeUnknown;

  final Assembly? assembly;
  final String? errorCode;
  final String? message;
  final Set<int> blockedTrackIds;
  final TariffProductRules? productRules;
  final Set<int> returnRequestedTrackIds;

  bool get isSuccess => assembly != null;

  factory AssemblyCreateResult.success(
    Assembly assembly, {
    List<Assembly>? assemblies,
  }) => AssemblyCreateResult._(
    assembly: assembly,
    assemblies: List.unmodifiable(assemblies ?? [assembly]),
  );

  factory AssemblyCreateResult.failure({String? errorCode, String? message}) =>
      AssemblyCreateResult._(errorCode: errorCode, message: message);

  const AssemblyCreateResult.unconfirmed() : this._(outcomeUnknown: true);

  factory AssemblyCreateResult.fromErrorResponse(Response<dynamic>? response) {
    // Only a definite rejection is safe to report as a failed creation.
    final status = response?.statusCode;
    if (status == null || status < 400 || status == 408 || status >= 500) {
      return const AssemblyCreateResult.unconfirmed();
    }
    final data = response?.data;
    if (status == 409 &&
        data is Map &&
        const {
          'ASSEMBLY_REQUEST_CONFLICT',
          'ASSEMBLY_REQUEST_UNAVAILABLE',
        }.contains(data['code'])) {
      return const AssemblyCreateResult.unconfirmed();
    }
    return AssemblyCreateResult.fromErrorData(data);
  }

  factory AssemblyCreateResult.fromErrorData(dynamic data) {
    if (data is! Map) return AssemblyCreateResult.failure();
    final error = data['error']?.toString().trim();
    final code = data['code']?.toString().trim();
    final structuredMessage = data['message']?.toString().trim();
    final message = structuredMessage?.isNotEmpty == true
        ? structuredMessage
        : (error?.isNotEmpty == true ? error : null);
    final details = data['details'];
    final trackIds = details is Map ? details['trackIds'] : null;
    final missingIds = details is Map ? details['missingTrackIds'] : null;
    final tracks = details is Map ? details['tracks'] : null;
    final blockedTracks = tracks is List
        ? tracks.whereType<Map>()
        : const <Map>[];
    return AssemblyCreateResult._(
      errorCode: code?.isNotEmpty == true ? code : null,
      message: message,
      productRules: details is Map && TariffProductRules.hasFlags(details)
          ? TariffProductRules.fromJson(details)
          : null,
      blockedTrackIds: Set.unmodifiable({
        if (trackIds is List) ...trackIds.whereType<int>(),
        if (missingIds is List) ...missingIds.whereType<int>(),
        ...blockedTracks.map((track) => track['id']).whereType<int>(),
      }),
      returnRequestedTrackIds: Set.unmodifiable(
        blockedTracks
            .where((track) => track['returnRequested'] == true)
            .map((track) => track['id'])
            .whereType<int>(),
      ),
    );
  }
}

/// Модель сборки
class Assembly {
  final int id;
  final String number;
  final String? name;
  final String status;
  final String statusName;
  final String? statusColor;
  final String? clientCode;
  final String? clientName;
  final bool hasInsurance;
  final double? insuranceAmount;
  final String? tariffName;
  final int? arrivalMarketId;
  final String? arrivalMarket;
  final String? arrivalMarketZh;
  final double tariffCost;
  final List<String> packagingNames;
  final double packagingCost; // Сумма стоимости упаковок
  final int trackCount;
  final List<AssemblyTrack> tracks;
  final String? scalePhotoUrl;
  final String? comment;
  final String? goodsDescription;
  final ForwardingPolicy? forwardingPolicy;
  final String?
  deliveryMethod; // Способ доставки: self_pickup или transport_company
  final String? recipientName; // Имя получателя (для ТК)
  final String? recipientPhone; // Телефон получателя (для ТК)
  final String? recipientCity; // Город получателя (для ТК)
  final String? transportCompanyName; // Название транспортной компании
  final int? deliveryDeclaredValueKopeks;
  final bool hasFragileGoods;
  final String placePreference;
  final String packagingRemoval;
  final String? packagingRemovalTarget;
  final bool supportsPackagingRemovalTargets;
  final DateTime createdAt;
  final DateTime updatedAt;

  const Assembly({
    required this.id,
    required this.number,
    this.name,
    required this.status,
    required this.statusName,
    this.statusColor,
    this.clientCode,
    this.clientName,
    this.hasInsurance = false,
    this.insuranceAmount,
    this.tariffName,
    this.arrivalMarketId,
    this.arrivalMarket,
    this.arrivalMarketZh,
    this.tariffCost = 0,
    this.packagingNames = const [],
    this.packagingCost = 0,
    this.trackCount = 0,
    this.tracks = const [],
    this.scalePhotoUrl,
    this.comment,
    this.goodsDescription,
    this.forwardingPolicy,
    this.deliveryMethod,
    this.recipientName,
    this.recipientPhone,
    this.recipientCity,
    this.transportCompanyName,
    this.deliveryDeclaredValueKopeks,
    this.hasFragileGoods = false,
    this.placePreference = 'unspecified',
    this.packagingRemoval = 'none',
    this.packagingRemovalTarget,
    this.supportsPackagingRemovalTargets = false,
    required this.createdAt,
    required this.updatedAt,
  });

  factory Assembly.fromJson(Map<String, dynamic> json) {
    // Парсим треки
    final tracksList = json['tracks'] as List<dynamic>? ?? [];
    final tracks = tracksList
        .map((t) => AssemblyTrack.fromJson(t as Map<String, dynamic>))
        .toList();

    // Парсим имена упаковки
    final packagingNames =
        (json['packagingNames'] as List<dynamic>?)
            ?.map((p) => p.toString())
            .toList() ??
        [];

    return Assembly(
      id: int.tryParse(json['id'].toString()) ?? 0,
      number: json['number'] as String? ?? '',
      name: json['name'] as String?,
      status: json['status'] as String? ?? '',
      statusName:
          json['statusName'] as String? ?? json['status'] as String? ?? '',
      statusColor: json['statusColor'] as String?,
      clientCode: json['clientCode'] as String?,
      clientName: json['clientName'] as String?,
      hasInsurance: json['hasInsurance'] as bool? ?? false,
      insuranceAmount: json['insuranceAmount'] != null
          ? double.tryParse(json['insuranceAmount'].toString())
          : null,
      tariffName: json['tariffName'] as String?,
      arrivalMarketId: int.tryParse(json['arrivalMarketId']?.toString() ?? ''),
      arrivalMarket: json['arrivalMarket'] as String?,
      arrivalMarketZh: json['arrivalMarketZh'] as String?,
      tariffCost: json['tariffCost'] != null
          ? double.tryParse(json['tariffCost'].toString()) ?? 0
          : 0,
      packagingNames: packagingNames,
      packagingCost: json['packagingCost'] != null
          ? double.tryParse(json['packagingCost'].toString()) ?? 0
          : 0,
      trackCount: json['trackCount'] as int? ?? tracks.length,
      tracks: tracks,
      scalePhotoUrl: json['scalePhotoUrl'] as String?,
      comment: json['comment'] as String?,
      goodsDescription: json['goodsDescription'] as String?,
      forwardingPolicy: ForwardingPolicy.parse(json['forwardingPolicy']),
      deliveryMethod: json['deliveryMethod'] as String?,
      recipientName: json['recipientName'] as String?,
      recipientPhone: json['recipientPhone'] as String?,
      recipientCity: json['recipientCity'] as String?,
      transportCompanyName: json['transportCompanyName'] as String?,
      deliveryDeclaredValueKopeks: int.tryParse(
        json['deliveryDeclaredValueKopeks']?.toString() ?? '',
      ),
      hasFragileGoods:
          json['hasFragileGoods'] == true || json['hasFragileGoods'] == 'true',
      placePreference: json['placePreference']?.toString() ?? 'unspecified',
      packagingRemoval: json['packagingRemoval']?.toString() ?? 'none',
      packagingRemovalTarget: json['packagingRemovalTarget']?.toString(),
      supportsPackagingRemovalTargets:
          json['supportsPackagingRemovalTargets'] == true,
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'].toString()) ?? DateTime.now()
          : DateTime.now(),
      updatedAt: json['updatedAt'] != null
          ? DateTime.tryParse(json['updatedAt'].toString()) ?? DateTime.now()
          : DateTime.now(),
    );
  }
}

/// Модель трека в сборке
class AssemblyTrack {
  final int id;
  final String trackNumber;
  final String? productName;
  final int quantity;
  final String? imageUrl;

  const AssemblyTrack({
    required this.id,
    required this.trackNumber,
    this.productName,
    this.quantity = 1,
    this.imageUrl,
  });

  factory AssemblyTrack.fromJson(Map<String, dynamic> json) {
    return AssemblyTrack(
      id: int.tryParse(json['id'].toString()) ?? 0,
      trackNumber: json['trackNumber'] as String? ?? '',
      productName: json['productName'] as String?,
      quantity: json['quantity'] as int? ?? 1,
      imageUrl: json['imageUrl'] as String?,
    );
  }
}

/// Провайдер для получения списка сборок по коду клиента
final assembliesListProvider = FutureProvider.family<List<Assembly>, String>((
  ref,
  clientCode,
) async {
  if (ref.watch(demoModeProvider)) return [];
  final apiClient = ref.read(apiClientProvider);

  try {
    final response = await apiClient.get(
      '/assemblies',
      queryParameters: {'clientCode': clientCode, 'take': 100},
    );

    if (response.statusCode == 200 && response.data != null) {
      final data = response.data as Map<String, dynamic>;
      final assembliesJson = data['assemblies'] as List<dynamic>? ?? [];

      return assembliesJson
          .map((json) => Assembly.fromJson(json as Map<String, dynamic>))
          .toList();
    }
    return [];
  } on DioException catch (e) {
    debugPrint('Error loading assemblies: $e');
    return [];
  }
});

/// Провайдер для дайджеста сборок - последние 5 сборок
final assembliesDigestProvider = FutureProvider.family<List<Assembly>, String>((
  ref,
  clientCode,
) async {
  if (ref.watch(demoModeProvider)) return [];
  final apiClient = ref.read(apiClientProvider);

  try {
    final response = await apiClient.get(
      '/assemblies',
      queryParameters: {'clientCode': clientCode, 'take': 5},
    );

    if (response.statusCode == 200 && response.data != null) {
      final data = response.data as Map<String, dynamic>;
      final assembliesJson = data['assemblies'] as List<dynamic>? ?? [];

      return assembliesJson
          .map((json) => Assembly.fromJson(json as Map<String, dynamic>))
          .toList();
    }
    return [];
  } on DioException catch (e) {
    debugPrint('Error loading assemblies digest: $e');
    return [];
  }
});

/// Провайдер для общего количества сборок
final assembliesCountProvider = FutureProvider.family<int, String>((
  ref,
  clientCode,
) async {
  if (ref.watch(demoModeProvider)) return 0;
  final apiClient = ref.read(apiClientProvider);

  try {
    final response = await apiClient.get(
      '/assemblies',
      queryParameters: {'clientCode': clientCode, 'take': 1},
    );

    if (response.statusCode == 200 && response.data != null) {
      final data = response.data as Map<String, dynamic>;
      final pagination = data['pagination'] as Map<String, dynamic>?;
      return pagination?['total'] as int? ?? 0;
    }
    return 0;
  } on DioException catch (e) {
    debugPrint('Error loading assemblies count: $e');
    return 0;
  }
});

// ==================== API Mutations ====================

/// The exact write is retained only for the lifetime of this provider. A new
/// attempt gets a fresh identity even when the server key is reused.
class _PendingAssembly {
  _PendingAssembly(this.bodies, {this.sending = false});
  // Each distinct payload may still finish on the server. Reusing an existing
  // fingerprint keeps one exact body and one UUID, even after editing back.
  final Map<String, Map<String, dynamic>> bodies;
  bool sending;
}

class AssemblyResolution {
  const AssemblyResolution.unavailable([this.statusCode])
    : number = null,
      _missing = null;
  const AssemblyResolution._found(this.number)
    : _missing = null,
      statusCode = null;
  const AssemblyResolution._notFound(this._missing)
    : number = null,
      statusCode = null;

  final String? number;
  final int? statusCode;
  final _PendingAssembly? _missing;
  bool get missing => _missing != null;
}

/// Сервис для API операций со сборками
class AssembliesApiService {
  final Ref _ref;

  AssembliesApiService(this._ref);

  final _pendingAssemblyRequests = <String, _PendingAssembly>{};

  ApiClient get _apiClient => _ref.read(apiClientProvider);

  /// Создать сборку (статус = new)
  Future<AssemblyCreateResult> createAssembly({
    required int clientId,
    String? draftScope,
    AssemblyResolution? verification,
    int? clientCodeId,
    String? clientCode,
    String? name,
    int? tariffId,
    String? expectedForwardingRevision,
    int? arrivalMarketId,
    List<int>? packagingTypeIds,
    bool hasFragileGoods = false,
    String placePreference = 'unspecified',
    String packagingRemoval = 'none',
    String? packagingRemovalTarget,
    bool supportsPackagingRemovalTargets = false,
    bool hasInsurance = false,
    double? insuranceAmount,
    String? goodsDescription,
    List<int>? trackIds,
    bool cancelPendingQuestions = false,
  }) async {
    return AnalyticsService.traceOperation(
      WorkflowAction.assemblyCreate,
      () async {
        final payload = <String, dynamic>{
          'clientId': clientId,
          if (clientCodeId != null)
            'clientCodeId': clientCodeId
          else if (clientCode != null)
            'clientCode': clientCode,
          if (name != null) 'name': name,
          if (tariffId != null) 'tariffId': tariffId,
          if (expectedForwardingRevision != null)
            'expectedForwardingRevision': expectedForwardingRevision,
          if (arrivalMarketId != null) 'arrivalMarketId': arrivalMarketId,
          if (packagingTypeIds != null && packagingTypeIds.isNotEmpty)
            'packagingTypeIds': List<int>.unmodifiable(packagingTypeIds),
          'hasFragileGoods': hasFragileGoods,
          'placePreference': placePreference,
          'packagingRemoval': 'none',
          if (supportsPackagingRemovalTargets) 'packagingRemovalTarget': null,
          'hasInsurance': hasInsurance,
          if (insuranceAmount != null) 'insuranceAmount': insuranceAmount,
          if (goodsDescription != null && goodsDescription.trim().isNotEmpty)
            'goodsDescription': goodsDescription.trim(),
          if (trackIds != null && trackIds.isNotEmpty)
            'trackIds': List<int>.unmodifiable(trackIds),
          if (cancelPendingQuestions) 'cancelPendingQuestions': true,
        };
        // Selection order can change after refreshing the list; it does not
        // change the batch and must retain the same retry key.
        final fingerprint = jsonEncode({
          ...payload,
          if (trackIds != null && trackIds.isNotEmpty)
            'trackIds': [...trackIds]..sort(),
          if (packagingTypeIds != null && packagingTypeIds.isNotEmpty)
            'packagingTypeIds': [...packagingTypeIds]..sort(),
        });
        final scope = draftScope ?? fingerprint;
        final previous = _pendingAssemblyRequests[scope];
        // A successful read is valid for just the attempt it checked. Do
        // not reuse a previous "missing" response after a second timeout.
        if ((verification != null && !verification.missing) ||
            previous != verification?._missing ||
            previous?.sending == true) {
          return const AssemblyCreateResult.unconfirmed();
        }
        final body =
            previous?.bodies[fingerprint] ??
            Map<String, dynamic>.unmodifiable({
              ...payload,
              'assemblyBatchProtocol': 1,
              'assemblyRequestId': const Uuid().v4(),
            });
        final attempt = _PendingAssembly({
          fingerprint: body,
          ...?previous?.bodies,
        }, sending: true);
        _pendingAssemblyRequests[scope] = attempt;
        final result = await _sendAssembly(body);
        attempt.sending = false;
        if (!result.outcomeUnknown) {
          if (result.isSuccess || previous == null) {
            _pendingAssemblyRequests.remove(scope);
          } else {
            // A 4xx only rejects this write. An earlier write can commit after
            // its negative lookup, even before this refusal reaches the app.
            _pendingAssemblyRequests[scope] = _PendingAssembly(previous.bodies);
          }
        }
        return result;
      },
      outcome: (result) =>
          result.isSuccess ? WorkflowStage.succeeded : WorkflowStage.failed,
    );
  }

  Future<AssemblyCreateResult> _sendAssembly(Map<String, dynamic> body) async {
    try {
      final response = await _apiClient.postOnce('/assemblies', data: body);
      if (response.statusCode != 200 && response.statusCode != 201) {
        return AssemblyCreateResult.fromErrorResponse(response);
      }
      final data = response.data;
      if (data is! Map<String, dynamic>) {
        return const AssemblyCreateResult.unconfirmed();
      }
      final children = data['assemblies'] is List
          ? (data['assemblies'] as List)
                .map(
                  (item) =>
                      Assembly.fromJson(Map<String, dynamic>.from(item as Map)),
                )
                .toList()
          : [Assembly.fromJson(data)];
      if (children.isEmpty ||
          children.any((a) => a.id < 1 || a.number.trim().isEmpty)) {
        return const AssemblyCreateResult.unconfirmed();
      }
      return AssemblyCreateResult.success(children.first, assemblies: children);
    } on DioException catch (e) {
      return AssemblyCreateResult.fromErrorResponse(e.response);
    } on Exception {
      return const AssemblyCreateResult.unconfirmed();
    } on TypeError {
      // A partially decoded response cannot establish whether a write landed.
      return const AssemblyCreateResult.unconfirmed();
    }
  }

  bool hasPendingAssembly(String scope) =>
      _pendingAssemblyRequests.containsKey(scope);

  /// Only a successful, explicit negative response authorizes a retry.
  Future<AssemblyResolution> resolveAssembly(String scope) async {
    final pending = _pendingAssemblyRequests[scope];
    if (pending == null || pending.sending) {
      return const AssemblyResolution.unavailable();
    }
    // Resolve all distinct keys in the same five-second window. A positive
    // match wins, but a new write requires every key to be absent.
    final checks = await Future.wait(
      pending.bodies.values.map((body) => _resolveAttempt(pending, body)),
    );
    if (pending != _pendingAssemblyRequests[scope]) {
      return const AssemblyResolution.unavailable();
    }
    for (final check in checks) {
      if (check.number != null) {
        _pendingAssemblyRequests.remove(scope);
        return check;
      }
    }
    return checks.firstWhere(
      (check) => !check.missing,
      orElse: () => checks.first,
    );
  }

  Future<AssemblyResolution> _resolveAttempt(
    _PendingAssembly pending,
    Map<String, dynamic> body,
  ) async {
    try {
      final response = await _apiClient
          .postOnce('/assemblies/resolve', data: body)
          .timeout(const Duration(seconds: 5));
      if (response.statusCode != 200) {
        return AssemblyResolution.unavailable(response.statusCode);
      }
      final data = response.data;
      if (data is! Map) return const AssemblyResolution.unavailable();
      if (data['found'] == false && data['assembly'] == null) {
        return AssemblyResolution._notFound(pending);
      }
      final assembly = data['assembly'];
      if (data['found'] != true || assembly is! Map) {
        return const AssemblyResolution.unavailable();
      }
      final number = assembly['number'];
      if ((int.tryParse(assembly['id'].toString()) ?? 0) < 1 ||
          number is! String ||
          number.trim().isEmpty) {
        return const AssemblyResolution.unavailable();
      }
      return AssemblyResolution._found(number.trim());
    } on DioException catch (e) {
      return AssemblyResolution.unavailable(e.response?.statusCode);
    } on Exception {
      return const AssemblyResolution.unavailable();
    }
  }

  /// Добавить треки в сборку
  Future<bool> addTracksToAssembly({
    required int assemblyId,
    required List<int> trackIds,
  }) async {
    try {
      final response = await _apiClient.post(
        '/assemblies/$assemblyId/tracks',
        data: {'trackIds': trackIds},
      );
      return response.statusCode == 200;
    } on DioException catch (e) {
      debugPrint('Error adding tracks to assembly: $e');
      return false;
    }
  }

  /// Удалить треки из сборки
  Future<bool> removeTracksFromAssembly({
    required int assemblyId,
    required List<int> trackIds,
  }) async {
    try {
      final response = await _apiClient.delete(
        '/assemblies/$assemblyId/tracks',
        data: {'trackIds': trackIds},
      );
      return response.statusCode == 200;
    } on DioException catch (e) {
      debugPrint('Error removing tracks from assembly: $e');
      return false;
    }
  }

  /// Обновить страховку сборки
  Future<bool> updateAssemblyInsurance({
    required int assemblyId,
    required bool hasInsurance,
    double? insuranceAmount,
  }) async {
    try {
      final response = await _apiClient.patch(
        '/assemblies/$assemblyId',
        data: {
          'hasInsurance': hasInsurance,
          if (insuranceAmount != null) 'insuranceAmount': insuranceAmount,
        },
      );
      return response.statusCode == 200;
    } on DioException catch (e) {
      debugPrint('Error updating assembly insurance: $e');
      return false;
    }
  }

  /// Обновить способ доставки сборки
  Future<AssemblyDeliveryUpdateResult> updateAssemblyDelivery({
    required int assemblyId,
    int? expectedTariffId,
    required String deliveryMethod,
    ({int? kopeks})? declaredValueUpdate,
    String? recipientName,
    String? recipientPhone,
    String? recipientCity,
    String? transportCompanyName,
  }) async {
    if (deliveryMethod != 'self_pickup' &&
        deliveryMethod != 'transport_company') {
      return AssemblyDeliveryUpdateResult.failed;
    }
    final changes = <String, dynamic>{
      'deliveryMethod': deliveryMethod,
      if (deliveryMethod == 'transport_company' && declaredValueUpdate != null)
        'deliveryDeclaredValueKopeks': declaredValueUpdate.kopeks,
      if (recipientName != null) 'recipientName': recipientName,
      if (recipientPhone != null) 'recipientPhone': recipientPhone,
      if (recipientCity != null) 'recipientCity': recipientCity,
      if (transportCompanyName != null)
        'transportCompanyName': transportCompanyName,
    };
    final path = '/assemblies/$assemblyId';
    try {
      final response = await _apiClient.patch(
        path,
        data: {
          ...changes,
          if (expectedTariffId != null) 'expectedTariffId': expectedTariffId,
        },
      );
      return response.statusCode == 200
          ? AssemblyDeliveryUpdateResult.saved
          : _assemblyDeliveryUpdateError(response);
    } on DioException catch (e) {
      debugPrint(
        'Error updating assembly delivery: ${e.type} (${e.response?.statusCode})',
      );
      final status = e.response?.statusCode;
      if (status == null || status >= 500) {
        // A dropped acknowledgement does not mean the write failed.
        try {
          final current = (await _apiClient.get(path)).data;
          if (current is! Map ||
              current['id']?.toString() != assemblyId.toString()) {
            return AssemblyDeliveryUpdateResult.unknown;
          }
          if (expectedTariffId != null &&
              current['tariffId']?.toString() != expectedTariffId.toString()) {
            return AssemblyDeliveryUpdateResult.forwardingChanged;
          }
          if (changes.entries.every(
            (field) =>
                current.containsKey(field.key) &&
                current[field.key] == field.value,
          )) {
            return AssemblyDeliveryUpdateResult.saved;
          }
        } on Exception {
          // Keep the draft until the client can read the assembly again.
        }
        return AssemblyDeliveryUpdateResult.unknown;
      }
      return _assemblyDeliveryUpdateError(e.response);
    } on Exception {
      return AssemblyDeliveryUpdateResult.failed;
    }
  }

  /// Подтвердить фактическое получение сборки клиентом.
  Future<bool> confirmAssemblyReceipt(int assemblyId) async {
    try {
      final response = await _apiClient.post(
        '/client/assemblies/$assemblyId/confirm-receipt',
      );
      return response.statusCode == 200;
    } on DioException catch (e) {
      debugPrint('Error confirming assembly receipt: $e');
      debugPrint('Response data: ${e.response?.data}');
      return false;
    }
  }
}

enum AssemblyDeliveryUpdateResult {
  saved,
  methodLocked,
  forwardingChanged,
  recipientRequired,
  unknown,
  failed,
}

AssemblyDeliveryUpdateResult _assemblyDeliveryUpdateError(Response? response) {
  final data = response?.data;
  if (data is! Map) return AssemblyDeliveryUpdateResult.failed;
  return switch (data['code']) {
    'ASSEMBLY_DELIVERY_METHOD_LOCKED' when response?.statusCode == 409 =>
      AssemblyDeliveryUpdateResult.methodLocked,
    'FORWARDING_RECIPIENT_REQUIRED' =>
      AssemblyDeliveryUpdateResult.recipientRequired,
    'FORWARDING_POLICY_INVALID' ||
    'FORWARDING_COMPANY_UNAVAILABLE' ||
    'FORWARDING_METHOD_NOT_ALLOWED' ||
    'FORWARDING_DELIVERY_CHANGED' ||
    'FORWARDING_RESET_REQUIRED' ||
    'FORWARDING_ADDRESS_MISMATCH' =>
      AssemblyDeliveryUpdateResult.forwardingChanged,
    _ => AssemblyDeliveryUpdateResult.failed,
  };
}

/// Провайдер для API сервиса сборок
final assembliesApiServiceProvider = Provider<AssembliesApiService>((ref) {
  return AssembliesApiService(ref);
});

/// Модель типа упаковки

/// Модель типа упаковки
class PackagingType {
  final int id;
  final String name;
  final String? nameRu;
  final String? nameZh;
  final String kind;
  final bool suitableForFragileGoods;
  final String unitLabel;
  final double unitStep;
  final double baseCost;

  const PackagingType({
    required this.id,
    required this.name,
    this.nameRu,
    this.nameZh,
    this.kind = 'primary',
    this.suitableForFragileGoods = false,
    this.unitLabel = 'шт.',
    this.unitStep = 1,
    this.baseCost = 0,
  });

  factory PackagingType.fromJson(Map<String, dynamic> json) {
    return PackagingType(
      id: int.tryParse(json['id'].toString()) ?? 0,
      name: json['name'] as String? ?? json['nameRu'] as String? ?? '',
      nameRu: json['nameRu'] as String?,
      nameZh: json['nameZh'] as String?,
      kind: json['kind'] as String? ?? 'primary',
      suitableForFragileGoods:
          json['suitableForFragileGoods'] as bool? ?? false,
      unitLabel: json['unitLabel']?.toString() ?? 'шт.',
      unitStep: json['unitStep'] != null
          ? double.tryParse(json['unitStep'].toString()) ?? 1
          : 1,
      baseCost: json['baseCost'] != null
          ? double.tryParse(json['baseCost'].toString()) ?? 0
          : 0,
    );
  }

  bool get isPrimary => kind != 'addon';
  bool get isAddon => kind == 'addon';
  String get displayName => nameRu ?? name;
  String localizedName(bool chinese) =>
      chinese && nameZh?.trim().isNotEmpty == true ? nameZh! : displayName;
}

// The wizard reads both futures without a listener. A Riverpod retry can
// remain paused indefinitely here. ApiClient already retries transient GETs.
/// Провайдер для тарифов (с поддержкой clientId)
final tariffsProvider = FutureProvider<List<Tariff>>((ref) async {
  final apiClient = ref.read(apiClientProvider);

  try {
    final response = await apiClient.get(
      '/tariffs',
      queryParameters: {'activeOnly': 'true'},
    );

    if (response.statusCode == 200 && response.data != null) {
      final data = response.data as Map<String, dynamic>;
      final tariffList =
          data['tariffs'] as List<dynamic>? ??
          data['data'] as List<dynamic>? ??
          [];

      return tariffList
          .map((json) => Tariff.fromJson(json as Map<String, dynamic>))
          .where((t) => t.isActive)
          .toList();
    }
    return [];
  } on DioException catch (e) {
    debugPrint('Error loading tariffs: $e');
    rethrow;
  }
}, retry: (_, _) => null);

/// Провайдер для типов упаковки
final packagingTypesProvider = FutureProvider<List<PackagingType>>((ref) async {
  final apiClient = ref.read(apiClientProvider);

  try {
    final response = await apiClient.get('/packagings');

    if (response.statusCode == 200 && response.data != null) {
      final data = response.data as Map<String, dynamic>;
      final packagingList =
          data['packagings'] as List<dynamic>? ??
          data['data'] as List<dynamic>? ??
          [];

      return packagingList
          .map((json) => PackagingType.fromJson(json as Map<String, dynamic>))
          .toList();
    }
    return [];
  } on DioException catch (e) {
    debugPrint('Error loading packaging types: $e');
    rethrow;
  }
}, retry: (_, _) => null);

DateTime? _parseDate(dynamic value) {
  if (value == null) return null;
  if (value is DateTime) return value;
  if (value is String && value.trim().isNotEmpty) {
    return DateTime.tryParse(value);
  }
  return null;
}

/// Модель тарифа
class Tariff {
  final int id;
  final String name;
  final String? nameZh;
  final double baseCost;
  final double? packagingRemovalTransportPrice;
  final double? packagingRemovalAllPrice;
  final bool supportsPackagingRemovalTargets;
  final bool isActive;
  final bool isCurrentlyActive;
  final DateTime? validFrom;
  final DateTime? validTo;
  final bool requiresProductInfo;
  final bool requiresCompleteProductInfo;
  final ForwardingPolicy? forwardingPolicy;
  final String? forwardingRevision;
  final TariffProductRules? _productRules;
  TariffProductRules get productRules =>
      _productRules ??
      TariffProductRules.legacy(
        requiresProductInfo,
        requiresCompleteProductInfo,
      );
  final int? cargoCarrierId;
  // null keeps the legacy workflow. An empty list blocks this tariff.
  final List<CargoMarket>? arrivalMarkets;
  final int? defaultArrivalMarketId;
  final Map<int, Set<int>> disabledPackagingByMarket;

  const Tariff({
    required this.id,
    required this.name,
    this.nameZh,
    required this.baseCost,
    this.packagingRemovalTransportPrice,
    this.packagingRemovalAllPrice,
    this.supportsPackagingRemovalTargets = false,
    this.isActive = true,
    this.isCurrentlyActive = true,
    this.validFrom,
    this.validTo,
    this.requiresProductInfo = false,
    this.requiresCompleteProductInfo = false,
    this.forwardingPolicy,
    this.forwardingRevision,
    this._productRules,
    this.cargoCarrierId,
    this.arrivalMarkets,
    this.defaultArrivalMarketId,
    this.disabledPackagingByMarket = const {},
  });

  String localizedName(bool chinese) =>
      chinese && nameZh?.trim().isNotEmpty == true ? nameZh! : name;

  factory Tariff.fromJson(Map<String, dynamic> json) {
    // A damaged revision must not silently disable the create precondition.
    final revision = json['forwardingRevision'];
    if (json.containsKey('forwardingRevision') &&
        (revision is! String ||
            !RegExp(r'^[0-9a-fA-F]{64}$').hasMatch(revision))) {
      throw const FormatException('Invalid forwardingRevision');
    }
    final carrierId = json['cargoCarrierId'];
    final markets = json['arrivalMarkets'] == null
        ? null
        : parseCargoMarkets(json['arrivalMarkets']);
    return Tariff(
      cargoCarrierId: carrierId is int ? carrierId : null,
      arrivalMarkets: markets,
      defaultArrivalMarketId: parseDefaultCargoMarketId(json, markets),
      disabledPackagingByMarket: parseMarketPackagingRestrictions(
        json['arrivalMarkets'],
      ),
      id: int.tryParse(json['id'].toString()) ?? 0,
      name: json['name'] as String? ?? '',
      nameZh: json['nameZh'] as String?,
      baseCost: json['baseCost'] != null
          ? double.tryParse(json['baseCost'].toString()) ?? 0
          : 0,
      packagingRemovalTransportPrice:
          json['packagingRemovalTransportPrice'] != null
          ? double.tryParse(json['packagingRemovalTransportPrice'].toString())
          : null,
      packagingRemovalAllPrice: json['packagingRemovalAllPrice'] != null
          ? double.tryParse(json['packagingRemovalAllPrice'].toString())
          : null,
      supportsPackagingRemovalTargets:
          json['supportsPackagingRemovalTargets'] == true,
      isActive: json['isActive'] as bool? ?? true,
      isCurrentlyActive:
          json['isCurrentlyActive'] as bool? ??
          json['isActive'] as bool? ??
          true,
      validFrom: _parseDate(json['validFrom']),
      validTo: _parseDate(json['validTo']),
      requiresProductInfo: json['requiresProductInfo'] as bool? ?? false,
      requiresCompleteProductInfo: json['requiresCompleteProductInfo'] == true,
      forwardingPolicy: ForwardingPolicy.parse(json['forwardingPolicy']),
      forwardingRevision: revision as String?,
      productRules: TariffProductRules.fromJson(json),
    );
  }
}
