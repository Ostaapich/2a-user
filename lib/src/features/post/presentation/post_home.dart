import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';

import '../../../core/ui/app_skeleton.dart';
import '../../../core/ui/blurred_modal_bottom_sheet.dart';
import '../../../core/utils/locale_text.dart';
import '../../home/data/current_cny_rate_provider.dart';
import '../data/post_api.dart';
import '../data/post_recent_events.dart';
import 'post_design.dart';
import 'post_shipment.dart';
import 'post_widgets.dart';

part 'post_events.dart';
part 'post_wide_home.dart';

/// The postage label is local artwork. Only the account cards need placeholders.
class PostHomeLoading extends StatelessWidget {
  const PostHomeLoading({super.key});

  @override
  Widget build(BuildContext context) {
    final d = PostDesign(context);
    const rates = _Rates(pending: true);
    const warehouse = AppSkeleton(
      kind: SkeletonKind.summary,
      height: 157,
      post: true,
    );
    final passport = AppSkeleton(
      kind: d.wide ? SkeletonKind.summary : SkeletonKind.row,
      count: 1,
      post: true,
      height: d.wide ? 157 : 70,
    );
    final calculator = AppSkeleton(
      kind: d.wide ? SkeletonKind.summary : SkeletonKind.row,
      count: 1,
      post: true,
      height: d.desktop
          ? 157
          : d.wide
          ? 136
          : 70,
    );
    final events = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 48,
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(
              _eventsTitle(context),
              style: d.text(d.wide ? 21 : 19, FontWeight.w800),
            ),
          ),
        ),
        _loadingEvents(d, compact: true),
      ],
    );
    return ListView(
      physics: const NeverScrollableScrollPhysics(),
      padding: d.wide
          ? EdgeInsets.zero
          : const EdgeInsets.fromLTRB(16, 15, 16, 25),
      children: _homeBlocks(
        context,
        warehouse: warehouse,
        passport: passport,
        calculator: calculator,
        rates: rates,
        shop: const AppSkeleton(
          kind: SkeletonKind.row,
          height: 72,
          count: 1,
          post: true,
        ),
        cargo: const AppSkeleton(
          kind: SkeletonKind.row,
          height: 72,
          count: 1,
          post: true,
        ),
        events: events,
      ),
    );
  }
}

class PostHome extends ConsumerStatefulWidget {
  const PostHome({
    super.key,
    this.onEvents,
    required this.data,
    required this.changed,
    required this.onCargo,
    required this.onShop,
    required this.onCalculator,
    required this.onTracks,
    required this.onShipments,
  });

  final PostRecord data;
  final VoidCallback? onEvents;
  final VoidCallback changed;
  final VoidCallback onCargo;
  final VoidCallback onShop;
  final VoidCallback onCalculator;
  final VoidCallback onTracks;
  final VoidCallback onShipments;

  @override
  ConsumerState<PostHome> createState() => _PostHomeState();
}

class _PostHomeState extends ConsumerState<PostHome> {
  bool _events = false;

