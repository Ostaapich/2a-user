import 'dart:async';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/utils/locale_text.dart';
import '../../auth/data/auth_provider.dart';

final screenTranslationAndroidSdkProvider = FutureProvider<int?>((ref) async {
  try {
    return (await DeviceInfoPlugin().androidInfo).version.sdkInt;
  } catch (_) {
    return null;
  }
});

final _androidScreenTranslationProvider =
    NotifierProvider<_AndroidScreenTranslation, bool>(
      _AndroidScreenTranslation.new,
    );

enum _Launch { started, cancelled, signIn, unavailable }

/// The Android service belongs to the account, independently of the menu.
class _AndroidScreenTranslation extends Notifier<bool> {
  static const _channel = MethodChannel(
    'com.twoalogistic.user/screen_translation',
  );

  int _generation = 0;
  bool _ownsSession = false;

  @override
  bool build() {
    ref.listen(authProvider.select(_scope), (previous, next) => _stop());
    ref.onDispose(_stop);
    return false;
  }

  (bool, int?, String?, String?) _scope(AuthState auth) =>
      (auth.isLoggedIn, auth.clientId, auth.userDomain, auth.userEmail);

  void _stop() {
    _generation++;
    if (!_ownsSession) return;
    _ownsSession = false;
    unawaited(_channel.invokeMethod<void>('stop').catchError((Object _) {}));
  }

  Future<_Launch> start({
    required int accent,
    required String language,
    required bool dark,
  }) async {
    if (state) return _Launch.cancelled;
    final auth = ref.read(authProvider);
    if (!auth.isLoggedIn || auth.clientId == null) return _Launch.signIn;
    final api = ref.read(apiClientProvider);
    final base = api.activeBaseUrl;
    final uri = Uri.tryParse(base);
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment) {
      return _Launch.unavailable;
    }
    final endpoint = uri.replace(
      path: '${uri.path.replaceFirst(RegExp(r'/+$'), '')}/screen-translate/v1',
    );
    final generation = _generation;
    state = true;
    try {
      final token = await api.getToken();
      if (!ref.mounted ||
          generation != _generation ||
          api.activeBaseUrl != base) {
        return _Launch.cancelled;
      }
      if (token == null || token.trim().isEmpty) return _Launch.signIn;
      _ownsSession = true;
      final started = await _channel.invokeMethod<bool>('present', {
        'endpoint': endpoint.toString(),
        'accessToken': token,
        'appearance': {'primary': accent, 'language': language, 'dark': dark},
      });
      if (!ref.mounted || generation != _generation) return _Launch.cancelled;
      return started == true ? _Launch.started : _Launch.cancelled;
    } catch (_) {
      return generation == _generation
          ? _Launch.unavailable
          : _Launch.cancelled;
    } finally {
      if (ref.mounted) state = false;
    }
  }
}

class AndroidScreenTranslationAction extends ConsumerWidget {
  const AndroidScreenTranslationAction({super.key, this.actionBuilder});

  final Widget Function(BuildContext, VoidCallback?, bool)? actionBuilder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final busy = ref.watch(_androidScreenTranslationProvider);

    Future<void> launch() async {
      final result = await ref
          .read(_androidScreenTranslationProvider.notifier)
          .start(
            accent: CargoDesign(context).accent.toARGB32(),
            language: Localizations.localeOf(context).languageCode,
            dark: Theme.of(context).brightness == Brightness.dark,
          );
      if (!context.mounted) return;
      final message = switch (result) {
        _Launch.signIn => tr(
          context,
          ru: 'Войдите в аккаунт заново.',
          zh: '请重新登录账户。',
        ),
        _Launch.unavailable => tr(
          context,
          ru: 'Не удалось запустить переводчик. Попробуйте снова.',
          zh: '无法启动翻译器，请重试。',
        ),
        _ => null,
      };
      if (message != null) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(message)));
      }
    }

    return actionBuilder?.call(context, busy ? null : launch, true) ??
        OutlinedButton.icon(
          onPressed: busy ? null : launch,
          icon: const Icon(Icons.translate_rounded),
          label: Text(tr(context, ru: 'Перевод экрана', zh: '屏幕翻译')),
        );
  }
}
