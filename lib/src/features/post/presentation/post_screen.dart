import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/ui/app_skeleton.dart';
import '../../../core/ui/blurred_modal_bottom_sheet.dart';
import '../../../core/utils/locale_text.dart';
import '../../home/presentation/home_agent_contacts_card.dart';
import '../../otcommerce/presentation/otcommerce_access_gate.dart';
import '../../otcommerce/presentation/otcommerce_shop_screen.dart';
import '../../otcommerce/presentation/otcommerce_pricing_scope.dart';
import '../../profile/data/profile_provider.dart';
import '../../support/presentation/support_chat_screen.dart';
import '../data/post_api.dart';
import 'cargo_post_entry.dart';
import 'post_calculator.dart';
import 'post_design.dart';
import 'post_home.dart';
import 'post_mode_transition.dart';
import 'post_shipments.dart';
import 'post_tracks.dart';
import 'post_widgets.dart';

class PostScreen extends ConsumerStatefulWidget {
  const PostScreen({super.key, this.initialTab});
  final String? initialTab;
  @override
  ConsumerState<PostScreen> createState() => _PostScreenState();
}

class _PostScreenState extends ConsumerState<PostScreen> {
  late PostTab _tab = _initial();
  PostTab _initial() =>
      PostTab.mobileTabs
          .where(
            (tab) =>
                tab.name == widget.initialTab &&
                tab != PostTab.support &&
                tab != PostTab.more,
          )
          .firstOrNull ??
      PostTab.home;
  @override
  void didUpdateWidget(PostScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialTab != widget.initialTab) {
      _tab = _initial();
      _events = widget.initialTab == PostTab.events.name;
      _openMore = widget.initialTab == PostTab.more.name;
    }
  }

  late bool _openMore = widget.initialTab == PostTab.more.name;
  int _version = 0;
  late bool _events = widget.initialTab == PostTab.events.name;

  void _reload() {
    if (!mounted) return;
    ref.invalidate(postOverviewProvider);
    setState(() => _version++);
  }

  void _cargo() => PostModeTransition.toCargo(context, restorePrevious: true);

  void _select(PostTab value) {
    if (value == PostTab.more) {
      showPostMore(
        context,
        onCargo: _cargo,
        onSelect: (tab) {
          if (_events || tab != _tab) _select(tab);
        },
      );
      return;
    }
    if (value == PostTab.profile) {
      context.push('/post/passport');
      return;
    }
    if (value == PostTab.support) {
      Navigator.of(
        context,
      ).push<void>(MaterialPageRoute(builder: (_) => const PostSupport()));
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    if (value == PostTab.home) ref.invalidate(postOverviewProvider);
    setState(() {
      if (value == PostTab.events) {
        _events = true;
        return;
      }
      if (_tab == PostTab.home && value == PostTab.home) _version++;
      _events = false;
      _tab = value;
    });
  }

  Widget _body(PostRecord data, PostTab active) {
    return switch (active) {
      PostTab.events => PostEvents(
        onBack: () => setState(() => _events = false),
        onTracks: () => _select(PostTab.tracks),
        onShipments: () => _select(PostTab.shipments),
      ),
      PostTab.tracks => PostTracks(
        key: ValueKey('tracks-$_version'),
        config: data,
        changed: _reload,
      ),
      PostTab.shipments => PostShipments(
        key: ValueKey('shipments-$_version'),
        config: data,
        changed: _reload,
      ),
      PostTab.shop =>
        postShopAvailable(data)
            ? Padding(
                padding: EdgeInsets.only(
                  top: PostDesign(context).wide ? 0 : 13,
                ),
                child: const OtcommerceAccessGate(
                  child: OtcommerceShopScreen(postDelivery: true),
                ),
              )
            : ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  PostSetupNotice(onRefresh: _reload),
                  if (data['hasHistory'] == true)
                    TextButton(
                      onPressed: () =>
                          context.push('/shop/orders?delivery=post'),
                      child: Text(
                        tr(
                          context,
                          ru: 'Заказы магазина с доставкой POST',
                          zh: 'POST 配送商城订单',
                        ),
                      ),
                    ),
                ],
              ),
      _ => PostHome(
        onShop: () => _select(PostTab.shop),
        key: ValueKey('home-$_version'),
        data: data,
        changed: _reload,
        onCargo: _cargo,
        onEvents: () => _select(PostTab.events),
        onCalculator: () => Navigator.of(context).push<void>(
          MaterialPageRoute(builder: (_) => PostCalculator(data: data)),
        ),
        onTracks: () => _select(PostTab.tracks),
        onShipments: () => _select(PostTab.shipments),
      ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final config = ref.watch(postOverviewProvider);
    final active = _events ? PostTab.events : _tab;
    final visible = ref.watch(cargoPostVisibleProvider);
    if (_openMore && config.hasValue) {
      _openMore = false;
      if (visible && !PostDesign(context).wide) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _select(PostTab.more);
        });
      }
    }
    return PostPage(
      root: true,
      tab: active,
      navigation: visible,
      loadingNavigation: config.isLoading && !visible,
      onSelect: _select,
      onCargo: _cargo,
      bottomNavigationBar:
          visible && MediaQuery.viewInsetsOf(context).bottom == 0
          ? PostNavigationBar(tab: _tab, select: _select)
          : null,
      child: config.when(
        skipLoadingOnRefresh: true,
        loading: () => _PostTabLoading(tab: active),
        error: (e, _) => Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Text(postErrorText(context, e), textAlign: TextAlign.center),
                TextButton(
                  onPressed: _reload,
                  child: Text(tr(context, ru: 'Попробовать снова', zh: '重试')),
                ),
              ],
            ),
          ),
        ),
        data: (data) => visible
            ? _body(data, active)
            : Center(
                child: Text(
                  tr(
                    context,
                    ru: '2A Post пока недоступен',
                    zh: '2A Post 暂未开通',
                  ),
                ),
              ),
      ),
    );
  }
}