  Future<void> _refresh() async {
    ref.invalidate(postRecentEventsProvider);
    if (ref.read(postAccountProvider) != null) {
      ref.invalidate(currentCnyRateProvider);
    }
    widget.changed();
    try {
      await ref.read(postOverviewProvider.future);
    } catch (_) {
      // PostScreen owns the overview error and retry.
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = PostDesign(context);
    final data = widget.data;
    final setup = data['setupRequired'] == true;
    final enabled = postEnabled(data);
    final passport = postRecord(data['passport']);
    final verified = passport['status'] == 'approved';
    if (_events) {
      return PostEvents(
        onBack: () => setState(() => _events = false),
        onTracks: widget.onTracks,
        onShipments: widget.onShipments,
      );
    }
    final warehouse = _Warehouse(data: data, refresh: _refresh);
    final passportCard = _Action(
      icon: 'passport',
      label: passport.isEmpty
          ? tr(context, ru: 'Заполнить данные', zh: '填写资料')
          : tr(context, ru: 'Открыть данные', zh: '查看资料'),
      color: verified ? d.accent : d.warning,
      title: tr(context, ru: 'Паспортные данные', zh: '护照资料'),
      detail: setup
          ? tr(context, ru: 'Будут доступны после настройки', zh: '设置完成后可填写')
          : verified
          ? tr(context, ru: 'Заполнены', zh: '已填写')
          : passport.isEmpty
          ? tr(context, ru: 'Нужно заполнить для отправки', zh: '寄件前请填写')
          : postState(context, passport['status']?.toString()),
      onTap: setup || (!enabled && passport.isEmpty)
          ? null
          : () async {
              await context.push('/post/passport');
              if (mounted) widget.changed();
            },
    );
    final calculator = _Action(
      icon: 'calculator',
      label: tr(context, ru: 'Рассчитать доставку', zh: '计算运费'),
      color: d.accent,
      title: tr(context, ru: 'Тарифы и калькулятор', zh: '运费与计算器'),
      detail: enabled
          ? (d.wide
                ? tr(
                    context,
                    ru: 'Вес, габариты и город получения',
                    zh: '重量、尺寸和收货城市',
                  )
                : tr(
                    context,
                    ru: 'Рассчитать стоимость доставки',
                    zh: '估算配送费用',
                  ))
          : tr(context, ru: 'Расчёт пока недоступен', zh: '暂无运费估算'),
      onTap: enabled ? widget.onCalculator : null,
    );
    final events = _RecentEvents(
      onOpen: widget.onEvents ?? () => setState(() => _events = true),
      onTracks: widget.onTracks,
      onShipments: widget.onShipments,
    );
    return RefreshIndicator(
      onRefresh: _refresh,
      color: d.accent,
      child: ListView(
        key: const PageStorageKey('post.home'),
        physics: const AlwaysScrollableScrollPhysics(),
        padding: d.wide
            ? EdgeInsets.zero
            : const EdgeInsets.fromLTRB(16, 15, 16, 25),
        children: _homeBlocks(
          context,
          notice: postInDevelopment(data)
              ? _PostDevelopmentNotice(pilot: enabled)
              : null,
          warehouse: warehouse,
          passport: passportCard,
          calculator: calculator,
          events: events,
          shop: ShopBanner(onTap: widget.onShop),
          cargo: PostModeBanner(toPost: false, onTap: widget.onCargo),
        ),
      ),
    );
  }
}

class _PostDevelopmentNotice extends StatelessWidget {
  const _PostDevelopmentNotice({required this.pilot});
  final bool pilot;

