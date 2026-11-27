import '../../../core/ui/agent_palette.dart';
import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../../../core/network/api_client.dart';

const _inviteTokenKey = 'pending_client_partner_invite_v1';
const _inviteIdempotencyKey = 'pending_client_partner_registration_key_v1';
final _inviteTokenPattern = RegExp(
  r'^[0-9a-fA-F-]{36}\.[1-9][0-9]{0,8}\.[A-Za-z0-9_-]{43}$',
);

enum ClientPartnerInvitePhase {
  loading,
  idle,
  pending,
  validating,
  valid,
  error,
}

enum ClientPartnerInviteFailure { invalid, expired, unavailable }

class ClientPartnerInviteState {
  const ClientPartnerInviteState({
    this.phase = ClientPartnerInvitePhase.loading,
    this.token,
    this.registrationIdempotencyKey,
    this.partnerName,
    this.agentName,
    this.agentDomain,
    this.colorPrimary,
    this.colorSecondary,
    this.clientThemePreset,
    this.prefix,
    this.shortCode,
    this.failure,
  });

  final ClientPartnerInvitePhase phase;
  final String? token;
  final String? registrationIdempotencyKey;
  final String? partnerName;
  final String? agentName;
  final String? agentDomain;
  final String? colorPrimary;
  final String? colorSecondary;
  final int? clientThemePreset;
  final String? prefix;
  final String? shortCode;
  final ClientPartnerInviteFailure? failure;

  bool get hasPendingInvite =>
      token != null && registrationIdempotencyKey != null;

  bool get isValidated => phase == ClientPartnerInvitePhase.valid;

  // A failed check does not cancel the invitation. Also wait for restoration
  // before deciding whether registration is ordinary or partner-attributed.
  bool get blocksRegistration =>
      phase == ClientPartnerInvitePhase.loading ||
      (hasPendingInvite && !isValidated);

  ClientPartnerInviteState copyWith({
    ClientPartnerInvitePhase? phase,
    String? token,
    String? registrationIdempotencyKey,
    String? partnerName,
    String? agentName,
    String? agentDomain,
    String? colorPrimary,
    String? colorSecondary,
    int? clientThemePreset,
    bool clearClientThemePreset = false,
    String? prefix,
    String? shortCode,
    ClientPartnerInviteFailure? failure,
    bool clearFailure = false,
  }) => ClientPartnerInviteState(
    phase: phase ?? this.phase,
    token: token ?? this.token,
    registrationIdempotencyKey:
        registrationIdempotencyKey ?? this.registrationIdempotencyKey,
    partnerName: partnerName ?? this.partnerName,
    agentName: agentName ?? this.agentName,
    agentDomain: agentDomain ?? this.agentDomain,
    colorPrimary: colorPrimary ?? this.colorPrimary,
    colorSecondary: colorSecondary ?? this.colorSecondary,
    clientThemePreset: clearClientThemePreset
        ? null
        : clientThemePreset ?? this.clientThemePreset,
    prefix: prefix ?? this.prefix,
    shortCode: shortCode ?? this.shortCode,
    failure: clearFailure ? null : (failure ?? this.failure),
  );
}

class ClientPartnerInviteNotifier extends Notifier<ClientPartnerInviteState> {
  late ApiClient _apiClient;
  bool _capturedDuringRestore = false;
  int _captureGeneration = 0;
  int _validationGeneration = 0;

  @override
  ClientPartnerInviteState build() {
    _apiClient = ref.read(apiClientProvider);
    unawaited(Future<void>.microtask(_restore));
    return const ClientPartnerInviteState();
  }

