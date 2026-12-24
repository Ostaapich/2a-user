import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/ui/agent_palette.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/logging/client_log_service.dart';
import '../../../core/network/api_client.dart';
import '../../../core/models/cargo_market.dart';
import '../../auth/data/auth_provider.dart';

const _kClientProfileCacheKey = 'client_profile_cache_v1';

enum ClientTerminal {
  lyublino,
  km19;

  String get nameRu {
    switch (this) {
      case ClientTerminal.lyublino:
        return 'Люблино';
      case ClientTerminal.km19:
        return '19 километр';
    }
  }

  static ClientTerminal? fromJson(String? value) {
    switch (value) {
      case 'lyublino':
        return ClientTerminal.lyublino;
      case 'km19':
        return ClientTerminal.km19;
      default:
        return null;
    }
  }

  String toJson() {
    switch (this) {
      case ClientTerminal.lyublino:
        return 'lyublino';
      case ClientTerminal.km19:
        return 'km19';
    }
  }
}

typedef TerminalMarket = CargoMarket;

/// Модель профиля клиента
class ClientProfile {
  final int id;
  final String fullName;
  final String email;
  final String? phone;
  final double balance;
  final bool isActive;
  final List<ClientCodeInfo> codes;
  final AgentInfo? agent;
  final DateTime createdAt;
  final DateTime? updatedAt;
  final ClientTerminal? terminal;
  final int? terminalMarketId;
  final TerminalMarket? terminalMarket;
  final List<TerminalMarket>? terminalMarkets;

  const ClientProfile({
    required this.id,
    required this.fullName,
    required this.email,
    this.phone,
    required this.balance,
    required this.isActive,
    required this.codes,
    this.agent,
    required this.createdAt,
    this.updatedAt,
    this.terminal,
    this.terminalMarketId,
    this.terminalMarket,
    this.terminalMarkets,
  });

  /// A preference for another market must not silently fall back to the default.
  CargoMarket? preferredArrivalMarket(
    List<CargoMarket> markets,
    int? defaultMarketId,
  ) {
    if (terminalMarketId == null && terminal == ClientTerminal.lyublino) {
      return markets
          .where((m) => m.name.toLowerCase() == 'люблино')
          .singleOrNull;
    }
    final preferredId = terminalMarketId ?? defaultMarketId;
    return markets.where((m) => m.id == preferredId).firstOrNull;
  }

  factory ClientProfile.fromJson(Map<String, dynamic> json) {
    final codesJson = json['codes'] as List<dynamic>? ?? [];
    final agentJson = json['agent'] as Map<String, dynamic>?;
    // Only older servers omit the directory. An empty list grants no choices.
    final markets = json.containsKey('terminalMarkets')
        ? parseCargoMarkets(json['terminalMarkets'])
        : null;
    final marketId = json['terminalMarketId'];
    final selected = parseCargoMarket(json['terminalMarket']);

    // Balance может приходить как String или num
    double parseBalance(dynamic value) {
      if (value == null) return 0.0;
      if (value is num) return value.toDouble();
      if (value is String) return double.tryParse(value) ?? 0.0;
      return 0.0;
    }

    return ClientProfile(
      id: json['id'] as int,
      fullName: json['fullName'] as String? ?? '',
      email: json['email'] as String? ?? '',
      phone: json['phone'] as String?,
      balance: parseBalance(json['balance']),
      isActive: json['isActive'] as bool? ?? true,
      codes: codesJson
          .map((c) => ClientCodeInfo.fromJson(c as Map<String, dynamic>))
          .toList(),
      agent: agentJson != null ? AgentInfo.fromJson(agentJson) : null,
      createdAt:
          DateTime.tryParse(json['createdAt']?.toString() ?? '') ??
          DateTime.now(),
      updatedAt: json['updatedAt'] != null
          ? DateTime.tryParse(json['updatedAt'].toString())
          : null,
      terminal: ClientTerminal.fromJson(json['terminal'] as String?),
      terminalMarketId: marketId is int && marketId > 0 ? marketId : null,
      terminalMarket: selected?.id == marketId
          ? selected
          : markets?.where((row) => row.id == marketId).firstOrNull,
      terminalMarkets: markets,
    );
  }
}

