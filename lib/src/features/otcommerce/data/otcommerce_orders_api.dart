import 'dart:typed_data';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http_parser/http_parser.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../../../core/network/api_client.dart';
import '../../payments/presentation/payment_receipt_picker.dart';
import 'otcommerce_store_api.dart';

final otcommerceOrdersApiProvider = Provider<OtcommerceOrdersApi>((ref) {
  ref.watch(otcommerceIdentityProvider);
  return OtcommerceOrdersApi(ref.watch(apiClientProvider));
});

Map<String, dynamic> otcommerceMap(dynamic value) =>
    Map<String, dynamic>.from(value as Map);

class OtcommerceOrdersApi {
  OtcommerceOrdersApi(this.api);
  final ApiClient api;

  Future<Map<String, dynamic>> list(int codeId, {int page = 1}) async {
    final r = await api.get(
      '/shop/otcommerce/orders',
      queryParameters: {'clientCodeId': codeId, 'page': page, 'limit': 20},
    );
    return otcommerceMap(r.data);
  }

  Future<Map<String, dynamic>> detail(int id) async => otcommerceMap(
    (await api.get('/shop/otcommerce/orders/$id')).data['order'],
  );

  /// Persist an intention before sending. A failed transport reuses the UUID.
  Future<Map<String, dynamic>> submit({
    required String owner,
    required int codeId,
    required String quoteToken,
    required List<Map<String, dynamic>> cartRevision,
    bool Function()? isCurrent,
  }) async {
    final ordered = [...cartRevision]
      ..sort((a, b) => a['id'].toString().compareTo(b['id'].toString()));
    final fingerprint = sha256
        .convert(utf8.encode(jsonEncode([owner, codeId, ordered])))
        .toString();
    final preferences = await SharedPreferences.getInstance();
    if (isCurrent != null && !isCurrent()) {
      throw StateError('order_scope_changed');
    }
    final key = 'otcommerce.order.pending.v1.$fingerprint';
    Map<String, dynamic>? intention;
    final saved = preferences.getString(key);
    if (saved != null) {
      try {
        final decoded = jsonDecode(saved);
        if (decoded is Map) intention = otcommerceMap(decoded);
      } on FormatException {
        intention = null;
      }
    }
    if (intention?['idempotencyKey'] is! String ||
        intention?['quoteToken'] is! String) {
      intention = {
        'idempotencyKey': const Uuid().v4(),
        'quoteToken': quoteToken,
      };
    }
    await preferences.setString(key, jsonEncode(intention));
    if (isCurrent != null && !isCurrent()) {
      throw StateError('order_scope_changed');
    }
    try {
      final response = await api.post(
        '/shop/otcommerce/orders',
        data: {
          'clientCodeId': codeId,
          'idempotencyKey': intention!['idempotencyKey'],
          'quoteToken': intention['quoteToken'],
        },
      );
      final order = otcommerceMap(response.data['order']);
      await preferences.remove(key);
      return order;
    } on DioException catch (error) {
      final data = error.response?.data;
      final reason = data is Map
          ? (data['reason'] ?? data['error'])?.toString()
          : null;
      if ([
        'quote_changed',
        'quote_expired',
        'quote_required',
        'cart_revision_conflict',
        'idempotency_conflict',
        'order_price_unavailable',
        'marketplace_unavailable',
      ].contains(reason)) {
        await preferences.remove(key);
      }
      rethrow;
    }
  }

  Future<Map<String, dynamic>> payment(int id) async => otcommerceMap(
    (await api.post('/shop/otcommerce/orders/$id/payment')).data['payment'],
  );

  Future<Map<String, dynamic>> receipt(
    int id,
    PaymentReceiptSelection file,
  ) async {
    final r = await api.post(
      '/shop/otcommerce/orders/$id/receipt',
      data: FormData.fromMap({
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
