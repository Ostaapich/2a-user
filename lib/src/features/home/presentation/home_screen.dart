import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/branding/company_branding_provider.dart';
import '../../../core/cache/stale_data_cache.dart';
import '../../../core/network/api_client.dart';
import '../../../core/ui/app_refresh_indicator.dart';
import '../../../core/ui/app_layout.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/ui/empty_state.dart';
import '../../../core/utils/locale_text.dart';
import '../../assemblies/data/assemblies_provider.dart';
import '../../assemblies/domain/assembly_item.dart';
import '../../auth/data/auth_provider.dart';
import '../../rules/data/client_terms_provider.dart';
import '../../rules/domain/client_terms_snapshot.dart';
import '../../rules/presentation/terms_document_sheet.dart';
import '../../rules/domain/terms_identity.dart';
import '../../shell/application/shell_branch_provider.dart';
import '../../news/data/news_provider.dart';
import '../../clients/application/client_codes_controller.dart';
import '../../clients/presentation/client_switcher_sheet.dart';
import '../../../core/ui/blurred_modal_bottom_sheet.dart';
import '../../invoices/data/invoices_provider.dart';
import '../../invoices/domain/invoice_item.dart';
import '../../invoices/presentation/invoices_screen.dart';
import '../../photos/data/photos_provider.dart';
import '../../photos/domain/photo_item.dart';
import '../../photos/presentation/photo_viewer_screen.dart';
import '../../profile/data/profile_provider.dart';
import '../../referral/data/referral_provider.dart';
import '../../self_buyout/data/self_buyout_service.dart';
import '../../tracks/data/tracks_provider.dart';
import '../../training/presentation/training_target.dart';
import '../../tracks/domain/track_item.dart';
import '../../tracks/presentation/add_tracks_dialog.dart';
import '../../tracks/presentation/tracks_screen.dart';
import '../../tracks/presentation/widgets/track_sheet_surface.dart';
import '../data/current_cny_rate_provider.dart';
import '../data/home_counts_provider.dart';
import 'cargo_home_widgets.dart';
import 'home_agent_contacts_card.dart';
import 'home_payment_attention.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  // Флаг для показа диалога принятия правил
  bool _termsCheckRunning = false;
  bool _termsCheckScheduled = false;
  bool _termsCheckQueued = false;
  bool _termsRetryAvailable = false;

  @override
  void initState() {
    super.initState();
    _checkAndShowTermsDialog(refreshRules: true);
  }

  bool get _canPresentTerms {
    if (ref.read(activeShellBranchIndexProvider) != ShellBranchIndex.home) {
      return false;
    }
    var current = ModalRoute.of(context)?.isCurrent ?? true;
    context.visitAncestorElements((element) {
      if (element.widget is Navigator) {
        final outerRoute = ModalRoute.of(element);
        if (outerRoute != null && !outerRoute.isCurrent) current = false;
      }
      return current;
    });
    return current;
  }

  /// Rechecks when identity/agent become ready, when home becomes active, and
  /// on explicit retry/refresh. Never interrupt an already open customer form.
  void _checkAndShowTermsDialog({bool refreshRules = false}) {
    if (_termsCheckRunning) {
      _termsCheckQueued = true;
      return;
    }
    if (_termsCheckScheduled) return;
    _termsCheckScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      _termsCheckScheduled = false;
      if (!mounted || _termsCheckRunning) return;
      final auth = ref.read(authProvider);
      final agentId = ref.read(clientAgentIdProvider);
      if (!auth.isLoggedIn ||
          auth.isLoading ||
          auth.clientId == null ||
          agentId == null) {
        return;
      }
      if (ref.read(activeShellBranchIndexProvider) != ShellBranchIndex.home) {
        return;
      }
      if (!_canPresentTerms) {
        setState(() => _termsRetryAvailable = true);
        return;
      }
      _termsCheckRunning = true;
      try {
        if (refreshRules) ref.invalidate(clientTermsSnapshotProvider);
        final snapshot = await ref.read(clientTermsSnapshotProvider.future);
        if (!mounted) return;
        final current = ref.read(authProvider);
        if (!current.isLoggedIn ||
            current.clientId != auth.clientId ||
            ref.read(clientAgentIdProvider) != agentId) {
          return;
        }
        if (!snapshot.available || snapshot.rules.isEmpty) {
          setState(() => _termsRetryAvailable = true);
          return;
        }
        if (snapshot.clientId != auth.clientId || snapshot.agentId != agentId) {
          setState(() => _termsRetryAvailable = true);
          return;
        }
        if (snapshot.accepted) {
          setState(() => _termsRetryAvailable = false);
          return;
        }
        if (!_canPresentTerms) {
          setState(() => _termsRetryAvailable = true);
          return;
        }
        setState(() => _termsRetryAvailable = false);
        final refresh = await showDialog<bool>(
          context: context,
          barrierDismissible: false,
          builder: (_) => _TermsAcceptanceDialog(snapshot: snapshot),
        );
        if (!mounted) return;
        if (refresh == true) {
          ref.invalidate(clientTermsSnapshotProvider);
          _termsCheckQueued = true;
        }
      } catch (_) {
        if (mounted) setState(() => _termsRetryAvailable = true);
      } finally {
        _termsCheckRunning = false;
        if (mounted && _termsCheckQueued) {
          _termsCheckQueued = false;
          _checkAndShowTermsDialog();
        }
      }
    });
  }

  Widget _termsRetryCard() => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: CargoHomeSectionError(
      message: tr(
        context,
        ru: 'Не удалось проверить правила. Проверьте соединение и повторите.',
        zh: '未能核对服务规则。请检查网络后重试。',
      ),
      retryLabel: tr(context, ru: 'Повторить проверку правил', zh: '重新核对规则'),
      onRetry: () => _checkAndShowTermsDialog(refreshRules: true),
    ),
  );

  Widget _withTermsRetry(Widget child) => !_termsRetryAvailable
      ? child
      : Column(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(
                16,
                AppLayout.useSideNavigation(context)
                    ? 10
                    : AppLayout.topBarTotalHeight(context) - 4,
                16,
                0,
              ),
              child: _termsRetryCard(),
            ),
            Expanded(child: child),
          ],
        );

  void _openNoCodeSearch() {
    context.push('/search-nocode');
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(
      authProvider.select(
        (value) => (value.isLoggedIn, value.isLoading, value.clientId),
      ),
      (_, _) => _checkAndShowTermsDialog(),
    );
    ref.listen(clientAgentIdProvider, (_, _) => _checkAndShowTermsDialog());
    ref.listen(activeShellBranchIndexProvider, (_, next) {
      if (next == ShellBranchIndex.home) {
        _checkAndShowTermsDialog(refreshRules: true);
      }
    });
    final clientCode = ref.watch(activeClientCodeProvider);
    final authState = ref.watch(authProvider);
    final clientProfile = ref.watch(clientProfileProvider);
    // Используем имя из профиля (актуальное с сервера), иначе из кэша авторизации
    final clientName =
        clientProfile.asData?.value?.fullName ??
        authState.clientName ??
        tr(context, ru: 'Клиент', zh: '客户');
    final shouldLoadDashboardData =
        authState.isLoggedIn && !authState.isLoading;

    if (clientCode == null) {
      final codes = ref.watch(clientCodesControllerProvider);
      if (codes.isLoading) {
        return const Center(child: CircularProgressIndicator());
      }
      return _withTermsRetry(
        EmptyState(
          icon: codes.hasError
              ? Icons.sync_problem_rounded
              : Icons.badge_outlined,
          title: tr(
            context,
            ru: codes.hasError
                ? 'Не удалось загрузить коды клиента'
                : 'Выберите или добавьте код клиента',
            zh: codes.hasError ? '无法加载客户代码' : '选择或添加客户代码',
          ),
          message: tr(
            context,
            ru: codes.hasError
                ? 'Проверьте соединение и повторите загрузку.'
                : 'Код объединяет ваши посылки, фотоотчёты и счета.',
            zh: codes.hasError ? '请检查网络连接后重试。' : '客户代码关联您的包裹、照片和账单。',
          ),
          actionLabel: tr(
            context,
            ru: codes.hasError ? 'Повторить' : 'Открыть коды клиента',
            zh: codes.hasError ? '重试' : '打开客户代码',
          ),
          onAction: codes.hasError
              ? () => ref.invalidate(clientCodesControllerProvider)
              : () => showClientSwitcherSheet(context, useRootNavigator: true),
        ),
      );
    }

    final AsyncValue<List<TrackItem>> tracksDigestAsync =
        shouldLoadDashboardData
        ? ref.watch(tracksDigestProvider(clientCode))
        : const AsyncValue.loading();
    final AsyncValue<List<AssemblyItem>> assembliesDigestAsync =
        shouldLoadDashboardData
        ? ref.watch(assembliesDigestProvider(clientCode))
        : const AsyncValue.loading();
    final AsyncValue<List<InvoiceItem>> invoicesDigestAsync =
        shouldLoadDashboardData
        ? ref.watch(invoicesDigestProvider(clientCode))
        : const AsyncValue.loading();
    final AsyncValue<List<PhotoItem>> recentPhotosAsync =
        shouldLoadDashboardData
        ? ref.watch(photosRecentProvider((clientCode: clientCode, limit: 12)))
        : const AsyncValue.loading();

    final warehouse = homeTracksCountProvider(clientCode);
    final pending = homePendingTracksCountProvider(clientCode);
    final assemblyProviders = {
      for (final stage in HomeAssemblyStage.values)
        stage: homeAssemblyStageCountProvider((clientCode, stage)),
    };
    final countsLoading = const AsyncValue<int>.loading();
    final warehouseCount = shouldLoadDashboardData
        ? ref.watch(warehouse)
        : countsLoading;
    final pendingCount = shouldLoadDashboardData
        ? ref.watch(pending)
        : countsLoading;
    final assemblyCounts = {
      for (final entry in assemblyProviders.entries)
        entry.key: shouldLoadDashboardData
            ? ref.watch(entry.value)
            : countsLoading,
    };
    final invoicesCount = shouldLoadDashboardData
        ? ref.watch(invoicesCountProvider(clientCode))
        : countsLoading;
    final referral = shouldLoadDashboardData
        ? ref.watch(referralProvider)
        : const AsyncValue<ReferralData>.loading();
    final rate = shouldLoadDashboardData
        ? ref.watch(currentCnyRateProvider)
        : const AsyncValue<CurrentCnyRate?>.loading();
    final selfBuyout = shouldLoadDashboardData
        ? ref.watch(selfBuyoutAvailabilityProvider).value
        : null;
    final agent = clientProfile.value?.agent;
    final design = CargoDesign(context);
    final tracksHaveError = warehouseCount.hasError || pendingCount.hasError;
    final assembliesHaveError = assemblyCounts.values.any(
      (count) => count.hasError,
    );
    final showTracks =
        warehouseCount.isLoading ||
        pendingCount.isLoading ||
        (warehouseCount.value ?? 0) > 0 ||
        (pendingCount.value ?? 0) > 0;
    final showAssemblies = assemblyCounts.values.any(
      (count) => count.isLoading || (count.value ?? 0) > 0,
    );
    final failedUpdates = <VoidCallback>[
      if (tracksDigestAsync.hasError)
        () => ref.invalidate(tracksDigestProvider(clientCode)),
      if (assembliesDigestAsync.hasError)
        () => ref.invalidate(assembliesDigestProvider(clientCode)),
      if (invoicesDigestAsync.hasError)
        () => ref.invalidate(invoicesDigestProvider(clientCode)),
      if (recentPhotosAsync.hasError)
        () => ref.invalidate(
          photosRecentProvider((clientCode: clientCode, limit: 12)),
        ),
      if (invoicesCount.hasError)
        () => ref.invalidate(invoicesCountProvider(clientCode)),
    ];

    void openTracks(
      String status, {
      bool groups = false,
      bool selectForAssembly = false,
    }) => context.go(
      Uri(
        path: '/tracks',
        queryParameters: {
          'view': groups ? 'groups' : 'singles',
          'status': status,
        },
      ).toString(),
      extra: selectForAssembly
          ? 'assemblyPicker:${DateTime.now().microsecondsSinceEpoch}'
          : DateTime.now().microsecondsSinceEpoch,
    );

    var refreshSucceeded = true;
    Future<void> onRefresh() async {
      _checkAndShowTermsDialog(refreshRules: true);
      ref.read(staleDataNoticeProvider.notifier).clear();
      refreshSucceeded = true;
      final providers = <FutureProvider<Object?>>[
        clientProfileProvider,
        tracksDigestProvider(clientCode),
        assembliesDigestProvider(clientCode),
        invoicesDigestProvider(clientCode),
        photosRecentProvider((clientCode: clientCode, limit: 12)),
        warehouse,
        pending,
        ...assemblyProviders.values,
        invoicesCountProvider(clientCode),
        referralProvider,
        currentCnyRateProvider,
        selfBuyoutAvailabilityProvider,
      ];
      await Future.wait(
        providers.map((provider) async {
          try {
            ref.invalidate(provider);
            await ref.read(provider.future);
          } catch (_) {
            refreshSucceeded = false;
            // Each section keeps its own loading/error state.
          }
        }),
      );
    }

    final hasWarehouseTracks = (warehouseCount.value ?? 0) > 0;
    final bonus = referral.value?.referralKgBalance;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final bonusLabel = bonus == null
        ? '—'
        : tr(
            context,
            ru: '${NumberFormat.decimalPattern(locale).format(bonus)} кг',
            zh: '${NumberFormat.decimalPattern(locale).format(bonus)} 公斤',
          );
    final updates = _buildHomeUpdates(
      clientCode: clientCode,
      tracks: tracksDigestAsync.value ?? const [],
      assemblies: assembliesDigestAsync.value ?? const [],
      invoices: invoicesDigestAsync.value ?? const [],
      photos: recentPhotosAsync.value ?? const [],
    );

    final addTrack = CargoHomeAction(
      title: tr(context, ru: 'Добавить трек-номер', zh: '添加运单号'),
      subtitle: tr(
        context,
        ru: 'Номер отправления из заказа у продавца',
        zh: '填写卖家订单中的运单号',
      ),
      icon: 'add',
      fill: design.muted,
      onTap: () => showAddTracksDialog(context, ref),
    );
    final noCodeSearch = CargoHomeAction(
      title: tr(context, ru: 'Товары без кода', zh: '无客户代码的货物'),
      subtitle: tr(
        context,
        ru: 'Поиск по трек-номеру и сверка по фото',
        zh: '按运单号搜索并核对照片',
      ),
      icon: 'nocode',
      height: 59,
      plainIcon: true,
      onTap: _openNoCodeSearch,
    );
    final rates = CargoHomeRates(
      rate: rate,
      onRetry: () => ref.invalidate(currentCnyRateProvider),
      onTariffs: () => context.push('/tariffs'),
      onSelfBuyout:
          selfBuyout?.available == true ||
              const {
                'rate_stale',
                'no_rate',
                'rate_invalid',
              }.contains(selfBuyout?.reason)
          ? () => context.push('/self-buyout')
          : null,
    );
    final payableCount = invoicesCount.value ?? 0;
    final payment = payableCount > 0
        ? HomePaymentAttentionCard(clientCode: clientCode, count: payableCount)
        : null;
    final contacts = agent?.hasCompanyContacts == true
        ? HomeAgentContactsCard(agent: agent!)
        : null;
    final activityError = failedUpdates.isEmpty
        ? null
        : CargoHomeSectionError(
            message: tr(
              context,
              ru: 'Часть данных не удалось загрузить',
              zh: '部分数据加载失败',
            ),
            onRetry: () {
              for (final retry in failedUpdates) {
                retry();
              }
            },
          );
    final recentUpdates = updates.isEmpty
        ? null
        : CargoHomeUpdates(updates: updates);
    final activity = [
      if (activityError != null) activityError,
      if (recentUpdates != null) recentUpdates,
    ];
    final noParcels =
        !showTracks &&
        !showAssemblies &&
        !tracksHaveError &&
        !assembliesHaveError;
    final wide = AppLayout.useSideNavigation(context);

    return ColoredBox(
      color: design.background,
      child: AppRefreshIndicator(
        onRefresh: onRefresh,
        isRefreshSuccessful: () => refreshSucceeded,
        child: LayoutBuilder(
          builder: (context, constraints) {
            const columnGap = 18.0;
            final gutter = AppLayout.useExpandedSideNavigation(context)
                ? 28.0
                : 22.0;
            final available = constraints.maxWidth - 2 * gutter;
            final columnCount = !wide || available < 700
                ? 1
                : available >= 1120 && recentUpdates != null
                ? 3
                : 2;
            final grid = columnCount > 1;
            final maxGridWidth =
                408 * columnCount + columnGap * (columnCount - 1);
            final sidePadding = grid
                ? (constraints.maxWidth - math.min(available, maxGridWidth)) / 2
                : constraints.maxWidth > 680
                ? (constraints.maxWidth - 648) / 2
                : 16.0;
            final primary = <Widget>[
              CargoHomeIdentity(
                keepBonusOnOneLine: grid,
                name: clientName,
                bonus: bonusLabel,
                onProfile: () => context.push('/profile'),
                onBonus: () => context.push('/referral'),
              ),
              if (tracksHaveError || showTracks) const SizedBox(height: 14),
              if (tracksHaveError)
                CargoHomeSectionError(
                  key: const ValueKey('dashboard-load-error'),
                  message: tr(
                    context,
                    ru: 'Не удалось загрузить трек-номера',
                    zh: '无法加载运单号',
                  ),
                  onRetry: () {
                    if (warehouseCount.hasError) ref.invalidate(warehouse);
                    if (pendingCount.hasError) ref.invalidate(pending);
                  },
                ),
              if (showTracks &&
                  (!tracksHaveError ||
                      hasWarehouseTracks ||
                      (pendingCount.value ?? 0) > 0))
                TrainingTarget(
                  id: 'home.tracks',
                  child: CargoHomeStages(
                    title: tr(context, ru: 'Трек-номера', zh: '运单号'),
                    stages: [
                      (
                        title: tr(context, ru: 'В ожидании', zh: '待入库'),
                        icon: 'truck',
                        count: pendingCount.value,
                        onTap: () => openTracks('pending'),
                      ),
                      (
                        title: tr(context, ru: 'На складе', zh: '已入库'),
                        icon: 'warehouse',
                        count: warehouseCount.value,
                        onTap: () => openTracks('in_warehouse'),
                      ),
                    ],
                  ),
                ),
              if (hasWarehouseTracks) ...[
                const SizedBox(height: 7),
                FilledButton(
                  style: design.filled().copyWith(
                    padding: const WidgetStatePropertyAll(
                      EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    ),
                    textStyle: WidgetStatePropertyAll(
                      design.text(16, FontWeight.w800, lineHeight: 20),
                    ),
                  ),
                  onPressed: () =>
                      openTracks('in_warehouse', selectForAssembly: true),
                  child: Row(
                    children: [
                      CargoIcon('assemble', color: design.onAccent, width: 16),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          tr(
                            context,
                            ru: 'Выбрать посылки для сборки',
                            zh: '选择要合箱的包裹',
                          ),
                        ),
                      ),
                      CargoIcon(
                        'assemblyActionArrow',
                        width: 14,
                        color: design.onAccent,
                      ),
                    ],
                  ),
                ),
              ],
              if (assembliesHaveError || showAssemblies)
                const SizedBox(height: 12),
              if (assembliesHaveError)
                CargoHomeSectionError(
                  message: tr(
                    context,
                    ru: 'Не удалось загрузить сборки',
                    zh: '无法加载集运包裹',
                  ),
                  onRetry: () {
                    for (final entry in assemblyProviders.entries) {
                      if (assemblyCounts[entry.key]!.hasError) {
                        ref.invalidate(entry.value);
                      }
                    }
                  },
                ),
              if (showAssemblies &&
                  (!assembliesHaveError ||
                      assemblyCounts.values.any(
                        (count) => (count.value ?? 0) > 0,
                      )))
                CargoHomeStages(
                  title: tr(context, ru: 'Сборки', zh: '集运包裹'),
                  container: true,
                  stages: [
                    for (final stage in HomeAssemblyStage.values)
                      (
                        title: switch (stage) {
                          HomeAssemblyStage.warehouse => tr(
                            context,
                            ru: 'На складе',
                            zh: '在仓库',
                          ),
                          HomeAssemblyStage.shipped => tr(
                            context,
                            ru: 'Отправлены',
                            zh: '已发货',
                          ),
                          HomeAssemblyStage.arrived => tr(
                            context,
                            ru: 'Прибыли',
                            zh: '已到达',
                          ),
                        },
                        icon: switch (stage) {
                          HomeAssemblyStage.warehouse => 'warehouse',
                          HomeAssemblyStage.shipped => 'truck',
                          HomeAssemblyStage.arrived => 'arrived',
                        },
                        count: assemblyCounts[stage]?.value,
                        onTap: () => openTracks(stage.status, groups: true),
                      ),
                  ],
                ),
              if (agent?.hasWarehouseContacts == true) ...[
                SizedBox(
                  height:
                      showTracks ||
                          showAssemblies ||
                          tracksHaveError ||
                          assembliesHaveError
                      ? 12
                      : 5,
                ),
                TrainingTarget(
                  id: 'warehouse.address',
                  child: CargoWarehouseLabel(
                    agent: agent!,
                    clientCode: clientCode,
                    highlightCopy:
                        !showTracks &&
                        !showAssemblies &&
                        !tracksHaveError &&
                        !assembliesHaveError,
                  ),
                ),
              ],
            ];
            final secondary = <Widget>[
              if (payment != null) payment,
              if (noParcels) addTrack,
              rates,
              if (!noParcels) ...[addTrack, noCodeSearch],
              if (contacts != null) contacts,
              if (noParcels) noCodeSearch,
              if (columnCount == 2) ...activity,
            ];
            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: EdgeInsets.fromLTRB(
                sidePadding,
                wide ? 15 : AppLayout.topBarTotalHeight(context) - 4,
                sidePadding,
                AppLayout.bottomBarObstruction(context) + (grid ? 22 : 12),
              ),
              children: [
                if (_termsRetryAvailable) _termsRetryCard(),
                if (grid)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: columnGap,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: primary,
                        ),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          spacing: 13,
                          children: secondary,
                        ),
                      ),
                      if (columnCount == 3)
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            spacing: 13,
                            children: activity,
                          ),
                        ),
                    ],
                  )
                else ...[
                  ...primary,
                  const SizedBox(height: 13),
                  addTrack,
                  if (payment != null) ...[const SizedBox(height: 8), payment],
                  SizedBox(height: payment == null ? 11 : 13),
                  rates,
                  if (contacts != null) ...[
                    const SizedBox(height: 18),
                    contacts,
                  ],
                  const SizedBox(height: 12),
                  noCodeSearch,
                  if (activityError != null) ...[
                    const SizedBox(height: 12),
                    activityError,
                  ],
                  if (recentUpdates != null) ...[
                    const SizedBox(height: 18),
                    recentUpdates,
                  ],
                ],
              ],
            );
          },
        ),
      ),
    );
  }

  List<CargoHomeUpdate> _buildHomeUpdates({
    required String clientCode,
    required List<TrackItem> tracks,
    required List<AssemblyItem> assemblies,
    required List<InvoiceItem> invoices,
    required List<PhotoItem> photos,
  }) {
    final locale = Localizations.localeOf(context).toLanguageTag();
    final entries = [
      for (final item in tracks)
        CargoHomeUpdate(
          icon: 'warehouse',
          title: item.statusCode == 'in_warehouse'
              ? tr(context, ru: 'Трек принят на склад', zh: '包裹已入库')
              : tr(context, ru: 'Статус трека обновлён', zh: '运单状态已更新'),
          detail: item.code,
          date: item.updatedAt,
          buildTrigger: (row) => TracksScreen.embedded(
            tracks: [item],
            detailTriggerBuilder: row,
            onEmbeddedChanged: () =>
                ref.invalidate(tracksDigestProvider(clientCode)),
          ),
        ),
      for (final item in assemblies)
        CargoHomeUpdate(
          icon: 'assemble',
          title: item.statusCode == 'shipped'
              ? tr(context, ru: 'Сборка передана перевозчику', zh: '集运包裹已交给承运商')
              : tr(context, ru: 'Статус сборки обновлён', zh: '集运包裹状态已更新'),
          detail: item.number,
          date: item.updatedAt,
          buildTrigger: (row) => _AssemblyUpdateAction(
            clientCode: clientCode,
            assembly: item,
            buildRow: row,
          ),
        ),
      for (final photo in photos)
        CargoHomeUpdate(
          icon: 'photo',
          title: tr(context, ru: 'Фотоотчёт готов', zh: '照片报告已完成'),
          detail: photo.trackingNumber ?? photo.assemblyNumber ?? '',
          date: photo.date,
          buildTrigger: (row) => row(
            () => Navigator.of(context, rootNavigator: true).push(
              MaterialPageRoute<void>(
                fullscreenDialog: true,
                builder: (_) => PhotoViewerScreen(item: photo),
              ),
            ),
          ),
        ),
      for (final invoice in invoices)
        if (invoice.createdAt != null)
          CargoHomeUpdate(
            icon: 'tariffs',
            title: tr(context, ru: 'Выставлен счёт', zh: '账单已开具'),
            detail:
                '${invoice.invoiceNumber} · ${NumberFormat.currency(locale: locale, symbol: '\$').format(invoice.totalCostUsd)}',
            date: invoice.createdAt!,
            buildTrigger: (row) => ClientInvoiceTile(
              item: invoice,
              clientCode: clientCode,
              detailTriggerBuilder: row,
            ),
          ),
    ];
    entries.sort((a, b) => b.date.compareTo(a.date));
    return entries.take(10).toList(growable: false);
  }
}