class ClientCodeInfo {
  final int id;
  final String code;

  const ClientCodeInfo({required this.id, required this.code});

  factory ClientCodeInfo.fromJson(Map<String, dynamic> json) {
    return ClientCodeInfo(
      id: json['id'] as int,
      code: json['code'] as String? ?? '',
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ClientCodeInfo && id == other.id && code == other.code;

  @override
  int get hashCode => Object.hash(id, code);
}

class AgentInfo {
  final int id;
  final String name;
  final String? domain;
  final String? prefix;
  final String? email;
  final String? phone;
  final String? colorPrimary;
  final String? colorSecondary;
  final int? clientThemePreset;
  final bool hasClientThemePreset;
  final String? logoUrl;
  final String? homeBannerImageUrl;
  final String? homeBannerEyebrow;
  final String? homeBannerTitle;
  final String? homeBannerDescription;
  final String? companyWebsiteUrl;
  final String? companyTelegramUrl;
  final String? companyTelegramChannelUrl;
  final String? companyWhatsappUrl;
  final String? companyVkUrl;
  final String? warehouseAddress;
  final String? warehousePhone;

  const AgentInfo({
    required this.id,
    required this.name,
    this.domain,
    this.prefix,
    this.email,
    this.phone,
    this.colorPrimary,
    this.colorSecondary,
    this.clientThemePreset,
    this.hasClientThemePreset = false,
    this.logoUrl,
    this.homeBannerImageUrl,
    this.homeBannerEyebrow,
    this.homeBannerTitle,
    this.homeBannerDescription,
    this.companyWebsiteUrl,
    this.companyTelegramUrl,
    this.companyTelegramChannelUrl,
    this.companyWhatsappUrl,
    this.companyVkUrl,
    this.warehouseAddress,
    this.warehousePhone,
  });

  factory AgentInfo.fromJson(Map<String, dynamic> json) {
    return AgentInfo(
      id: json['id'] as int,
      name: json['name'] as String? ?? '',
      domain: json['domain'] as String?,
      prefix: json['prefix'] as String?,
      email: json['email'] as String?,
      phone: json['phone'] as String?,
      colorPrimary: json['colorPrimary'] as String?,
      colorSecondary: json['colorSecondary'] as String?,
      clientThemePreset: AgentPalette.parsePreset(json['clientThemePreset']),
      hasClientThemePreset: json.containsKey('clientThemePreset'),
      logoUrl: json['logoUrl'] as String?,
      homeBannerImageUrl: json['homeBannerImageUrl'] as String?,
      homeBannerEyebrow: json['homeBannerEyebrow'] as String?,
      homeBannerTitle: json['homeBannerTitle'] as String?,
      homeBannerDescription: json['homeBannerDescription'] as String?,
      companyWebsiteUrl: json['companyWebsiteUrl'] as String?,
      companyTelegramUrl: json['companyTelegramUrl'] as String?,
      companyTelegramChannelUrl: json['companyTelegramChannelUrl'] as String?,
      companyWhatsappUrl: json['companyWhatsappUrl'] as String?,
      companyVkUrl: json['companyVkUrl'] as String?,
      warehouseAddress: json['warehouseAddress'] as String?,
      warehousePhone: json['warehousePhone'] as String?,
    );
  }

  bool get hasHomeBanner =>
      _hasText(homeBannerImageUrl) ||
      _hasText(homeBannerEyebrow) ||
      _hasText(homeBannerTitle) ||
      _hasText(homeBannerDescription);

  bool get hasCompanyContacts =>
      _hasText(phone) ||
      _hasText(email) ||
      _hasText(companyWebsiteUrl) ||
      _hasText(companyTelegramUrl) ||
      _hasText(companyTelegramChannelUrl) ||
      _hasText(companyWhatsappUrl) ||
      _hasText(companyVkUrl);

  bool get hasWarehouseContacts =>
      _hasText(warehouseAddress) || _hasText(warehousePhone);

  static bool _hasText(String? value) => value?.trim().isNotEmpty == true;
}

/// Модель статистики клиента
class ClientStats {
  final Map<String, int> tracks;
  final Map<String, int> invoices;
  final Map<String, int> photoRequests;
  final Map<String, int> questions;
  final int totalTracks;
  final int totalInvoices;
  final int totalAssemblies;

  const ClientStats({
    required this.tracks,
    required this.invoices,
    required this.photoRequests,
    required this.questions,
    required this.totalTracks,
    required this.totalInvoices,
    required this.totalAssemblies,
  });

  factory ClientStats.fromJson(Map<String, dynamic> json) {
    final tracksMap = (json['tracks'] as Map<String, dynamic>? ?? {}).map(
      (k, v) => MapEntry(k, v as int? ?? 0),
    );
    final invoicesMap = (json['invoices'] as Map<String, dynamic>? ?? {}).map(
      (k, v) => MapEntry(k, v as int? ?? 0),
    );
    final photoRequestsMap =
        (json['photoRequests'] as Map<String, dynamic>? ?? {}).map(
          (k, v) => MapEntry(k, v as int? ?? 0),
        );
    final questionsMap = (json['questions'] as Map<String, dynamic>? ?? {}).map(
      (k, v) => MapEntry(k, v as int? ?? 0),
    );
    final totals = json['totals'] as Map<String, dynamic>? ?? {};

    return ClientStats(
      tracks: tracksMap,
      invoices: invoicesMap,
      photoRequests: photoRequestsMap,
      questions: questionsMap,
      totalTracks: totals['tracks'] as int? ?? 0,
      totalInvoices: totals['invoices'] as int? ?? 0,
      totalAssemblies: totals['assemblies'] as int? ?? 0,
    );
  }

  /// Пустая статистика
  static const empty = ClientStats(
    tracks: {},
    invoices: {},
    photoRequests: {},
    questions: {},
    totalTracks: 0,
    totalInvoices: 0,
    totalAssemblies: 0,
  );
}

/// Провайдер для получения профиля клиента
final clientProfileProvider = FutureProvider<ClientProfile?>((ref) async {
  final clientId = ref.watch(
    authProvider.select((state) => state.isLoggedIn ? state.clientId : null),
  );
  if (clientId == null) return null;
  final auth = ref.read(authProvider.notifier);
  final generation = auth.clientSessionGeneration;
  bool isCurrent() =>
      ref.mounted && auth.isCurrentClientSession(clientId, generation);
  final apiClient = ref.read(apiClientProvider);

  // Проверяем, есть ли токен перед запросом (используем async версию для корректной работы после hot restart)
  final hasToken = await apiClient.hasTokenAsync();
  if (!isCurrent() || !hasToken) {
    debugPrint('🔐 No auth token, skipping profile request');
    return null;
  }

  final cachedProfile = await _readCachedClientProfile(clientId);
  if (!isCurrent()) return null;
  if (cachedProfile != null && !ref.isRefresh) {
    unawaited(
      _refreshCachedClientProfile(
        apiClient,
        clientId: clientId,
        isCurrent: isCurrent,
        onChanged: (profile) {
          final cachedAgent = cachedProfile.agent;
          final agent = profile.agent;
          if (isCurrent() &&
              (profile.updatedAt != cachedProfile.updatedAt ||
                  profile.fullName != cachedProfile.fullName ||
                  profile.email != cachedProfile.email ||
                  profile.phone != cachedProfile.phone ||
                  !listEquals(profile.codes, cachedProfile.codes) ||
                  profile.terminal != cachedProfile.terminal ||
                  profile.terminalMarketId != cachedProfile.terminalMarketId ||
                  profile.terminalMarket != cachedProfile.terminalMarket ||
                  !listEquals(
                    profile.terminalMarkets,
                    cachedProfile.terminalMarkets,
                  ) ||
                  agent?.id != cachedAgent?.id ||
                  agent?.clientThemePreset != cachedAgent?.clientThemePreset ||
                  agent?.hasClientThemePreset !=
                      cachedAgent?.hasClientThemePreset)) {
            ref.invalidateSelf();
          }
        },
      ),
    );
    return cachedProfile;
  }

  try {
    return await _fetchAndCacheClientProfile(
      apiClient,
      clientId: clientId,
      isCurrent: isCurrent,
    );
  } on DioException catch (e) {
    debugPrint('Error loading client profile: $e');
    ClientLogService.instance.add(
      type: 'client_profile_load_error',
      level: 'warning',
      message: 'Не удалось загрузить профиль клиента',
      data: {'dioType': e.type.name, 'error': e.toString()},
    );
    final fallback = await _readCachedClientProfile(clientId);
    return isCurrent() ? fallback : null;
  }
});

Future<void> _refreshCachedClientProfile(
  ApiClient apiClient, {
  required int clientId,
  required bool Function() isCurrent,
  required void Function(ClientProfile) onChanged,
}) async {
  try {
    final profile = await _fetchAndCacheClientProfile(
      apiClient,
      clientId: clientId,
      isCurrent: isCurrent,
    );
    if (profile != null) onChanged(profile);
  } on DioException catch (e) {
    debugPrint('Background client profile refresh failed: $e');
  } catch (e, stackTrace) {
    ClientLogService.instance.error(
      'Не удалось обновить кэш профиля клиента в фоне',
      error: e,
      stackTrace: stackTrace,
    );
  }
}

Future<void> cacheClientProfileData(Map<String, dynamic> profileData) async {
  if (!_hasFullAgentProfileData(profileData)) return;
  await _cacheClientProfile(profileData, source: _ProfileSource.auth);
}

Future<void> clearCachedClientProfile() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kClientProfileCacheKey);
  } catch (error, stackTrace) {
    ClientLogService.instance.error(
      'Не удалось очистить кэш профиля клиента',
      error: error,
      stackTrace: stackTrace,
    );
  }
}

