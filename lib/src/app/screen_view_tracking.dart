import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';

/// Tracks the active page across root and indexed-stack navigators.
VoidCallback trackScreenViews(GoRouter router, ValueChanged<String> report) {
  final delegate = router.routerDelegate;
  (String, ValueKey<String>, String)? previousPage;

  void reportCurrentScreen() {
    final configuration = delegate.currentConfiguration;
    final match = configuration.isError ? null : configuration.lastOrNull;
    final name = match?.route.name;
    if (match == null || name == null || name == 'splash') {
      previousPage = null;
      return;
    }

    // Use the matched location locally to distinguish two detail pages.
    // Only the static route name is sent to analytics.
    final page = (name, match.pageKey, match.matchedLocation);
    if (page == previousPage) return;
    previousPage = page;
    report(name);
  }

  delegate.addListener(reportCurrentScreen);
  reportCurrentScreen();
  return () => delegate.removeListener(reportCurrentScreen);
}
