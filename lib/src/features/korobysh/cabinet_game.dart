import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:twoalogisticcabineuser/src/core/persistence/shared_preferences_provider.dart';
import 'package:twoalogisticcabineuser/src/core/utils/error_utils.dart';
import 'package:twoalogisticcabineuser/src/core/utils/locale_text.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/client_achievements.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/client_warehouse.dart';

import '../../core/network/api_client.dart';
import '../../core/ui/app_toast.dart';
import '../auth/data/auth_provider.dart';
import '../clients/application/client_codes_controller.dart';
import '../referral/data/referral_provider.dart';
import 'earnings_api.dart';
import 'game/journey_ui.dart';
import 'game/live_scene.dart';
import 'game/warehouse_art.dart';
import 'game/warehouse_game.dart';
import 'game/progress.dart';
import 'merch_api.dart';
import 'merch_panel.dart';
import 'visits.dart';
import 'visits_api.dart';
import 'wallet_api.dart';
import 'warehouse_opening.dart';
import 'warehouse_save.dart';

class CabinetGame extends ConsumerWidget {
  const CabinetGame({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scope = ref.watch(warehouseScopeProvider);
    if (scope == null) {
      return WarehouseOpening(notice: _selectCode(context, ref));
    }

    // Dispose all dialogs, transient game state and messages with the account.
    return _GameSession(key: ValueKey(scope), scope: scope);
  }

  Widget? _selectCode(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authProvider);
    if (auth.isLoading) return null;
    if (!auth.isLoggedIn) return _noCode(context);
    final codes = ref.watch(clientCodesControllerProvider);
    if (codes.isLoading) return null;
    if (codes.hasError) {
      return _failure(
        context,
        codes.error!,
        () => ref.invalidate(clientCodesControllerProvider),
      );
    }
    final selected = codes.asData?.value.activeCode;
    if (selected == null || selected.isEmpty) return _noCode(context);
    final available = ref.watch(warehouseAvailableCodesProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        WarehouseNotice(
          title: tr(context, ru: 'Выбранный код недоступен', zh: '所选客户编号不可用'),
          message: available.isEmpty
              ? tr(
                  context,
                  ru: 'Войдите в кабинет заново, чтобы обновить список кодов.',
                  zh: '请重新登录以更新客户编号列表。',
                )
              : tr(
                  context,
                  ru: 'Выберите доступный код клиента, чтобы открыть склад.',
                  zh: '请选择可用的客户编号以打开仓库。',
                ),
        ),
        for (final code in available)
          OutlinedButton(
            onPressed: () async {
              try {
                await ref
                    .read(clientCodesControllerProvider.notifier)
                    .selectClient(code);
              } catch (error) {
                if (!context.mounted) return;
                AppToast.show(
                  context,
                  ErrorUtils.getErrorInfo(error).getMessage(context),
                  isError: true,
                );
              }
            },
            child: Text(code),
          ),
      ],
    );
  }
}

class _GameSession extends ConsumerStatefulWidget {
  const _GameSession({super.key, required this.scope});

  final String scope;

  @override
  ConsumerState<_GameSession> createState() => _GameSessionState();
}

class _GameSessionState extends ConsumerState<_GameSession> {
  final _navigator = GlobalKey<NavigatorState>();
  late final _storage = WarehouseSave(
    ref.read(sharedPreferencesProvider),
    widget.scope,
  );
  late Future<GameProgress> _progress = _storage.restore();
  final _gate = WarehouseGate();
  bool _practising = false;