Future<ClientProfile?> _fetchAndCacheClientProfile(
  ApiClient apiClient, {
  required int clientId,
  required bool Function() isCurrent,
}) async {
  final response = await apiClient.get('/client/profile');
  if (!isCurrent() || response.statusCode != 200 || response.data == null) {
    return null;
  }

  final data = response.data as Map<String, dynamic>;
  final profileData = data['data'] as Map<String, dynamic>?;
  if (profileData == null || profileData['id'] != clientId) return null;

  final profile = ClientProfile.fromJson(profileData);
  final saved = await _cacheClientProfile(profileData, isCurrent: isCurrent);
  if (!isCurrent()) return null;
  return identical(saved, profileData)
      ? profile
      : ClientProfile.fromJson(saved);
}

enum _ProfileSource { profile, auth, patch }

const _terminalFields = [
  'terminal',
  'terminalMarketId',
  'terminalMarket',
  'terminalMarkets',
];

Map<String, dynamic>? _cachedData(SharedPreferences prefs, int id) {
  final raw = prefs.getString(_kClientProfileCacheKey);
  if (raw == null || raw.isEmpty) return null;
  try {
    final data = jsonDecode(raw);
    if (data is! Map<String, dynamic> || data['id'] != id) return null;
    return data;
  } on FormatException {
    return null;
  }
}

