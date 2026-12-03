import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/config/sentry_config.dart';
import '../../../core/logging/client_log_service.dart';
import '../../../core/network/api_client.dart';
import '../../../core/services/platform_helper.dart';
import '../../../core/services/update_service.dart';
import '../../../core/ui/app_search_field.dart';
import '../../../core/ui/app_toast.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/utils/locale_text.dart';
import '../../auth/data/auth_provider.dart';
import '../../partner_program/data/client_partner_program_provider.dart';
import '../../screen_translation/presentation/screen_translation_section.dart';
import '../../self_buyout/data/self_buyout_service.dart';
import '../../shop/data/shop_availability_provider.dart';
import '../../training/presentation/training_target.dart';
import '../domain/menu_search.dart';

(int, String?)? menuClientSession(AuthState auth) => switch (auth) {
  AuthState(
    isLoading: false,
    isLoggedIn: true,
    clientId: final id?,
    userDomain: final domain,
  )
      when id > 0 =>
    (id, domain),
  _ => null,
};

Future<bool> menuTranslationAllowed(ApiClient api) async {
  try {
    final response = await api.get<Map<String, dynamic>>(
      '/screen-translate/session',
    );
    return response.statusCode == 200 && response.data?['available'] == true;
  } catch (_) {
    return false;
  }
}

void showMenuServiceUnavailable(BuildContext context, MenuSearchEntry entry) {
  final (ru, zh) = switch (entry) {
    MenuSearchEntry.marketplace => ('Магазин временно недоступен', '商城暂不可用'),
    MenuSearchEntry.selfBuyout => ('Самовыкуп временно недоступен', '自助采购暂不可用'),
    MenuSearchEntry.partner => (
      'Партнёрская программа временно недоступна',
      '合作伙伴计划暂不可用',
    ),
    MenuSearchEntry.referral => (
      'Реферальная программа временно недоступна',
      '推荐奖励暂不可用',
    ),
    MenuSearchEntry.translator => ('Переводчик временно недоступен', '翻译器暂不可用'),
    _ => ('Раздел временно недоступен', '此功能暂不可用'),
  };
  AppToast.showCargo(context, tr(context, ru: ru, zh: zh), isError: true);
}

class MoreSheet extends ConsumerStatefulWidget {
  const MoreSheet({
    super.key,
    this.screenTranslationEnabled = ScreenTranslationSection.featureEnabled,
  });

  final bool screenTranslationEnabled;

  @override
  ConsumerState<MoreSheet> createState() => _MoreSheetState();
}

class _MoreSheetState extends ConsumerState<MoreSheet> {
  final _searchController = TextEditingController();
  String _query = '';
  bool _updateCheckRunning = false;
  bool _checkingTranslationAccess = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _go(String route) {
    final router = GoRouter.of(context);
    Navigator.of(context).pop();
    if (route == '/support') {
      router.go(route);
    } else {
      router.push(route);
    }
  }

  T? _confirmed<T>(AsyncValue<T> status) =>
      status.isLoading || status.hasError ? null : status.asData?.value;

  void _openService(MenuSearchEntry entry) {
    final available = switch (entry) {
      MenuSearchEntry.marketplace =>
        _confirmed(ref.read(shopAvailabilityProvider))?.otcommerceAvailable ==
            true,
      MenuSearchEntry.selfBuyout =>
        _confirmed(ref.read(selfBuyoutAvailabilityProvider))?.canOpenSection ==
            true,
      MenuSearchEntry.partner =>
        _confirmed(ref.read(clientPartnerProgramProvider))?.active == true,
      MenuSearchEntry.referral =>
        menuClientSession(ref.read(authProvider)) != null,
      _ => true,
    };
    if (available) {
      _go(entry.route!);
    } else {
      showMenuServiceUnavailable(context, entry);
    }
  }

