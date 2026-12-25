import 'package:intl/intl.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_colors.dart';
import '../../../core/ui/app_skeleton.dart';
import '../../../core/ui/app_refresh_indicator.dart';
import '../../../core/ui/app_search_field.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/branding/company_branding_provider.dart';
import '../../../core/ui/empty_state.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/utils/error_utils.dart';
import '../../help/presentation/help_ui.dart';
import '../../purchase_blanks/presentation/procurement_ui.dart';
import 'sp_procurement_widgets.dart';
import '../../../core/ui/app_layout.dart';
import '../../../core/ui/app_toast.dart';
import '../../../core/ui/scroll_to_top_button.dart';
import '../../../core/utils/locale_text.dart';
import '../data/sp_organizer_customer_models.dart';
import '../data/sp_organizer_models.dart';
import '../data/sp_organizer_provider.dart';
import '../../profile/presentation/cargo_profile_ui.dart';
import 'sp_finance_ui.dart';
import 'sp_workflow_ui.dart';
import 'sp_workflow_customer.dart';
import '../data/sp_v2_provider.dart';
import 'sp_organizer_navigation.dart';

class SpOrganizerCustomersScreen extends ConsumerStatefulWidget {
  final bool embedded;

  const SpOrganizerCustomersScreen({super.key, this.embedded = false});

  @override
  ConsumerState<SpOrganizerCustomersScreen> createState() =>
      _SpOrganizerCustomersScreenState();
}

