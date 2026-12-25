import '../../../app/theme/web_cjk_font.dart';
import '../../../core/ui/app_skeleton.dart';
import '../../../core/ui/app_refresh_indicator.dart';
import '../../../core/ui/app_search_field.dart';
import '../../../core/utils/locale_text.dart';
import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../training/presentation/training_target.dart';
import '../../../core/ui/app_colors.dart';
import '../../../core/ui/unsaved_changes_guard.dart';
import '../../../core/ui/app_layout.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/utils/error_utils.dart';
import '../../clients/application/client_codes_controller.dart';
import '../../help/presentation/help_ui.dart';
import '../../profile/data/profile_provider.dart';
import '../../profile/presentation/cargo_profile_ui.dart';
import '../../purchase_blanks/presentation/procurement_ui.dart';
import '../../../core/ui/scroll_to_top_button.dart';
import '../data/sp_organizer_provider.dart';
import '../data/sp_v2_models.dart';
import '../data/sp_v2_provider.dart';
import '../data/sp_workflow_repository.dart';
import 'sp_finance_date_range_sheet.dart';
import 'sp_finance_ui.dart';
import 'sp_organizer_navigation.dart';
import 'sp_organizer_purchase_kind.dart';
import 'sp_procurement_widgets.dart';
import 'sp_status_text.dart';
import 'sp_v2_help_sheet.dart';
import 'sp_workflow_track_lookup.dart';
import 'sp_workflow_ui.dart';

class SpV2PurchasesScreen extends ConsumerStatefulWidget {
  final bool embedded;

  const SpV2PurchasesScreen({super.key, this.embedded = false});

  @override
  ConsumerState<SpV2PurchasesScreen> createState() =>
      _SpV2PurchasesScreenState();
}

class _SpV2PurchasesScreenState extends ConsumerState<SpV2PurchasesScreen> {
  final _scrollController = ScrollController();
  final _searchController = TextEditingController();
  Timer? _searchDebounce;
  bool _createSheetPending = false;
  bool _loadScheduled = true;

