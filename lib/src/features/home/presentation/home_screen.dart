import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/cache/stale_data_cache.dart';
import '../../../core/network/api_client.dart';
import '../../../core/services/app_appearance_provider.dart';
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
import '../../notifications/presentation/notifications_bell_button.dart';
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
import 'initial_appearance_picker.dart';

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
        if (snapshot.accepted && snapshot.acceptedAt != null) {
          setState(() => _termsRetryAvailable = false);
          await _showInitialAppearance(snapshot.identity);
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
        } else if (refresh == false) {
          await _showInitialAppearance(snapshot.identity);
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

  Future<void> _showInitialAppearance(TermsIdentity identity) async {
    if (!_canPresentTerms || !_isCurrentTermsAccount(ref, identity)) return;
    final notifier = ref.read(appAppearanceProvider.notifier);
    if (!notifier.hasPendingInitialSelection(identity.accountScope)) return;
    final appearance = ref.read(appAppearanceProvider);
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => Consumer(
        builder: (dialogContext, ref, _) {
          void closeIfAccountChanged() {
            if (_isCurrentTermsAccount(ref, identity)) return;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (dialogContext.mounted &&
                  ModalRoute.of(dialogContext)?.isCurrent == true &&
                  !_isCurrentTermsAccount(ref, identity)) {
                Navigator.of(dialogContext).pop();
              }
            });
          }

          ref.listen(
            authProvider.select((auth) => (auth.isLoggedIn, auth.clientId)),
            (_, _) => closeIfAccountChanged(),
          );
          ref.listen(clientAgentIdProvider, (_, _) => closeIfAccountChanged());
          return InitialAppearancePicker(
            initialStyle: appearance.style,
            initialThemeMode: appearance.themeMode,
            onConfirm: (style, mode) async {
              if (!_isCurrentTermsAccount(ref, identity)) return false;
              final saved = await notifier.save(
                style: style,
                themeMode: mode,
                completeInitialSelection: true,
              );
              if (saved &&
                  dialogContext.mounted &&
                  ModalRoute.of(dialogContext)?.isCurrent == true) {
                Navigator.of(dialogContext).pop();
              }
              return saved;
            },
          );
        },
      ),
    );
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
    ref.listen(activeClientCodeProvider, (previous, next) {
      if (next == null || next == previous) return;
      ref.invalidate(homeTracksCountProvider(next));
      ref.invalidate(homePendingTracksCountProvider(next));
      ref.invalidate(tracksDigestProvider(next));
      ref.invalidate(assembliesDigestProvider(next));
      ref.invalidate(invoicesDigestProvider(next));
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
    final updates = _buildHomeUpdates(
      clientCode: clientCode,
      tracks: tracksDigestAsync.value ?? const [],
      assemblies: assembliesDigestAsync.value ?? const [],
      invoices: invoicesDigestAsync.value ?? const [],
      photos: recentPhotosAsync.value ?? const [],
    );

    final rates = CargoHomeRates(
      rate: rate,
      onRetry: () => ref.invalidate(currentCnyRateProvider),
    );
    final canOpenSelfBuyout =
        selfBuyout?.available == true ||
        const {
          'rate_stale',
          'no_rate',
          'rate_invalid',
        }.contains(selfBuyout?.reason);
    final identity = CargoHomeIdentity(
      name: clientName,
      onProfile: () => context.push('/profile'),
    );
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
        : CargoHomeUpdates(
            updates: updates,
            onNotifications: () =>
                showClientNotifications(context, clientCode: clientCode),
          );
    final activity = [
      if (activityError != null) activityError,
      if (recentUpdates != null) recentUpdates,
    ];

    final trackActions = CargoHomeTrackActions(
      onAddTrack: () => showAddTracksDialog(context, ref),
      onCreateAssembly: hasWarehouseTracks
          ? () => openTracks('in_warehouse', selectForAssembly: true)
          : null,
    );
    final trackStages = CargoHomeStages(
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
      trackActions: trackActions,
    );
    final tracks = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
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
        trackStages,
      ],
    );
    final assemblies = <Widget>[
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
              assemblyCounts.values.any((count) => (count.value ?? 0) > 0)))
        CargoHomeStages(
          title: tr(context, ru: 'Сборки', zh: '集运包裹'),
          assembly: true,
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
                  HomeAssemblyStage.warehouse => 'homeAssemblyWarehouse',
                  HomeAssemblyStage.shipped => 'homeAssemblyTruck',
                  HomeAssemblyStage.arrived => 'homeAssemblyArrived',
                },
                count: assemblyCounts[stage]?.value,
                onTap: () => openTracks(stage.status, groups: true),
              ),
          ],
        ),
    ];
    final warehouseLabel = agent?.hasWarehouseContacts == true
        ? TrainingTarget(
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
          )
        : null;
    final wide = AppLayout.useSideNavigation(context);

    Widget section(List<Widget> children, {double spacing = 13}) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: spacing,
      children: children,
    );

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
            final grid = wide && available >= 700;
            final services = CargoHomeServices(
              onSelfBuyout: canOpenSelfBuyout
                  ? () => context.push('/self-buyout')
                  : null,
              onTariffs: () => context.push('/tariffs'),
              wideLayout: grid,
            );
            final catalog = CargoHomeCatalog(
              onOpen: () => context.push('/shop'),
              wideLayout: grid,
            );
            final compact = constraints.maxWidth <= 352;
            final sidePadding = grid
                ? (constraints.maxWidth - math.min(available, 834)) / 2
                : constraints.maxWidth > 680
                ? (constraints.maxWidth - 648) / 2
                : 16.0;
            final topInset = wide
                ? 15.0
                : AppLayout.topBarTotalHeight(context) - 4;
            final bottomInset = AppLayout.bottomBarObstruction(context);
            final fixedViewport = grid || (!wide && !design.bubble);
            final scrollView = ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: EdgeInsets.fromLTRB(
                grid ? sidePadding - gutter : sidePadding,
                fixedViewport ? 0 : topInset,
                grid ? sidePadding - gutter : sidePadding,
                (fixedViewport ? 0 : bottomInset) + (grid ? 22 : 12),
              ),
              children: [
                if (_termsRetryAvailable) _termsRetryCard(),
                identity,
                SizedBox(height: grid || !design.bubble ? 12 : 10),
                rates,
                SizedBox(height: grid ? 16 : 15),
                if (grid)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: columnGap,
                    children: [
                      Expanded(
                        child: section([
                          tracks,
                          if (assemblies.isNotEmpty) ...[
                            const SizedBox(height: 18),
                            section(assemblies, spacing: 8),
                          ],
                          if (warehouseLabel != null) ...[
                            const SizedBox(height: 16),
                            warehouseLabel,
                          ],
                        ], spacing: 0),
                      ),
                      Expanded(
                        child: section([services, catalog, ...activity]),
                      ),
                    ],
                  )
                else if (design.bubble) ...[
                  tracks,
                  SizedBox(height: compact ? 20 : 24),
                  section([
                    catalog,
                    ...assemblies,
                    services,
                    if (warehouseLabel != null) warehouseLabel,
                    ...activity,
                  ]),
                ] else ...[
                  tracks,
                  if (assemblies.isNotEmpty) ...[
                    const SizedBox(height: 18),
                    section(assemblies, spacing: 8),
                  ],
                  const SizedBox(height: 16),
                  catalog,
                  const SizedBox(height: 13),
                  services,
                  if (warehouseLabel != null) ...[
                    const SizedBox(height: 16),
                    warehouseLabel,
                  ],
                  if (activity.isNotEmpty) ...[
                    const SizedBox(height: 13),
                    section(activity),
                  ],
                ],
              ],
            );
            return fixedViewport
                ? Padding(
                    padding: EdgeInsets.only(
                      left: grid ? gutter : 0,
                      top: topInset,
                      right: grid ? gutter : 0,
                      bottom: grid
                          ? 10
                          : (bottomInset > 0 ? bottomInset + 8 : 0),
                    ),
                    child: scrollView,
                  )
                : scrollView;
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
          title: tr(context, ru: 'Данные сборки обновлены', zh: '集运包裹信息已更新'),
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

