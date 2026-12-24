import 'dart:async';

import 'package:dio/dio.dart';
import 'package:uuid/uuid.dart';

import '../../core/network/api_client.dart';
import 'game/progress.dart';

class WalletApi implements WalletGateway {
  WalletApi(this.api, this.codeId, {required this.onExchange, this.onGate});
  final void Function(bool open, int version)? onGate;
  final ApiClient api;
  final int codeId;
  final void Function() onExchange;
  static const _path = '/client/korobysh/wallet';
  static const _timeout = Duration(seconds: 10);

  @override
  String requestId() => const Uuid().v4();
  @override
  void exchanged() => onExchange();

  WalletSnapshot _parse(Map<String, dynamic> data) {
    final snapshot = WalletSnapshot.fromJson(data);
    final gate = data['gateOpen'], version = data['gateVersion'];
    if (gate is bool && version is int && version >= 0) {
      onGate?.call(gate, version);
    }
    return snapshot;
  }

  @override
  Future<WalletSnapshot> load({String? requestId}) async {
    final request = api.get<Map<String, dynamic>>(
      _path,
      queryParameters: {
        'clientCodeId': codeId,
        if (requestId != null) 'requestId': requestId,
      },
    );
    try {
      final response = await request.timeout(
        _timeout,
        onTimeout: () {
          ApiClient.cancelSupersededGet(request);
          throw WalletFault.unavailable;
        },
      );
      return _parse(response.data!);
    } on DioException catch (e) {
      final data = e.response?.data;
      throw switch (e.response?.statusCode) {
        401 => WalletFault.expired,
        403 => WalletFault.forbidden,
        404 when data is Map && data['code'] == 'client_code_not_found' =>
          WalletFault.forbidden,
        404 => WalletFault.legacy,
        _ => WalletFault.unavailable,
      };
    }
  }

  @override
  Future<WalletSnapshot> submit(WalletOrder order) async {
    try {
      final response = await api
          .postOnce<Map<String, dynamic>>(
            _path,
            data: {'clientCodeId': codeId, ...order.toJson()},
          )
          .timeout(_timeout);
      return _parse(response.data!);
    } on DioException catch (error) {
      final data = error.response?.data;
      final code = data is Map ? data['code'] ?? data['error'] : null;
      throw switch (error.response?.statusCode) {
        401 => WalletFault.expired,
        403 => WalletFault.forbidden,
        404 when code == 'client_code_not_found' => WalletFault.forbidden,
        400 => WalletFault.invalid,
        409 => switch (code) {
          'exchange_disabled' => WalletFault.disabled,
          'insufficient_coins' => WalletFault.insufficient,
          'already_owned' => WalletFault.alreadyOwned,
          'request_conflict' => WalletFault.conflict,
          _ => WalletFault.changed,
        },
        _ => WalletFault.unconfirmed,
      };
    }
  }
}