class _PostTabLoading extends StatelessWidget {
  const _PostTabLoading({required this.tab});
  final PostTab tab;

  @override
  Widget build(BuildContext context) {
    final d = PostDesign(context);
    if (tab == PostTab.home) return const PostHomeLoading();
    if (tab == PostTab.shop) {
      return Padding(
        padding: EdgeInsets.only(top: d.wide ? 0 : 13),
        child: const StorePageSkeleton(postDelivery: true),
      );
    }
    final tracks = tab == PostTab.tracks;
    final title = tracks
        ? tr(context, ru: 'Трек-номера', zh: '运单号')
        : tab.label(context);
    final list = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (tracks) ...[
          const AppSkeleton(
            kind: SkeletonKind.row,
            post: true,
            height: 95,
            count: 2,
          ),
          const SizedBox(height: 14),
        ],
        AppSkeleton(post: true, height: tracks ? (d.wide ? 350 : 384) : 360),
      ],
    );
    return ListView(
      padding: d.wide ? EdgeInsets.zero : const EdgeInsets.all(16),
      children: [
        if (d.wide) PostWideTitle(title) else PostSectionTitle(title),
        SizedBox(height: d.wide ? 31 : 17),
        if (tab == PostTab.events)
          Align(
            alignment: Alignment.centerLeft,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: const AppSkeleton(kind: SkeletonKind.row, post: true),
            ),
          )
        else if (d.desktop)
          Row(
            spacing: 20,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 486, child: list),
              const Expanded(
                flex: 650,
                child: AppSkeleton(kind: SkeletonKind.detail, post: true),
              ),
            ],
          )
        else
          list,
      ],
    );
  }
}

// Keep shop deep links within the same delivery mode and access scope.
class PostStorePage extends ConsumerWidget {
  const PostStorePage({
    super.key,
    required this.child,
    this.orders = false,
    this.product = false,
  });
  final Widget child;
  final bool orders, product;

  Widget _loading(BuildContext context) {
    final route = GoRouter.maybeOf(context)?.state.name;
    if (orders) {
      return ListView(
        padding: PostDesign(context).wide
            ? EdgeInsets.zero
            : const EdgeInsets.symmetric(horizontal: 16),
        children: [
          AppSkeleton(
            kind: route == 'otcommerce-order-detail'
                ? SkeletonKind.detail
                : SkeletonKind.list,
            post: true,
          ),
        ],
      );
    }
    return StorePageSkeleton(
      postDelivery: true,
      product: product,
      cart: route == 'otcommerce-basket',
      seller: route == 'otcommerce-seller',
      favorites: route == 'otcommerce-favorites',
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final overview = ref.watch(postOverviewProvider);
    final data = overview.value;
    final allowed =
        postShopAvailable(data) ||
        (orders && data?['visible'] != false && data?['hasHistory'] == true);
    void select(PostTab tab) {
      if (tab == PostTab.more) {
        showPostMore(context, onSelect: select);
      } else if (tab == PostTab.support) {
        Navigator.of(
          context,
        ).push<void>(MaterialPageRoute(builder: (_) => const PostSupport()));
      } else if (tab == PostTab.profile) {
        context.push('/post/passport');
      } else {
        navigatePostTab(context, tab);
      }
    }

    return PostPage(
      tab: PostTab.shop,
      bottomNavigationBar: MediaQuery.viewInsetsOf(context).bottom > 0
          ? null
          : PostNavigationBar(tab: PostTab.shop, select: select),
      child: allowed
          ? OtcommercePricingScope(child: child)
          : overview.isLoading
          ? _loading(context)
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (product && !PostDesign(context).wide)
                  PostSectionTitle(
                    tr(context, ru: 'Товар', zh: '商品'),
                    onBack: () => context.canPop()
                        ? context.pop()
                        : context.go('/post?tab=shop'),
                  ),
                if (overview.hasError) ...[
                  Text(postErrorText(context, overview.error!)),
                  TextButton(
                    onPressed: () => ref.invalidate(postOverviewProvider),
                    child: Text(tr(context, ru: 'Повторить', zh: '重试')),
                  ),
                ] else
                  Text(
                    tr(
                      context,
                      ru: '2A Post пока недоступен',
                      zh: '2A Post 暂未开通',
                    ),
                  ),
              ],
            ),
    );
  }
}

