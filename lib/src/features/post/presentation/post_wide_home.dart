part of 'post_home.dart';

// Pixso 36:203558 and 36:207239. Each row can grow with warehouse data.
List<Widget> _homeBlocks(
  BuildContext context, {
  required Widget warehouse,
  required Widget passport,
  required Widget calculator,
  required Widget cargo,
  required Widget shop,
  required Widget events,
  Widget? notice,
  Widget rates = const _Rates(),
}) {
  final d = PostDesign(context);
  if (!d.wide) {
    return [
      if (notice != null) ...[notice, const SizedBox(height: 14)],
      const _PostageLabel(),
      const SizedBox(height: 14),
      shop,
      const SizedBox(height: 13),
      warehouse,
      const SizedBox(height: 11),
      passport,
      const SizedBox(height: 17),
      Text(
        tr(context, ru: 'Курс валют', zh: '汇率'),
        style: d.text(19, FontWeight.w800, height: 23 / 19),
      ),
      const SizedBox(height: 6),
      rates,
      const SizedBox(height: 13),
      calculator,
      const SizedBox(height: 13),
      cargo,
      events,
    ];
  }
  final gap = d.desktop ? 20.0 : 18.0;
  Widget cards(List<Widget> children) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: gap,
    children: [for (final child in children) Expanded(child: child)],
  );
  return [
    PostWideTitle(tr(context, ru: 'Главная', zh: '首页')),
    const SizedBox(height: 31),
    if (notice != null) ...[notice, SizedBox(height: gap)],
    if (d.desktop)
      Row(
        spacing: 20,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Expanded(child: _WidePostageLabel()),
          SizedBox(width: 320, child: rates),
        ],
      )
    else
      const _WidePostageLabel(),
    SizedBox(height: gap),
    shop,
    SizedBox(height: gap),
    cards([warehouse, passport, if (d.desktop) calculator]),
    if (!d.desktop) ...[
      SizedBox(height: gap),
      cards([rates, calculator]),
    ],
    SizedBox(height: gap),
    cargo,
    SizedBox(height: d.desktop ? 25 : 24),
    events,
  ];
}

class _PostageRoute extends StatelessWidget {
  const _PostageRoute();

  @override
  Widget build(BuildContext context) {
    final d = PostDesign(context);
    final size = d.wide ? 13.0 : 12.0;
    return Padding(
      padding: EdgeInsets.only(left: d.wide ? 1 : 0),
      child: Text(
        tr(context, ru: 'Китай  →  Россия', zh: '中国  →  俄罗斯'),
        style: d
            .text(
              size,
              FontWeight.w500,
              color: const Color(0xff295f4d),
              height: 15 / size,
            )
            .copyWith(fontFamily: isZh(context) ? 'Gilroy' : 'IBM Plex Mono'),
      ),
    );
  }
}

class _Perforation extends CustomPainter {
  const _Perforation(this.step);
  final double step;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = const Color(0xff579983);
    for (double x = 0; x + step <= size.width; x += step) {
      canvas.drawRect(Rect.fromLTWH(x, 0, 3, 1), paint);
    }
  }

  @override
  bool shouldRepaint(_Perforation oldDelegate) => oldDelegate.step != step;
}

class _WidePostageLabel extends StatelessWidget {
  const _WidePostageLabel();
  @override
  Widget build(BuildContext context) {
    final d = PostDesign(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: d.bubble ? const Color(0xffaef4d8) : d.mint,
        borderRadius: BorderRadius.circular(d.radius),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ConstrainedBox(
            constraints: BoxConstraints(minHeight: d.desktop ? 140 : 132),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(22, 22, 146, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const _PostageRoute(),
                      const SizedBox(height: 19),
                      Text(
                        tr(
                          context,
                          ru: 'Из Китая до вашей двери',
                          zh: '从中国送到您家',
                        ),
                        style: d.text(
                          38,
                          FontWeight.w800,
                          color: d.deep,
                          height: 42 / 38,
                        ),
                      ),
                    ],
                  ),
                ),
                Positioned(
                  right: 23,
                  top: 21,
                  child: SvgPicture.asset(
                    'assets/images/2a_post/home_stamp.svg',
                    width: 117,
                    excludeFromSemantics: true,
                  ),
                ),
              ],
            ),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 23),
            child: CustomPaint(
              size: Size.fromHeight(1),
              painter: _Perforation(7),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 15, 24, 29),
            child: Text(
              tr(
                context,
                ru: 'Доставка от одного товара с таможенным оформлением',
                zh: '单件起运，含清关服务',
              ),
              style: d.text(
                14,
                FontWeight.w700,
                color: d.deep,
                height: 17 / 14,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _WideHomeCard extends StatelessWidget {
  const _WideHomeCard({
    required this.title,
    required this.icon,
    required this.color,
    required this.body,
    required this.action,
  });
  final String title;
  final String icon;
  final Color color;
  final Widget body;
  final Widget action;
  @override
  Widget build(BuildContext context) {
    final d = PostDesign(context);
    final calc = icon == 'calculator';
    return _Surface(
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: calc && !d.desktop ? 136 : 157),
        child: Padding(
          padding: EdgeInsets.fromLTRB(18, 17, 18, calc ? 11 : 13),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: icon == 'passport' ? 9 : 8,
                    children: [
                      PostIcon(
                        icon,
                        color: color,
                        size: calc
                            ? 22
                            : icon == 'passport'
                            ? 20
                            : 21,
                      ),
                      Expanded(
                        child: Text(
                          title,
                          style: d.text(18, FontWeight.w800, height: 21 / 18),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: icon == 'passport' ? 19 : 14),
                  body,
                  const SizedBox(height: 11),
                ],
              ),
              action,
            ],
          ),
        ),
      ),
    );
  }
}