bool _isOlderProfile(
  Map<String, dynamic> incoming,
  Map<String, dynamic> cached,
) {
  final version = DateTime.tryParse(incoming['updatedAt']?.toString() ?? '');
  final stored = DateTime.tryParse(cached['updatedAt']?.toString() ?? '');
  return version != null && stored != null && version.isBefore(stored);
}

// Auth or PATCH can carry just the selection. GET also supplies the directory
// and can describe an inactive market absent from that directory.
Map<String, dynamic> _mergePartialProfile(
  Map<String, dynamic> incoming,
  Map<String, dynamic> profile, {
  bool patch = false,
}) {
  const contacts = ['fullName', 'email', 'phone'];
  final merged = patch
      ? {
          ...profile,
          // A partial PATCH must not carry the previous snapshot's version.
          'updatedAt': incoming['updatedAt'],
          for (final field in [...contacts, ..._terminalFields])
            if (incoming.containsKey(field)) field: incoming[field],
        }
      : {
          for (final field in _terminalFields)
            if (profile.containsKey(field)) field: profile[field],
          ...incoming,
        };
  final id = merged['terminalMarketId'];
  if (id != profile['terminalMarketId'] && !incoming.containsKey('terminal')) {
    merged.remove('terminal');
  }
  if (id == null || parseCargoMarket(merged['terminalMarket'])?.id != id) {
    merged.remove('terminalMarket');
  }
  const editable = [...contacts, 'terminal', 'terminalMarketId'];
  if (!patch &&
      merged['updatedAt'] == null &&
      profile['updatedAt'] != null &&
      editable.every((key) => merged[key] == profile[key])) {
    merged['updatedAt'] = profile['updatedAt'];
  }
  return merged;
}

