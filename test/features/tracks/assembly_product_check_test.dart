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
}
