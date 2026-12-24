import 'progress.dart';

/// All requests belong to one account/code and a single mounted game. The
/// persistent cumulative cursor also reconciles lost replies and late visits.
class RewardSync {
  RewardSync({required this.load, required this.claim});

  final Future<GameEarnings> Function() load;
  final Future<GameEarnings> Function(Need, int) claim;
  bool _busy = false;
  bool failed = false;

  Future<void> run(
    GameProgress game, {
    required bool refresh,
    required bool Function() current,
    required void Function(int) update,
  }) async {
    if (_busy || !current()) return;
    _busy = true;
    try {
      if (refresh || game.needsRewardDate) {
        final summary = await load();
        if (!current()) return;
        failed = false;
        final amount = game.reconcile(summary);
        if (refresh || amount > 0 || !game.pendingRewards) update(amount);
      }
      while (current() && game.pendingRewards) {
        final task = game.pendingTasks.first;
        final day = game.day;
        final summary = await claim(task, day);
        if (!current()) return;
        final amount = game.reconcile(summary);
        failed = game.pendingTasks.contains(task);
        update(amount);
        if (failed) return;
      }
    } catch (_) {
      failed = true;
      if (current()) update(0);
    } finally {
      _busy = false;
    }
  }
}
