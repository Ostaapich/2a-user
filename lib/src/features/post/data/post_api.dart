import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../auth/data/auth_provider.dart';

typedef PostRecord = Map<String, dynamic>;

PostRecord postRecord(Object? value) =>
    value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};

List<PostRecord> postRows(Object? value) =>
    value is List ? value.whereType<Map>().map(postRecord).toList() : [];

// Use the company returned by login / auth/me, never the selected code or
// an agent's display name. Older saved profiles only have the nested agent.
bool isPostAgent(AuthState auth) {
  if (!auth.isLoggedIn) return false;
  final client = auth.clientData;
  final agent = postRecord(client?['agent']);
  final id = client?['agentId'] ?? agent['id'];
  return id == 1 || (id == null && agent['domain'] == '2a-logistic.ru');
}

bool postEnabled(PostRecord? overview) =>
    overview?['visible'] != false &&
    overview?['enabled'] == true &&
    overview?['setupRequired'] != true;

bool postShopAvailable(PostRecord? data) =>
    data?['visible'] == true ||
    (data?['visible'] != false &&
        (postEnabled(data) || data?['setupRequired'] == true));

bool postInDevelopment(PostRecord data) =>
    data['companyEnabled'] == false ||
    (data['companyEnabled'] == null && data['setupRequired'] == true);

List<PostRecord> postClientCodes(PostRecord overview) => [
  for (final row in postRows(overview['codes'] ?? overview['clientCodes']))
    if (row case {
      'id': int id,
      'code': String code,
    } when id > 0 && code.trim().isNotEmpty)
      row,
];

final postApiProvider = Provider<PostApi>(
  (ref) => PostApi(ref.watch(apiClientProvider)),
);

final postOverviewProvider = FutureProvider.autoDispose<PostRecord>((ref) {
  final auth = ref.watch(authProvider);
  if (!isPostAgent(auth)) return <String, dynamic>{};
  return ref.watch(postApiProvider).overview().then((data) {
    if (data['visible'] == false) return <String, dynamic>{};
    // API versions before the company rollout only flagged the Chrome pilot.
    if (!data.containsKey('visible') && data['enabled'] == false) {
      return <String, dynamic>{
        ...data,
        'visible': true,
        'companyEnabled': false,
        if (data['hasHistory'] != true) 'setupRequired': true,
      };
    }
    return data;
  });
});

final class PostApi {
  const PostApi(this.api);
  final ApiClient api;

  Future<PostRecord> overview() async =>
      postRecord((await api.get('/client/post')).data['data']);

  Future<double> estimate({
    required int cityCode,
    required String mode,
    required int weightGrams,
    required int lengthCm,
    required int widthCm,
    required int heightCm,
  }) async {
    final response = await api.get(
      '/client/post',
      queryParameters: {
        'view': 'estimate',
        'cityCode': cityCode,
        'mode': mode,
        'weightGrams': weightGrams,
        'lengthCm': lengthCm,
        'widthCm': widthCm,
        'heightCm': heightCm,
      },
    );
    final result = postRecord(response.data?['data']);
    final amount = double.tryParse('${result['totalRub']}');
    if (result['cityCode'] != cityCode ||
        result['mode'] != mode ||
        amount == null ||
        !amount.isFinite ||
        amount <= 0) {
      throw const FormatException();
    }
    return amount;
  }

  Future<String?> translateTitle(String title) async {
    final response = await api.post(
      '/translate',
      data: {'text': title, 'direction': 'ru-zh'},
    );
    final value = response.data?['translation'];
    if (value is! String ||
        value.trim().isEmpty ||
        value.trim().length > 150 ||
        value.trim() == title ||
        !RegExp(r'[\u3400-\u9fff]').hasMatch(value)) {
      return null;
    }
    return value.trim();
  }

  Future<PostRecord> page(
    String view, {
    int page = 1,
    int? codeId,
    bool available = false,
    String? search,
  }) async {
    final response = await api.get(
      '/client/post',
      queryParameters: {
        'view': view,
        'page': page,
        if (codeId != null) 'clientCodeId': codeId,
        if (available) 'available': '1',
        if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
      },
    );
    return postRecord(response.data['data']);
  }

  Future<PostRecord> create(String action, PostRecord data) async {
    final response = await api.post(
      '/client/post',
      data: {'action': action, ...data},
    );
    return postRecord(response.data['data']);
  }

  Future<PostRecord> shipment(String id) async =>
      postRecord((await api.get('/client/post/shipments/$id')).data['data']);

  Future<String?> shipmentByRequest(String requestId) async {
    final response = await api.get(
      '/client/post',
      queryParameters: {'view': 'submission', 'requestId': requestId},
    );
    return postRecord(response.data['data'])['id'] as String?;
  }

  Future<PostRecord> change(String id, String action, {int? version}) async {
    final response = await api.post(
      '/client/post/shipments/$id',
      data: {'action': action, if (version != null) 'version': version},
    );
    return postRecord(response.data['data']);
  }

  Future<List<PostRecord>> cities(String query) async => postRows(
    (await api.get(
      '/client/post',
      queryParameters: {'view': 'cities', 'search': query},
    )).data['data'],
  );

  Future<List<PostRecord>> offices(int cityCode) async => postRows(
    (await api.get(
      '/client/post',
      queryParameters: {'view': 'offices', 'cityCode': cityCode},
    )).data['data'],
  );

  Future<Uint8List> photo(String id) async {
    final response = await api.get<List<int>>(
      '/client/post/shipments/$id',
      queryParameters: {'photo': '1'},
      options: Options(responseType: ResponseType.bytes),
    );
    return Uint8List.fromList(response.data ?? []);
  }
}
