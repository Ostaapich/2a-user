import 'dart:async';
import 'package:flutter/widgets.dart';

/// Ties root navigator forms to the screen/session that owns their callbacks.
/// List items can be recycled while the form is open.
class ModalRouteOwner {
  final _routes = <ModalRoute<dynamic>>{};
  bool _disposed = false;

  bool get isActive => !_disposed;

  WidgetBuilder bind(WidgetBuilder builder) => (context) {
    final route = ModalRoute.of(context)!;
    if (_disposed) {
      _removeAfterBuild(route);
      return const SizedBox.shrink();
    }
    if (_routes.add(route)) {
      unawaited(route.completed.then<void>((_) => _routes.remove(route)));
    }
    return builder(context);
  };

  void dispose() {
    _disposed = true;
    for (final route in _routes.toList().reversed) {
      _removeAfterBuild(route);
    }
    _routes.clear();
  }

  static void _removeAfterBuild(ModalRoute<dynamic> route) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final navigator = route.navigator;
      if (navigator != null && navigator.mounted && route.isActive) {
        navigator.removeRoute(route);
      }
    });
  }
}