  @override
  void initState() {
    super.initState();
    _searchController.text = ref.read(spV2PurchasesControllerProvider).query;
    _scrollController.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() => _loadScheduled = false);
      final controller = ref.read(spV2PurchasesControllerProvider.notifier);
      final current = ref.read(spV2PurchasesControllerProvider).directoryQuery;
      if (current.stageGroup == null) {
        controller.updateDirectoryQuery(
          current.copyWith(stageGroup: 'current'),
        );
      } else {
        controller.load();
      }
    });
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(spV2PurchasesControllerProvider);
    final organizerCapabilities = ref
        .watch(spOrganizerCapabilitiesProvider)
        .asData
        ?.value;
    final topPad = widget.embedded
        ? 13.0
        : cargoProfilePagePadding(context).top;
    final bottomPad = AppLayout.bottomScrollPadding(context);
    final query = state.directoryQuery;
    final archived = query.scope == 'archived';

    return Stack(
      children: [
        AppRefreshIndicator(
          onRefresh: () =>
              ref.read(spV2PurchasesControllerProvider.notifier).load(),
          child: ListView(
            controller: _scrollController,
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(16, topPad, 16, bottomPad + 20),
            children: [
              if (!widget.embedded) ...[
                SpPageHeader(
                  title: tr(context, ru: 'Совместные покупки', zh: '共同采购'),
                  trailing: SpV2HelpButton(
                    onTap: () => showSpV2HelpSheet(context),
                  ),
                ),
                const SizedBox(height: 12),
              ],
              if (!widget.embedded) ...[
                if (organizerCapabilities?.hasOrganizerTools == true) ...[
                  const SizedBox(height: 12),
                  SpOrganizerNavigation(
                    capabilities: organizerCapabilities!,
                    selected: SpOrganizerSection.purchases,
                  ),
                ],
                const SizedBox(height: 14),
              ],
              _SearchCreateBar(
                controller: _searchController,
                isLoading: state.isLoading,
                filterCount: state.directoryQuery.activeFilterCount,
                onChanged: _onSearchChanged,
                onFilter: () => _showDirectoryFilters(
                  showKinds: organizerCapabilities?.purchaseKinds == true,
                ),
                showFilters: !widget.embedded,
              ),
              const SizedBox(height: 13),
              Row(
                spacing: 8,
                children: [
                  Expanded(
                    child: SpWorkflowButton(
                      tr(context, ru: 'Создать СП', zh: '创建采购'),
                      key: const Key('sp-create-purchase'),
                      icon: 'sp22Plus',
                      onPressed: state.isLoading
                          ? null
                          : _showCreatePurchaseSheet,
                    ),
                  ),
                  Expanded(
                    child: Tooltip(
                      message: tr(
                        context,
                        ru: 'Узнать по этикетке, чей это товар',
                        zh: '扫描标签，查询商品归属',
                      ),
                      child: SpWorkflowButton(
                        tr(context, ru: 'Сканировать трек', zh: '扫描运单'),
                        key: const Key('sp-scan-track'),
                        icon: 'sp22Scanner',
                        outline: true,
                        onPressed: _findTrack,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 13),
              SpWorkflowSegments(
                options: [
                  ('current', tr(context, ru: 'Активные', zh: '进行中')),
                  ('completed', tr(context, ru: 'Завершённые', zh: '已完成')),
                  ('archived', tr(context, ru: 'Архив', zh: '归档')),
                ],
                selected: archived ? 'archived' : query.stageGroup ?? 'current',
                onSelected: (group) => ref
                    .read(spV2PurchasesControllerProvider.notifier)
                    .updateDirectoryQuery(
                      query.copyWith(
                        stageGroup: group,
                        scope: group == 'archived'
                            ? 'archived'
                            : archived
                            ? 'active'
                            : query.scope,
                        status: null,
                      ),
                    ),
              ),
              const SizedBox(height: 13),
              if (state.error != null && state.purchases.isNotEmpty) ...[
                _DirectoryInlineError(
                  message: state.error!,
                  onRetry: () =>
                      ref.read(spV2PurchasesControllerProvider.notifier).load(),
                ),
                const SizedBox(height: 12),
              ],
              if (state.error != null && state.purchases.isEmpty)
                HelpStateCard(
                  title: tr(
                    context,
                    ru: 'Не удалось загрузить покупки',
                    zh: '无法加载采购',
                  ),
                  message: ErrorUtils.getErrorInfo(
                    state.error!,
                  ).getMessage(context),
                  onRetry: () =>
                      ref.read(spV2PurchasesControllerProvider.notifier).load(),
                )
              else if ((_loadScheduled || state.isLoading) &&
                  state.purchases.isEmpty)
                AppSkeleton(
                  label: tr(context, ru: 'Загружаем закупки', zh: '正在加载采购'),
                )
              else if (state.purchases.isEmpty)
                CargoProfileCard(
                  children: [
                    SpWorkflowRow(
                      icon: 'helpBox',
                      title: archived
                          ? tr(
                              context,
                              ru: 'В архиве пока нет покупок',
                              zh: '暂无已归档采购',
                            )
                          : query.stageGroup == 'completed'
                          ? tr(
                              context,
                              ru: 'Завершённых СП пока нет',
                              zh: '没有已完成的采购',
                            )
                          : state.summary.hasPurchases
                          ? tr(context, ru: 'Покупки не найдены', zh: '没有找到采购')
                          : tr(context, ru: 'Покупок пока нет', zh: '暂无采购'),
                      subtitle:
                          archived ||
                              state.summary.hasPurchases ||
                              query.stageGroup == 'completed'
                          ? null
                          : tr(
                              context,
                              ru: 'Создайте СП и внесите заказы, которые собрали в переписке.',
                              zh: '创建采购并录入您在会话中收集的订单。',
                            ),
                    ),
                  ],
                )
              else
                _PurchaseDirectoryGrid(
                  state: state,
                  showKind: organizerCapabilities?.purchaseKinds == true,
                  onLoadMore: () => ref
                      .read(spV2PurchasesControllerProvider.notifier)
                      .loadMore(),
                ),
            ],
          ),
        ),
        ScrollToTopButton(controller: _scrollController),
      ],
    );
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    if (position.extentAfter > 420) return;
    ref.read(spV2PurchasesControllerProvider.notifier).loadMore();
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 350), () {
      ref.read(spV2PurchasesControllerProvider.notifier).search(value);
    });
  }

  Future<void> _showDirectoryFilters({required bool showKinds}) async {
    final state = ref.read(spV2PurchasesControllerProvider);
    final updated = await showSpFinanceModalSheet<SpV2PurchaseDirectoryQuery>(
      context: context,
      builder: (context) => _PurchaseDirectoryFilterSheet(
        initial: state.directoryQuery,
        statusOptions: state.statusOptions,
        showKinds: showKinds,
      ),
    );
    if (!mounted || updated == null) return;
    await ref
        .read(spV2PurchasesControllerProvider.notifier)
        .updateDirectoryQuery(updated);
    if (!mounted) return;
  }

  Future<void> _findTrack() => showSpWorkflowTrackLookup(
    context,
    ref.read(spWorkflowRepositoryProvider),
  );

  Future<void> _showCreatePurchaseSheet() async {
    if (_createSheetPending) return;
    _createSheetPending = true;
    try {
      final created = await showSpFinanceModalSheet<SpV2Purchase>(
        context: context,
        builder: (context) => const _CreatePurchaseSheet(),
      );
      if (!mounted || created == null) return;
      context.push('/sp-finance/purchases/${created.id}');
    } finally {
      _createSheetPending = false;
    }
  }
}

