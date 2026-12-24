part of 'progress.dart';

/// UTC midnight for the date label of a Shanghai game day.
DateTime _dateOf(int day) => DateTime.fromMillisecondsSinceEpoch(
  day * Duration.millisecondsPerDay,
  isUtc: true,
);
String gameDate(int day) => _dateOf(day).toIso8601String().substring(0, 10);
int _monthOf(int day) {
  final date = _dateOf(day);
  return date.year * 12 + date.month;
}

/// Earned figures are gross across the account. The lifetime cursor is per code.
class GameEarnings {
  const GameEarnings._(
    this.day,
    this.earnedToday,
    this.earnedMonth,
    this.earnedTotal,
    this.walletEarnedTotal,
    this.tasks,
    this.hasHelped,
  );
  final int day, earnedToday, earnedMonth, earnedTotal;
  final int? walletEarnedTotal;
  final Set<Need> tasks;
  final bool hasHelped;

  factory GameEarnings.fromJson(Map<String, dynamic> data) {
    final today = data['earnedToday'],
        month = data['earnedMonth'],
        total = data['earnedTotal'];
    // Older apps consume earnedToday without shipment credits.
    final shipments = data['shipmentCoinsToday'] ?? 0;
    final raw = data['tasks'];
    final credited = data['walletEarnedTotal'];
    final date = DateTime.tryParse('${data["day"]}T00:00:00Z');
    final helped = data['helped'];
    if (date == null ||
        gameDate(chinaDay(date)) != data['day'] ||
        today is! int ||
        today < 0 ||
        shipments is! int ||
        shipments < 0 ||
        today + shipments > GameProgress.dailyLimit ||
        month is! int ||
        month < today + shipments ||
        month > GameProgress.monthlyLimit ||
        total is! int ||
        total < 0 ||
        (credited != null &&
            (credited is! int || credited < 0 || credited > total)) ||
        helped is! int ||
        helped < 0 ||
        helped > 10 ||
        raw is! List ||
        raw.length > Need.values.length) {
      throw const FormatException('invalid_game_earnings');
    }
    final tasks = Need.values.where((n) => raw.contains(n.name)).toSet();
    if (tasks.length != raw.length ||
        today >
            tasks.length * GameProgress.dailyReward +
                helped * GameProgress.visitReward) {
      throw const FormatException('invalid_game_rewards');
    }
    return GameEarnings._(
      chinaDay(date),
      today + shipments,
      month,
      total,
      credited as int?,
      tasks,
      data['hasHelped'] == true,
    );
  }
}
