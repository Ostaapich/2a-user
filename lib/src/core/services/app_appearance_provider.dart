import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../persistence/shared_preferences_provider.dart';
import '../ui/app_interface_style.dart';

final hadClientAccountAtLaunchProvider = Provider<bool>((ref) => false);

final appAppearanceProvider =
    NotifierProvider<AppAppearanceNotifier, AppAppearance>(
      AppAppearanceNotifier.new,
    );

@immutable
class AppAppearance {
  const AppAppearance({
    required this.style,
    required this.themeMode,
    required this.initialSelectionComplete,
  });

  final AppInterfaceStyle style;
  final ThemeMode themeMode;
  final bool initialSelectionComplete;
}

class AppAppearanceNotifier extends Notifier<AppAppearance> {
  static const _key = 'app_appearance';
  static const _updateSelectionPendingKey =
      'appearance_update_selection_pending';
  final _pendingAccounts = <String>{};
  Future<bool> _writeQueue = Future.value(true);
  bool _updateSelectionPending = false;
  String? _updateSelectionAccount;

  @override
  AppAppearance build() {
    final preferences = ref.watch(sharedPreferencesProvider);
    final savedUpdatePending = preferences.getBool(_updateSelectionPendingKey);
    _updateSelectionPending =
        savedUpdatePending ?? ref.read(hadClientAccountAtLaunchProvider);
    if (savedUpdatePending == null) {
      final pendingAtLaunch = _updateSelectionPending;
      _writeQueue = _writeQueue.then((_) async {
        try {
          return await preferences.setBool(
            _updateSelectionPendingKey,
            pendingAtLaunch,
          );
        } catch (_) {
          return false;
        }
      });
    }
    final saved = preferences.getString(_key)?.split(':');
    if (saved != null && saved.length == 3) {
      return AppAppearance(
        style: _styleFromName(saved[0]),
        themeMode: _themeModeFromName(saved[1]),
        initialSelectionComplete: saved[2] == 'true',
      );
    }
    return AppAppearance(
      style: _styleFromName(preferences.getString('app_interface_style')),
      themeMode: _themeModeFromName(preferences.getString('app_theme_mode')),
      initialSelectionComplete: false,
    );
  }

  String _pendingKey(String account) => 'initial_appearance_pending.$account';

  bool hasPendingInitialSelection(String account) =>
      !state.initialSelectionComplete &&
      (_pendingAccounts.contains(account) ||
          ref.read(sharedPreferencesProvider).getBool(_pendingKey(account)) ==
              true);

  bool hasPendingUpdateSelection(String account) {
    if (!_updateSelectionPending) return false;
    _updateSelectionAccount ??= account;
    return _updateSelectionAccount == account;
  }

  Future<void> prepareInitialSelection(String account) async {
    if (hasPendingInitialSelection(account) || state.initialSelectionComplete) {
      return;
    }
    _pendingAccounts.add(account);
    try {
      await ref
          .read(sharedPreferencesProvider)
          .setBool(_pendingKey(account), true);
    } catch (_) {
      // Keep the choice pending in this session if storage is unavailable.
    }
  }

  Future<bool> save({
    AppInterfaceStyle? style,
    ThemeMode? themeMode,
    bool completeInitialSelection = false,
    bool completeUpdateSelection = false,
  }) {
    _writeQueue = _writeQueue.then(
      (_) => _save(
        style,
        themeMode,
        completeInitialSelection,
        completeUpdateSelection,
      ),
    );
    return _writeQueue;
  }

  Future<bool> _save(
    AppInterfaceStyle? style,
    ThemeMode? themeMode,
    bool completeInitialSelection,
    bool completeUpdateSelection,
  ) async {
    if (!ref.mounted) return false;
    final current = state;
    final next = AppAppearance(
      style: style ?? current.style,
      themeMode: themeMode ?? current.themeMode,
      initialSelectionComplete:
          current.initialSelectionComplete || completeInitialSelection,
    );
    try {
      final preferences = ref.read(sharedPreferencesProvider);
      if (next.style != current.style ||
          next.themeMode != current.themeMode ||
          next.initialSelectionComplete != current.initialSelectionComplete) {
        final saved = await preferences.setString(
          _key,
          '${next.style.name}:${next.themeMode.name}:${next.initialSelectionComplete}',
        );
        if (!saved) return false;
        if (ref.mounted) state = next;
      }
      if (completeUpdateSelection && _updateSelectionPending) {
        if (!await preferences.setBool(_updateSelectionPendingKey, false)) {
          return false;
        }
        _updateSelectionPending = false;
      }
      return true;
    } catch (_) {
      return false;
    }
  }
}

AppInterfaceStyle _styleFromName(String? name) =>
    name == 'bubble' ? AppInterfaceStyle.bubble : AppInterfaceStyle.strict;

ThemeMode _themeModeFromName(String? name) => switch (name) {
  'light' => ThemeMode.light,
  'dark' => ThemeMode.dark,
  _ => ThemeMode.system,
};
