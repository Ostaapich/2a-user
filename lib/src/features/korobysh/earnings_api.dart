import 'dart:async';
import 'package:dio/dio.dart';

import '../../core/network/api_client.dart';
import 'game/progress.dart';

class EarningsApi {
  EarningsApi(this.api, this.codeId);
  final ApiClient api;
  final int codeId;
  bool? _wallet;
  static const _path = '/client/korobysh/earnings';

  Future<GameEarnings> load() async {
    final request = api.get<Map<String, dynamic>>(
      _path,
      queryParameters: {'clientCodeId': codeId},
    );
    final response = await request.timeout(
      const Duration(seconds: 10),
      onTimeout: () {
        ApiClient.cancelSupersededGet(request);
        throw TimeoutException('earnings_timeout');
      },
    );
    final summary = GameEarnings.fromJson(response.data!);
    _wallet = summary.walletEarnedTotal != null;
    return summary;
  }

  Future<GameEarnings> claim(Need task, int day) async {
    // A failed initial read must not downgrade an award to local-only coins.
    if (_wallet == null) {
      final summary = await load();
      if (summary.day != day || summary.tasks.contains(task)) return summary;
    }
    try {
      final response = await api
          .postOnce<Map<String, dynamic>>(
            _path,
            data: {
              'clientCodeId': codeId,
              'task': task.name,
              if (_wallet == true) 'wallet': true,
              'day': gameDate(day),
            },
          )
          .timeout(const Duration(seconds: 10));
      return GameEarnings.fromJson(response.data!);
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      if (status != null && status < 500 && status != 409) rethrow;
    } on TimeoutException {
      // The write could have committed. Reconcile before a same-key retry.
    }
    final summary = await load();
    if (summary.day == day && !summary.tasks.contains(task)) {
      throw TimeoutException('unconfirmed_task');
    }
    return summary;
  }
}