  @override
  Widget build(BuildContext context) {
    final d = PostDesign(context);
    final compact = MediaQuery.sizeOf(context).width < 360;
    return Semantics(
      container: true,
      liveRegion: true,
      child: Container(
        key: const ValueKey('post.development'),
        padding: EdgeInsets.all(
          d.wide
              ? 20
              : compact
              ? 12
              : 16,
        ),
        decoration: d
            .card(
              color: Color.alphaBlend(
                d.warning.withValues(alpha: 0.10),
                d.surface,
              ),
              shadow: false,
            )
            .copyWith(
              border: Border.all(color: d.warning.withValues(alpha: 0.52)),
            ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: compact ? 10 : 14,
          children: [
            Container(
              padding: EdgeInsets.all(compact ? 7 : 10),
              decoration: BoxDecoration(
                color: d.warning.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(d.controlRadius),
              ),
              child: PostIcon(
                'clock',
                size: compact ? 19 : 24,
                color: d.warning,
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 5,
                children: [
                  Text(
                    tr(context, ru: 'Post в разработке', zh: 'Post 功能开发中'),
                    style: d.text(
                      d.wide ? 23 : 19,
                      FontWeight.w800,
                      color: d.warning,
                    ),
                  ),
                  Text(
                    pilot
                        ? tr(
                            context,
                            ru: 'У вас есть тестовый доступ. Добавленные треки и отправки сохраняются.',
                            zh: '您已获得试用权限。添加的运单和包裹会实际保存。',
                          )
                        : tr(
                            context,
                            ru: 'Сейчас доступен предварительный просмотр. Добавлять треки и отправлять посылки можно будет после запуска.',
                            zh: '目前仅供预览。Post 上线后即可添加运单和寄送包裹。',
                          ),
                    style: d.text(
                      d.wide ? 16 : 14,
                      FontWeight.w600,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Surface extends StatelessWidget {
  const _Surface({
    required this.child,
    this.onTap,
    this.radius,
    this.color,
    this.shadow,
  });
  final bool? shadow;
  final Widget child;
  final VoidCallback? onTap;
  final double? radius;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final d = PostDesign(context);
    final decoration = d.card(radius: radius, color: color, shadow: shadow);
    return DecoratedBox(
      decoration: decoration,
      child: Material(
        type: MaterialType.transparency,
        borderRadius: decoration.borderRadius,
        clipBehavior: Clip.antiAlias,
        child: onTap == null
            ? child
            : Semantics(
                button: true,
                child: InkWell(onTap: onTap, child: child),
              ),
      ),
    );
  }
}

class _PostageLabel extends StatelessWidget {
  const _PostageLabel();

  @override
  Widget build(BuildContext context) {
    final d = PostDesign(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final fraction = ((width - 288) / 70).clamp(0.0, 1.0);
        final size = 23 + 9 * fraction;
        final stampSize = 71 + 8 * fraction;
        final barcode =
            width >= 320 && MediaQuery.textScalerOf(context).scale(13) <= 15;
        return DecoratedBox(
          decoration: BoxDecoration(
            color: d.bubble ? const Color(0xffaef4d8) : const Color(0xffa0f3c8),
            borderRadius: BorderRadius.circular(d.radius),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 118),
                child: Stack(
                  children: [
                    Padding(
                      padding: EdgeInsets.fromLTRB(16, 14, stampSize + 8, 13),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const _PostageRoute(),
                          const SizedBox(height: 8),
                          Text(
                            tr(
                              context,
                              ru: 'Из Китая\nдо вашей двери',
                              zh: '从中国\n送到您家',
                            ),
                            style: d.text(
                              size,
                              FontWeight.w800,
                              color: d.deep,
                              height: (26 + 8 * fraction) / size,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Positioned(
                      right: 8,
                      top: 41,
                      child: SvgPicture.asset(
                        'assets/images/2a_post/home_stamp.svg',
                        width: stampSize,
                        excludeFromSemantics: true,
                      ),
                    ),
                  ],
                ),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 14),
                child: CustomPaint(
                  size: Size.fromHeight(1),
                  painter: _Perforation(6),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 11, 15, 16),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        tr(
                          context,
                          ru: 'Доставка от одного товара\nс таможенным оформлением',
                          zh: '单件起运，含清关服务',
                        ),
                        style: d.text(
                          13,
                          FontWeight.w700,
                          color: d.deep,
                          height: 16 / 13,
                        ),
                      ),
                    ),
                    if (barcode)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Row(
                          spacing: 2,
                          children: [
                            for (int i = 0; i < 23; i++)
                              SizedBox(
                                width: const <double>[
                                  1,
                                  2,
                                  1,
                                  3,
                                  1,
                                  1,
                                  2,
                                  3,
                                ][i % 8],
                                height: 20,
                                child: const ColoredBox(
                                  color: Color(0xff487762),
                                ),
                              ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Warehouse extends StatefulWidget {
  const _Warehouse({required this.data, required this.refresh});
  final PostRecord data;
  final Future<void> Function() refresh;

  @override
  State<_Warehouse> createState() => _WarehouseState();
}

class _WarehouseState extends State<_Warehouse> {
  Timer? _reset;
  bool _copied = false;
  bool _busy = false;

  @override
  void dispose() {
    _reset?.cancel();
    super.dispose();
  }

  Future<void> _copy(
    String address,
    String contact,
    String phone,
    List<PostRecord> codes,
  ) async {
    if (_busy || codes.isEmpty) return;
    final data = widget.data;
    _busy = true;
    try {
      final code = codes.length == 1
          ? codes.single['code'] as String
          : await showBlurredModalBottomSheet<String>(
              context: context,
              useRootNavigator: true,
              builder: (context) => ListView(
                shrinkWrap: true,
                children: [
                  for (final row in codes)
                    ListTile(
                      title: Text(
                        tr(
                          context,
                          ru: 'Скопировать с кодом ${row['code']}',
                          en: 'Copy with ${row['code']}',
                          be: 'Скапіраваць з кодам ${row['code']}',
                          zh: '复制地址及客户编号 ${row['code']}',
                        ),
                      ),
                      onTap: () => Navigator.pop(context, row['code']),
                    ),
                ],
              ),
            );
      if (!mounted || code == null || !identical(widget.data, data)) return;
      await Clipboard.setData(
        ClipboardData(
          text: [
            address,
            [contact, code].where((s) => s.isNotEmpty).join(' '),
            phone,
          ].where((s) => s.isNotEmpty).join('\n'),
        ),
      );
      if (!mounted || !identical(widget.data, data)) return;
      _reset?.cancel();
      setState(() => _copied = true);
      _reset = Timer(const Duration(seconds: 2), () {
        if (mounted) setState(() => _copied = false);
      });
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            tr(
              context,
              ru: 'Не удалось скопировать адрес. Выделите его и скопируйте вручную.',
              zh: '复制失败，请选中地址并手动复制。',
            ),
          ),
        ),
      );
    } finally {
      _busy = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = PostDesign(context);
    final data = widget.data;
    final setup = data['setupRequired'] == true;
    final warehouse = postRecord(data['warehouse']);
    final address = warehouse['address']?.toString().trim() ?? '';
    final contact = warehouse['contact']?.toString().trim() ?? '';
    final phone = warehouse['phone']?.toString().trim() ?? '';
    final details = [contact, phone].where((s) => s.isNotEmpty).join(' · ');
    final codes = postClientCodes(data);
    final allowCopy =
        postEnabled(data) && address.isNotEmpty && codes.isNotEmpty;
    final hint = setup
        ? tr(context, ru: '2A POST ещё не настроен', zh: '2A POST 尚未配置完成')
        : address.isEmpty
        ? tr(context, ru: 'Адрес склада пока недоступен', zh: '暂无仓库地址')
        : address;
    final description = setup
        ? tr(
            context,
            ru: 'После настройки склада и тарифа можно будет оформлять отправки.',
            zh: '仓库和运费设置完成后即可创建包裹。',
          )
        : !allowCopy
        ? tr(
            context,
            ru: 'Уточните данные у поддержки и обновите страницу.',
            zh: '请联系客服确认信息并刷新页面。',
          )
        : details;
    final label = !allowCopy
        ? tr(context, ru: 'Обновить', zh: '刷新')
        : _copied
        ? tr(context, ru: 'Адрес скопирован', zh: '地址已复制')
        : tr(context, ru: 'Скопировать адрес', zh: '复制地址');
    void activate() {
      if (allowCopy) {
        _copy(address, contact, phone, codes);
      } else {
        widget.refresh();
      }
    }

    if (d.wide) {
      return _WideHomeCard(
        title: tr(context, ru: 'Адрес склада 2A Post', zh: '2A Post 仓库地址'),
        icon: 'pin',
        color: d.accent,
        body: SelectionArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(hint, style: d.text(14, FontWeight.w700, height: 17 / 14)),
              if (description.isNotEmpty) ...[
                const SizedBox(height: 5),
                Text(
                  description,
                  style: d.text(
                    13,
                    FontWeight.w500,
                    color: d.secondary,
                    height: 15 / 13,
                  ),
                ),
              ],
            ],
          ),
        ),
        action: Semantics(
          liveRegion: true,
          child: allowCopy && _copied
              ? Padding(
                  padding: const EdgeInsets.fromLTRB(2, 17, 0, 8),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 9,
                    children: [
                      const PostIcon('check', size: 19),
                      Flexible(
                        child: Text(
                          label,
                          style: d.text(
                            14,
                            FontWeight.w800,
                            color: d.accent,
                            height: 17 / 14,
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              : PostWideButton(
                  label,
                  onPressed: activate,
                  outlined: true,
                  width: 186,
                  icon: allowCopy ? 'copy' : null,
                ),
        ),
      );
    }
    return _Surface(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 13, 12, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      PostIcon('pin', size: 22, color: d.accent),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          tr(
                            context,
                            ru: 'Адрес склада 2A Post',
                            zh: '2A Post 仓库地址',
                          ),
                          style: d.text(18, FontWeight.w800, height: 21 / 18),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SelectionArea(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          hint,
                          style: d.text(14, FontWeight.w700, height: 17 / 14),
                        ),
                        if (description.isNotEmpty) ...[
                          const SizedBox(height: 3),
                          Text(
                            description,
                            style: d.text(
                              13,
                              FontWeight.w500,
                              color: d.secondary,
                              height: 15 / 13,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 9),
                  Divider(color: d.border, height: 1, thickness: 1),
                ],
              ),
            ),
            const SizedBox(height: 9),
            _Surface(
              radius: d.bubble ? 17 : 7,
              shadow: false,
              color: _copied && allowCopy ? d.success : d.inset,
              onTap: activate,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 11,
                ),
                child: Row(
                  children: [
                    if (allowCopy)
                      PostIcon(_copied ? 'check' : 'copy', color: d.accent)
                    else
                      Icon(Icons.refresh, size: 20, color: d.accent),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Semantics(
                        liveRegion: true,
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 1),
                          child: Text(
                            label,
                            style: d.text(14, FontWeight.w800, height: 17 / 14),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Action extends StatelessWidget {
  const _Action({
    required this.icon,
    required this.color,
    required this.title,
    required this.detail,
    required this.label,
    required this.onTap,
  });
  final String icon;
  final Color color;
  final String title;
  final String detail;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final d = PostDesign(context);
    final calc = icon == 'calculator';
    if (d.wide) {
      return _WideHomeCard(
        title: title,
        icon: icon,
        color: color,
        body: Text(
          detail,
          style: d.text(
            14,
            calc ? FontWeight.w500 : FontWeight.w700,
            color: calc ? d.secondary : color,
            height: 17 / 14,
          ),
        ),
        action: PostWideButton(
          label,
          outlined: !calc,
          width: calc ? 184 : 173,
          onPressed: onTap,
        ),
      );
    }
    final picture = PostIcon(icon, color: color, size: 21);
    final small = calc && MediaQuery.sizeOf(context).width <= 320;
    return _Surface(
      onTap: onTap,
      child: Padding(
        padding: calc
            ? const EdgeInsets.fromLTRB(12, 12, 9, 15)
            : const EdgeInsets.fromLTRB(13, 13, 10, 28),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (calc)
              Container(
                margin: const EdgeInsets.only(top: 2),
                width: 37,
                height: 37,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(d.bubble ? 18 : 8),
                  color: d.bubble ? const Color(0xffddf6ef) : d.success,
                ),
                child: Center(child: picture),
              )
            else
              Padding(padding: const EdgeInsets.only(top: 1), child: picture),
            SizedBox(width: calc ? 9 : 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: d.text(16, FontWeight.w800, height: 19 / 16),
                  ),
                  SizedBox(height: calc ? 5 : 4),
                  Text(
                    detail,
                    style: d.text(
                      small ? 11.5 : 13,
                      calc ? FontWeight.w500 : FontWeight.w700,
                      color: calc ? d.secondary : color,
                      height: small ? 14 / 11.5 : 15 / 13,
                    ),
                  ),
                ],
              ),
            ),
            if (onTap != null)
              Padding(
                padding: EdgeInsets.only(top: calc ? 12 : 15, left: 4),
                child: PostIcon(
                  'chevron',
                  size: calc ? 17 : 19,
                  color: d.secondary,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Rates extends ConsumerWidget {
  const _Rates({this.pending = false});
  final bool pending;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final d = PostDesign(context);
    final rates = pending || ref.watch(postAccountProvider) == null
        ? const AsyncData<CurrentCnyRate?>(null)
        : ref.watch(currentCnyRateProvider);
    final data = rates.value;
    Widget currency(String name, String symbol, double? value) {
      final decimal = value?.toStringAsFixed(2);
      final amount = const {'zh', 'en'}.contains(AppCopy.languageOf(context))
          ? decimal
          : decimal?.replaceFirst('.', ',');
      final text = amount != null ? '1 $symbol = $amount ₽' : '—';
      Widget price(double size, double line) {
        if (pending || (rates.isLoading && data == null)) {
          return SizedBox(
            height: line,
            width: size * 5.5,
            child: Align(
              alignment: Alignment.centerLeft,
              child: AppSkeleton(
                kind: SkeletonKind.bar,
                height: size * .7,
                post: true,
              ),
            ),
          );
        }
        return Text(
          text,
          style: d.text(size, FontWeight.w800, height: line / size),
        );
      }

      if (d.wide) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              name,
              style: d.text(
                13,
                FontWeight.w700,
                color: d.secondary,
                height: 15 / 13,
              ),
            ),
            const SizedBox(height: 7),
            price(d.desktop ? 21 : 17, d.desktop ? 25 : 20),
          ],
        );
      }
      return Expanded(
        child: LayoutBuilder(
          builder: (context, box) {
            final small = box.maxWidth < 147;
            return Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 10, 15),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: d.text(
                      12,
                      FontWeight.w700,
                      color: d.secondary,
                      height: 14 / 12,
                    ),
                  ),
                  const SizedBox(height: 5),
                  price(small ? 15 : 18, small ? 18 : 21),
                ],
              ),
            );
          },
        ),
      );
    }

    if (d.wide && !rates.hasError) {
      final yuan = currency(
        tr(context, ru: 'Юань', zh: '人民币'),
        '¥',
        data?.rubPerCny,
      );
      final dollar = currency(
        tr(context, ru: 'Доллар', zh: '美元'),
        r'$',
        data?.rubPerUsd,
      );
      return _Surface(
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: d.desktop ? 202 : 136),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 17, 18, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr(context, ru: 'Курсы валют', zh: '汇率'),
                  style: d.text(18, FontWeight.w800, height: 21 / 18),
                ),
                SizedBox(height: d.desktop ? 18 : 17),
                if (d.desktop) ...[
                  yuan,
                  const SizedBox(height: 10),
                  Divider(height: 1, color: d.border),
                  const SizedBox(height: 7),
                  dollar,
                ] else
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: yuan),
                      Container(
                        margin: const EdgeInsets.only(top: 2),
                        width: 1,
                        height: 49,
                        color: d.border,
                      ),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(left: 12),
                          child: dollar,
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      );
    }
    return _Surface(
      child: rates.hasError
          ? TextButton(
              onPressed: () => ref.invalidate(currentCnyRateProvider),
              child: Text(
                tr(
                  context,
                  ru: 'Курсы недоступны. Повторить',
                  zh: '无法获取汇率，点击重试',
                ),
              ),
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                currency(
                  tr(context, ru: 'Юань', zh: '人民币'),
                  '¥',
                  data?.rubPerCny,
                ),
                Container(
                  width: 1,
                  height: 41,
                  margin: const EdgeInsets.symmetric(vertical: 12),
                  color: d.border,
                ),
                currency(
                  tr(context, ru: 'Доллар', zh: '美元'),
                  r'$',
                  data?.rubPerUsd,
                ),
              ],
            ),
    );
  }
}
