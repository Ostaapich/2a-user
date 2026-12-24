import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/domain/otcommerce_product.dart';

Map<String, dynamic> productJson({String provider = '1688'}) => {
  'provider': provider,
  'id': '900156901059',
  'title': 'Product',
  'priceCny': 145,
  'quantity': 200,
  'fakeQuantity': false,
  'mainImageUrl': 'https://example.com/a.jpg',
  'imageUrls': ['https://example.com/a.jpg', 'javascript:alert(1)'],
  'configuredItems': [
    {
      'id': 'hash-sku',
      'quantity': null,
      'priceCny': 160,
      'options': [
        {'name': 'Размер', 'value': '39'},
      ],
    },
  ],
};

void main() {
  test('catalog block takes precedence over a positive sale flag', () {
    final legacy = {...productJson(), 'isSellAllowed': true};
    expect(OtcommerceProduct.fromJson(legacy).unavailable, isFalse);
    expect(
      OtcommerceProduct.fromJson({
        ...legacy,
        'catalogBlocked': true,
      }).unavailable,
      isTrue,
    );
  });

  test('identity separates equal product numbers by marketplace', () {
    final a = OtcommerceProduct.fromJson(productJson());
    final b = OtcommerceProduct.fromJson(productJson(provider: 'poizon'));
    expect(a.id, '900156901059');
    expect(a.identity, isNot(b.identity));
    expect(a.configuredItems.single.id, 'hash-sku');
    expect(a.configuredItems.single.optionLabels, ['Размер: 39']);
    expect(a.imageUrls, ['https://example.com/a.jpg']);
  });
  test(
    'fake inventory and unknown SKU inventory never become available counts',
    () {
      final item = OtcommerceProduct.fromJson({
        ...productJson(),
        'fakeQuantity': true,
      });
      expect(item.quantity, isNull);
      expect(item.configuredItems.single.quantity, isNull);
    },
  );
  test('missing and invalid prices stay unknown instead of becoming zero', () {
    for (final value in [null, -1, double.nan, double.infinity, '12']) {
      expect(
        OtcommerceProduct.fromJson({
          ...productJson(),
          'priceCny': value,
        }).priceCny,
        isNull,
      );
    }
    expect(
      OtcommerceProduct.fromJson({...productJson(), 'priceCny': 0}).priceCny,
      0,
    );
  });
  test('prefixed product IDs are rejected', () {
    expect(
      () => OtcommerceProduct.fromJson({...productJson(), 'id': 'abb-123'}),
      throwsFormatException,
    );
  });
  test('unknown provider is rejected and partial results remain explicit', () {
    expect(
      () => OtcommerceProduct.fromJson(productJson(provider: 'other')),
      throwsFormatException,
    );
    final result = OtcommerceSearchPage.fromJson({
      'items': [productJson()],
      'hasMore': true,
      'partial': true,
    });
    expect(result.partial, isTrue);
    expect(result.hasMore, isTrue);
  });
  test(
    'sales/review metadata defaults preserve unknown and genuine zero reviews',
    () {
      final legacy = OtcommerceProduct.fromJson(productJson());
      expect(legacy.salesCount, isNull);
      expect(legacy.reviewCount, isNull);
      expect(legacy.videoUrls, isEmpty);
      final actual = OtcommerceProduct.fromJson({
        ...productJson(),
        'salesCount': 7823,
        'salesPeriodDays': null,
        'reviewCount': 0,
      });
      expect(actual.salesCount, 7823);
      expect(actual.salesPeriodDays, isNull);
      expect(actual.reviewCount, 0);
      expect(
        OtcommerceProduct.fromJson({
          ...productJson(),
          'salesCount': 336,
          'salesPeriodDays': 30,
        }).salesPeriodDays,
        30,
      );
      for (final bad in [0, -1, 1.5, '12', 9007199254740992]) {
        final value = OtcommerceProduct.fromJson({
          ...productJson(),
          'salesCount': bad,
          'salesPeriodDays': 30,
        });
        expect(value.salesCount, isNull);
        expect(value.salesPeriodDays, isNull);
      }
      for (final bad in [-1, 1.5, '12', 9007199254740992]) {
        expect(
          OtcommerceProduct.fromJson({
            ...productJson(),
            'reviewCount': bad,
          }).reviewCount,
          isNull,
        );
      }
    },
  );
  test('videos accept bounded deduplicated public HTTPS only', () {
    final actual = OtcommerceProduct.fromJson({
      ...productJson(),
      'videoUrls': [
        'https://cloud.video.taobao.com/a.mp4',
        'https://cloud.video.taobao.com/a.mp4',
        'http://example.com/v',
        '//example.com/v',
        'javascript:alert(1)',
        'https://user:pass@example.com/v',
        'https://127.0.0.1/v',
        'https://[::1]/v',
        'https://shop.local/v',
        'https://shop.internal/v',
        'https://localhost/v',
        'https://example.com:8080/v',
        for (var i = 0; i < 20; i++) 'https://example.com/$i.mp4',
      ],
    });
    expect(actual.videoUrls.length, 10);
    expect(actual.videoUrls.first, 'https://cloud.video.taobao.com/a.mp4');
  });
}
