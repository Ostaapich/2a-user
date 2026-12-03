import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';

import 'sp_v2_models.dart';

final spWorkflowRepositoryProvider = Provider(
  (ref) => SpWorkflowRepository(ref.watch(apiClientProvider)),
);
final spWorkflowProvider = FutureProvider.autoDispose.family<SpWorkflow, int>(
  (ref, id) => ref.watch(spWorkflowRepositoryProvider).load(id),
  retry: (_, _) => null,
);

class SpWorkflow {
  const SpWorkflow(this.json);
  factory SpWorkflow.purchaseSnapshot(SpV2Purchase purchase) {
    final customers = <int, Map<String, dynamic>>{};
    for (final item in purchase.items) {
      final customer = item.customer;
      if (customer == null ||
          const {'cancelled', 'not_purchased'}.contains(item.status)) {
        continue;
      }
      final row = customers.putIfAbsent(
        customer.id,
        () => {
          'customerId': customer.id,
          'name': customer.fullName,
          'isOrganizerSelf': customer.isOrganizerSelf,
          'items': 0,
        },
      );
      row['items'] = spWorkflowInt(row, 'items') + 1;
    }
    return SpWorkflow({'customers': customers.values.toList(growable: false)});
  }

  final Map<String, dynamic> json;

  int get version => spWorkflowInt(json, 'version');
  int get cityCost => spWorkflowInt(json, 'cityCost');
  Map<String, dynamic>? get assembly => spWorkflowMap(json, 'assembly');
  Map<String, dynamic>? get invoice => spWorkflowMap(json, 'invoice');
  Map<String, dynamic>? get preview => spWorkflowMap(json, 'preview');
  Map<String, dynamic>? get posting => spWorkflowMap(json, 'posting');
  Map<String, dynamic> get rule =>
      spWorkflowMap(json, 'rule') ?? const {'mode': 'cost', 'value': 0};
  Map<String, dynamic> get earnings =>
      spWorkflowMap(json, 'earnings') ?? const {};
  List<Map<String, dynamic>> get tracks => spWorkflowRows(json, 'tracks');
  List<Map<String, dynamic>> get customers => spWorkflowRows(json, 'customers');
  List<Map<String, dynamic>> get receipts => spWorkflowRows(json, 'receipts');
  int get weighed => spWorkflowInt(json, 'weighed');

  int total(String key) =>
      customers.fold(0, (sum, row) => sum + spWorkflowInt(row, key));

  Map<String, dynamic>? customer(int id) {
    return customers.where((row) => row['customerId'] == id).firstOrNull;
  }
}

Map<String, dynamic>? spWorkflowMap(Map<String, dynamic> json, String key) {
  final value = json[key];
  return value is Map<String, dynamic> ? value : null;
}

List<Map<String, dynamic>> spWorkflowRows(
  Map<String, dynamic> json,
  String key,
) {
  final value = json[key];
  return value is List
      ? value.whereType<Map<String, dynamic>>().toList(growable: false)
      : const [];
}

int spWorkflowInt(Map<String, dynamic> json, String key) =>
    (json[key] as num?)?.toInt() ?? 0;

class SpWorkflowRepository {
  const SpWorkflowRepository(this._api);
  final ApiClient _api;

  String _path(int id) => '/client/sp-v2/purchases/$id/workflow';

  Future<Map<String, dynamic>> loadDefaults() async {
    final response = await _api.get('/client/sp-v2/organizer/defaults');
    return response.data as Map<String, dynamic>;
  }

  Future<void> saveDefaults(Map<String, dynamic> values) async {
    await _api.patch('/client/sp-v2/organizer/defaults', data: values);
  }

  Future<Map<String, dynamic>> lookupTrack(String number) async {
    final response = await _api.get(
      '/client/sp-v2/track-lookup',
      queryParameters: {'track': number},
    );
    return response.data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> attachTrack(String number, int itemId) async {
    final response = await _api.post(
      '/client/sp-v2/track-lookup',
      data: {'track': number, 'itemId': itemId},
    );
    return response.data as Map<String, dynamic>;
  }

  Future<SpWorkflow> load(int id) async {
    final response = await _api.get(_path(id));
    return SpWorkflow(response.data as Map<String, dynamic>);
  }

  Future<SpWorkflow> update(int id, Map<String, dynamic> command) async {
    final response = await _api.post(_path(id), data: command);
    return SpWorkflow(response.data as Map<String, dynamic>);
  }

  Future<List<Map<String, dynamic>>> findAssemblies(
    int id,
    String query,
  ) async {
    final response = await _api.get(
      _path(id),
      queryParameters: {'assemblies': query},
    );
    return spWorkflowRows(response.data as Map<String, dynamic>, 'assemblies');
  }
}
