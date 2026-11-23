BigInt? otcommerceScaledAmount(String text, int decimals) {
  if (!RegExp(r'^\d+(?:\.\d+)?$').hasMatch(text)) return null;
  final parts = text.split('.'), fraction = parts.length > 1 ? parts[1] : '';
  final factor = BigInt.from(10).pow(decimals);
  var value =
      BigInt.parse(parts[0]) * factor +
      BigInt.parse(
        fraction.padRight(decimals, '0').substring(0, decimals).isEmpty
            ? '0'
            : fraction.padRight(decimals, '0').substring(0, decimals),
      );
  if (fraction.length > decimals && int.parse(fraction[decimals]) >= 5) {
    value += BigInt.one;
  }
  return value;
}

BigInt _round(BigInt numerator, BigInt denominator) =>
    (numerator + denominator ~/ BigInt.two) ~/ denominator;
String otcommerceRubles(BigInt amount) {
  final digits = (amount ~/ BigInt.from(100)).toString();
  final grouped = digits.replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => '\u00a0',
  );
  final kopecks = (amount % BigInt.from(100)).toString().padLeft(2, '0');
  return '$grouped,$kopecks ₽';
}

class OtcommerceCommissionTier {
  const OtcommerceCommissionTier({
    required this.minimumKopecks,
    required this.basisPoints,
  });
  final BigInt minimumKopecks;
  final int basisPoints;
}

class OtcommerceCommissionPolicy {
  const OtcommerceCommissionPolicy({
    required this.mode,
    this.percentBasisPoints = 0,
    this.basis = 'unit_price',
    this.tiers = const [],
  });
  final String mode, basis;
  final int percentBasisPoints;
  final List<OtcommerceCommissionTier> tiers;
  factory OtcommerceCommissionPolicy.fromJson(Map<String, dynamic> json) {
    if (json['version'] != 1) {
      throw const FormatException('invalid_pricing_version');
    }
    final mode = json['mode'];
    int percent(Object? value) {
      if (!RegExp(r'^\d{1,15}(?:\.\d{1,2})?$').hasMatch(value.toString())) {
        throw const FormatException('invalid_commission');
      }
      final parsed = otcommerceScaledAmount(value.toString(), 2);
      if (parsed == null || parsed > BigInt.from(10000)) {
        throw const FormatException('invalid_commission');
      }
      return parsed.toInt();
    }

    if (mode == 'none') return const OtcommerceCommissionPolicy(mode: 'none');
    if (mode == 'flat') {
      return OtcommerceCommissionPolicy(
        mode: 'flat',
        percentBasisPoints: percent(json['percent']),
      );
    }
    if (mode != 'tiered' ||
        !['unit_price', 'order_subtotal'].contains(json['basis']) ||
        json['tiers'] is! List) {
      throw const FormatException('invalid_commission_policy');
    }
    if ((json['tiers'] as List).length > 20) {
      throw const FormatException('invalid_commission_tiers');
    }
    final tiers = <OtcommerceCommissionTier>[];
    for (final value in json['tiers'] as List) {
      final tier = Map<String, dynamic>.from(value as Map),
          minimum = otcommerceScaledAmount(tier['minRub'].toString(), 2);
      if (minimum == null ||
          tiers.isEmpty && minimum != BigInt.zero ||
          tiers.isNotEmpty && minimum <= tiers.last.minimumKopecks) {
        throw const FormatException('invalid_commission_tier');
      }
      tiers.add(
        OtcommerceCommissionTier(
          minimumKopecks: minimum,
          basisPoints: percent(tier['percent']),
        ),
      );
    }
    if (tiers.isEmpty) throw const FormatException('empty_commission_tiers');
    return OtcommerceCommissionPolicy(
      mode: 'tiered',
      basis: json['basis'] as String,
      tiers: tiers,
    );
  }
  int? percentFor({required BigInt unitBaseRub, BigInt? orderSubtotalRub}) {
    if (mode == 'none') return 0;
    if (mode == 'flat') return percentBasisPoints;
    final amount = basis == 'unit_price' ? unitBaseRub : orderSubtotalRub;
    if (amount == null) return null;
    return tiers.lastWhere((tier) => tier.minimumKopecks <= amount).basisPoints;
  }
}

class OtcommercePricingMetadata {
  const OtcommercePricingMetadata({
    required this.policy,
    this.rateMicro,
    this.rateDate,
  });
  final OtcommerceCommissionPolicy policy;
  final BigInt? rateMicro;
  final DateTime? rateDate;
  factory OtcommercePricingMetadata.fromJson(Map<String, dynamic> json) {
    final rate = json['rate'] is Map ? json['rate'] as Map : const {};
    final value = otcommerceScaledAmount('${rate['cnyRub'] ?? ''}', 6);
    return OtcommercePricingMetadata(
      policy: OtcommerceCommissionPolicy.fromJson(
        Map<String, dynamic>.from(json['policy'] as Map),
      ),
      rateMicro: value != null && value > BigInt.zero ? value : null,
      rateDate: DateTime.tryParse('${rate['date'] ?? ''}'),
    );
  }
  BigInt? baseRub(double? cny, {int quantity = 1}) {
    if (cny == null ||
        !cny.isFinite ||
        cny < 0 ||
        quantity < 1 ||
        rateMicro == null) {
      return null;
    }
    final cents = otcommerceScaledAmount(cny.toString(), 2);
    return cents == null
        ? null
        : _round(
            cents * BigInt.from(quantity) * rateMicro!,
            BigInt.from(1000000),
          );
  }

  ({BigInt baseRub, BigInt commissionRub, BigInt totalRub, int percent})? quote(
    double? cny, {
    int quantity = 1,
    BigInt? orderSubtotalRub,
  }) {
    final unit = baseRub(cny), base = baseRub(cny, quantity: quantity);
    if (unit == null || base == null) return null;
    final percent = policy.percentFor(
      unitBaseRub: unit,
      orderSubtotalRub: orderSubtotalRub,
    );
    if (percent == null) return null;
    final fee = _round(base * BigInt.from(percent), BigInt.from(10000));
    return (
      baseRub: base,
      commissionRub: fee,
      totalRub: base + fee,
      percent: percent,
    );
  }
}