class _SearchCreateBar extends StatelessWidget {
  final TextEditingController controller;
  final bool isLoading;
  final int filterCount;
  final ValueChanged<String> onChanged;
  final VoidCallback onFilter;
  final bool showFilters;

  const _SearchCreateBar({
    required this.controller,
    required this.isLoading,
    required this.filterCount,
    required this.onChanged,
    required this.onFilter,
    required this.showFilters,
  });

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final filterLabel = tr(context, ru: 'Фильтры', zh: '筛选');
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: Row(
        spacing: 8,
        children: [
          Expanded(
            child: AppSearchField(
              controller: controller,
              onChanged: onChanged,
              cargo: true,
              height: 48,
              radius: 12,
              cargoIcon: 'sp22Search',
              prefixWidth: 36,
              textInputAction: TextInputAction.search,
              hintText: tr(context, ru: 'Найти СП или трек', zh: '查找采购或运单'),
            ),
          ),
          if (showFilters)
            SpFinanceHeaderActionButton(
              buttonKey: const Key('sp-purchase-filter-button'),
              onTap: onFilter,
              tooltip: filterCount == 0
                  ? filterLabel
                  : '$filterLabel · $filterCount',
              child: Badge.count(
                count: filterCount,
                isLabelVisible: filterCount > 0,
                backgroundColor: design.accent,
                textColor: design.onAccent,
                child: CargoIcon(
                  'procurementFilter',
                  width: 20,
                  height: 20,
                  color: design.ink,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _DirectoryInlineError extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _DirectoryInlineError({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF7ED),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFFED7AA)),
      ),
      child: Row(
        children: [
          const Icon(Icons.info_outline_rounded, color: Color(0xFFEA580C)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: context.appInk,
                fontFamily: 'Gilroy',
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          TextButton(
            onPressed: onRetry,
            child: Text(
              tr(
                context,
                ru: 'Повторить',
                en: 'Retry',
                be: 'Паўтарыць',
                zh: '重试',
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PurchaseDirectoryGrid extends StatelessWidget {
  final SpV2PurchasesState state;
  final bool showKind;
  final VoidCallback onLoadMore;

  const _PurchaseDirectoryGrid({
    required this.state,
    required this.showKind,
    required this.onLoadMore,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 1080
            ? 3
            : constraints.maxWidth >= 680
            ? 2
            : 1;
        const spacing = 9.0;
        final cardWidth =
            (constraints.maxWidth - spacing * (columns - 1)) / columns;

        return Column(
          children: [
            Wrap(
              spacing: spacing,
              runSpacing: spacing,
              children: state.purchases
                  .map(
                    (purchase) => SizedBox(
                      width: cardWidth,
                      child: _SpV2PurchaseCard(
                        purchase: purchase,
                        showKind: showKind,
                        trainingTarget: purchase.id == state.purchases.first.id,
                      ),
                    ),
                  )
                  .toList(growable: false),
            ),
            if (state.isLoadingMore) ...[
              const SizedBox(height: 18),
              const AppSkeleton(count: 1),
            ] else if (state.hasNextPage) ...[
              const SizedBox(height: 16),
              OutlinedButton.icon(
                key: const Key('sp-purchase-load-more'),
                onPressed: onLoadMore,
                icon: const Icon(Icons.expand_more_rounded),
                label: Text(
                  tr(
                    context,
                    ru:
                        'Показать ещё · ${state.purchases.length} из '
                        '${state.pagination.total}',
                    en: 'Show more · ${state.purchases.length} of ${state.pagination.total}',
                    be: 'Паказаць яшчэ · ${state.purchases.length} з ${state.pagination.total}',
                    zh: '加载更多 · ${state.purchases.length} / ${state.pagination.total}',
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: context.brandInk,
                  minimumSize: const Size.fromHeight(48),
                  side: BorderSide(
                    color: context.brandInk.withValues(alpha: 0.22),
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                  textStyle: const TextStyle(
                    fontFamily: 'Gilroy',
                    fontFamilyFallback: webCjkFallback,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

class _PurchaseDirectoryFilterSheet extends StatefulWidget {
  final SpV2PurchaseDirectoryQuery initial;
  final List<SpV2PurchaseDirectoryStatus> statusOptions;
  final bool showKinds;

  const _PurchaseDirectoryFilterSheet({
    required this.initial,
    required this.statusOptions,
    required this.showKinds,
  });

  @override
  State<_PurchaseDirectoryFilterSheet> createState() =>
      _PurchaseDirectoryFilterSheetState();
}

class _PurchaseDirectoryFilterSheetState
    extends State<_PurchaseDirectoryFilterSheet> {
  late String? _status;
  late String? _kind;
  late String _scope;
  late String _sortBy;
  late String _sortDirection;
  DateTimeRange? _period;

  @override
  void initState() {
    super.initState();
    _status = widget.initial.status;
    _kind = widget.initial.kind;
    _scope = widget.initial.scope;
    _sortBy = widget.initial.sortBy;
    _sortDirection = widget.initial.sortDirection;
    final from = widget.initial.dateFrom;
    final to = widget.initial.dateTo;
    if (from != null || to != null) {
      final fallback = from ?? to!;
      _period = DateTimeRange(start: from ?? fallback, end: to ?? fallback);
    }
  }

  @override
  Widget build(BuildContext context) {
    String label(String ru, String zh) => tr(context, ru: ru, zh: zh);
    final statuses = widget.statusOptions.isEmpty
        ? [
            for (final status in SpV2PurchaseStatusInfo.all)
              SpV2PurchaseDirectoryStatus(
                code: status.code,
                label: status.label,
              ),
          ]
        : widget.statusOptions;
    final scopes = [
      ('all', label('Все закупки', '所有采购')),
      ('active', label('Активные', '进行中')),
      ('archived', label('Архив', '已归档')),
    ];
    final statusOptions = <(String?, String)>[
      (null, label('Все статусы', '所有状态')),
      for (final status in statuses)
        (
          status.code,
          spStatusText(context, status.code, fallback: status.label),
        ),
    ];
    final kinds = <(String?, String)>[
      (null, label('Все форматы', '所有类型')),
      for (final kind in ['personal', 'individual', 'group'])
        (kind, spOrganizerPurchaseKindLabel(context, kind)),
    ];
    final sorts = [
      ('createdAt', label('Дата создания', '创建时间')),
      ('updatedAt', label('Обновление', '更新时间')),
      ('title', label('Название', '名称')),
      ('itemsCount', label('Товары', '商品数量')),
      ('totalDueRub', label('Сумма', '金额')),
      ('totalProfitRub', label('Прибыль', '利润')),
    ];
    final directions = [
      ('desc', label('По убыванию', '降序')),
      ('asc', label('По возрастанию', '升序')),
    ];
    final sortOptions = [
      for (final sort in sorts)
        for (final direction in directions)
          (
            (sort.$1, direction.$1),
            '${sort.$2} · ${direction.$2.toLowerCase()}',
          ),
    ];
    return SpFinanceModalSurface(
      key: const Key('sp-purchase-filter-sheet'),
      icon: Icons.tune_rounded,
      title: label('Фильтры закупок', '采购筛选'),
      showCloseButton: false,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
      footer: ProcurementActions(
        cancelKey: const Key('sp-purchase-filter-reset'),
        confirmKey: const Key('sp-purchase-filter-apply'),
        cancelLabel: label('Сбросить', '重置'),
        confirmLabel: label('Показать закупки', '显示采购'),
        onCancel: _reset,
        onConfirm: _apply,
      ),
      body: SingleChildScrollView(
        child: CargoProfileCard(
          children: [
            SpSettingRow(
              title: label('Показывать', '显示'),
              value: scopes.firstWhere((scope) => scope.$1 == _scope).$2,
              onTap: () async {
                final result = await showSpChoice(
                  context,
                  title: label('Показывать', '显示'),
                  options: scopes,
                  selected: _scope,
                );
                if (mounted && result != null) {
                  setState(() => _scope = result.$1);
                }
              },
            ),
            const CargoProfileDivider(),
            SpSettingRow(
              key: const Key('sp-purchase-status'),
              title: label('Статус', '状态'),
              value: statusOptions
                  .firstWhere(
                    (status) => status.$1 == _status,
                    orElse: () => statusOptions.first,
                  )
                  .$2,
              onTap: () async {
                final result = await showSpChoice(
                  context,
                  title: label('Статус', '状态'),
                  options: statusOptions,
                  selected: _status,
                  keyPrefix: 'sp-purchase-status-',
                );
                if (mounted && result != null) {
                  setState(() => _status = result.$1);
                }
              },
            ),
            if (widget.showKinds) ...[
              const CargoProfileDivider(),
              SpSettingRow(
                title: label('Формат', '类型'),
                value: kinds
                    .firstWhere(
                      (kind) => kind.$1 == _kind,
                      orElse: () => kinds.first,
                    )
                    .$2,
                onTap: () async {
                  final result = await showSpChoice(
                    context,
                    title: label('Формат', '类型'),
                    options: kinds,
                    selected: _kind,
                  );
                  if (mounted && result != null) {
                    setState(() => _kind = result.$1);
                  }
                },
              ),
            ],
            const CargoProfileDivider(),
            SpSettingRow(
              key: const Key('sp-purchase-period'),
              title: label('Период создания', '创建时间'),
              value: _period == null
                  ? label('Любой', '不限')
                  : '${DateFormat('dd.MM.yyyy').format(_period!.start)} — ${DateFormat('dd.MM.yyyy').format(_period!.end)}',
              onTap: _selectPeriod,
            ),
            if (_period != null)
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton(
                  onPressed: () => setState(() => _period = null),
                  child: Text(label('Сбросить период', '清除日期')),
                ),
              ),
            const CargoProfileDivider(),
            SpSettingRow(
              title: label('Сортировка', '排序'),
              value: sortOptions
                  .firstWhere(
                    (sort) => sort.$1 == (_sortBy, _sortDirection),
                    orElse: () => sortOptions.first,
                  )
                  .$2,
              onTap: () async {
                final result = await showSpChoice(
                  context,
                  title: label('Сортировка', '排序'),
                  options: sortOptions,
                  selected: (_sortBy, _sortDirection),
                );
                if (mounted && result != null) {
                  setState(() {
                    _sortBy = result.$1.$1;
                    _sortDirection = result.$1.$2;
                  });
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _selectPeriod() async {
    final now = DateTime.now();
    final selected = await showSpFinanceDateRangeSheet(
      context: context,
      title: tr(
        context,
        ru: 'Период создания закупки',
        en: 'Procurement period',
        be: 'Перыяд стварэння закупкі',
        zh: '采购期间',
      ),
      subtitle: tr(
        context,
        ru: 'Укажите даты, за которые нужно показать закупки',
        en: 'Indicate the dates for which the procurement is required',
        be: 'Пакажыце даты, за якія трэба паказаць закупкі',
        zh: '指明要求采购的日期',
      ),
      firstDate: DateTime(2020),
      lastDate: DateTime(now.year + 3, 12, 31),
      initialDateRange: _period,
      cancelText: 'Отмена',
      confirmText: 'Выбрать',
    );
    if (!mounted || selected == null) return;
    setState(() => _period = selected);
  }

  void _reset() {
    Navigator.of(context).pop(
      SpV2PurchaseDirectoryQuery(
        query: widget.initial.query,
        limit: widget.initial.limit,
      ),
    );
  }

  void _apply() {
    Navigator.of(context).pop(
      widget.initial.copyWith(
        status: _status,
        stageGroup:
            widget.initial.stageGroup == 'archived' && _scope != 'archived'
            ? 'current'
            : widget.initial.stageGroup,
        kind: widget.showKinds ? _kind : widget.initial.kind,
        scope: _scope,
        dateFrom: _period?.start,
        dateTo: _period?.end,
        sortBy: _sortBy,
        sortDirection: _sortDirection,
        page: 1,
      ),
    );
  }
}

class _SpV2PurchaseCard extends StatelessWidget {
  const _SpV2PurchaseCard({
    required this.purchase,
    required this.showKind,
    this.trainingTarget = false,
  });

  final SpV2Purchase purchase;
  final bool showKind;
  final bool trainingTarget;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    String text(String ru, String zh) => tr(context, ru: ru, zh: zh);
    final status =
        purchase.assemblyReceived &&
            const {
              'purchased',
              'in_transit',
              'arrived_msk',
              'sorting',
              'calculating',
            }.contains(purchase.status)
        ? 'arrived_msk'
        : purchase.status;
    final stats = purchase.stats;
    final date = purchase.startedAt ?? purchase.createdAt;
    final deliveryDue = purchase.workflowDeliveryDue ?? stats.deliveryDueRub;
    final outstanding =
        deliveryDue - (purchase.workflowDeliveryPaid ?? stats.deliveryPaidRub);
    final count = stats.customersCount;
    final customers = tr(
      context,
      zh: '$count 位客户',
      en: Intl.plural(
        count,
        locale: 'en',
        one: '$count customer',
        other: '$count customers',
      ),
      be: Intl.plural(
        count,
        locale: 'be',
        one: '$count кліент',
        few: '$count кліенты',
        other: '$count кліентаў',
      ),
      ru: Intl.plural(
        count,
        locale: 'ru',
        one: '$count клиент',
        few: '$count клиента',
        other: '$count клиентов',
      ),
    );
    final metadata = [
      tr(
        context,
        ru: 'СП №${purchase.id}',
        zh: '采购 №${purchase.id}',
        en: 'Group purchase #${purchase.id}',
        be: 'Сумесная закупка №${purchase.id}',
      ),
      if (status == 'arrived_msk' && date != null)
        tr(
          context,
          ru: 'с ${procurementDate(context, date)}',
          en: 'since ${procurementDate(context, date)}',
          be: 'з ${procurementDate(context, date)}',
          zh: '${procurementDate(context, date)} 起',
        )
      else
        customers,
      if (showKind && purchase.kind != 'group')
        spOrganizerPurchaseKindLabel(context, purchase.kind),
    ].join(' · ');
    final (label, action, subtitle, icon, destination) = switch (status) {
      _ when purchase.isArchived => (
        text('В архиве', '已归档'),
        text('Открыть закупку', '打开采购'),
        null,
        'helpBox',
        '',
      ),
      'open' => (
        text('Идёт сбор заказов', '正在收集订单'),
        text('Добавить заказ', '添加订单'),
        null,
        'sp22Plus',
        '?tab=orders&action=add',
      ),
      'arrived_msk' || 'sorting' => (
        text('Сборка получена', '已收到包裹'),
        text('Взвесить товары', '称量商品'),
        text('Внести чистый вес по трекам', '按运单填写净重'),
        'sp22Scale',
        '?tab=delivery&action=weigh',
      ),
      'collecting_payments' => (
        text('Доставка начислена', '已计运费'),
        text('Записать оплату', '记录付款'),
        outstanding > 0
            ? tr(
                context,
                ru: 'Осталось получить ${procurementAmount(context, outstanding, symbol: '', decimals: outstanding == outstanding.roundToDouble() ? 0 : 2)} ₽',
                en: 'Outstanding: ${procurementAmount(context, outstanding, symbol: '', decimals: outstanding == outstanding.roundToDouble() ? 0 : 2)} ₽',
                be: 'Засталося атрымаць ${procurementAmount(context, outstanding, symbol: '', decimals: outstanding == outstanding.roundToDouble() ? 0 : 2)} ₽',
                zh: '剩余应收 ${procurementAmount(context, outstanding, symbol: '', decimals: 2)} ₽',
              )
            : null,
        'sp22Wallet',
        '?tab=payments',
      ),
      'completed' => (
        text('Завершена', '已完成'),
        text('Открыть закупку', '打开采购'),
        outstanding <= 0 && deliveryDue > 0
            ? text('Доставка оплачена полностью', '运费已付清')
            : null,
        'helpBox',
        '',
      ),
      _ => (
        spStatusText(context, status),
        text('Открыть закупку', '打开采购'),
        null,
        'helpBox',
        '',
      ),
    };
    final route = '/sp-finance/purchases/${purchase.id}';
    final statusColor = purchase.isArchived
        ? design.secondary
        : design.statusInk(switch (status) {
            'open' || 'arrived_msk' => 'new',
            'collecting_payments' => 'in_assembly',
            'completed' => 'delivered',
            _ => status,
          });
    return CargoProfileCard(
      key: ValueKey('sp-purchase-card-${purchase.id}'),
      hasEdgeCutouts: true,
      children: [
        InkWell(
          onTap: () => context.push(route),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 9),
            child: LayoutBuilder(
              builder: (context, constraints) => Row(
                spacing: 8,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 3,
                      children: [
                        TrainingTarget(
                          id: trainingTarget
                              ? 'organizer.open'
                              : 'organizer.open.${purchase.id}',
                          onActivate: () => context.push(route),
                          child: Text(
                            purchase.title,
                            style: design.text(
                              17,
                              FontWeight.w800,
                              lineHeight: 21,
                            ),
                          ),
                        ),
                        Text(
                          metadata,
                          style: design.text(
                            13,
                            FontWeight.w600,
                            lineHeight: 18,
                            color: design.secondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: constraints.maxWidth * .28,
                    ),
                    child: Text(
                      label,
                      style: design.text(
                        12,
                        FontWeight.w700,
                        lineHeight: 17,
                        color: statusColor,
                      ),
                      textAlign: TextAlign.end,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        CargoPerforation(
          background: procurementPageBackground(design),
          height: 10,
          lineInset: 12,
          strokeWidth: 1,
        ),
        SpWorkflowRow(
          title: action,
          subtitle: subtitle,
          icon: icon,
          onTap: () => context.push('$route$destination'),
        ),
      ],
    );
  }
}

class _CreatePurchaseSheet extends ConsumerStatefulWidget {
  const _CreatePurchaseSheet();

  @override
  ConsumerState<_CreatePurchaseSheet> createState() =>
      _CreatePurchaseSheetState();
}

class _CreatePurchaseSheetState extends ConsumerState<_CreatePurchaseSheet> {
  final _title = TextEditingController();
  final _rate = TextEditingController();
  final _today = DateUtils.dateOnly(DateTime.now());
  late DateTime _start = _today;
  DateTime? _planned;
  String _currency = 'RUB';
  bool _currencyEdited = false;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadDefaults();
  }

  Future<void> _loadDefaults() async {
    try {
      final values = await ref
          .read(spWorkflowRepositoryProvider)
          .loadDefaults();
      if (mounted &&
          !_currencyEdited &&
          !_saving &&
          values['currency'] == 'CNY') {
        setState(() => _currency = 'CNY');
      }
    } catch (_) {
      // The default currency remains available while the server is unreachable.
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _rate.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final activeCode = ref.watch(activeClientCodeProvider);
    String text(String ru, String zh) => tr(context, ru: ru, zh: zh);
    return UnsavedFormGuard(
      controllers: [_title, _rate],
      extraState: '$_start/$_planned/$_currency',
      isBusy: _saving,
      child: SpFinanceModalSurface(
        icon: Icons.add_rounded,
        showCloseButton: false,
        key: const Key('sp-create-purchase-modal'),
        title: text('Создать СП', '创建采购'),
        keyboardAware: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16),
        footer: Row(
          spacing: 8,
          children: [
            SizedBox(
              width: 100,
              child: SpWorkflowButton(
                text('Отмена', '取消'),
                outline: true,
                onPressed: _saving
                    ? null
                    : () => Navigator.of(context).maybePop(),
              ),
            ),
            Expanded(
              child: SpWorkflowButton(
                _saving
                    ? text('Создаём…', '正在创建…')
                    : text('Создать СП', '创建采购'),
                onPressed: _saving ? null : _save,
              ),
            ),
          ],
        ),
        body: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              SpProcurementField(
                controller: _title,
                title: text('Название закупки', '采购名称'),
              ),
              CargoProfileCard(
                children: [
                  SpWorkflowRow(
                    title: text('Код клиента', '客户代码'),
                    subtitle: activeCode == null || activeCode.isEmpty
                        ? text(
                            'Выберите код в шапке приложения',
                            '请在应用顶部选择客户代码',
                          )
                        : activeCode,
                    icon: 'sp22Scanner',
                  ),
                  const CargoProfileDivider(),
                  SpWorkflowRow(
                    title: text('Дата начала', '开始日期'),
                    subtitle:
                        '${_start == _today ? text('Сегодня, ', '今天，') : ''}${procurementDate(context, _start)}',
                    icon: 'sp22Calendar',
                    onTap: () => _pickDate(planned: false),
                  ),
                  const CargoProfileDivider(),
                  SpWorkflowRow(
                    title: text('Плановое окончание', '计划完成日期'),
                    subtitle: _planned == null
                        ? text('Указать при необходимости', '选填')
                        : procurementDate(context, _planned!),
                    icon: 'sp22Calendar',
                    onTap: () => _pickDate(planned: true),
                  ),
                  const CargoProfileDivider(),
                  SpWorkflowRow(
                    title: text('Валюта товаров', '商品货币'),
                    subtitle: _currency == 'RUB'
                        ? text('Рубли ₽', '卢布 ₽')
                        : text('Юани ¥', '人民币 ¥'),
                    icon: 'sp22Exchange',
                    onTap: _selectCurrency,
                  ),
                ],
              ),
              if (_currency == 'CNY')
                CargoProfileCard(
                  children: [
                    SpWorkflowRow(
                      title: text('Курс юаня', '人民币汇率'),
                      subtitle: text(
                        'Для рублёвого расчёта по товарам',
                        '用于以卢布计算商品价格',
                      ),
                      icon: 'sp22Exchange',
                      trailing: Text(
                        _rate.text.isEmpty ? '—' : '${_rate.text} ₽',
                        style: design.text(14, FontWeight.w800, lineHeight: 18),
                      ),
                      onTap: _editRate,
                    ),
                  ],
                ),
              if (_error case final error?)
                Text(
                  error,
                  style: design.text(
                    13,
                    FontWeight.w700,
                    color: cargoProfileDanger(context),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pickDate({required bool planned}) async {
    final latest = DateTime(_today.year + 10, 12, 31);
    final result = await showDatePicker(
      context: context,
      firstDate: planned ? _start : DateTime(2000),
      lastDate: planned ? latest : _today,
      initialDate: planned ? _planned ?? _start : _start,
    );
    if (!mounted || result == null) return;
    setState(() {
      if (planned) {
        _planned = result;
      } else {
        _start = result;
        if (_planned?.isBefore(result) == true) _planned = null;
      }
    });
  }

  Future<void> _selectCurrency() async {
    final result = await showSpChoice<String>(
      context,
      title: tr(context, ru: 'Валюта товаров', zh: '商品货币'),
      selected: _currency,
      options: [
        ('CNY', tr(context, ru: 'Юани ¥', zh: '人民币 ¥')),
        ('RUB', tr(context, ru: 'Рубли ₽', zh: '卢布 ₽')),
      ],
    );
    if (mounted && result != null) {
      setState(() {
        _currencyEdited = true;
        _currency = result.$1;
      });
    }
  }

  Future<void> _editRate() async {
    final controller = TextEditingController(text: _rate.text);
    try {
      final result = await showSpFinanceModalSheet<String>(
        context: context,
        waitForExit: true,
        builder: (context) => SpFinanceModalSurface(
          icon: Icons.swap_horiz,
          showCloseButton: false,
          keyboardAware: true,
          title: tr(context, ru: 'Курс юаня для товаров', zh: '商品人民币汇率'),
          body: SpProcurementField(
            controller: controller,
            title: tr(context, ru: '1 юань в рублях', zh: '1 人民币兑换卢布'),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
          ),
          footer: SpWorkflowButton(
            tr(context, ru: 'Сохранить курс', zh: '保存汇率'),
            onPressed: () => Navigator.of(context).pop(controller.text.trim()),
          ),
        ),
      );
      if (mounted && result != null) setState(() => _rate.text = result);
    } finally {
      controller.dispose();
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    final name = _title.text.trim();
    final rate = double.tryParse(_rate.text.trim().replaceAll(',', '.'));
    if (name.isEmpty ||
        (_currency == 'CNY' && (rate == null || !rate.isFinite || rate <= 0))) {
      setState(
        () => _error = name.isEmpty
            ? tr(context, ru: 'Укажите название закупки.', zh: '请输入采购名称。')
            : tr(
                context,
                ru: 'Укажите курс юаня больше нуля.',
                zh: '请输入大于零的汇率。',
              ),
      );
      return;
    }
    final activeCode = ref.read(activeClientCodeProvider);
    if (activeCode == null || activeCode.isEmpty) {
      setState(() {
        _error = tr(
          context,
          ru: 'Выберите код клиента в шапке приложения.',
          zh: '请在应用顶部选择客户代码。',
        );
      });
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      var codeId = ref.read(activeClientCodeIdProvider);
      if (codeId == null || codeId <= 0) {
        // A code just linked by PIN can appear before the auth snapshot has its ID.
        final profile = await ref.refresh(clientProfileProvider.future);
        codeId = profile?.codes
            .where(
              (entry) => entry.code.toUpperCase() == activeCode.toUpperCase(),
            )
            .firstOrNull
            ?.id;
      }
      if (!mounted) return;
      if (ref.read(activeClientCodeProvider) != activeCode) {
        setState(() {
          _error = tr(
            context,
            ru: 'Код клиента изменился. Проверьте его и нажмите «Создать СП» ещё раз.',
            zh: '客户代码已更改。请核对后再次点击“创建采购”。',
          );
        });
        return;
      }
      if (codeId == null || codeId <= 0) {
        setState(() => _error = _unavailableCodeMessage());
        return;
      }
      final purchase = await ref
          .read(spV2PurchasesControllerProvider.notifier)
          .createPurchase(
            CreateSpV2PurchaseInput(
              title: name,
              workflow: true,
              clientCodeId: codeId,
              startedAt: _start,
              plannedCompletionAt: _planned,
              currency: _currency,
              purchaseRate: _currency == 'CNY' ? rate : null,
            ),
          );
      if (mounted) Navigator.of(context).pop(purchase);
    } catch (error) {
      if (mounted) {
        final data = error is DioException ? error.response?.data : null;
        setState(() {
          _error = switch (data) {
            {
              'code': 'SP_CLIENT_CODE_INVALID' || 'SP_CLIENT_CODE_UNAVAILABLE',
            } =>
              _unavailableCodeMessage(),
            _ => ErrorUtils.getErrorInfo(error).getMessage(context),
          };
        });
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String _unavailableCodeMessage() => tr(
    context,
    ru: 'Этот код клиента недоступен. Выберите другой код.',
    zh: '此客户代码不可用。请选择其他代码。',
  );
}
