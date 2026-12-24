import 'progress.dart' show GameProgress, ParcelExtra;

/// A training rack. Its size is unrelated to the client's inventory.
enum StorageRack {
  initial(1, 2, 3),
  extended(3, 3, 3),
  full(10, 3, 4);

  const StorageRack(this.level, this.columns, this.rows);
  final int level, columns, rows;
  int get count => columns * rows;

  static StorageRack atLevel(int level) =>
      values.lastWhere((rack) => level >= rack.level, orElse: () => initial);
}

/// Fictional, reproducible waybill shared by every step of one delivery.
/// The seller's contents are fixed before the player decides about photos.
class JourneyParcel {
  const JourneyParcel(
    this.variant, {
    this.extra = ParcelExtra.none,
    this.rack = StorageRack.initial,
  }) : assert(variant >= 0);

  /// The board and the 3D scene resolve the same waybill, even during a drill.
  factory JourneyParcel.forGame(GameProgress game, {int? practiceIndex}) {
    if (practiceIndex != null) {
      return JourneyParcel.practice(
        practiceIndex,
        rack: StorageRack.atLevel(game.levelNumber),
      );
    }
    return JourneyParcel(
      game.journey.variant,
      extra: game.journey.extra,
      rack: StorageRack.atLevel(game.journey.rackLevel ?? game.levelNumber),
    );
  }
  factory JourneyParcel.practice(
    int variant, {
    StorageRack rack = StorageRack.initial,
  }) => JourneyParcel(
    variant,
    rack: rack,
    extra: ParcelExtra.values[variant % ParcelExtra.values.length],
  );
  final int variant;
  final ParcelExtra extra;
  final StorageRack rack;
  ParcelExtra get availableExtra =>
      variant.isEven ? ParcelExtra.backpack : ParcelExtra.tea;

  // One sealed parcel, including its wrapping. The same dimensions and
  // integer tenths of kg are used at assembly, packing and final inspection.
  int get massTenths => switch (extra) {
    ParcelExtra.none => 14,
    ParcelExtra.backpack => 22,
    ParcelExtra.tea => 19,
  };
  int get litres => switch (extra) {
    ParcelExtra.none => 12,
    ParcelExtra.backpack => 20,
    ParcelExtra.tea => 16,
  };
  List<int> get boxSizes => switch (extra) {
    ParcelExtra.none => const [8, 12, 20],
    ParcelExtra.backpack => const [12, 20, 24],
    ParcelExtra.tea => const [8, 12, 16],
  };

  String get order => '${1000 + (6124 + variant * 1877) % 9000}';
  bool get compareTracks => variant % 3 != 0;
  String get track => trackWithOffset(0);
  String trackWithOffset(int offset) {
    final prefix = 100 + (622 + variant * 347) % 900;
    final serial = 1000 + (60 + variant * 2381 + offset) % 8900;
    return 'SF $prefix $serial';
  }

  List<String> get nearbyTracks {
    final offset = 1 + variant % 9;
    return [
      trackWithOffset(variant.isEven ? -offset : offset),
      trackWithOffset((variant ~/ 2).isEven ? offset * 10 : -offset * 10),
    ];
  }

  // Select without replacement so even a transposition is a valid decoy.
  String get code {
    final digits = List.generate(10, (i) => i);
    final index = (5 + variant * 251) % (9 * 9 * 8);
    final first = digits.removeAt(1 + index ~/ 72);
    final second = digits.removeAt(index ~/ 8 % 9);
    return 'K-$first$second${digits[index % 8]}';
  }

  int get house => 10 + (2 + variant * 7) % 39;
  int get gate => 1 + (1 + variant * 3) % 5;
  bool get misrouted => const {1, 4, 6}.contains(variant % 8);

  int get row => 1 + (8 + variant * 4) % 9;
  int get claimIndex => variant == 0 ? 2 : (1 - variant - variant ~/ 3) % 3;
  List<String> get claimLabels {
    final offset = 1 + variant % 8;
    return [trackWithOffset(offset * 100), trackWithOffset(-offset * 11)]
      ..insert(claimIndex, track);
  }

  int get storageIndex {
    if (rack == StorageRack.initial) {
      return (5 - const [0, 1, 4, 2, 5, 3][variant % 6] - variant ~/ 6) % 6;
    }
    // Step five visits every slot because it is coprime with both 9 and 12.
    final count = rack.count;
    return (5 * variant + variant ~/ count - 1) % count;
  }

  List<String> get decoys {
    final label = code;
    final a = label[2], b = label[3], c = label[4];
    final others = ['$a$c$b', '$c$b$a', '$b$a$c', '$b$c$a', '$c$a$b'];
    final start = (variant + variant ~/ 5) % others.length;
    return [...others.skip(start), ...others.take(start)];
  }

  List<String> get storageLabels {
    final target = code.substring(2);
    final labels = decoys;
    // All six permutations are already taken. Change a single digit in
    // additional codes. None can then match a permutation, even with a zero.
    for (var i = 0; i < rack.count - 6; i++) {
      final column = (variant + i) % 3;
      final digit = (int.parse(target[column]) + 1 + i ~/ 3) % 10;
      labels.insert(
        (variant + 3 * i) % (labels.length + 1),
        target.replaceRange(column, column + 1, '$digit'),
      );
    }
    return labels..insert(storageIndex, target);
  }

  List<int> get sortingRows {
    final offset = 1 + (2 + variant ~/ 2 * 3) % 8;
    final other = 1 + (offset + (1 + variant ~/ 3) % 7) % 8;
    return [1 + (row - 1 + offset) % 9, 1 + (row - 1 + other) % 9, row];
  }

  int get _sizeIndex => (variant + variant ~/ 3) % 3;
  int get shoeSize => const [42, 44, 39][_sizeIndex];
  String get model => (7 + 13 * variant % 90).toString().padLeft(2, '0');
  Set<String> get mismatches => const [
    {'color', 'size'},
    {'model'},
    <String>{},
    {'color'},
    {'size', 'model'},
    {'size'},
    <String>{},
    {'color', 'model'},
  ][variant % 8];
  bool get wrongSize => mismatches.contains('size');
  bool get wrongModel => mismatches.contains('model');
  bool get wrongColor => mismatches.contains('color');
  // Include both matching and mismatched orders with and without photos.
  bool get practiceRequested =>
      variant % 8 < 4 ? variant.isEven : variant.isOdd;
  bool wrongAtHome({required bool requested}) =>
      !requested && mismatches.isNotEmpty;
  int get sentSize => wrongSize ? const [39, 42, 44][_sizeIndex] : shoeSize;
  String get sentModel =>
      !wrongModel ? model : (int.parse(model) + 1).toString().padLeft(2, '0');
}
