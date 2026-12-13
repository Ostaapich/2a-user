enum InvoiceGiftKind { discount, bonusKg, insurance }

class InvoiceGiftOption {
  const InvoiceGiftOption({
    required this.id,
    required this.kind,
    required this.value,
  });

  final String id;
  final InvoiceGiftKind kind;
  final double value;

  static InvoiceGiftOption? fromJson(Object? json) {
    if (json is! Map || json['id'] is! String || json['value'] is! num) {
      return null;
    }
    final kind = switch (json['kind']) {
      'discount_per_kg' => InvoiceGiftKind.discount,
      'bonus_kg' => InvoiceGiftKind.bonusKg,
      'insurance' => InvoiceGiftKind.insurance,
      _ => null,
    };
    final value = (json['value'] as num).toDouble();
    if (kind == null || !value.isFinite || value <= 0) return null;
    return InvoiceGiftOption(
      id: json['id'] as String,
      kind: kind,
      value: value,
    );
  }
}

class InvoicePaymentGift {
  const InvoicePaymentGift({
    required this.state,
    required this.options,
    this.prize,
    this.discountUsd = 0,
    this.insuranceAmountCny,
  });

  final String state;
  final List<InvoiceGiftOption> options;
  final InvoiceGiftOption? prize;
  final double discountUsd;
  final double? insuranceAmountCny;

  bool get canDraw => state == 'available' && options.isNotEmpty;
  bool get needsInsuranceAmount => state == 'needs_amount';
  bool get hasResult => state == 'reserved' || needsInsuranceAmount;
  bool get applied => state == 'applied';
  bool get hasDrawn => prize != null;

  static InvoicePaymentGift? fromJson(Object? json) {
    if (json is! Map || json['state'] is! String) return null;
    final state = json['state'] as String;
    final items = json['options'];
    final options = items is List
        ? items
              .map(InvoiceGiftOption.fromJson)
              .whereType<InvoiceGiftOption>()
              .toList(growable: false)
        : const <InvoiceGiftOption>[];
    final prize = InvoiceGiftOption.fromJson(json);
    if (state == 'available' ? options.isEmpty : prize == null) return null;
    return InvoicePaymentGift(
      state: state,
      options: options,
      prize: prize,
      discountUsd: (json['discountUsd'] as num?)?.toDouble() ?? 0,
      insuranceAmountCny: (json['insuranceAmountCny'] as num?)?.toDouble(),
    );
  }
}