  Future<void> _openTranslator(BuildContext owner, VoidCallback launch) async {
    if (_checkingTranslationAccess) return;
    if (menuClientSession(ref.read(authProvider)) == null) {
      showMenuServiceUnavailable(context, MenuSearchEntry.translator);
      return;
    }
    final route = ModalRoute.of(context);
    var sessionChanged = false;
    final sessionListener = ref.listenManual(
      authProvider.select(menuClientSession),
      (_, _) => sessionChanged = true,
    );
    setState(() => _checkingTranslationAccess = true);
    var allowed = false;
    try {
      allowed = await menuTranslationAllowed(ref.read(apiClientProvider));
    } finally {
      sessionListener.close();
      if (mounted) setState(() => _checkingTranslationAccess = false);
    }
    if (!mounted ||
        !owner.mounted ||
        sessionChanged ||
        route?.isCurrent == false) {
      return;
    }
    if (allowed) {
      launch();
    } else {
      showMenuServiceUnavailable(context, MenuSearchEntry.translator);
    }
  }

  Future<void> _checkForUpdate() async {
    if (_updateCheckRunning) return;
    setState(() => _updateCheckRunning = true);
    ClientLogService.instance.action('Ручная проверка обновления');
    try {
      await UpdateService.manualCheckAndPrompt(context);
    } finally {
      if (mounted) setState(() => _updateCheckRunning = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final availability = _confirmed(ref.watch(selfBuyoutAvailabilityProvider));
    final waitingForRates = const {
      'rate_stale',
      'no_rate',
      'rate_invalid',
    }.contains(availability?.reason);
    final showStore =
        _confirmed(ref.watch(shopAvailabilityProvider))?.otcommerceAvailable ==
        true;
    ref.watch(clientPartnerProgramProvider);

    _MenuAction action(
      MenuSearchEntry key,
      IconData icon, {
      String? subtitleRu,
      String? subtitleZh,
      String? training,
    }) => _MenuAction(
      key: key,
      icon: icon,
      title: tr(context, ru: key.ru, zh: key.zh),
      subtitle: subtitleRu == null
          ? null
          : tr(context, ru: subtitleRu, zh: subtitleZh ?? subtitleRu),
      onTap: () => _openService(key),
      training: training,
    );

    final support = [
      action(MenuSearchEntry.support, Icons.support_agent_rounded),
      action(MenuSearchEntry.paymentChat, Icons.account_balance_wallet_rounded),
    ];
    final shipping = [
      action(
        MenuSearchEntry.tariffs,
        Icons.price_change_rounded,
        subtitleRu: 'Стоимость услуг и доставки',
        subtitleZh: '服务与运输费用',
        training: 'menu.tariffs',
      ),
      action(MenuSearchEntry.calculator, Icons.calculate_rounded),
      action(
        MenuSearchEntry.unlinkedTrack,
        Icons.manage_search_rounded,
        subtitleRu: 'Поиск по трек-номеру',
        subtitleZh: '按运单号搜索',
      ),
    ];
    final account = [
      action(MenuSearchEntry.profile, Icons.person_rounded),
      action(MenuSearchEntry.referral, Icons.card_giftcard_rounded),
      action(MenuSearchEntry.partner, Icons.handshake_rounded),
    ];
    final training = [
      action(
        MenuSearchEntry.training,
        Icons.school_rounded,
        training: 'menu.training',
      ),
      action(MenuSearchEntry.warehouseLesson, Icons.place_outlined),
      action(MenuSearchEntry.tracksLesson, Icons.inventory_2_outlined),
      action(MenuSearchEntry.assemblyLesson, Icons.layers_outlined),
    ];
    final rulesAndNews = [
      action(MenuSearchEntry.rules, Icons.rule_rounded),
      action(MenuSearchEntry.news, Icons.newspaper_rounded),
    ];
    final utilities = [
      if (!kIsWeb &&
          shouldShowManualUpdateMenu(
            isAndroid: isAndroidImpl(),
            isRustoreDistribution: UpdateService.isRustoreDistribution,
          ))
        _MenuAction(
          key: MenuSearchEntry.updates,
          icon: Icons.system_update_rounded,
          title: tr(
            context,
            ru: _updateCheckRunning
                ? 'Проверяем обновления…'
                : 'Проверить обновления',
            zh: _updateCheckRunning ? '正在检查更新…' : '检查更新',
          ),
          onTap: _updateCheckRunning ? null : _checkForUpdate,
        ),
      if (SentryConfig.verifyButtonEnabled)
        _MenuAction(
          key: MenuSearchEntry.sentry,
          icon: Icons.bug_report_rounded,
          title: 'Verify Sentry Setup',
          onTap: () => throw StateError('Sentry verify test exception'),
        ),
    ];

    return ScreenTranslationSection(
      enabled: widget.screenTranslationEnabled,
      actionBuilder: (context, launchTranslation, translationSupported) {
        final shopping = [
          action(
            MenuSearchEntry.selfBuyout,
            Icons.savings_rounded,
            subtitleRu: waitingForRates
                ? 'Ожидаем курсы'
                : 'Помощь с Alipay и WeChat Pay',
            subtitleZh: waitingForRates ? '等待汇率' : '协助使用 Alipay 和微信支付',
            training: 'menu.self-buyout',
          ),
          action(
            MenuSearchEntry.purchaseBlanks,
            Icons.description_rounded,
            subtitleRu: 'Выкуп товаров по ссылкам',
            subtitleZh: '通过链接代购商品',
          ),
          action(
            MenuSearchEntry.marketplace,
            Icons.storefront_rounded,
            subtitleRu: showStore ? '1688 · Taobao · Poizon' : null,
            subtitleZh: showStore ? '1688 · 淘宝 · 得物' : null,
          ),
          action(MenuSearchEntry.jointPurchases, Icons.shopping_bag_rounded),
          if (!kIsWeb)
            _MenuAction(
              key: MenuSearchEntry.translator,
              icon: Icons.translate_rounded,
              title: tr(
                context,
                ru: MenuSearchEntry.translator.ru,
                zh: MenuSearchEntry.translator.zh,
              ),
              subtitle: tr(context, ru: 'Перевод экрана', zh: '屏幕翻译'),
              onTap: !translationSupported
                  ? () => showMenuServiceUnavailable(
                      context,
                      MenuSearchEntry.translator,
                    )
                  : _checkingTranslationAccess || launchTranslation == null
                  ? null
                  : () => _openTranslator(context, launchTranslation),
            ),
        ];
        final sections = [
          (tr(context, ru: 'Доставка', zh: '运输'), shipping),
          (tr(context, ru: 'Покупки в Китае', zh: '中国采购'), shopping),
          (tr(context, ru: 'Аккаунт', zh: '账户'), account),
          (tr(context, ru: 'Инструкции', zh: '教程'), training),
          (tr(context, ru: 'Правила и новости', zh: '规则与新闻'), rulesAndNews),
        ];
        final searching = _query.isNotEmpty;
        final matches = searching
            ? [
                    ...support,
                    ...sections.expand((section) => section.$2),
                    ...utilities,
                  ]
                  .where(
                    (entry) => matchesMenuSearch(
                      _query,
                      entry.key,
                      title: entry.title,
                      subtitle: entry.subtitle ?? '',
                    ),
                  )
                  .toList()
            : const <_MenuAction>[];
        final window = MediaQuery.sizeOf(context);
        final keyboard = MediaQuery.viewInsetsOf(context).bottom;
        return Padding(
          padding: EdgeInsets.only(bottom: keyboard),
          child: Container(
            constraints: BoxConstraints(
              maxHeight: (window.height - keyboard) * 0.9,
            ),
            decoration: BoxDecoration(
              color: design.background,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(24),
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const CargoSheetHandle(bottom: 15),
                Flexible(
                  child: SingleChildScrollView(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: EdgeInsets.fromLTRB(
                      16,
                      0,
                      16,
                      24 + MediaQuery.paddingOf(context).bottom,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        AppSearchField(
                          key: const ValueKey('more-menu-search'),
                          cargo: true,
                          controller: _searchController,
                          hintText: tr(
                            context,
                            ru: 'Найти раздел или услугу',
                            zh: '查找页面或服务',
                          ),
                          onChanged: (value) =>
                              setState(() => _query = value.trim()),
                        ),
                        SizedBox(height: searching ? 14 : 12),
                        if (searching)
                          ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 142),
                            child: Align(
                              alignment: Alignment.topCenter,
                              child: matches.isEmpty
                                  ? Container(
                                      width: double.infinity,
                                      padding: const EdgeInsets.fromLTRB(
                                        13,
                                        13,
                                        13,
                                        16,
                                      ),
                                      constraints: const BoxConstraints(
                                        minHeight: 77,
                                      ),
                                      decoration: design.box(
                                        radius: 14,
                                        bubbleRadius: 20,
                                        raised: true,
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            tr(
                                              context,
                                              ru: 'Ничего не найдено',
                                              zh: '没有找到结果',
                                            ),
                                            style: design.text(
                                              15,
                                              FontWeight.w800,
                                              lineHeight: 21,
                                            ),
                                          ),
                                          const SizedBox(height: 5),
                                          Text(
                                            tr(
                                              context,
                                              ru: 'Введите другое название раздела.',
                                              zh: '请输入其他页面名称。',
                                            ),
                                            style: design.text(
                                              13,
                                              FontWeight.w600,
                                              color: design.secondary,
                                              lineHeight: 18,
                                            ),
                                          ),
                                        ],
                                      ),
                                    )
                                  : _MenuGroup(
                                      actions: matches,
                                      searchResults: true,
                                    ),
                            ),
                          )
                        else ...[
                          Container(
                            decoration: design.box(
                              color: design.muted,
                              radius: 12,
                              bubbleRadius: 27,
                            ),
                            child: IntrinsicHeight(
                              child: Row(
                                children: [
                                  Expanded(
                                    child: _MenuRow(
                                      action: support.first,
                                      compact: true,
                                    ),
                                  ),
                                  VerticalDivider(
                                    width: 1,
                                    indent: 12,
                                    endIndent: 12,
                                    color: design.border,
                                  ),
                                  Expanded(
                                    child: _MenuRow(
                                      action: support.last,
                                      compact: true,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          for (final (title, actions) in sections) ...[
                            const SizedBox(height: 18),
                            Text(
                              title,
                              style: design.text(
                                17,
                                FontWeight.w800,
                                lineHeight: 22,
                              ),
                            ),
                            const SizedBox(height: 6),
                            _MenuGroup(actions: actions),
                          ],
                          if (utilities.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            _MenuGroup(actions: utilities),
                          ],
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _MenuAction {
  const _MenuAction({
    required this.key,
    required this.icon,
    required this.title,
    required this.onTap,
    this.subtitle,
    this.training,
  });
  final MenuSearchEntry key;
  final IconData icon;
  final String title;
  final String? subtitle;
  final String? training;
  final VoidCallback? onTap;
}

class _MenuGroup extends StatelessWidget {
  const _MenuGroup({required this.actions, this.searchResults = false});

  final List<_MenuAction> actions;
  final bool searchResults;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final bubbleSearchResults = design.bubble && searchResults;
    final group = Material(
      color: bubbleSearchResults ? design.inputSurface : design.surface,
      shape: RoundedRectangleBorder(
        borderRadius: design.corners(14, searchResults ? 20 : 24),
        side: BorderSide(
          color: bubbleSearchResults ? design.inputBorder : design.border,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (final (index, action) in actions.indexed) ...[
            if (index > 0)
              Divider(
                indent: 44,
                endIndent: 14,
                height: 1,
                color: design.border,
              ),
            if (action.training case final String id)
              TrainingTarget(
                id: id,
                child: _MenuRow(action: action),
              )
            else
              _MenuRow(action: action),
          ],
        ],
      ),
    );
    return bubbleSearchResults ? group : design.withCardShadow(group);
  }
}

class _MenuRow extends StatelessWidget {
  const _MenuRow({required this.action, this.compact = false});
  final _MenuAction action;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: action.onTap,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: compact
                ? 52
                : action.subtitle == null
                ? 49
                : 56,
          ),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 10 : 12,
              vertical: 7,
            ),
            child: Row(
              children: [
                SizedBox(
                  width: 19,
                  child: Center(
                    child: switch (action.key) {
                      MenuSearchEntry.support => CargoIcon(
                        'menuSupport',
                        color: design.ink,
                      ),
                      MenuSearchEntry.paymentChat => CargoIcon(
                        'menuPayment',
                        color: design.ink,
                      ),
                      MenuSearchEntry.tariffs => CargoIcon(
                        'menuTariffs',
                        color: design.ink,
                      ),
                      MenuSearchEntry.calculator => CargoIcon(
                        'menuCalculator',
                        color: design.ink,
                      ),
                      MenuSearchEntry.unlinkedTrack => CargoIcon(
                        'menuNocode',
                        color: design.ink,
                      ),
                      MenuSearchEntry.selfBuyout => CargoIcon(
                        'menuSelfBuyout',
                        color: design.ink,
                      ),
                      MenuSearchEntry.purchaseBlanks => CargoIcon(
                        'menuPurchase',
                        color: design.ink,
                      ),
                      MenuSearchEntry.marketplace => CargoIcon(
                        'menuStore',
                        color: design.ink,
                      ),
                      MenuSearchEntry.jointPurchases => CargoIcon(
                        'menuJoint',
                        color: design.ink,
                      ),
                      MenuSearchEntry.translator => CargoIcon(
                        'menuTranslator',
                        color: design.ink,
                        width: 19,
                        height: 18,
                      ),
                      MenuSearchEntry.profile => CargoIcon(
                        'menuProfile',
                        color: design.ink,
                      ),
                      MenuSearchEntry.referral => CargoIcon(
                        'menuReferral',
                        color: design.ink,
                      ),
                      MenuSearchEntry.partner => CargoIcon(
                        'menuPartner',
                        color: design.ink,
                      ),
                      MenuSearchEntry.training => CargoIcon(
                        'menuTraining',
                        color: design.ink,
                      ),
                      MenuSearchEntry.rules => CargoIcon(
                        'menuRules',
                        color: design.ink,
                      ),
                      MenuSearchEntry.warehouseLesson => CargoIcon(
                        'helpMarker',
                        color: design.ink,
                      ),
                      MenuSearchEntry.tracksLesson => CargoIcon(
                        'helpBox',
                        color: design.ink,
                      ),
                      MenuSearchEntry.assemblyLesson => CargoIcon(
                        'helpLayers',
                        color: design.ink,
                      ),
                      MenuSearchEntry.news => CargoIcon(
                        'menuNews',
                        color: design.ink,
                      ),
                      _ => Icon(action.icon, size: 18, color: design.ink),
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        action.title,
                        style: design.text(
                          compact ? 13.5 : 15,
                          FontWeight.w800,
                        ),
                      ),
                      if (action.subtitle case final String subtitle) ...[
                        const SizedBox(height: 3),
                        Text(
                          subtitle,
                          style: design.text(
                            12,
                            FontWeight.w600,
                            color: design.secondary,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (!compact)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: CargoIcon(
                      'chevron',
                      width: 6,
                      color: design.secondary,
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

@visibleForTesting
bool shouldShowManualUpdateMenu({
  required bool isAndroid,
  required bool isRustoreDistribution,
}) => isAndroid && !isRustoreDistribution;
