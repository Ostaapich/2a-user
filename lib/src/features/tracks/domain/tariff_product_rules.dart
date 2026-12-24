/// Independent Cargo requirements. A permitted list substitutes for every
/// individual field, including photo and unit price.
class TariffProductRules {
  const TariffProductRules({
    this.nameQuantity = false,
    this.photo = false,
    this.price = false,
    this.allowDescription = false,
    this.legacy = false,
  });

  final bool nameQuantity;
  final bool photo;
  final bool price;
  final bool allowDescription;
  final bool legacy;
  bool get any => nameQuantity || photo || price;

  factory TariffProductRules.legacy(bool names, bool complete) =>
      TariffProductRules(
        nameQuantity: names || complete,
        photo: complete,
        allowDescription: names && !complete,
        legacy: true,
      );

  static bool hasFlags(Map json) => const [
    'requiresProductNameQuantity',
    'requiresProductPhoto',
    'requiresProductPrice',
    'allowsGoodsDescription',
  ].every((key) => json[key] is bool);

  factory TariffProductRules.fromJson(Map json) {
    final complete = json['requiresCompleteProductInfo'] == true;
    final names = json['requiresProductInfo'] == true;
    if (!hasFlags(json)) {
      return TariffProductRules.legacy(names, complete);
    }
    return TariffProductRules(
      legacy: json['hasExplicitProductRules'] == false,
      nameQuantity: json['requiresProductNameQuantity'] == true,
      photo: json['requiresProductPhoto'] == true,
      price: json['requiresProductPrice'] == true,
      allowDescription: json['allowsGoodsDescription'] == true,
    );
  }
}