bool _isCurrentTermsAccount(WidgetRef ref, TermsIdentity identity) {
  final auth = ref.read(authProvider);
  return auth.isLoggedIn &&
      auth.clientId == identity.clientId &&
      ref.read(clientAgentIdProvider) == identity.agentId;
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
    if (_submitting) return;
    if (_versionChanged) {
      Navigator.of(context).pop(true);
      return;
    }
    if (!_isCurrentTermsAccount(ref, identity)) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await ref
          .read(appAppearanceProvider.notifier)
          .prepareInitialSelection(identity.accountScope);
      if (!mounted) return;
      if (!_isCurrentTermsAccount(ref, identity)) {
        Navigator.of(context).pop(true);
        return;
      }
      await ref.read(clientTermsServiceProvider).accept(widget.snapshot);
      if (!mounted) return;
      ref.invalidate(clientTermsSnapshotProvider);
      if (!_isCurrentTermsAccount(ref, identity)) {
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
          ru: 'Документы обновились. Загрузите и прочитайте актуальную версию.',
          zh: '文件已更新，请加载并阅读最新版本。',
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
          ru: 'Не удалось подтвердить принятие на сервере. Проверьте соединение и повторите.',
          zh: '无法确认服务器是否已保存您的同意，请检查网络后重试。',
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
                  tr(context, ru: 'Правила и оферта', zh: '服务规则与要约'),
                  style: design.text(24, FontWeight.w800, lineHeight: 28),
                ),
                const SizedBox(height: 6),
                Text(
                  tr(
                    context,
                    ru: 'Перед началом работы ознакомьтесь с офертой и правилами.',
                    zh: '开始使用前，请阅读服务要约与规则。',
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
                          ? 'Обновить документы'
                          : 'Принять',
                      zh: _submitting
                          ? '正在保存…'
                          : _versionChanged
                          ? '更新文件'
                          : '接受',
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  tr(
                    context,
                    ru: 'Нажимая «Принять», вы подтверждаете, что ознакомились и согласны с правилами оказания услуг и офертой.',
                    zh: '点击「接受」即表示您已阅读并同意服务规则与要约。',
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