class _SpOrganizerCustomersScreenState
    extends ConsumerState<SpOrganizerCustomersScreen> {
  final _scrollController = ScrollController();
  final _searchController = TextEditingController();
  Timer? _searchDebounce;
  bool _loadScheduled = true;
  final Set<int> _busyCustomerIds = <int>{};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final capabilities = await ref.read(
        spOrganizerCapabilitiesProvider.future,
      );
      if (!mounted) return;
      setState(() => _loadScheduled = false);
      if (!capabilities.customersDirectory) return;
      await ref.read(spOrganizerCustomersControllerProvider.notifier).load();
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
    final capabilitiesAsync = ref.watch(spOrganizerCapabilitiesProvider);
    final state = ref.watch(spOrganizerCustomersControllerProvider);
    final bottomPad = AppLayout.bottomScrollPadding(context);

    return Stack(
      children: [
        AppRefreshIndicator(
          onRefresh: () async {
            if (capabilitiesAsync.asData?.value.customersDirectory != true) {
              return;
            }
            await ref
                .read(spOrganizerCustomersControllerProvider.notifier)
                .load();
          },
          child: ListView(
            controller: _scrollController,
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
              16,
              widget.embedded ? 17 : cargoProfilePagePadding(context).top,
              16,
              bottomPad + 20,
            ),
            children: [
              if (!widget.embedded) ...[
                SpPageHeader(
                  title: tr(context, ru: 'Клиенты организатора', zh: '团长客户'),
                  fallbackRoute: '/sp-finance',
                ),
                const SizedBox(height: 12),
              ],
              capabilitiesAsync.when(
                loading: () => const AppSkeleton(kind: SkeletonKind.row),
                error: (_, _) => _CustomersUnavailableCard(
                  title: tr(
                    context,
                    ru: 'Справочник временно недоступен',
                    zh: '客户目录暂不可用',
                  ),
                  message: tr(
                    context,
                    ru: 'Текущие закупки и участники продолжают работать.',
                    zh: '现有采购和参与者仍可正常使用。',
                  ),
                ),
                data: (capabilities) {
                  if (!capabilities.customersDirectory) {
                    return _CustomersUnavailableCard(
                      title: tr(
                        context,
                        ru: 'Справочник пока не включён',
                        zh: '客户目录尚未启用',
                      ),
                      message: tr(
                        context,
                        ru: 'Новый раздел выключен на сервере. Существующие данные СП не изменяются.',
                        zh: '服务器尚未启用此页面，现有拼团数据不会改变。',
                      ),
                    );
                  }
                  return _buildEnabledContent(context, capabilities, state);
                },
              ),
            ],
          ),
        ),
        ScrollToTopButton(controller: _scrollController),
      ],
    );
  }

  Widget _buildEnabledContent(
    BuildContext context,
    SpOrganizerCapabilities capabilities,
    SpOrganizerCustomersState state,
  ) {
    final companyName = ref.watch(companyNameProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!widget.embedded) ...[
          _CustomersHero(total: state.total, scope: state.scope),
          const SizedBox(height: 12),
          SpOrganizerNavigation(
            capabilities: capabilities,
            selected: SpOrganizerSection.customers,
          ),
          const SizedBox(height: 12),
        ],
        if (widget.embedded && state.scope == 'active')
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              AppSearchField(
                cargo: true,
                controller: _searchController,
                hintText: tr(context, ru: 'Имя или телефон', zh: '姓名或电话'),
                onChanged: _onSearchChanged,
              ),
              SpWorkflowButton(
                tr(context, ru: 'Новый клиент', zh: '新客户'),
                icon: 'sp22Plus',
                onPressed: () async {
                  final customer = await showSpNewCustomer(
                    context,
                    ref.read(spV2RepositoryProvider),
                  );
                  if (!mounted || customer == null) return;
                  ref.invalidate(spV2CustomersProvider);
                  await ref
                      .read(spOrganizerCustomersControllerProvider.notifier)
                      .load();
                },
              ),
            ],
          )
        else
          _CustomersToolbar(
            controller: _searchController,
            scope: state.scope,
            isLoading: state.isLoading,
            onChanged: _onSearchChanged,
            onScopeChanged: (scope) {
              ref
                  .read(spOrganizerCustomersControllerProvider.notifier)
                  .setScope(scope);
            },
          ),
        const SizedBox(height: 14),
        if (state.error != null && state.customers.isEmpty)
          HelpStateCard(
            icon: 'menuProfile',
            title: tr(
              context,
              ru: 'Не удалось загрузить клиентов',
              zh: '无法加载客户',
            ),
            message: ErrorUtils.getErrorInfo(state.error!).getMessage(context),
            onRetry: () => ref
                .read(spOrganizerCustomersControllerProvider.notifier)
                .load(),
          )
        else if ((_loadScheduled || state.isLoading) && state.customers.isEmpty)
          const AppSkeleton(kind: SkeletonKind.row)
        else if (state.customers.isEmpty)
          _CustomersEmptyCard(scope: state.scope)
        else ...[
          if (widget.embedded && state.scope == 'active')
            CargoProfileCard(
              children: [
                for (final (index, customer) in state.customers.indexed) ...[
                  if (index > 0) const CargoProfileDivider(),
                  SpWorkflowRow(
                    title: customer.fullName,
                    subtitle: _purchaseCount(
                      context,
                      customer.metrics.purchasesCount,
                    ),
                    icon: 'menuProfile',
                    onTap: () =>
                        context.push('/sp-finance/customers/${customer.id}'),
                  ),
                ],
              ],
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final desktop = constraints.maxWidth >= 760;
                final cardWidth = desktop
                    ? (constraints.maxWidth - 12) / 2
                    : constraints.maxWidth;
                return Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: state.customers
                      .map(
                        (customer) => SizedBox(
                          width: cardWidth,
                          child: _CustomerCard(
                            customer: customer,
                            onOpen: () => context.push(
                              '/sp-finance/customers/${customer.id}',
                            ),
                            onArchive: customer.isArchived
                                ? () => _restoreCustomer(customer)
                                : () => _archiveCustomer(customer),
                          ),
                        ),
                      )
                      .toList(growable: false),
                );
              },
            ),
          if (state.hasMore) ...[
            const SizedBox(height: 14),
            OutlinedButton.icon(
              onPressed: state.isLoadingMore
                  ? null
                  : () => ref
                        .read(spOrganizerCustomersControllerProvider.notifier)
                        .loadMore(),
              icon: state.isLoadingMore
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.expand_more_rounded),
              label: Text(tr(context, ru: 'Показать ещё', zh: '加载更多')),
            ),
          ],
        ],
        const SizedBox(height: 12),
        if (widget.embedded && state.scope == 'active')
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () => ref
                  .read(spOrganizerCustomersControllerProvider.notifier)
                  .setScope('archived'),
              child: Text(tr(context, ru: 'Архив', zh: '归档')),
            ),
          )
        else
          SpInfoNotice(
            icon: Icons.lock_outline_rounded,
            title: tr(context, ru: 'Отдельный внутренний учёт', zh: '独立内部账本'),
            message: tr(
              context,
              ru: 'Долги клиентов организатора не смешиваются со счетами организатора перед $companyName. Архив не удаляет историю.',
              en: 'The obligations of the organiser\'s clients are not mixed with the invoice of the organizer before $companyName. The archives do not remove history.',
              be: 'Даўгі кліентаў арганізатара ўлічваюцца асобна ад рахункаў арганізатара перад $companyName. Архіў захоўвае гісторыю.',
              zh: '团长客户欠款不会与团长对$companyName的账单混合，归档不会删除历史。',
            ),
          ),
      ],
    );
  }

  String _purchaseCount(BuildContext context, int count) {
    final ending = (count % 100 >= 11 && count % 100 <= 14)
        ? 'закупок'
        : switch (count % 10) {
            1 => 'закупка',
            2 || 3 || 4 => 'закупки',
            _ => 'закупок',
          };
    return tr(
      context,
      ru: '$count $ending',
      en: Intl.plural(
        count,
        locale: 'en',
        one: '$count purchase',
        other: '$count purchases',
      ),
      be: Intl.plural(
        count,
        locale: 'be',
        one: '$count закупка',
        few: '$count закупкі',
        other: '$count закупак',
      ),
      zh: '$count 次采购',
    );
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 350), () {
      ref.read(spOrganizerCustomersControllerProvider.notifier).search(value);
    });
  }

  Future<void> _archiveCustomer(SpOrganizerCustomer customer) async {
    if (_busyCustomerIds.contains(customer.id)) return;
    setState(() => _busyCustomerIds.add(customer.id));
    try {
      final confirmed = await showSpFinanceConfirmationSheet(
        context: context,
        icon: Icons.archive_rounded,
        title: tr(context, ru: 'Архивировать клиента?', zh: '归档此客户？'),
        message: tr(
          context,
          ru: '${customer.fullName} исчезнет из выбора для новых товаров. История, оплаты и отправки сохранятся.',
          en: '${customer.fullName} will disappear from the choice for new goods, and history, payment and shipping will be preserved.',
          be: '${customer.fullName} знікне з выбару для новых тавараў. Гісторыя, аплаты і адпраўкі захаваюцца.',
          zh: '${customer.fullName} 将不再出现在新商品的客户选择中，历史、付款和发货都会保留。',
        ),
        confirmLabel: tr(context, ru: 'Перенести в архив', zh: '移至归档'),
        cancelLabel: tr(context, ru: 'Отмена', zh: '取消'),
      );
      if (!mounted || confirmed != true) return;
      await ref
          .read(spOrganizerCustomersControllerProvider.notifier)
          .archiveCustomer(customer.id);
      if (!mounted) return;
      AppToast.show(
        context,
        tr(context, ru: 'Клиент перенесён в архив', zh: '客户已归档'),
      );
    } catch (error) {
      if (!mounted) return;
      AppToast.show(
        context,
        ErrorUtils.getErrorInfo(error).getMessage(context),
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _busyCustomerIds.remove(customer.id));
    }
  }

  Future<void> _restoreCustomer(SpOrganizerCustomer customer) async {
    if (_busyCustomerIds.contains(customer.id)) return;
    setState(() => _busyCustomerIds.add(customer.id));
    try {
      await ref
          .read(spOrganizerCustomersControllerProvider.notifier)
          .restoreCustomer(customer.id);
      if (!mounted) return;
      AppToast.show(
        context,
        tr(context, ru: 'Клиент восстановлен', zh: '客户已恢复'),
      );
    } catch (error) {
      if (!mounted) return;
      AppToast.show(
        context,
        ErrorUtils.getErrorInfo(error).getMessage(context),
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _busyCustomerIds.remove(customer.id));
    }
  }
}

