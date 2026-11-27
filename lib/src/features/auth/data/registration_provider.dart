import '../../../core/services/analytics_service.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import 'auth_provider.dart';
import 'client_partner_invite_provider.dart';
import 'partner_link_provider.dart';

/// Состояние регистрации
class RegistrationState {
  final bool isLoading;
  final String? error;
  final String? errorCode;
  final bool accountCreated;

  const RegistrationState({
    this.isLoading = false,
    this.error,
    this.errorCode,
    this.accountCreated = false,
  });

  RegistrationState copyWith({
    bool? isLoading,
    String? error,
    String? errorCode,
    bool clearError = false,
  }) {
    return RegistrationState(
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : (error ?? this.error),
      errorCode: clearError ? null : (errorCode ?? this.errorCode),
      accountCreated: accountCreated,
    );
  }
}

/// Notifier для управления регистрацией
class RegistrationNotifier extends Notifier<RegistrationState> {
  late ApiClient _apiClient;
  ({String token, Map<String, dynamic> user, bool fromInvite})? _pendingSession;

  @override
  RegistrationState build() {
    _apiClient = ref.read(apiClientProvider);
    return const RegistrationState();
  }

  /// Сбросить состояние
  void reset() {
    _pendingSession = null;
    state = const RegistrationState();
  }

  Future<bool> openRegisteredAccount() async {
    final pending = _pendingSession;
    if (pending == null || state.isLoading) return false;
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      if (pending.fromInvite) await _clearInvitation();
      final loggedIn = await ref
          .read(authProvider.notifier)
          .loginWithData(token: pending.token, userData: pending.user);
      if (loggedIn) _pendingSession = null;
      return loggedIn;
    } finally {
      state = state.copyWith(isLoading: false);
    }
  }

  Future<void> _clearInvitation() async {
    await ref.read(clientPartnerInviteProvider.notifier).clear();
    await ref.read(partnerLinkProvider.notifier).clear();
  }

  /// Самостоятельная регистрация — создаёт клиента, выдаёт код 2A-XXXX, логинит.
  Future<bool> register({
    required String fullName,
    required String phone,
    required String email,
    required String password,
    required String confirmPassword,
    required String phoneVerificationToken,
    String? agentCode,
    String? referralCode,
    String? partnerLinkToken,
    String? clientPartnerInviteToken,
    String? registrationIdempotencyKey,
    bool deferLogin = false,
  }) async {
    return AnalyticsService.traceOperation(
      WorkflowAction.registration,
      () async {
        state = state.copyWith(isLoading: true, clearError: true);
        final normalizedClientPartnerInviteToken = clientPartnerInviteToken
            ?.trim();
        final hasClientPartnerInvite =
            normalizedClientPartnerInviteToken?.isNotEmpty == true;

        try {
          final response = await _apiClient.post(
            '/register',
            data: {
              'fullName': fullName.trim(),
              'phone': phone.trim(),
              'email': email.trim().toLowerCase(),
              'password': password,
              'confirmPassword': confirmPassword,
              'phoneVerificationToken': phoneVerificationToken,
              if (deferLogin) 'validateReferralCode': true,
              if (!hasClientPartnerInvite &&
                  agentCode != null &&
                  agentCode.trim().isNotEmpty)
                'agentCode': agentCode.trim(),
              if (!hasClientPartnerInvite &&
                  referralCode != null &&
                  referralCode.isNotEmpty)
                'referralCode': referralCode.trim().toUpperCase(),
              if (!hasClientPartnerInvite &&
                  partnerLinkToken != null &&
                  partnerLinkToken.trim().isNotEmpty)
                'partnerLinkToken': partnerLinkToken.trim(),
              if (hasClientPartnerInvite)
                'clientPartnerInviteToken': normalizedClientPartnerInviteToken,
              if (registrationIdempotencyKey != null &&
                  registrationIdempotencyKey.trim().isNotEmpty)
                'registrationIdempotencyKey': registrationIdempotencyKey.trim(),
            },
          );

          if (response.statusCode == 200 || response.statusCode == 201) {
            final data = response.data as Map<String, dynamic>;
            final token = data['token'] as String;
            final userData = data['user'] as Map<String, dynamic>;

            if (deferLogin) {
              _pendingSession = (
                token: token,
                user: userData,
                fromInvite: hasClientPartnerInvite,
              );
              state = const RegistrationState(accountCreated: true);
              return true;
            }

            if (hasClientPartnerInvite) {
              await _clearInvitation();
            }

            // Автологин — тот же метод что использует сброс пароля
            final loggedIn = await ref
                .read(authProvider.notifier)
                .loginWithData(token: token, userData: userData);

            if (!loggedIn) {
              state = state.copyWith(
                isLoading: false,
                error:
                    'Аккаунт создан, но не удалось войти автоматически. Войдите вручную.',
              );
              return false;
            }

            state = state.copyWith(isLoading: false);
            return true;
          } else {
            final body = response.data;
            final errorMsg =
                _responseString(body, 'error') ??
                'Не удалось зарегистрироваться';
            state = state.copyWith(
              isLoading: false,
              error: errorMsg,
              errorCode: _responseString(body, 'code'),
            );
            return false;
          }
        } on DioException catch (e) {
          final body = e.response?.data;
          final errorCode = _responseString(body, 'code');
          final msg = _responseString(body, 'error');
          String errorMessage;
          if (e.response?.statusCode == 409) {
            if (msg?.toLowerCase().contains('телефон') == true) {
              errorMessage =
                  'Аккаунт с этим телефоном уже зарегистрирован. Авторизуйтесь, чтобы войти.';
            } else if (msg?.toLowerCase().contains('email') == true) {
              errorMessage =
                  'Аккаунт с этим email уже зарегистрирован. Авторизуйтесь, чтобы войти.';
            } else {
              errorMessage =
                  msg ??
                  'Пользователь с такими данными уже зарегистрирован. Авторизуйтесь, чтобы войти.';
            }
          } else if (e.response?.statusCode == 400) {
            errorMessage = msg ?? 'Проверьте введённые данные';
          } else {
            errorMessage = msg ?? 'Ошибка сети. Попробуйте позже';
          }

          state = state.copyWith(
            isLoading: false,
            error: errorMessage,
            errorCode:
                errorCode ??
                (e.response == null ? 'NO_CONNECTION' : 'REGISTRATION_FAILED'),
          );
          return false;
        } catch (e) {
          debugPrint('Register error: $e');
          state = state.copyWith(
            isLoading: false,
            error: 'Произошла ошибка. Попробуйте позже',
          );
          return false;
        }
      },
      outcome: (result) =>
          result ? WorkflowStage.succeeded : WorkflowStage.failed,
    );
  }
}

String? _responseString(Object? body, String field) =>
    body is Map && body[field] is String ? body[field] as String : null;

/// Провайдер состояния регистрации
final registrationProvider =
    NotifierProvider<RegistrationNotifier, RegistrationState>(
      RegistrationNotifier.new,
    );