final _homeAssemblyDetailProvider = FutureProvider.autoDispose
    .family<TrackAssembly, int>((ref, id) async {
      ref.watch(
        authProvider.select((auth) => (auth.clientId, auth.userDomain)),
      );
      final response = await ref.read(apiClientProvider).get('/assemblies/$id');
      final data = response.data as Map<String, dynamic>;
      return TrackAssembly.fromJson({
        ...data,
        'trackCount':
            data['trackCount'] ?? (data['tracks'] as List<dynamic>?)?.length,
      });
    });

class _AssemblyUpdateAction extends ConsumerWidget {
  const _AssemblyUpdateAction({
    required this.clientCode,
    required this.assembly,
    required this.buildRow,
  });

  final String clientCode;
  final AssemblyItem assembly;
  final Widget Function(VoidCallback) buildRow;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = tracksListProvider(
      TracksListParams(
        clientCode: clientCode,
        assemblyId: assembly.id.toString(),
        take: 200,
      ),
    );
    List<TrackItem>? tracksForAssembly(AsyncValue<List<TrackItem>> result) {
      final tracks = result.value;
      return tracks?.firstOrNull?.assembly?.id == assembly.id ? tracks : null;
    }

    Widget buildDetailsTrigger(
      List<TrackItem> tracks,
      Widget Function(VoidCallback) trigger, {
      TrackAssembly? detail,
    }) => TracksScreen.embedded(
      tracks: tracks,
      asAssembly: true,
      assembly: detail,
      detailTriggerBuilder: trigger,
      onEmbeddedChanged: () {
        if (!context.mounted) return;
        ref.invalidate(provider);
        ref.invalidate(_homeAssemblyDetailProvider(assembly.id));
        ref.invalidate(assembliesDigestProvider(clientCode));
      },
    );

