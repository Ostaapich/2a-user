import 'dart:typed_data';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http_parser/http_parser.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../../../core/network/api_client.dart';
import '../../payments/data/payment_ui.dart';
import '../../payments/presentation/payment_receipt_picker.dart';
import 'otcommerce_store_api.dart';

final otcommerceOrdersApiProvider = Provider<OtcommerceOrdersApi>((ref) {
  ref.watch(otcommerceIdentityProvider);
  return OtcommerceOrdersApi(ref.watch(apiClientProvider));
});

final otcommercePendingOrdersProvider = FutureProvider.autoDispose
    .family<
      ({bool pending, Map<String, int> confirmed}),
      ({String identity, int codeId})
    >(
      (ref, scope) => ref
          .watch(otcommerceOrdersApiProvider)
          .checkPending(
            owner: scope.identity,
            codeId: scope.codeId,
            isCurrent: () =>
                ref.mounted && scope == ref.read(otcommerceCartScopeProvider),
          ),
    );

Map<String, dynamic> otcommerceMap(dynamic value) =>
    Map<String, dynamic>.from(value as Map);

class OtcommerceOrdersApi {
  OtcommerceOrdersApi(this.api);
  final ApiClient api;

  Future<Map<String, dynamic>> list(
    int codeId, {
    int page = 1,
    bool postDelivery = false,
  }) async {
    final r = await api.get(
      '/shop/otcommerce/orders',
      queryParameters: {
        ...paymentUiQuery,
        'clientCodeId': codeId,
        'page': page,
        'limit': 20,
        if (postDelivery) 'serviceDirection': 'post',
      },
    );
    return otcommerceMap(r.data);
  }

  Future<Map<String, dynamic>> detail(int id) async => otcommerceMap(
    (await api.get(
      '/shop/otcommerce/orders/$id',
      queryParameters: paymentUiQuery,
    )).data['order'],
  );

  static String _fingerprint(Object value) =>
      sha256.convert(utf8.encode(jsonEncode(value))).toString();

  static String _pendingPrefix(String owner, int codeId) =>
      'otcommerce.order.pending.v2.${_fingerprint([owner, codeId])}.';

  static String _cartFingerprint(
    String owner,
    int codeId,
    List<Map<String, dynamic>> revision, {
    bool postDelivery = false,
  }) {
    final ordered = [...revision]
      ..sort((a, b) => a['id'].toString().compareTo(b['id'].toString()));
    return _fingerprint([owner, codeId, ordered, if (postDelivery) 'post']);
  }

  static Map<String, dynamic>? _readIntention(String? saved) {
    if (saved == null) return null;
    try {
      final decoded = jsonDecode(saved);
      if (decoded is Map &&
          decoded['idempotencyKey'] is String &&
          decoded['quoteToken'] is String) {
        return otcommerceMap(decoded);
      }
    } on FormatException {
      return null;
    }
    return null;
  }

  static const _rejectedIntentionReasons = {
    'quote_changed',
    'quote_expired',
    'quote_required',
    'cart_revision_conflict',
    'idempotency_conflict',
    'order_price_unavailable',
    'product_stale',
    'marketplace_unavailable',
    'client_code_not_found',
  };

  static bool requiresNewQuote(Object error) {
    final response = error is DioException ? error.response : null;
    final data = response?.data;
    return data is Map &&
        _rejectedIntentionReasons.contains(data['reason'] ?? data['error']);
  }

  static bool outcomeUnknown(Object error) => otcommerceWriteUncertain(error);

  /// Persist an intention before sending. A failed transport reuses the UUID.
  Future<Map<String, dynamic>> submit({
    required String owner,
    required int codeId,
    required String quoteToken,
    required List<Map<String, dynamic>> cartRevision,
    bool postDelivery = false,
    bool Function()? isCurrent,
  }) async {
    final fingerprint = _cartFingerprint(
      owner,
      codeId,
      cartRevision,
      postDelivery: postDelivery,
    );
    final preferences = await SharedPreferences.getInstance();
    if (isCurrent?.call() == false) throw StateError('order_scope_changed');

    final key = '${_pendingPrefix(owner, codeId)}$fingerprint';
    final legacyKey = 'otcommerce.order.pending.v1.$fingerprint';
    final intention =
        _readIntention(preferences.getString(key)) ??
        _readIntention(preferences.getString(legacyKey)) ??
        {'idempotencyKey': const Uuid().v4(), 'quoteToken': quoteToken};
    if (!await preferences.setString(key, jsonEncode(intention))) {
      throw StateError('order_intention_not_persisted');
    }
    if (isCurrent?.call() == false) throw StateError('order_scope_changed');

    try {
      final response = await api.post(
        '/shop/otcommerce/orders',
        queryParameters: paymentUiQuery,
        options: Options(receiveTimeout: const Duration(seconds: 50)),
        data: {
          'clientCodeId': codeId,
          'idempotencyKey': intention['idempotencyKey'],
          'quoteToken': intention['quoteToken'],
          if (postDelivery) 'serviceDirection': 'post',
        },
      );
      final data = response.data;
      final order = data is Map ? data['order'] : null;
      if (order is! Map || order['id'] is! int || (order['id'] as int) <= 0) {
        throw const FormatException('Invalid order submission response');
      }
      await preferences.remove(key);
      if (preferences.containsKey(legacyKey)) {
        await preferences.remove(legacyKey);
      }
      return otcommerceMap(order);
    } on DioException catch (error) {
      if (requiresNewQuote(error)) {
        await preferences.remove(key);
        if (preferences.containsKey(legacyKey)) {
          await preferences.remove(legacyKey);
        }
      }
      rethrow;
    }
  }