  @override
  void dispose() {
    _gate.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final snapshot = ref.watch(warehouseTracksProvider);
    return FutureBuilder<GameProgress>(
      future: _progress,
      builder: (context, state) {
        if (state.connectionState != ConnectionState.done) {
          return const WarehouseOpening();
        }
        if (state.error is UnreadableWarehouseSave) {
          return WarehouseOpening(
            notice: WarehouseNotice(
              title: tr(
                context,
                ru: 'Не удалось проверить сохранение',
                zh: '无法验证游戏存档',
              ),
              message: tr(
                context,
                ru: 'Сохранение повреждено. Чтобы проверить последние операции с монетами и восстановить доступ, обратитесь в поддержку.',
                zh: '存档已损坏。请联系客服核实最近的金币操作并恢复访问。',
              ),
            ),
          );
        }
        if (state.hasError) {
          return WarehouseOpening(
            notice: WarehouseNotice(
              title: tr(
                context,
                ru: 'Хранилище игры недоступно',
                zh: '无法访问游戏存储',
              ),
              message: tr(
                context,
                ru: 'Проверьте свободное место и доступ к хранилищу, затем попробуйте снова.',
                zh: '请检查可用空间和存储权限后重试。',
              ),
              onRetry: () => setState(() {
                _progress = _storage.restore();
              }),
            ),
          );
        }
        return _warehouse(context, state.requireData, snapshot);
      },
    );
  }