    final tracks = tracksForAssembly(ref.watch(provider));
    if (tracks != null) return buildDetailsTrigger(tracks, buildRow);

    return buildRow(
      () => showBlurredModalBottomSheet<void>(
        context: context,
        useRootNavigator: true,
        isScrollControlled: true,
        builder: (_) => Consumer(
          builder: (context, ref, _) {
            final result = ref.watch(provider);
            final tracks = tracksForAssembly(result);
            final detailProvider = _homeAssemblyDetailProvider(assembly.id);
            final details = tracks == null && !result.isLoading
                ? ref.watch(detailProvider)
                : null;
            final detail = details?.asData?.value;
            return TrackSheetSurface(
              icon: Icons.inventory_2_outlined,
              title: assembly.number,
              subtitle: assembly.status,
              child: tracks != null || detail != null
                  ? buildDetailsTrigger(
                      tracks ?? const [],
                      (openDetails) => FilledButton(
                        onPressed: openDetails,
                        child: Text(
                          tr(context, ru: 'Открыть подробности', zh: '查看详情'),
                        ),
                      ),
                      detail: detail,
                    )
                  : result.isLoading || details?.isLoading == true
                  ? const Center(child: CircularProgressIndicator())
                  : CargoHomeSectionError(
                      message: tr(
                        context,
                        ru: 'Не удалось загрузить подробности сборки',
                        zh: '无法加载集运包裹详情',
                      ),
                      onRetry: () {
                        ref.invalidate(provider);
                        ref.invalidate(detailProvider);
                      },
                    ),
            );
          },
        ),
      ),
    );
  }
}

