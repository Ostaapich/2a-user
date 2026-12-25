import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_client.dart';
import '../../core/ui/cargo_design.dart';
import '../../core/utils/error_utils.dart';
import '../../core/utils/locale_text.dart';
import '../clients/application/client_codes_controller.dart';
import '../profile/presentation/cargo_profile_ui.dart';
import 'client_warehouse.dart';
import 'freight_album.dart';
import 'freight_progress.dart';

// Both the album and the warehouse use the same account and code scope.
final freightProgressProvider = FutureProvider.autoDispose
    .family<FreightProgress?, String?>((ref, gameScope) async {
      final current = ref.watch(warehouseScopeProvider);
      if (current == null || (gameScope != null && current != gameScope)) {
        return null;
      }
      final id = ref.watch(activeClientCodeIdProvider);
      if (id == null || id <= 0) return null;
      final request = ref
          .watch(apiClientProvider)
          .get<dynamic>(
            '/client/korobysh/stats',
            queryParameters: {'clientCodeId': id},
          );
      ref.onDispose(() => ApiClient.cancelSupersededGet(request));
      // Do not hold the album hostage to the shared GET queue and retry budget.
      final response = await request.timeout(
        const Duration(seconds: 10),
        onTimeout: () {
          ApiClient.cancelSupersededGet(request);
          throw TimeoutException('freight_stats_timeout');
        },
      );
      return FreightProgress.fromJson(response.data, clientCodeId: id);
    }, retry: (_, _) => null);

class ClientAchievementsSheet extends StatelessWidget {
  const ClientAchievementsSheet({super.key});

  @override
  Widget build(BuildContext context) => CargoProfileSheet(
    title: tr(context, ru: 'Достижения', zh: '成就'),
    child: const ClientFreightAlbum(),
  );
}

class ClientFreightAlbum extends ConsumerWidget {
  const ClientFreightAlbum({super.key, this.gameScope});

  // A game dialog is disposed with its session. Do not start a request for
  // the next account while the previous dialog is still closing.
  final String? gameScope;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = freightProgressProvider(gameScope);
    final progress = ref.watch(provider);
    final design = CargoDesign(context);
    void refresh() => ref.invalidate(provider);

    return progress.when(
      skipLoadingOnRefresh: false,
      skipLoadingOnReload: false,
      loading: () => const FreightGoals(loading: true),
      error: (error, _) => _error(context, error, refresh),
      data: (value) {
        if (value == null) {
          return CargoProfileNotice(
            title: tr(context, ru: 'Код клиента не выбран', zh: '未选择客户编号'),
            message: tr(
              context,
              ru: 'Закройте окно и выберите свой код в верхнем меню.',
              zh: '请关闭此窗口，在顶部菜单中选择您的客户编号。',
            ),
            icon: 'profileBox',
            error: false,
          );
        }
        final code = ref.watch(activeClientCodeProvider);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    tr(
                      context,
                      ru: 'Код клиента · $code',
                      en: 'Client code · $code',
                      be: 'Код кліента · $code',
                      zh: '客户编号 · $code',
                    ),
                    style: design.text(15, FontWeight.w700),
                  ),
                ),
                IconButton(
                  tooltip: tr(context, ru: 'Обновить', zh: '刷新'),
                  onPressed: refresh,
                  icon: Icon(Icons.refresh_rounded, color: design.ink),
                ),
              ],
            ),
            ClipRRect(
              borderRadius: design.corners(15, 24),
              child: FreightAlbum(progress: value),
            ),
          ],
        );
      },
    );
  }

  Widget _error(BuildContext context, Object error, VoidCallback retry) {
    final response = error is DioException ? error.response : null;
    final status = response?.statusCode;
    final missingCode =
        status == 404 &&
        response?.data is Map &&
        response?.data['code'] == 'client_code_not_found';
    if (status == 403 || missingCode) {
      return CargoProfileNotice(
        title: tr(context, ru: 'Нет доступа к достижениям', zh: '无权查看成就'),
        message: tr(
          context,
          ru: 'Вернитесь в кабинет и выберите доступный код клиента.',
          zh: '请返回个人中心选择可用的客户编号。',
        ),
      );
    }
    final info = ErrorUtils.getErrorInfo(error);
    if (status == 401) {
      return CargoProfileNotice(
        title: info.getTitle(context),
        message: info.getMessage(context),
      );
    }
    if (status == 404 || status == 501) {
      return FreightGoals(onRetry: retry);
    }
    if (error is TimeoutException ||
        error is DioException &&
            (error.type == DioExceptionType.connectionTimeout ||
                error.type == DioExceptionType.receiveTimeout)) {
      return FreightGoals(
        onRetry: retry,
        title: info.getTitle(context),
        detail: info.getMessage(context),
      );
    }
    final unavailable = error is FormatException;
    return CargoProfileRetryCard(
      title: unavailable
          ? tr(context, ru: 'Достижения пока недоступны', zh: '成就暂不可用')
          : info.getTitle(context),
      message: unavailable
          ? tr(
              context,
              ru: 'Статистика по грузам пока недоступна. Попробуйте позже.',
              zh: '货运统计暂时不可用，请稍后重试。',
            )
          : info.getMessage(context),
      onRetry: retry,
    );
  }
}
