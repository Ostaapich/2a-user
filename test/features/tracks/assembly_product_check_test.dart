import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogisticcabineuser/src/features/tracks/data/assemblies_provider.dart';
import 'package:twoalogisticcabineuser/src/features/tracks/domain/assembly_product_check.dart';
import 'package:twoalogisticcabineuser/src/features/tracks/domain/product_info_completeness.dart';
import 'package:twoalogisticcabineuser/src/features/tracks/domain/track_item.dart';

void main() {
  final date = DateTime(2026);
  TrackItem track(int id, List<ProductInfo> rows) => TrackItem(
    id: id,
    code: 'YT-$id',
    status: 'in_warehouse',
    date: date,
    createdAt: date,
    updatedAt: date,
    productInfo: rows.firstOrNull,
    productInfos: rows,
  );
  const photoOnly = ProductInfo(name: '  ', quantity: 1, imageUrl: '/img.jpg');
  const named = ProductInfo(name: 'Шарф', quantity: 1);
  final selected = [
    track(1, [photoOnly, named]),
    track(2, [photoOnly]),
    track(3, []),
  ];
  test(
    'only unnamed tracks need a general description, including old photos without a name',
    () {
      final result = AssemblyProductCheck(
        selected: selected,
        requireNames: true,
        requireComplete: false,
      );
      expect(result.needsDescription, isTrue);
      expect(result.tracks.map((t) => t.id), [2, 3]);
      expect(result.needsIndividualItems, isFalse);
    },
  );
  test('optional tariffs do not require any product data', () {
    final result = AssemblyProductCheck(
      selected: selected,
      requireNames: false,
      requireComplete: false,
    );
    expect(result.needsDescription, isFalse);
    expect(result.needsIndividualItems, isFalse);
  });
  test('strict requirements cannot be bypassed by a description', () {
    final result = AssemblyProductCheck(
      selected: selected,
      requireNames: true,
      requireComplete: true,
    );
    expect(result.needsDescription, isFalse);
    expect(result.issue, ProductInfoCompleteness.missingNameOrQuantity);
    expect(result.tracks, selected);
  });
  test(
    'fresh server requirement takes priority for the affected selected track',
    () {
      final error = AssemblyCreateResult.fromErrorData({
        'code': 'TRACK_PRODUCT_PHOTO_REQUIRED',
        'details': {
          'missingTrackIds': [1, 99],
        },
      });
      final result = AssemblyProductCheck(
        selected: selected,
        requireNames: true,
        requireComplete: false,
        rejection: error.errorCode,
        missingIds: error.blockedTrackIds,
      );
      expect(result.needsDescription, isFalse);
      expect(result.issue, ProductInfoCompleteness.missingPhoto);
      expect(result.tracks.single.id, 1);
    },
  );

  for (var mask = 0; mask < 16; mask++) {
    test(
      'independent item requirements $mask override legacy export flags',
      () {
        final names = mask & 1 != 0;
        final photos = mask & 2 != 0;
        final prices = mask & 4 != 0;
        final allow = mask & 8 != 0;
        final any = names || photos || prices;
        final rules = Tariff.fromJson({
          'requiresProductInfo': !names,
          'requiresCompleteProductInfo': !photos,
          'requiresProductNameQuantity': names,
          'requiresProductPhoto': photos,
          'requiresProductPrice': prices,
          'allowsGoodsDescription': allow,
        }).productRules;
        final empty = AssemblyProductCheck(
          selected: [track(1, [])],
          rules: rules,
        );
        expect(empty.needsDescription, any && allow);
        expect(empty.needsIndividualItems, any && !allow);
        expect(empty.showDescription, allow);
        expect(empty.missing.expand((item) => item.issues), [
          if (names) ProductInfoCompleteness.missingNameOrQuantity,
          if (photos) ProductInfoCompleteness.missingPhoto,
          if (prices) ProductInfoCompleteness.missingPrice,
        ]);
        final complete = ProductInfo(
          name: names ? 'Футболка' : null,
          quantity: names ? 3 : 0,
          imageUrl: photos ? '/uploads/1.jpg' : null,
          priceCny: prices ? '50' : null,
        );
        expect(
          AssemblyProductCheck(
            selected: [
              track(1, [complete]),
            ],
            rules: rules,
          ).missing,
          isEmpty,
        );
      },
    );
  }

  test(
    'only one item needs a price, including on a track with a name and a photo',
    () {
      final row = Tariff.fromJson({
        'requiresProductNameQuantity': true,
        'requiresProductPhoto': true,
        'requiresProductPrice': true,
        'allowsGoodsDescription': false,
      });
      final check = AssemblyProductCheck(
        rules: row.productRules,
        selected: [
          track(1, const [
            ProductInfo(
              name: 'А',
              quantity: 3,
              imageUrl: '/a.jpg',
              priceCny: '50',
            ),
            ProductInfo(
              name: 'Б',
              quantity: 1,
              imageUrl: '/b.jpg',
              priceCny: '0',
            ),
          ]),
        ],
      );
      expect(check.missing.single.index, 1);
      expect(check.missing.single.issues, [
        ProductInfoCompleteness.missingPrice,
      ]);
      expect(check.showDescription, isFalse);
    },
  );
}
