/// Final delivery after Cargo arrives. Assemblies use their own snapshot,
/// never the latest tariff or a later version of the global directory.
class ForwardingPolicy {
  const ForwardingPolicy._({
    required this.mode,
    required this.allowCustom,
    required this.companies,
    this.warehouseAddress,
  });

  final String mode;
  final bool allowCustom;
  final List<String> companies;
  final String? warehouseAddress;

  static const _invalid = ForwardingPolicy._(
    mode: 'invalid',
    allowCustom: false,
    companies: [],
  );

  static ForwardingPolicy? parse(Object? raw) {
    // Only a missing policy denotes the legacy, unrestricted workflow.
    if (raw == null) return null;
    if (raw is! Map) return _invalid;
    final mode = raw['mode'];
    final allowCustom = raw['allowCustom'];
    final destination = raw['destination'];
    final address = raw['warehouseAddress'];
    final ids = raw['companyIds'];
    final rows = raw['companies'];
    if (mode is! String ||
        !const {'choice', 'self_pickup', 'transport_company'}.contains(mode) ||
        allowCustom is! bool ||
        (destination != 'address' && destination != 'warehouse') ||
        (destination == 'warehouse' &&
            (address is! String || address.trim().isEmpty)) ||
        (destination == 'address' && address != null) ||
        !raw.containsKey('companyIds') ||
        (ids != null &&
            (ids is! List ||
                ids.isEmpty ||
                ids.any((id) => id is! int || id < 1) ||
                ids.toSet().length != ids.length)) ||
        (mode == 'self_pickup' &&
            (ids != null || allowCustom || destination != 'address')) ||
        rows is! List) {
      return _invalid;
    }
    final companies = <String>[];
    for (final row in rows) {
      if (row is! Map || row['id'] is! int || row['name'] is! String) {
        return _invalid;
      }
      final name = (row['name'] as String).trim();
      if (name.isEmpty ||
          (row['id'] as int) < 1 ||
          (ids is List && !ids.contains(row['id']))) {
        return _invalid;
      }
      if (row['isActive'] != false) companies.add(name);
    }
    return ForwardingPolicy._(
      mode: mode,
      allowCustom: allowCustom,
      companies: List.unmodifiable(companies),
      warehouseAddress: destination == 'warehouse'
          ? (address as String).trim()
          : null,
    );
  }

  bool get pickup => mode == 'choice' || mode == 'self_pickup';
  bool get transport =>
      (mode == 'choice' || mode == 'transport_company') &&
      (allowCustom || companies.isNotEmpty);
  bool get available => pickup || transport;

  bool allows(String method) => switch (method) {
    'self_pickup' => pickup,
    'transport_company' => transport,
    _ => false,
  };

  String? get fixedMethod => pickup == transport
      ? null
      : pickup
      ? 'self_pickup'
      : 'transport_company';

  String? get fixedCompany =>
      !allowCustom && companies.length == 1 ? companies.single : null;

  String? companyFor(String? input) {
    if (fixedCompany != null) return fixedCompany;
    if (input == null || !transport) return null;
    final name = input.trim();
    return allowCustom || companies.contains(name) ? name : null;
  }
}
