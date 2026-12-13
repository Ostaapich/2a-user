import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// A focus change alone (e.g. opening the keyboard) is not a background trip.
final appForegroundProvider = NotifierProvider<AppForeground, bool>(
  AppForeground.new,
);

class AppForeground extends Notifier<bool> {
  @override
  bool build() {
    final binding = WidgetsBinding.instance;
    final listener = AppLifecycleListener(
      binding: binding,
      onStateChange: (next) {
        if (next == AppLifecycleState.inactive) return;
        state = next == AppLifecycleState.resumed;
      },
    );
    ref.onDispose(listener.dispose);
    return switch (binding.lifecycleState) {
      AppLifecycleState.hidden ||
      AppLifecycleState.paused ||
      AppLifecycleState.detached => false,
      _ => true,
    };
  }
}

/// Coalesce a burst of background read requests into one refresh on return.
/// Keep listening to the socket, without buffering payloads or user data.
class ForegroundRefresh {
  ForegroundRefresh(Ref ref, VoidCallback onReturn)
    : _visible = ref.read(appForegroundProvider) {
    ref.listen(appForegroundProvider, (_, visible) {
      _visible = visible;
      if (visible && _pending) {
        _pending = false;
        onReturn();
      }
    });
  }

  bool _visible;
  bool _pending = false;

  bool deferIfHidden() {
    if (_visible) return false;
    _pending = true;
    return true;
  }
}