Future<Map<String, dynamic>> _cacheClientProfile(
  Map<String, dynamic> profileData, {
  bool Function()? isCurrent,
  _ProfileSource source = _ProfileSource.profile,
}) async {
  try {
    final prefs = await SharedPreferences.getInstance();
    if (isCurrent != null && !isCurrent()) return profileData;
    final id = profileData['id'];
    if (id is int) {
      final cached = _cachedData(prefs, id);
      final agentId = profileData['agent']?['id'];
      final sameAgent =
          agentId != null &&
          cached?['agent'] is Map &&
          cached?['agent']['id'] == agentId;
      if (source == _ProfileSource.patch) {
        // PATCH may omit the agent. The repository checks the session and ID.
        if (cached == null || (agentId != null && !sameAgent)) {
          return profileData;
        }
        if (_isOlderProfile(profileData, cached)) return cached;
        profileData = _mergePartialProfile(profileData, cached, patch: true);
      } else if (sameAgent && cached != null) {
        final stale = _isOlderProfile(profileData, cached);
        if (source == _ProfileSource.auth) {
          if (stale) return cached;
          profileData = _mergePartialProfile(profileData, cached);
        } else if (stale) {
          // GET and /auth/me can finish in either order.
          profileData = _mergePartialProfile(cached, profileData);
        }
      }
    }
    await prefs.setString(_kClientProfileCacheKey, jsonEncode(profileData));
  } catch (error, stackTrace) {
    ClientLogService.instance.error(
      'Не удалось сохранить профиль клиента в кэш',
      error: error,
      stackTrace: stackTrace,
    );
  }
  return profileData;
}

Future<ClientProfile?> _readCachedClientProfile(int clientId) async {
  try {
    final prefs = await SharedPreferences.getInstance();
    final json = _cachedData(prefs, clientId);
    if (json == null) return null;
    ClientLogService.instance.add(
      type: 'client_profile_cache_hit',
      level: 'info',
      message: 'Используем кэшированный профиль клиента',
    );
    return ClientProfile.fromJson(json);
  } catch (error, stackTrace) {
    ClientLogService.instance.error(
      'Не удалось прочитать кэш профиля клиента',
      error: error,
      stackTrace: stackTrace,
    );
    return null;
  }
}

