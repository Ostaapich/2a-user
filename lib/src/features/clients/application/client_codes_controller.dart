import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/persistence/shared_preferences_provider.dart';
import '../../auth/data/auth_provider.dart';
import '../domain/client_codes_state.dart';

final clientCodesControllerProvider =
    AsyncNotifierProvider<ClientCodesController, ClientCodesState>(
      ClientCodesController.new,
    );

final activeClientCodeProvider = Provider<String?>((ref) {
  final asyncState = ref.watch(clientCodesControllerProvider);
  return asyncState.asData?.value.activeCode;
});

/// Возвращает integer ID активного кода из clientData (если доступен)
final activeClientCodeIdProvider = Provider<int?>((ref) {
  final activeCode = ref.watch(activeClientCodeProvider);
  if (activeCode == null) return null;
  final authState = ref.watch(authProvider);
  final codes = authState.clientData?['codes'] as List<dynamic>?;
  if (codes == null) return null;
  for (final c in codes) {
    if (c is Map) {
      final code = c['code']?.toString();
      if (code?.toUpperCase() == activeCode.toUpperCase()) {
        return c['id'] as int?;
      }
    }
  }
  return null;
});

class ClientCodesController extends AsyncNotifier<ClientCodesState> {
  static const _activeKey = 'active_client_code';
  static const _codesKey = 'client_codes_list';

  ({String active, String codes})? _keysFor(AuthState auth) {
    final id = auth.clientId;
    if (!auth.isLoggedIn || auth.isLoading || id == null || id <= 0) {
      return null;
    }
    final account = '${auth.userDomain ?? ''}:$id';
    return (active: '$_activeKey:$account', codes: '$_codesKey:$account');
  }

  @override
  FutureOr<ClientCodesState> build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    final authState = ref.watch(authProvider);

    // Если авторизация ещё грузится - ждём
    final keys = _keysFor(authState);
    if (keys == null) {
      return const ClientCodesState(codes: [], activeCode: null);
    }

    // Получаем коды из данных авторизации
    final List<String> authCodes = [];

    if (authState.clientData != null) {
      final clientCodes = authState.clientData!['codes'];
      if (clientCodes is List) {
        authCodes.addAll(
          clientCodes.map((e) {
            if (e is Map) return (e['code'] ?? e.toString()).toString();
            return e.toString();
          }),
        );
      }
    }

    // Коды из локального хранилища (могут содержать коды, добавленные через PIN)
    // Legacy keys were shared by all clients on a device. Only server-confirmed
    // codes may migrate; a previous account's cached codes must never fan out
    // into this client's switcher and background count requests.
    final cachedCodes = prefs.getStringList(keys.codes);
    final savedCodes =
        cachedCodes ??
        (prefs.getStringList(_codesKey) ?? []).where(authCodes.contains);
    final codes = <String>{...authCodes, ...savedCodes}.toList()..sort();
    if (codes.isEmpty) {
      return const ClientCodesState(codes: [], activeCode: null);
    }

    final cachedActive = prefs.getString(keys.active);
    final storedActive = cachedActive ?? prefs.getString(_activeKey);
    final active = storedActive != null && codes.contains(storedActive)
        ? storedActive
        : codes.first;
    final selection = ClientCodesState(
      codes: List.unmodifiable(codes),
      activeCode: active,
    );

    // A transient loading state clears the active code and causes Home to
    // request its data again when /auth/me refreshes an unchanged selection.
    final saveCodes = !listEquals(cachedCodes, codes);
    final saveActive = cachedActive != active;
    if (!saveCodes && !saveActive) return selection;

    Future<ClientCodesState> persist() async {
      if (saveCodes) await prefs.setStringList(keys.codes, codes);
      if (saveActive) await prefs.setString(keys.active, active);
      return selection;
    }

    return persist();
  }

  Future<void> selectClient(String code) async {
    final keys = _keysFor(ref.read(authProvider));
    if (keys == null) return;
    final current = state.asData?.value;
    if (current == null) return;
    if (!current.codes.contains(code)) return;

    state = AsyncValue.data(current.copyWith(activeCode: code));
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setString(keys.active, code);
  }

  Future<void> addClient({required String code, required String pin}) async {
    final keys = _keysFor(ref.read(authProvider));
    if (keys == null) return;
    final trimmedCode = code.trim().toUpperCase();
    final trimmedPin = pin.trim();

    if (trimmedCode.isEmpty) {
      throw Exception('Введите код клиента');
    }
    if (trimmedPin.length != 4) {
      throw Exception('PIN должен быть из 4 цифр');
    }

    // Проверяем, не привязан ли уже этот код
    final current =
        state.asData?.value ??
        const ClientCodesState(codes: [], activeCode: null);
    if (current.codes.contains(trimmedCode)) {
      throw Exception('Этот код уже привязан к вашему аккаунту');
    }

    // Вызываем API для привязки кода к клиенту
    final apiClient = ref.read(apiClientProvider);

    try {
      final response = await apiClient.post(
        '/client-codes/link-by-pin',
        data: {'code': trimmedCode, 'pin': trimmedPin},
      );

      if (response.statusCode != 200 && response.statusCode != 201) {
        throw Exception('Не удалось привязать код');
      }

      if (!ref.mounted || _keysFor(ref.read(authProvider)) != keys) return;

      // Успешно привязали - добавляем код в список
      final nextCodes = <String>{...current.codes, trimmedCode}.toList()
        ..sort();
      final nextState = ClientCodesState(
        codes: List.unmodifiable(nextCodes),
        activeCode: trimmedCode,
      );

      state = AsyncValue.data(nextState);

      final prefs = ref.read(sharedPreferencesProvider);
      await prefs.setString(keys.active, trimmedCode);
      await prefs.setStringList(keys.codes, nextCodes);

      debugPrint('✅ Код $trimmedCode успешно привязан');
    } on DioException catch (e) {
      debugPrint('❌ Ошибка привязки кода: $e');

      String errorMessage = 'Не удалось привязать код';

      if (e.response?.statusCode == 404) {
        errorMessage = 'Код не найден';
      } else if (e.response?.statusCode == 400) {
        final data = e.response?.data;
        if (data is Map && data['error'] != null) {
          errorMessage = data['error'].toString();
        } else {
          errorMessage = 'Неверный PIN или код уже привязан';
        }
      } else if (e.response?.statusCode == 409) {
        errorMessage = 'Этот код уже привязан к другому клиенту';
      } else if (e.response?.data is Map) {
        final data = e.response!.data as Map;
        if (data['error'] != null) {
          errorMessage = data['error'].toString();
        }
      }

      throw Exception(errorMessage);
    }
  }

  Future<void> logout() async {
    final prefs = ref.read(sharedPreferencesProvider);
    final keys = _keysFor(ref.read(authProvider));
    if (keys != null) {
      await prefs.remove(keys.active);
      await prefs.remove(keys.codes);
    }
    await prefs.remove(_activeKey);
    await prefs.remove(
      _codesKey,
    ); // Очищаем PIN-коды чтобы они не попали к следующему пользователю
    state = const AsyncValue.data(
      ClientCodesState(codes: [], activeCode: null),
    );
  }
}