  Future<void> _restore() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString(_inviteTokenKey);
      final idempotencyKey = prefs.getString(_inviteIdempotencyKey);
      if (_capturedDuringRestore) return;
      if (token != null &&
          _inviteTokenPattern.hasMatch(token) &&
          idempotencyKey != null &&
          idempotencyKey.length >= 8) {
        state = ClientPartnerInviteState(
          phase: ClientPartnerInvitePhase.pending,
          token: token,
          registrationIdempotencyKey: idempotencyKey,
        );
        unawaited(validate());
      } else {
        await _clearPreferences(prefs);
        state = const ClientPartnerInviteState(
          phase: ClientPartnerInvitePhase.idle,
        );
      }
    } catch (error) {
      debugPrint('Client partner invite restore failed: $error');
      if (!_capturedDuringRestore) {
        state = const ClientPartnerInviteState(
          phase: ClientPartnerInvitePhase.idle,
        );
      }
    }
  }

  Future<bool> captureToken(String rawToken) async {
    final token = rawToken.trim();
    _capturedDuringRestore = true;
    final captureGeneration = ++_captureGeneration;
    _validationGeneration += 1;
    if (!_inviteTokenPattern.hasMatch(token)) {
      state = const ClientPartnerInviteState(
        phase: ClientPartnerInvitePhase.error,
        failure: ClientPartnerInviteFailure.invalid,
      );
      return false;
    }

    final isSameToken = state.token == token;
    final idempotencyKey =
        isSameToken && state.registrationIdempotencyKey != null
        ? state.registrationIdempotencyKey!
        : const Uuid().v4();
    state = ClientPartnerInviteState(
      phase: ClientPartnerInvitePhase.pending,
      token: token,
      registrationIdempotencyKey: idempotencyKey,
    );
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_inviteTokenKey, token);
      await prefs.setString(_inviteIdempotencyKey, idempotencyKey);
      if (captureGeneration != _captureGeneration) {
        await _persistCurrentInvite(prefs);
      }
    } catch (error) {
      debugPrint('Client partner invite persist failed: $error');
    }
    return true;
  }

  Future<bool> validate() async {
    final token = state.token;
    final idempotencyKey = state.registrationIdempotencyKey;
    if (token == null || idempotencyKey == null) return false;
    final validationGeneration = ++_validationGeneration;
    state = state.copyWith(
      phase: ClientPartnerInvitePhase.validating,
      clearFailure: true,
    );
    try {
      final response = await _apiClient.get<Map<String, dynamic>>(
        '/public/client-partner-invites/${Uri.encodeComponent(token)}',
      );
      final data = response.data?['data'];
      if (data is! Map) {
        throw const FormatException('Invalid client partner invite response');
      }
      if (!_isCurrentValidation(validationGeneration, token, idempotencyKey)) {
        return false;
      }
      final preset = AgentPalette.fromAgentData(data);
      state = state.copyWith(
        phase: ClientPartnerInvitePhase.valid,
        partnerName: data['partnerName'] as String?,
        agentName: data['agentName'] as String?,
        agentDomain: data['agentDomain'] as String?,
        colorPrimary: data['colorPrimary'] as String?,
        colorSecondary: data['colorSecondary'] as String?,
        clientThemePreset: preset,
        clearClientThemePreset: preset == null,
        prefix: data['prefix'] as String?,
        shortCode: data['shortCode'] as String?,
        clearFailure: true,
      );
      return true;
    } catch (error) {
      if (!_isCurrentValidation(validationGeneration, token, idempotencyKey)) {
        return false;
      }
      state = state.copyWith(
        phase: ClientPartnerInvitePhase.error,
        failure: _failureFromError(error),
      );
      return false;
    }
  }

  Future<void> clear() async {
    _capturedDuringRestore = true;
    _captureGeneration += 1;
    _validationGeneration += 1;
    try {
      final prefs = await SharedPreferences.getInstance();
      await _clearPreferences(prefs);
    } catch (error) {
      debugPrint('Client partner invite cleanup failed: $error');
    }
    state = const ClientPartnerInviteState(
      phase: ClientPartnerInvitePhase.idle,
    );
  }

  Future<void> _clearPreferences(SharedPreferences prefs) async {
    await prefs.remove(_inviteTokenKey);
    await prefs.remove(_inviteIdempotencyKey);
  }

  bool _isCurrentValidation(
    int validationGeneration,
    String token,
    String idempotencyKey,
  ) =>
      validationGeneration == _validationGeneration &&
      state.token == token &&
      state.registrationIdempotencyKey == idempotencyKey;

  Future<void> _persistCurrentInvite(SharedPreferences prefs) async {
    final token = state.token;
    final idempotencyKey = state.registrationIdempotencyKey;
    if (token == null || idempotencyKey == null) {
      await _clearPreferences(prefs);
      return;
    }
    await prefs.setString(_inviteTokenKey, token);
    await prefs.setString(_inviteIdempotencyKey, idempotencyKey);
  }

  ClientPartnerInviteFailure _failureFromError(Object error) {
    if (error is DioException) {
      final response = error.response;
      final data = response?.data;
      final code = data is Map ? data['code'] : null;
      if (response?.statusCode == 410 || code == 'INVITE_UNAVAILABLE') {
        return ClientPartnerInviteFailure.expired;
      }
      if (response?.statusCode == 404 || code == 'INVITE_INVALID') {
        return ClientPartnerInviteFailure.invalid;
      }
    }
    return ClientPartnerInviteFailure.unavailable;
  }
}

final clientPartnerInviteProvider =
    NotifierProvider<ClientPartnerInviteNotifier, ClientPartnerInviteState>(
      ClientPartnerInviteNotifier.new,
    );