class PostSupport extends ConsumerStatefulWidget {
  const PostSupport({super.key});

  @override
  ConsumerState<PostSupport> createState() => _PostSupportState();
}

class _PostSupportState extends ConsumerState<PostSupport> {
  // Keep the composer, current reply and attachments when the layout changes.
  final _chatKey = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final chat = SupportChatScreen(key: _chatKey, standalone: true, post: true);
    final d = PostDesign(context);
    final agent = ref.watch(clientProfileProvider).value?.agent;
    if (d.wide) {
      final panel = Container(
        clipBehavior: Clip.antiAlias,
        decoration: d.card(),
        child: chat,
      );
      return PostPage(
        tab: PostTab.support,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PostWideTitle(tr(context, ru: 'Чат поддержки', zh: '客服聊天')),
            const SizedBox(height: 31),
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(bottom: d.desktop ? 8 : 0),
                      child: panel,
                    ),
                  ),
                  if (d.desktop) ...[
                    const SizedBox(width: 20),
                    SizedBox(
                      width: 296,
                      child: ListView(
                        padding: EdgeInsets.zero,
                        children: [
                          PostCard(
                            padding: const EdgeInsets.fromLTRB(16, 16, 16, 19),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  tr(
                                    context,
                                    ru: 'Помощь с доставкой',
                                    zh: '配送帮助',
                                  ),
                                  style: d.text(
                                    19,
                                    FontWeight.w800,
                                    height: 23 / 19,
                                  ),
                                ),
                                const SizedBox(height: 13),
                                Text(
                                  tr(
                                    context,
                                    ru: 'Трек и обновления доступны в карточке отправки.',
                                    zh: '运单号与物流动态可在包裹详情中查看。',
                                  ),
                                  style: d.text(
                                    14,
                                    FontWeight.w500,
                                    color: d.secondary,
                                    height: 20 / 14,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                PostWideButton(
                                  tr(context, ru: 'Мои отправки', zh: '我的包裹'),
                                  outlined: true,
                                  onPressed: () => navigatePostTab(
                                    context,
                                    PostTab.shipments,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (agent != null && agent.hasCompanyContacts) ...[
                            const SizedBox(height: 16),
                            HomeAgentContactsCard(agent: agent),
                          ],
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      );
    }
    return PostPage(
      tab: PostTab.support,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 1, 16, 5),
            child: Row(
              spacing: 10,
              children: [
                IconButton.outlined(
                  tooltip: tr(context, ru: 'Назад', zh: '返回'),
                  onPressed: () => Navigator.of(context).pop(),
                  style: IconButton.styleFrom(
                    minimumSize: const Size(38, 44),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    padding: EdgeInsets.zero,
                    backgroundColor: d.surface,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(d.bubble ? 22 : 8),
                    ),
                    side: BorderSide(color: d.border),
                  ),
                  icon: PostIcon('back', color: d.secondary),
                ),
                Expanded(
                  child: Text(
                    tr(context, ru: 'Чат поддержки', zh: '客服聊天'),
                    style: d.text(23, FontWeight.w800),
                  ),
                ),
                if (agent != null && agent.hasCompanyContacts)
                  Builder(
                    builder: (context) => OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(84, 44),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        backgroundColor: d.surface,
                        side: BorderSide(color: d.border),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(
                            d.bubble ? 22 : 8,
                          ),
                        ),
                      ),
                      onPressed: () => showBlurredModalBottomSheet<void>(
                        context: context,
                        builder: (_) => SingleChildScrollView(
                          padding: const EdgeInsets.all(16),
                          child: HomeAgentContactsCard(agent: agent),
                        ),
                      ),
                      child: Text(
                        tr(context, ru: 'Контакты', zh: '联系方式'),
                        style: d.text(12, FontWeight.w800),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(child: chat),
        ],
      ),
    );
  }
}