bool _hasFullAgentProfileData(Map<String, dynamic> profileData) {
  final agent = profileData['agent'];
  if (agent is! Map<String, dynamic>) return false;

  return agent.containsKey('colorPrimary') ||
      agent.containsKey('colorSecondary') ||
      agent.containsKey('logoUrl') ||
      agent.containsKey('homeBannerImageUrl');
}

/// Провайдер для получения статистики клиента
final clientStatsProvider = FutureProvider.family<ClientStats, String?>((
  ref,
  clientCode,
) async {
  final apiClient = ref.read(apiClientProvider);

  try {
    final queryParams = <String, dynamic>{};
    if (clientCode != null && clientCode.isNotEmpty) {
      queryParams['clientCode'] = clientCode;
    }

    final response = await apiClient.get(
      '/client/stats',
      queryParameters: queryParams,
    );

    if (response.statusCode == 200 && response.data != null) {
      final data = response.data as Map<String, dynamic>;
      final statsData = data['data'] as Map<String, dynamic>?;
      if (statsData != null) {
        return ClientStats.fromJson(statsData);
      }
    }
    return ClientStats.empty;
  } on DioException catch (e) {
    debugPrint('Error loading client stats: $e');
    return ClientStats.empty;
  }
});

/// Репозиторий для работы с профилем клиента
class ProfileRepository {
  final ApiClient _apiClient;
  final bool Function(int id)? _isCurrentClient;

  ProfileRepository(this._apiClient, [this._isCurrentClient]);

  /// Обновить профиль клиента
  Future<void> updateProfile({
    DateTime? expectedUpdatedAt,
    String? fullName,
    String? email,
    String? phone,
    ClientTerminal? terminal,
    bool clearTerminal = false,
    int? terminalMarketId,
    bool clearTerminalMarket = false,
  }) async {
    final data = <String, dynamic>{};
    if (expectedUpdatedAt != null) {
      data['expectedUpdatedAt'] = DateTime.fromMillisecondsSinceEpoch(
        expectedUpdatedAt.millisecondsSinceEpoch,
        isUtc: true,
      ).toIso8601String();
    }
    if (fullName != null) data['fullName'] = fullName;
    if (email != null) data['email'] = email;
    if (phone != null) data['phone'] = phone;
    if (clearTerminalMarket || terminalMarketId != null) {
      data['terminalMarketId'] = clearTerminalMarket ? null : terminalMarketId;
    } else if (clearTerminal) {
      data['terminal'] = null;
    } else if (terminal != null) {
      data['terminal'] = terminal.toJson();
    }

    final response = await _apiClient.patch('/client/profile', data: data);

    if (response.statusCode != 200) {
      throw DioException.badResponse(
        statusCode: response.statusCode ?? 0,
        requestOptions: response.requestOptions,
        response: response,
      );
    }
    if (response.data case {'data': final Map<String, dynamic> profile}) {
      final id = profile['id'];
      if (id is int && _isCurrentClient != null) {
        await _cacheClientProfile(
          profile,
          source: _ProfileSource.patch,
          isCurrent: () => _isCurrentClient(id),
        );
      }
    }
  }

  /// Сменить пароль
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final response = await _apiClient.post(
      '/client/profile',
      data: {
        'action': 'changePassword',
        'currentPassword': currentPassword,
        'newPassword': newPassword,
      },
    );

    if (response.statusCode != 200) {
      final error = response.data?['error'] as String? ?? 'Ошибка смены пароля';
      throw Exception(error);
    }
  }
}

/// Провайдер для репозитория профиля
final profileRepositoryProvider = Provider<ProfileRepository>((ref) {
  final clientId = ref.watch(authProvider.select((state) => state.clientId));
  final auth = ref.read(authProvider.notifier);
  final generation = auth.clientSessionGeneration;
  return ProfileRepository(
    ref.read(apiClientProvider),
    (id) =>
        ref.mounted &&
        id == clientId &&
        auth.isCurrentClientSession(clientId, generation),
  );
});