  /// An empty result can mean the original request is still being processed.
  /// This lookup never submits again or consumes items from the cart.
  Future<({bool pending, Map<String, int> confirmed})> checkPending({
    required String owner,
    required int codeId,
    required bool Function() isCurrent,
    List<Map<String, dynamic>>? cartRevision,
    bool postDelivery = false,
  }) async {
    final preferences = await SharedPreferences.getInstance();
    final prefix = _pendingPrefix(owner, codeId);
    final confirmed = <String, int>{};
    var pending = false;
    final keys = cartRevision == null
        ? preferences.getKeys().where((key) => key.startsWith(prefix))
        : [
            '$prefix${_cartFingerprint(owner, codeId, cartRevision, postDelivery: postDelivery)}',
          ];
    for (final key in keys) {
      if (!isCurrent()) break;
      final intention = _readIntention(preferences.getString(key));
      if (intention == null) continue;
      try {
        final response = await api.get(
          '/shop/otcommerce/orders/submission',
          queryParameters: {
            'clientCodeId': codeId,
            'idempotencyKey': intention['idempotencyKey'],
          },
        );
        final data = response.data;
        final order = data is Map ? data['order'] : null;
        final id = order is Map ? order['id'] : null;
        if (id is int && id > 0) {
          confirmed[key] = id;
        } else {
          pending = true;
        }
      } on DioException {
        pending = true;
      }
    }
    return (pending: pending, confirmed: confirmed);
  }

  Future<void> acknowledgePending(String key) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.remove(key);
  }

  Future<Map<String, dynamic>> payment(
    int id, {
    String? method,
    int? currentPaymentId,
  }) async => otcommerceMap(
    (await api.post(
      '/shop/otcommerce/orders/$id/payment',
      queryParameters: paymentUiQuery,
      data: method == null
          ? null
          : {
              'method': method,
              if (currentPaymentId != null)
                'currentPaymentId': currentPaymentId,
            },
    )).data['payment'],
  );

  Future<Map<String, dynamic>> receipt(
    int id,
    PaymentReceiptSelection file, {
    int? paymentId,
  }) async {
    final r = await api.post(
      '/shop/otcommerce/orders/$id/receipt',
      data: FormData.fromMap({
        if (paymentId != null) 'paymentId': paymentId.toString(),
        'file': MultipartFile.fromBytes(
          file.bytes,
          filename: file.fileName,
          contentType: MediaType.parse(file.mimeType),
        ),
      }),
    );
    return otcommerceMap(r.data['payment']);
  }

  Future<({Uint8List bytes, String extension})> receiptFile(
    int id,
    String url,
  ) async {
    final uri = Uri.tryParse(url);
    final path = uri?.path.replaceFirst(RegExp(r'^/api/'), '/') ?? '';
    if (!RegExp(
      '^/shop/otcommerce/orders/$id/receipts/[1-9][0-9]*/file'
      r'$',
    ).hasMatch(path)) {
      throw const FormatException('Invalid receipt URL');
    }
    final r = await api.get<List<int>>(
      path,
      options: Options(responseType: ResponseType.bytes),
    );
    if (r.data == null || r.data!.isEmpty) {
      throw const FormatException('Empty receipt file');
    }
    final mime = r.headers.value('content-type')?.split(';').first;
    final ext = switch (mime) {
      'application/pdf' => 'pdf',
      'image/png' => 'png',
      'image/webp' => 'webp',
      'image/heic' => 'heic',
      'image/heif' => 'heif',
      'image/jpeg' => 'jpg',
      _ => 'bin',
    };
    return (bytes: Uint8List.fromList(r.data!), extension: ext);
  }
}
