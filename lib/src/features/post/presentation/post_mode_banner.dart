part of 'post_design.dart';

class PostModeBanner extends StatelessWidget {
  const PostModeBanner({super.key, required this.toPost, required this.onTap});

  final bool toPost;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => _HomeBanner(
    destination: toPost ? _Destination.post : _Destination.cargo,
    onTap: onTap,
  );
}

class ShopBanner extends ConsumerWidget {
  const ShopBanner({super.key, required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) => _HomeBanner(
    destination: _Destination.shop,
    onTap: onTap,
    shopSubtitle: shopMarketLabels(
      context,
      ref.watch(otcommerceMarketsProvider),
      banner: true,
    ),
  );
}

enum _Destination {
  post('box', Color(0xffa0f3c8), Color(0xffc7f3e8)),
  cargo('truck', Color(0xffffbd77), Color(0xffffe4c6)),
  shop('shop', Color(0xffffda80), Color(0xffe6dcff));

  const _Destination(this.icon, this.accent, this.subtitleColor);
  final String icon;
  final Color accent;
  final Color subtitleColor;
}

class _HomeBanner extends StatefulWidget {
  const _HomeBanner({
    required this.destination,
    required this.onTap,
    this.shopSubtitle,
  });
  final String? shopSubtitle;
  final _Destination destination;
  final VoidCallback onTap;

  @override
  State<_HomeBanner> createState() => _HomeBannerState();
}

class _HomeBannerState extends State<_HomeBanner>
    with SingleTickerProviderStateMixin {
  late final _drive = AnimationController.unbounded(vsync: this);
  late final _shopScene = ShopBannerScene(_drive.view);
  FreightBanner? _scene;
  bool _canPlay = false;

  void _resolveScene() {
    if (widget.destination == _Destination.shop) return;
    final toPost = widget.destination == _Destination.post;
    final title = toPost ? postModeName : cargoModeName(context);
    if (_scene?.title == title && _scene?.toPost == toPost) return;
    _scene?.dispose();
    _scene = FreightBanner(progress: _drive.view, title: title, toPost: toPost);
  }

  @override
  void didUpdateWidget(_HomeBanner oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.destination != oldWidget.destination) _resolveScene();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _resolveScene();
    _canPlay =
        TickerMode.valuesOf(context).enabled &&
        !MediaQuery.disableAnimationsOf(context);
    if (!_canPlay) {
      _drive.value = math.max(1.0, _drive.value.ceilToDouble());
    } else if (_drive.value == 0) {
      _play(true);
    }
  }

  void _play(bool active) {
    if (!active || !_canPlay || _drive.isAnimating) return;
    _drive.animateTo(
      _drive.value + 1,
      curve: Curves.easeInOut,
      duration: const Duration(milliseconds: 2200),
    );
  }

  @override
  void dispose() {
    _scene?.dispose();
    _drive.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final shop = widget.destination == _Destination.shop;
    final title = shop ? tr(context, ru: 'Магазин', zh: '商城') : _scene!.title;
    final background = shop ? ShopBannerScene.background : _scene!.background;
    final subtitle = switch (widget.destination) {
      _Destination.post => tr(
        context,
        ru: 'Почтовая доставка до адреса',
        zh: '邮寄到家',
      ),
      _Destination.cargo => tr(context, ru: 'Доставка и сборки', zh: '货运与集运'),
      _Destination.shop => widget.shopSubtitle!,
    };
    final scale = MediaQuery.textScalerOf(context).scale(13) / 13;
    final chinese = isZh(context);
    return Material(
      color: background,
      borderRadius: design.corners(10, 20),
      clipBehavior: Clip.antiAlias,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final compact = width < 240 + 220 * scale;
          final labelWidth =
              (shop
                  ? (compact ? 132 : 160)
                  : chinese
                  ? 84
                  : compact
                  ? 122
                  : widget.destination == _Destination.post
                  ? 220
                  : 148) *
              scale;
          final caption = math.min(
            width - 97,
            labelWidth + (compact ? 12 : 64),
          );
          return Stack(
            children: [
              Positioned.fill(
                left: math.max(0, caption - 28),
                child: RepaintBoundary(
                  child: CustomPaint(painter: shop ? _shopScene : _scene),
                ),
              ),
              Material(
                type: MaterialType.transparency,
                child: InkWell(
                  onHover: _play,
                  onFocusChange: _play,
                  onTap: widget.onTap,
                  child: Semantics(
                    button: true,
                    label: '$title${chinese ? '，' : ', '}$subtitle',
                    excludeSemantics: true,
                    child: _content(
                      design,
                      background,
                      title,
                      subtitle,
                      caption,
                      compact,
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _content(
    CargoDesign design,
    Color ink,
    String label,
    String subtitle,
    double caption,
    bool compact,
  ) {
    final accent = widget.destination.accent;
    final icon = widget.destination.icon;
    final arrowSize = compact ? 30.0 : 36.0;
    final title = Text(
      label,
      style: design.text(
        20,
        FontWeight.w800,
        lineHeight: 23,
        color: Colors.white,
      ),
    );
    return Container(
      constraints: const BoxConstraints(minHeight: 72),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Row(
        children: [
          if (!compact) ...[
            Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: accent,
                borderRadius: design.corners(9, 20),
              ),
              child: PostIcon(icon, color: ink, size: 24),
            ),
            const SizedBox(width: 12),
          ],
          SizedBox(
            width: math.max(0, caption - (compact ? 12 : 64)),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 3,
              children: [
                if (compact)
                  Row(
                    spacing: 6,
                    children: [
                      PostIcon(icon, color: accent),
                      Flexible(child: title),
                    ],
                  )
                else
                  title,
                Text(
                  subtitle,
                  style: design.text(
                    compact ? 12 : 14,
                    FontWeight.w600,
                    lineHeight: compact ? 14 : 17,
                    color: widget.destination == _Destination.post
                        ? const Color(0xffc7f3e8)
                        : const Color(0xffffe4c6),
                  ),
                ),
              ],
            ),
          ),
          const Spacer(),
          Container(
            width: arrowSize,
            height: arrowSize,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
            child: RotatedBox(
              quarterTurns: widget.destination == _Destination.cargo ? 2 : 0,
              child: PostIcon('arrow', color: ink, size: 23),
            ),
          ),
        ],
      ),
    );
  }
}
