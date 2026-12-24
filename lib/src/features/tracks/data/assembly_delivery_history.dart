import '../../../core/network/api_client.dart';
import '../domain/forwarding_policy.dart';

typedef AssemblyDeliveryHistoryIdentity = (
  String,
  String,
  String,
  String,
  String,
);

class AssemblyDeliveryHistoryEntry {
  const AssemblyDeliveryHistoryEntry({
    required this.assemblyNumber,
    required this.method,
    this.recipientName = '',
    this.recipientPhone = '',
    this.recipientCity = '',
    this.transportCompanyName = '',
  });

  final String assemblyNumber;
  final String method;
  final String recipientName;
  final String recipientPhone;
  final String recipientCity;
  final String transportCompanyName;

  AssemblyDeliveryHistoryIdentity get identity => method == 'self_pickup'
      ? (method, '', '', '', '')
      : (
          method,
          transportCompanyName,
          recipientName,
          recipientPhone,
          recipientCity,
        );
}

class AssemblyDeliveryHistoryPage {
  const AssemblyDeliveryHistoryPage({
    required this.entries,
    required this.nextOffset,
  });

  final List<AssemblyDeliveryHistoryEntry> entries;
  final int? nextOffset;
}

Future<AssemblyDeliveryHistoryPage> fetchAssemblyDeliveryHistory(
  ApiClient api, {
  required int assemblyId,
  required int offset,
}) async {
  const pageSize = 20;
  // With no clientCode the API returns all assemblies owned by the current client.
  final response = await api.get(
    '/assemblies',
    queryParameters: {
      'take': pageSize,
      'skip': offset,
      'sortBy': 'createdAt',
      'sortDirection': 'desc',
    },
  );
  final data = response.data;
  if (data is! Map || data['assemblies'] is! List) {
    throw const FormatException('Invalid assembly delivery history response');
  }

  final rows = data['assemblies'] as List;
  final entries = <AssemblyDeliveryHistoryEntry>[];
  for (final row in rows.whereType<Map>()) {
    final id = int.tryParse(row['id'].toString());
    if (id == null || id <= 0 || id == assemblyId) continue;
    final entry = _parseEntry(row);
    if (entry != null) entries.add(entry);
  }

  final nextOffset = offset + rows.length;
  final pagination = data['pagination'];
  final total = pagination is Map ? pagination['total'] : data['total'];
  final hasMore = switch (data['hasMore']) {
    final bool hasMore => hasMore,
    _ => total is int ? nextOffset < total : rows.length == pageSize,
  };
  return AssemblyDeliveryHistoryPage(
    entries: List.unmodifiable(entries),
    nextOffset: rows.isNotEmpty && hasMore ? nextOffset : null,
  );
}

AssemblyDeliveryHistoryEntry? _parseEntry(Map row) {
  String field(String key) => switch (row[key]) {
    final String value => value.trim(),
    _ => '',
  };

  final assemblyNumber = field('number');
  if (assemblyNumber.isEmpty) return null;
  final method = field('deliveryMethod');
  if (method == 'self_pickup') {
    return AssemblyDeliveryHistoryEntry(
      assemblyNumber: assemblyNumber,
      method: method,
    );
  }
  if (method != 'transport_company') return null;

  final policy = ForwardingPolicy.parse(row['forwardingPolicy']);
  if (policy?.transport == false) return null;
  final carrier = field('transportCompanyName');
  final name = field('recipientName');
  final phone = field('recipientPhone');
  final city = field('recipientCity');
  if (carrier.isEmpty || name.isEmpty || phone.isEmpty || city.isEmpty) {
    return null;
  }

  return AssemblyDeliveryHistoryEntry(
    assemblyNumber: assemblyNumber,
    method: method,
    transportCompanyName: carrier,
    recipientName: name,
    recipientPhone: phone,
    // A terminal is never a customer address, even inside delivery history.
    recipientCity: policy?.warehouseAddress == null ? city : '',
  );
}
