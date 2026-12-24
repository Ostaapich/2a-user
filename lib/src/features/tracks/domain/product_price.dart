/// Decimal(12, 2) за одну единицу. Ввод и протокол не проходят через double.
String? normalizedProductPriceCny(String? input) {
  final value = input?.trim().replaceAll(',', '.') ?? '';
  if (!RegExp(r'^\d{1,10}(?:\.\d{1,2})?$').hasMatch(value)) return null;
  final parts = value.split('.');
  final whole = parts.first.replaceFirst(RegExp(r'^0+(?=\d)'), '');
  final fraction = parts.length == 2
      ? parts.last.replaceFirst(RegExp(r'0+$'), '')
      : '';
  if (fraction.isNotEmpty) return '$whole.$fraction';
  return whole == '0' ? null : whole;
}
