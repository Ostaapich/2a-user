part of 'progress.dart';

/// All identifiers in this route are fictional. No task, wallet or live track
/// identifiers are accepted. A step name is stable across additions to the map.
enum Lesson {
  desk(0, 'desk'),
  item(0, 'desk'),
  address(0, 'desk'),
  seller(0, 'desk'),
  tracking(1, 'tracking'),
  request(1, 'tracking'),
  terminal(1, 'terminal'),
  receiving(2, 'receiving'),
  noCode(2, 'noCode'),
  photo(2, 'photo'),
  defect(2, 'photo'),
  sorting(2, 'sorting'),
  cart(2, 'cart'),
  storage(2, 'storage'),
  night(3, 'storage'),
  assembly(3, 'assembly'),
  packing(3, 'packing'),
  density(3, 'packing'),
  dispatch(4, 'dispatch'),
  road(4, 'road'),
  weigh(4, 'home'),
  home(4, 'home'),
  finish(4, 'home');

  const Lesson(this.chapter, this.scene);
  final int chapter;
  final String scene;

  Profession get role => switch (this) {
    Lesson.photo || Lesson.defect => Profession.photographer,
    Lesson.finish || Lesson.home => Profession.china,
    _ => [
      Profession.buyer,
      Profession.keeper,
      Profession.keeper,
      Profession.packer,
      Profession.driver,
    ][chapter],
  };
}

enum Profession { buyer, keeper, photographer, packer, driver, china, gold }

enum PurchaseWay { shop, self, manager }

enum ParcelExtra { none, backpack, tea }

class Journey {
  Lesson step = Lesson.desk;
  PurchaseWay way = PurchaseWay.shop;
  ParcelExtra extra = ParcelExtra.none;
  bool dismissed = false, missingCode = false, requested = false;
  int runs = 0;
  int? _variant;
  // Keep the parcel in its slot when the warehouse grows between lessons.
  int? _rackLevel;
  int? get rackLevel => _rackLevel;
  // Old saves only recorded completed deliveries.
  int get variant => _variant ?? (finished && runs > 0 ? runs - 1 : runs);
  Profession? outfit;
  final _done = <Lesson>{};
  final _practised = <Lesson>{};
  bool _skipPacking = false;
  void skipHelping() {
    if (step == Lesson.packing) _skipPacking = true;
  }

  bool mastered(Lesson step) =>
      _done.contains(step) || _practised.contains(step);
  bool learnedInPractice(Lesson step) =>
      step != Lesson.finish && !mastered(step) && _practised.add(step);
  bool get started => _done.isNotEmpty;
  bool get finished => step == Lesson.finish;
  bool get invite => !dismissed && !started;

  bool unlocked(Profession role) => switch (role) {
    Profession.buyer => mastered(Lesson.item),
    Profession.keeper => mastered(Lesson.storage),
    Profession.photographer => mastered(Lesson.photo),
    Profession.packer => mastered(Lesson.packing),
    Profession.driver => mastered(Lesson.dispatch),
    Profession.china => runs > 0,
    Profession.gold =>
      runs > 0 &&
          Lesson.values.where((l) => l != Lesson.finish).every(mastered),
  };

  void restart() {
    _variant = null;
    _rackLevel = null;
    step = Lesson.desk;
    missingCode = requested = false;
    way = PurchaseWay.shop;
    extra = ParcelExtra.none;
    _skipPacking = false;
  }

  void advance() {
    if (finished) return;
    if (step != Lesson.packing || !_skipPacking) _done.add(step);
    _skipPacking = false;
    step = switch (step) {
      Lesson.item when way != PurchaseWay.self => Lesson.seller,
      Lesson.receiving when missingCode => Lesson.noCode,
      Lesson.receiving ||
      Lesson.noCode => requested ? Lesson.photo : Lesson.sorting,
      Lesson.defect => Lesson.cart,
      _ => Lesson.values[step.index + 1],
    };
    if (finished) runs++;
  }