class _TermsAcceptanceDialog extends ConsumerStatefulWidget {
  const _TermsAcceptanceDialog({required this.snapshot});
  final ClientTermsSnapshot snapshot;
  @override
  ConsumerState<_TermsAcceptanceDialog> createState() =>
      _TermsAcceptanceDialogState();
}

class _TermsAcceptanceDialogState
    extends ConsumerState<_TermsAcceptanceDialog> {
  bool _submitting = false;
  bool _versionChanged = false;
  String? _error;
  TermsIdentity get identity => widget.snapshot.identity;
  Future<void> _accept() async {
    if (_versionChanged) {
      Navigator.of(context).pop(true);
      return;
    }
    final auth = ref.read(authProvider);
    if (auth.clientId != identity.clientId ||
        ref.read(clientAgentIdProvider) != identity.agentId) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await ref.read(clientTermsServiceProvider).accept(widget.snapshot);
      if (!mounted) return;
      final current = ref.read(authProvider);
      ref.invalidate(clientTermsSnapshotProvider);
      if (current.clientId != identity.clientId ||
          ref.read(clientAgentIdProvider) != identity.agentId) {
        Navigator.of(context).pop(true);
        return;
      }
      Navigator.of(context).pop(false);
    } on TermsVersionChanged {
      if (!mounted) return;
      setState(() {
        _versionChanged = true;
        _error = tr(
          context,
          ru: 'Правила обновились. Загрузите и прочитайте актуальную версию.',
          zh: '规则已更新，请加载并阅读最新版本。',
        );
      });
    } on TermsAccountChanged {
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } catch (_) {
      if (!mounted) return;
      setState(
        () => _error = tr(
          context,
          ru: 'Не удалось сохранить принятие правил на сервере. Проверьте соединение и повторите.',
          zh: '无法将规则确认保存到服务器，请检查网络后重试。',
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final companyName = ref.watch(companyNameProvider);
    final design = CargoDesign(context);
    return PopScope(
      canPop: false,
      child: Dialog(
        backgroundColor: design.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: design.border),
        ),
        insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 392),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: design.inset,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Center(
                      child: CargoIcon(
                        'termsDocument',
                        width: 14.6,
                        color: design.ink,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  tr(context, ru: 'Правила оказания услуг', zh: '服务规则'),
                  style: design.text(24, FontWeight.w800, lineHeight: 28),
                ),
                const SizedBox(height: 6),
                Text(
                  tr(
                    context,
                    ru: 'Перед началом работы ознакомьтесь с правилами $companyName.',
                    zh: '请先阅读 $companyName 的服务规则。',
                  ),
                  style: design.text(
                    14.5,
                    FontWeight.w500,
                    color: design.secondary,
                    lineHeight: 20,
                  ),
                ),
                const SizedBox(height: 16),
                OutlinedButton(
                  style: design
                      .outline(radius: 12, height: 46)
                      .copyWith(
                        textStyle: WidgetStatePropertyAll(
                          design.text(15, FontWeight.w700, lineHeight: 20),
                        ),
                      ),
                  onPressed: _submitting
                      ? null
                      : () => showBlurredModalBottomSheet<void>(
                          context: context,
                          useRootNavigator: true,
                          isScrollControlled: true,
                          builder: (_) =>
                              TermsDocumentSheet(snapshot: widget.snapshot),
                        ),
                  child: Text(tr(context, ru: 'Открыть правила', zh: '打开规则')),
                ),
                const SizedBox(height: 8),
                if (_error != null) ...[
                  Text(
                    _error!,
                    style: design.text(
                      13,
                      FontWeight.w600,
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                FilledButton(
                  style: design
                      .filled(height: 50)
                      .copyWith(
                        textStyle: WidgetStatePropertyAll(
                          design.text(15, FontWeight.w700, lineHeight: 20),
                        ),
                      ),
                  onPressed: _submitting ? null : _accept,
                  child: Text(
                    tr(
                      context,
                      ru: _submitting
                          ? 'Сохраняем…'
                          : _versionChanged
                          ? 'Обновить правила'
                          : 'Принять правила',
                      zh: _submitting
                          ? '正在保存…'
                          : _versionChanged
                          ? '更新规则'
                          : '接受规则',
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  tr(
                    context,
                    ru: 'Нажимая «Принять правила», вы подтверждаете, что ознакомились с правилами оказания услуг и обязуетесь их соблюдать.',
                    zh: '点击「接受规则」即表示您已阅读并同意遵守服务规则。',
                  ),
                  style: design.text(
                    12,
                    FontWeight.w400,
                    color: design.secondary,
                    lineHeight: 16,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
