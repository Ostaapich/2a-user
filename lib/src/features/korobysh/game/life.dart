part of 'progress.dart';

enum SkillMode { beginner, experienced, master }

/// These seven jobs are optional drills. The calendar is the warehouse's,
/// including the Monday following a Sunday. No job is a wallet operation.
const weeklyJobs = [
  Lesson.noCode,
  Lesson.defect,
  Lesson.dispatch,
  Lesson.road,
  Lesson.weigh,
  Lesson.sorting,
  Lesson.assembly,
];

class _Life {
  SkillMode mode = SkillMode.beginner;
  final scores = <String, int>{};
  final masters = <String>{};
  final cards = <Lesson, int>{};
  final meals = <Goods, int>{};
  int? lastVisit, lastArrival;
  bool guest = false;
  Map<String, Object> encode() => {
    'mode': mode.name,
    'scores': scores,
    'masters': masters.toList(),
    'cards': {for (final e in cards.entries) e.key.name: e.value},
    'meals': {for (final e in meals.entries) e.key.name: e.value},
    if (lastVisit != null) 'lastVisit': lastVisit!,
    if (lastArrival != null) 'lastArrival': lastArrival!,
  };

  void restore(Object? source) {
    if (source is! Map) return;
    mode =
        SkillMode.values.where((m) => m.name == source['mode']).firstOrNull ??
        SkillMode.beginner;
    if (source['scores'] case final Map values) {
      for (final MapEntry(:key, :value) in values.entries) {
        if (key is String && value is int && value >= 0 && value <= 100) {
          scores[key] = value;
        }
      }
    }
    if (source['masters'] case final List ids) {
      masters.addAll(ids.whereType<String>());
    }
    if (source['cards'] case final Map saved) {
      for (final lesson in weeklyJobs) {
        if (saved[lesson.name] case final int day) cards[lesson] = day;
      }
    }
    if (source['meals'] case final Map saved) {
      for (final item in Goods.of(Department.food)) {
        if (saved[item.name] case final int count when count > 0) {
          meals[item] = count;
        }
      }
    }
    if (source['lastVisit'] case final int day) lastVisit = day;
    if (source['lastArrival'] case final int stamp) lastArrival = stamp;
  }
}

extension WarehouseLife on GameProgress {
  SkillMode get skillMode => _life.mode;
  set skillMode(SkillMode mode) => _life.mode = mode;
  bool get isGuest => _life.guest;
  int? bestScore(String key) => _life.scores[key];
  bool recordScore(String key, int value) {
    if (value < 0 || value > 100 || value <= (_life.scores[key] ?? -1)) {
      return false;
    }
    _life.scores[key] = value;
    return true;
  }

  bool markMastered(String id) => _life.masters.add(id);
  int get masteredCount => _life.masters.length;
  Lesson get todayJob => weeklyJobs[(day + 3) % 7];
  int? lastCard(Lesson step) => _life.cards[step];
  bool get jobComplete => lastCard(todayJob) == day;
  bool collectCard(Lesson step, int startDay) {
    if (step != weeklyJobs[(startDay + 3) % 7] ||
        (_life.cards[step] ?? -1) >= startDay) {
      return false;
    }
    _life.cards[step] = startDay;
    return true;
  }

  Goods? get favouriteDessert {
    Goods? top;
    for (final food in _life.meals.keys) {
      if (_life.meals[food]! > (_life.meals[top] ?? 0)) top = food;
    }
    return top;
  }

  int enterWarehouse() {
    final previous = _life.lastVisit;
    _life.lastVisit = day;
    return previous == null || previous > day ? 0 : day - previous;
  }

  /// Only a timestamp travels into the local save, never real tracking numbers.
  bool receiveArrival(DateTime stamp) {
    final time = stamp.millisecondsSinceEpoch;
    final last = _life.lastArrival;
    if (last != null && time <= last) return false;
    _life.lastArrival = time;
    if (last == null && chinaDay(stamp) != chinaDay(now)) return false;
    _react('play', -1);
    return true;
  }
}