class _CustomersHero extends StatelessWidget {
  final int total;
  final String scope;

  const _CustomersHero({required this.total, required this.scope});

  @override
  Widget build(BuildContext context) {
    return SpAnimatedHeroSurface(
      child: Row(
        children: [
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              color: context.appSurface(Colors.white).withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
            ),
            child: const Icon(
              Icons.people_alt_rounded,
              color: Colors.white,
              size: 30,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr(context, ru: 'Вся клиентская база', zh: '完整客户库'),
                  style: const TextStyle(
                    color: Colors.white,
                    fontFamily: 'Gilroy',
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 7),
                Text(
                  tr(
                    context,
                    ru: 'Контакты, история закупок, оплаты и отправки в одном месте.',
                    zh: '集中查看联系方式、采购历史、付款和发货。',
                  ),
                  style: TextStyle(
                    color: context.appSurface(const Color(0xE6FFFFFF)),
                    fontFamily: 'Gilroy',
                    fontSize: 13,
                    height: 1.2,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 10),
                SpHeroChip(
                  icon: scope == 'archived'
                      ? Icons.archive_rounded
                      : Icons.person_rounded,
                  label: scope == 'archived'
                      ? tr(
                          context,
                          ru: '$total в архиве',
                          en: '$total in the archives',
                          be: '$total ў архіве',
                          zh: '$total 位已归档',
                        )
                      : tr(
                          context,
                          ru: '$total активных',
                          en: '$total active',
                          be: '$total актыўных',
                          zh: '$total 位活跃客户',
                        ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CustomersToolbar extends StatelessWidget {
  final TextEditingController controller;
  final String scope;
  final bool isLoading;
  final ValueChanged<String> onChanged;
  final ValueChanged<String> onScopeChanged;

  const _CustomersToolbar({
    required this.controller,
    required this.scope,
    required this.isLoading,
    required this.onChanged,
    required this.onScopeChanged,
  });

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 17,
      children: [
        Text(
          tr(context, ru: 'Клиенты', zh: '客户'),
          style: SpFinanceUi.sectionTitleStyle(context),
        ),
        AppSearchField(
          controller: controller,
          onChanged: onChanged,
          textInputAction: TextInputAction.search,
          hintText: tr(context, ru: 'Имя, телефон или email', zh: '姓名、电话或邮箱'),
          cargo: true,
          height: 46,
          radius: 11,
          cargoIcon: 'procurementSearch',
          prefixWidth: 36,
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            color: design.inset,
            borderRadius: BorderRadius.circular(11),
          ),
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: Row(
              spacing: 4,
              children: [
                for (final (value, label) in [
                  ('active', tr(context, ru: 'Активные', zh: '活跃')),
                  ('archived', tr(context, ru: 'Архив', zh: '归档')),
                ])
                  Expanded(
                    child: SpSegmentButton(
                      label: label,
                      selected: value == scope,
                      onTap: () {
                        if (!isLoading && value != scope) onScopeChanged(value);
                      },
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _CustomerCard extends StatelessWidget {
  final SpOrganizerCustomer customer;
  final VoidCallback onOpen;
  final VoidCallback onArchive;

  const _CustomerCard({
    required this.customer,
    required this.onOpen,
    required this.onArchive,
  });

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final metrics = customer.metrics;
    final archive = customer.isArchived;
    return ProcurementTicket(
      title: customer.fullName,
      subtitle: customer.compactContacts.firstOrNull ?? customer.city,
      onOpen: onOpen,
      status: Text(
        archive
            ? tr(context, ru: 'В архиве', zh: '已归档')
            : metrics.debtRub > 0
            ? tr(context, ru: 'Есть долг', zh: '有欠款')
            : tr(context, ru: 'Без долга', zh: '无欠款'),
        style: design.text(
          13,
          FontWeight.w700,
          color: archive
              ? design.secondary
              : design.statusInk(
                  metrics.debtRub > 0 ? 'in_assembly' : 'delivered',
                ),
          lineHeight: 17,
        ),
      ),
      trailing: archive
          ? IconButton(
              tooltip: tr(context, ru: 'Восстановить', zh: '恢复'),
              onPressed: onArchive,
              icon: Icon(Icons.unarchive_outlined, color: design.ink, size: 19),
            )
          : null,
      metrics: [
        (tr(context, ru: 'Закупки', zh: '采购'), '${metrics.purchasesCount}'),
        (
          tr(context, ru: 'Оборот', zh: '成交额'),
          procurementRubles(context, metrics.turnoverRub),
        ),
        (
          tr(context, ru: 'Долг', zh: '欠款'),
          procurementRubles(context, metrics.debtRub),
        ),
      ],
    );
  }
}

class _CustomersEmptyCard extends StatelessWidget {
  final String scope;

  const _CustomersEmptyCard({required this.scope});

  @override
  Widget build(BuildContext context) {
    return EmptyState(
      icon: scope == 'archived'
          ? Icons.archive_outlined
          : Icons.people_outline_rounded,
      title: scope == 'archived'
          ? tr(context, ru: 'Архив пуст', zh: '归档为空')
          : tr(context, ru: 'Клиенты не найдены', zh: '未找到客户'),
      message: scope == 'archived'
          ? tr(
              context,
              ru: 'Архивированные клиенты появятся здесь без потери истории.',
              zh: '归档客户会显示在这里，历史不会丢失。',
            )
          : tr(
              context,
              ru: 'Новый клиент появится после добавления участника или товара в закупку.',
              zh: '在采购中添加参与者或商品后，客户会显示在这里。',
            ),
    );
  }
}

class _CustomersUnavailableCard extends StatelessWidget {
  final String title;
  final String message;

  const _CustomersUnavailableCard({required this.title, required this.message});

  @override
  Widget build(BuildContext context) {
    return EmptyState(
      icon: Icons.people_outline_rounded,
      title: title,
      message: message,
    );
  }
}