  Map<String, Object> encode() => {
    'step': step.name,
    'way': way.name,
    'extra': extra.name,
    'dismissed': dismissed,
    'missingCode': missingCode,
    'requested': requested,
    'runs': runs,
    if (_rackLevel != null) 'rackLevel': _rackLevel!,
    if (_variant != null) 'variant': _variant!,
    'done': _done.map((l) => l.name).toList(),
    if (_practised.isNotEmpty)
      'practised': _practised.map((l) => l.name).toList(),
    if (outfit != null) 'outfit': outfit!.name,
  };

  void restore(Object? raw) {
    if (raw is! Map) return;
    final done = raw['done'];
    if (done is List) {
      _done.addAll(Lesson.values.where((l) => done.contains(l.name)));
    }
    final practice = raw['practised'];
    if (practice is List) {
      _practised.addAll(
        Lesson.values.where(
          (l) => l != Lesson.finish && practice.contains(l.name),
        ),
      );
    }
    step =
        Lesson.values.where((l) => l.name == raw['step']).firstOrNull ??
        Lesson.desk;
    way =
        PurchaseWay.values.where((w) => w.name == raw['way']).firstOrNull ??
        PurchaseWay.shop;
    if (raw['runs'] case final int n when n > 0) runs = n;
    _rackLevel = switch (raw['rackLevel']) {
      final int n when n > 0 => n,
      // In older saves a parcel already put away is on the original rack.
      _ when step == Lesson.night || step == Lesson.assembly => 1,
      _ => null,
    };
    _variant = switch (raw['variant']) {
      final int n when n >= 0 => n,
      _ => null,
    };
    // Old odd-numbered deliveries required tea. The optional backpack
    // wasn't recorded, so never assume it was added to a legacy shipment.
    extra =
        ParcelExtra.values.where((e) => e.name == raw['extra']).firstOrNull ??
        (variant.isOdd && step.index > Lesson.assembly.index
            ? ParcelExtra.tea
            : ParcelExtra.none);
    dismissed = raw['dismissed'] == true;
    missingCode = raw['missingCode'] == true;
    requested = raw['requested'] == true;
    outfit = Profession.values
        .where((p) => p.name == raw['outfit'] && unlocked(p))
        .firstOrNull;
  }
}

extension WarehouseLessons on GameProgress {
  static const welcomeXp = 20;

  static const _practiceKey = 'practice.';

  /// Reserve the waybill once. A resumed story must keep the same parcel,
  /// even if the player practised other jobs at the warehouse in between.
  void beginJourney() {
    journey.dismissed = true;
    if (journey.finished ||
        (journey.step == Lesson.desk && journey._variant == null)) {
      var next = journey.finished ? journey.variant + 1 : journey.runs;
      for (final entry in _levels.entries) {
        if (entry.key.startsWith(_practiceKey) && entry.value > next) {
          next = entry.value;
        }
      }
      journey.restart();
      journey._variant = next;
    }
    journey._rackLevel ??= levelNumber;
  }

  /// Reserve on entry, including when the player closes a drill early.
  /// These cursors use a separate namespace in the existing local save.
  int beginPractice(Lesson lesson) {
    final key = '$_practiceKey${lesson.name}';
    final hasStory =
        journey._variant != null ||
        journey.started ||
        journey.finished ||
        journey.step != Lesson.desk;
    final first = hasStory ? journey.variant + 1 : 0;
    final saved = _levels[key] ?? 0;
    final variant = saved >= first ? saved : first;
    _levels[key] = variant + 1;
    return variant;
  }

  /// A single welcome award per save. Replays never call complete(Need).
  void passLesson(Lesson expected) {
    if (journey.step != expected || journey.finished) return;
    journey.advance();
    if (journey.finished && journey.runs == 1) _xp += welcomeXp;
  }
}