  Widget _warehouse(
    BuildContext context,
    GameProgress game,
    AsyncValue<WarehouseInventory?> snapshot,
  ) {
    // Keep watching the inventory while the player finishes. Leaving this
    // scoped subtree discards the drill even during a drag or a replay.
    if (_practising) {
      return _Warmup(
        haptics: game.hapticsEnabled,
        status: switch (snapshot) {
          AsyncValue(isLoading: true) => tr(
            context,
            ru: 'Учебная посылка',
            zh: '练习包裹',
          ),
          AsyncData(:final value) when value?.scope == widget.scope => tr(
            context,
            ru: 'Склад открыт',
            zh: '仓库已开放',
          ),
          _ => tr(context, ru: 'Склад не открылся', zh: '仓库未能打开'),
        },
        close: () => setState(() => _practising = false),
      );
    }
    game.serverRewards = true;
    void refresh() => ref.invalidate(warehouseTracksProvider);
    return snapshot.when(
      skipLoadingOnReload: false,
      skipLoadingOnRefresh: false,
      loading: () => WarehouseOpening(
        level: game.levelNumber,
        progress: game.levelProgress,
        onPractice: () {
          if (mounted &&
              ref.read(warehouseScopeProvider) == widget.scope &&
              ref.read(warehouseTracksProvider).isLoading) {
            setState(() => _practising = true);
          }
        },
      ),
      error: (error, _) =>
          WarehouseOpening(notice: _failure(context, error, refresh)),
      data: (data) {
        if (data == null || data.scope != widget.scope) {
          return WarehouseOpening(notice: _noCode(context));
        }
        final api = EarningsApi(ref.read(apiClientProvider), data.clientCodeId);
        game.wallet ??= WalletApi(
          ref.read(apiClientProvider),
          data.clientCodeId,
          onExchange: () {
            if (mounted && widget.scope == ref.read(warehouseScopeProvider)) {
              ref.invalidate(referralProvider);
            }
          },
          onGate: (open, version) {
            if (mounted) _gate.accept(open, version);
          },
        );
        final cabinet = CabinetWarehouse(
          gate: _gate.open,
          gatePanel: (visit) => GatePanel(
            gate: _gate,
            visit: visit,
            game: game,
            api: VisitsApi(ref.read(apiClientProvider), data.clientCodeId),
          ),
          loadEarnings: api.load,
          claim: api.claim,
          clientCodeId: data.clientCodeId,
          tracks: data.tracks,
          merch: MerchPanel(
            key: ValueKey(widget.scope),
            api: MerchApi(ref.read(apiClientProvider), data.clientCodeId),
            journal: GiftJournal(
              ref.read(sharedPreferencesProvider),
              widget.scope,
            ),
            clientCode:
                ref.read(activeClientCodeProvider) ??
                data.clientCodeId.toString(),
            isCurrent: () =>
                mounted && widget.scope == ref.read(warehouseScopeProvider),
          ),
          openVisits: (context, helped) => showWarehouseVisits(
            context,
            game: game,
            gate: _gate,
            helped: helped,
          ),
          freightAlbum: Theme(
            data: Theme.of(context),
            child: ClientFreightAlbum(gameScope: widget.scope),
          ),
          refresh: refresh,
          exit: () => Navigator.of(context).maybePop(),
        );
        return Theme(
          data: warehouseTheme(),
          child: ScaffoldMessenger(
            child: NavigatorPopHandler<Object?>(
              onPopWithResult: (result) =>
                  _navigator.currentState?.maybePop(result),
              child: Navigator(
                key: _navigator,
                onGenerateRoute: (_) => MaterialPageRoute<void>(
                  builder: (_) => WarehouseGame(
                    game: game,
                    images: modelPreview,
                    localError: false,
                    save: _storage.save,
                    cabinet: cabinet,
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// An isolated, fictional exercise. The client's journey, save callback,
/// wallet and server awards are deliberately unavailable to the board.
class _Warmup extends StatefulWidget {
  const _Warmup({
    required this.haptics,
    required this.status,
    required this.close,
  });

  final bool haptics;
  final String status;
  final VoidCallback close;

  @override
  State<_Warmup> createState() => _WarmupState();
}

class _WarmupState extends State<_Warmup> {
  late final _demo = GameProgress()..hapticsEnabled = widget.haptics;
  int _round = 0;

  @override
  Widget build(BuildContext context) => PopScope<Object?>(
    canPop: false,
    onPopInvokedWithResult: (popped, _) {
      if (!popped && mounted) widget.close();
    },
    child: Theme(
      data: warehouseTheme(),
      child: Scaffold(
        backgroundColor: warehouseInk,
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(6, 4, 12, 6),
                child: Row(
                  spacing: 8,
                  children: [
                    IconButton(
                      tooltip: tr(
                        context,
                        ru: 'Вернуться на склад',
                        zh: '返回仓库',
                      ),
                      icon: const Icon(
                        Icons.close_rounded,
                        color: Colors.white,
                      ),
                      onPressed: widget.close,
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            tr(context, ru: 'Разминка', zh: '热身练习'),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          Semantics(
                            liveRegion: true,
                            child: Text(
                              widget.status,
                              style: const TextStyle(
                                color: warehouseGold,
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: LessonBoard(
                  key: ValueKey(_round),
                  game: _demo,
                  step: Lesson.storage,
                  practice: true,
                  saveError: false,
                  replayIndex: _round,
                  replay: () => setState(() => _round++),
                  onPass: widget.close,
                  onAlbum: widget.close,
                  onClose: widget.close,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

Widget _noCode(BuildContext context) => WarehouseNotice(
  title: tr(context, ru: 'Код клиента не выбран', zh: '未选择客户编号'),
  message: tr(
    context,
    ru: 'Вернитесь в кабинет и выберите свой код.',
    zh: '请返回个人中心选择客户编号。',
  ),
);

Widget _failure(BuildContext context, Object error, VoidCallback retry) {
  final status = error is DioException ? error.response?.statusCode : null;
  if (status == 403) {
    return WarehouseNotice(
      title: tr(context, ru: 'Нет доступа к складу', zh: '无权查看仓库'),
      message: tr(
        context,
        ru: 'Выберите доступный код в кабинете.',
        zh: '请在个人中心选择有权访问的客户编号。',
      ),
    );
  }
  final info = ErrorUtils.getErrorInfo(error);
  if (status == 401) {
    return WarehouseNotice(
      title: info.getTitle(context),
      message: info.getMessage(context),
    );
  }
  final incomplete = error is FormatException;
  return WarehouseNotice(
    title: incomplete
        ? tr(context, ru: 'Не удалось загрузить весь склад', zh: '未能加载全部仓库数据')
        : info.getTitle(context),
    message: incomplete
        ? tr(context, ru: 'Обновите список посылок ещё раз.', zh: '请重新刷新包裹列表。')
        : info.getMessage(context),
    onRetry: retry,
  );
}
