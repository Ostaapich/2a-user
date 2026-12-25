part of 'journey_ui.dart';

/// These two workbenches operate only on the current fictional order.
class _OrderFrame extends StatelessWidget {
  const _OrderFrame({
    required this.body,
    required this.submit,
    required this.id,
    required this.caption,
    this.message,
  });
  final Widget body;
  final VoidCallback submit;
  final String id, caption;
  final String? message;
  @override
  Widget build(BuildContext context) => _ConsoleShell(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Material(
          color: const Color(0xffd9ede5),
          clipBehavior: Clip.antiAlias,
          borderRadius: BorderRadius.circular(14),
          child: body,
        ),
        if (message != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 6),
            child: Semantics(
              liveRegion: true,
              child: Text(
                message!,
                textAlign: TextAlign.center,
                style: _packingText.copyWith(color: const Color(0xffffdb9a)),
              ),
            ),
          ),
        const SizedBox(height: 6),
        FilledButton.icon(
          key: ValueKey('lesson-$id'),
          style: FilledButton.styleFrom(
            foregroundColor: warehouseInk,
            backgroundColor: warehouseGold,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
            minimumSize: const Size(48, 46),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          onPressed: submit,
          icon: const Icon(Icons.check_circle_outline_rounded, size: 21),
          label: Text(
            caption,
            style: _packingText.copyWith(fontSize: 16),
            textAlign: TextAlign.center,
          ),
        ),
      ],
    ),
  );
}

class _ShoeOrder extends StatefulWidget {
  const _ShoeOrder({required this.target, required this.onDone});
  final int target;
  final VoidCallback onDone;
  @override
  State<_ShoeOrder> createState() => _ShoeOrderState();
}

class _ShoeOrderState extends State<_ShoeOrder> {
  int number = 1;
  late int size = widget.target == 39 ? 44 : 39;
  bool white = true;
  String? hint;
  double swipe = 0;
  String t(String ru, String zh) => _word(context, ru, zh);

  void change(VoidCallback edit) {
    _floorClick(context);
    setState(() {
      edit();
      hint = null;
    });
  }

  void confirm() {
    if (!white && size == widget.target && number == 1) {
      widget.onDone();
      return;
    }
    _floorClick(context);
    setState(
      () => hint = white
          ? t('Сверь цвет. Нужна чёрная пара.', '请核对颜色，需要黑色。')
          : size != widget.target
          ? tr(
              context,
              ru: 'Сверь размер на ярлыке. Нужен ${widget.target}.',
              en: 'Check the size on the label. ${widget.target}.',
              be: 'Цвер памер на цэтліку. Патрэбен ${widget.target}.',
              zh: '核对尺码，需要${widget.target}码。',
            )
          : t('В заказе только одна пара.', '订单只要一双。'),
    );
  }

  Widget tone(bool light) {
    final selected = white == light;
    final name = t(light ? 'Белые' : 'Чёрные', light ? '白色' : '黑色');
    return Semantics(
      selected: selected,
      label: name,
      button: true,
      child: InkWell(
        key: ValueKey(light ? 'lesson-white' : 'lesson-black'),
        onTap: () => change(() => white = light),
        borderRadius: BorderRadius.circular(18),
        child: SizedBox.square(
          dimension: 44,
          child: Center(
            child: AnimatedContainer(
              duration: warehouseMotion(context),
              width: 35,
              height: 35,
              decoration: BoxDecoration(
                color: light ? Colors.white : const Color(0xff172530),
                shape: BoxShape.circle,
                border: Border.all(
                  width: selected ? 3 : 1,
                  color: selected ? warehouseGold : const Color(0xffa9c6bc),
                ),
              ),
              child: selected
                  ? Icon(
                      Icons.check_rounded,
                      size: 22,
                      color: light ? warehouseInk : Colors.white,
                    )
                  : null,
            ),
          ),
        ),
      ),
    );
  }

  Widget count(int by) {
    final add = by > 0;
    final next = number + by;
    return IconButton(
      key: ValueKey(add ? 'lesson-plus' : 'lesson-minus'),
      onPressed: next < 1 || next > 9
          ? null
          : () => change(() => number = next),
      style: IconButton.styleFrom(
        minimumSize: const Size.square(44),
        backgroundColor: Colors.white,
        disabledBackgroundColor: const Color(0xffe9f4ef),
        disabledForegroundColor: const Color(0xff6b9186),
        foregroundColor: warehouseInk,
      ),
      tooltip: add ? t('Добавить пару', '增加一双') : t('Убрать пару', '减少一双'),
      icon: Icon(add ? Icons.add_rounded : Icons.remove_rounded, size: 22),
    );
  }

  @override
  Widget build(BuildContext context) => _OrderFrame(
    id: 'confirm',
    caption: t('Проверить заказ', '核对订单'),
    message: hint,
    submit: confirm,
    body: Column(
      children: [
        Row(
          children: [
            Column(children: [tone(true), tone(false)]),
            Expanded(
              child: GestureDetector(
                key: const ValueKey('lesson-shoe'),
                behavior: HitTestBehavior.opaque,
                onHorizontalDragStart: (_) => swipe = 0,
                onHorizontalDragUpdate: (d) => swipe += d.delta.dx,
                onHorizontalDragEnd: (_) {
                  if (swipe.abs() > 20) change(() => white = !white);
                },
                child: SizedBox(
                  height: 92,
                  child: AnimatedSwitcher(
                    duration: warehouseMotion(context),
                    transitionBuilder: (child, animation) =>
                        ScaleTransition(scale: animation, child: child),
                    child: Stack(
                      key: ValueKey((white, size)),
                      alignment: Alignment.center,
                      children: [
                        Positioned.fill(
                          child: FittedBox(child: _Sneaker(white: white)),
                        ),
                        Positioned(
                          right: 10,
                          top: 5,
                          child: Transform.rotate(
                            angle: .08,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: warehouseGold,
                                borderRadius: BorderRadius.circular(5),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                child: Text(
                                  'EU $size',
                                  style: _packingText.copyWith(fontSize: 12),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  '×$number',
                  style: _packingText.copyWith(fontSize: 19),
                ),
              ),
            ),
            Column(children: [count(1), count(-1)]),
          ],
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 4, 4, 7),
          child: Row(
            children: [
              for (final n in [39, 42, 44])
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: Semantics(
                      selected: size == n,
                      child: Material(
                        color: size == n ? _packed : Colors.white,
                        borderRadius: BorderRadius.circular(10),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          key: ValueKey('lesson-size-$n'),
                          onTap: () => change(() => size = n),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 44),
                            child: Center(
                              child: Text(
                                'EU $n',
                                textAlign: TextAlign.center,
                                style: _packingText.copyWith(
                                  color: size == n
                                      ? Colors.white
                                      : warehouseInk,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _BundleBench extends StatefulWidget {
  const _BundleBench({required this.parcel, required this.onDone});
  final JourneyParcel parcel;
  final ValueChanged<ParcelExtra> onDone;
  @override
  State<_BundleBench> createState() => _BundleBenchState();
}

class _BundleBenchState extends State<_BundleBench> {
  final Set<int> items = {};
  ParcelExtra get extra => items.contains(1)
      ? ParcelExtra.backpack
      : items.contains(2)
      ? ParcelExtra.tea
      : ParcelExtra.none;
  int get receivedToday => widget.parcel.availableExtra == ParcelExtra.backpack
      ? ParcelExtra.tea.index
      : ParcelExtra.backpack.index;
  String? message;
  String t(String ru, String zh) => _word(context, ru, zh);

  void choose(int i) {
    _floorClick(context);
    setState(() {
      message = null;
      if (i == receivedToday) {
        message = tr(
          context,
          ru: '${name(i)} приняли сегодня. Добавить можно завтра.',
          en: '${name(i)} have been accepted today, plus tomorrow.',
          be: '${name(i)} прынялі сёння. Дадаць можна заўтра.',
          zh: '${name(i)}今天才入库，明天可寄。',
        );
      } else if (!items.add(i)) {
        items.remove(i);
      }
    });
  }

  void send() {
    if (items.contains(0)) {
      widget.onDone(extra);
    } else {
      _floorClick(context);
      setState(() => message = t('Положи в коробку кроссовки.', '请把运动鞋装进箱子。'));
    }
  }

  Widget art(int i) => SizedBox(
    width: 69,
    height: 46,
    child: i == 0
        ? const FittedBox(child: _Sneaker())
        : CustomPaint(painter: _BundlePaint(i)),
  );
  String name(int i) =>
      [t('Кроссовки', '运动鞋'), t('Рюкзак', '背包'), t('Чай', '茶叶')][i];
  Widget tile(int i) {
    final picked = items.contains(i);
    final target = Semantics(
      selected: picked,
      button: true,
      child: Material(
        color: picked ? _packed : Colors.white,
        borderRadius: BorderRadius.circular(11),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: ValueKey('lesson-track-$i'),
          onTap: () => choose(i),
          child: Stack(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(child: art(i)),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 2, 4, 6),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        name(i),
                        style: _packingText.copyWith(
                          color: picked ? Colors.white : warehouseInk,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              if (picked || i == receivedToday)
                Positioned(
                  top: 3,
                  right: 3,
                  child: CircleAvatar(
                    radius: 10,
                    backgroundColor: warehouseGold,
                    child: Icon(
                      picked ? Icons.check_rounded : Icons.lock_clock_outlined,
                      size: 14,
                      color: warehouseInk,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3),
        child: picked
            ? target
            : Draggable<int>(
                data: i,
                maxSimultaneousDrags: 1,
                feedback: art(i),
                childWhenDragging: Opacity(opacity: .6, child: target),
                child: target,
              ),
      ),
    );
  }

  String get caption {
    if (!items.contains(0)) return t('Собрать выбранное', '合并所选商品');
    final pack = JourneyParcel(widget.parcel.variant, extra: extra);
    final mass = _parcelMass(context, pack);
    return tr(
      context,
      ru: 'Собрать · $mass кг · ${pack.litres} л',
      en: 'Collect · $mass kg · ${pack.litres} l',
      be: 'Сабраць · $mass кг · ${pack.litres} л',
      zh: '合箱 · $mass 公斤 · ${pack.litres} 升',
    );
  }

  @override
  Widget build(BuildContext context) => _OrderFrame(
    id: 'assemble',
    caption: caption,
    submit: send,
    message: message,
    body: Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 7, 4, 0),
          child: Row(
            children: [
              for (final i in _choices(widget.parcel.variant, [0, 1, 2]))
                tile(i),
            ],
          ),
        ),
        DragTarget<int>(
          key: const ValueKey('lesson-box'),
          onAcceptWithDetails: (d) {
            if (!items.contains(d.data)) choose(d.data);
          },
          builder: (_, over, _) => Semantics(
            liveRegion: true,
            label: items.isEmpty
                ? t('Коробка пуста', '空箱')
                : t('В коробке ', '箱内 ') + items.map(name).join(', '),
            child: SizedBox(
              height: 97,
              width: double.infinity,
              child: CustomPaint(
                painter: const _BundlePaint(0),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    if (items.isEmpty)
                      Positioned(
                        top: 6,
                        child: Icon(
                          Icons.south_rounded,
                          size: 38,
                          color: over.isNotEmpty ? warehouseGold : _packed,
                        ),
                      ),
                    Positioned(
                      top: 1,
                      child: Row(
                        children: [
                          for (final i in items)
                            TweenAnimationBuilder<double>(
                              key: ValueKey(i),
                              tween: Tween(begin: 0, end: 1),
                              duration: warehouseMotion(context),
                              curve: Curves.easeOutBack,
                              builder: (_, value, child) =>
                                  Transform.scale(scale: value, child: child),
                              child: art(i),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

class _BundlePaint extends CustomPainter {
  const _BundlePaint(this.id);
  final int id;
  @override
  bool shouldRepaint(_BundlePaint old) => id != old.id;
  @override
  void paint(Canvas c, Size size) {
    final p = _PackingBrush(c);
    c.save();
    if (id == 0) {
      c.translate((size.width - 240) / 2, 0);
      p.oval(120, 86, 189, 14, 0x22103d37);
      p.shape(0xff9c6033, [46, 41, 58, 19, 182, 19, 194, 41]);
      p.shape(0xffffd89d, [58, 19, 70, 7, 170, 7, 182, 19]);
      p.box(46, 41, 148, 46, 0xffecaa61, 3);
      p.box(111, 50, 18, 37, 0xfff9cf95);
      p.label(161, 64);
      p.shape(0xffffdc9e, [46, 41, 194, 41, 212, 59, 28, 59]);
      p.line(46, 41, 194, 41, 0xfff4b877);
    } else {
      c.scale(size.width / 70, size.height / 46);
      p.oval(35, 42, 44, 6, 0x30173a33);
      if (id == 1) {
        p.box(27, 2, 16, 9, 0xff345766, 5);
        p.box(14, 22, 42, 18, 0xffc3733c, 5);
        p.box(18, 6, 34, 36, 0xffb56034, 11);
        p.box(19, 6, 31, 32, 0xffffaf50, 10);
        p.box(22, 22, 24, 17, 0xffe47c34, 5);
        p.line(26, 26, 42, 26, 0xffffeed0);
        p.box(30, 12, 8, 6, 0xff345766, 1);
        p.line(42, 27, 42, 30, 0xff345766);
      } else {
        p.box(20, 9, 30, 32, 0xff227666, 6);
        p.oval(35, 39, 30, 6, 0xff227666);
        p.box(20, 16, 30, 16, 0xff54ae8b);
        p.box(19, 9, 32, 5, 0xffffbd54);
        p.oval(35, 9, 32, 6, 0xffffdd99);
        p.oval(35, 24, 12, 12, 0xffffeed0);
        p.line(33, 26, 37, 22, 0xff227666, 3);
      }
    }
    c.restore();
  }
}

class _ShoeTicket extends StatelessWidget {
  const _ShoeTicket(this.size);
  final int size;

  @override
  Widget build(BuildContext context) {
    String t(String ru, String zh) => _word(context, ru, zh);
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: ColoredBox(
        color: warehouseInk,
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(width: 9),
              const Center(child: _Sneaker()),
              const SizedBox(width: 8),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        t('Кроссовки', '运动鞋'),
                        style: _bold.copyWith(color: Colors.white),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        t('Чёрные · 1 пара', '黑色 · 1 双'),
                        style: _small.copyWith(color: const Color(0xffa5e4ca)),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 5),
              const SizedBox(
                width: 7,
                child: CustomPaint(painter: _Perforation()),
              ),
              Container(
                color: warehouseGold,
                padding: const EdgeInsets.symmetric(
                  vertical: 9,
                  horizontal: 10,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      t('Размер', '尺码'),
                      style: _small.copyWith(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text('$size', style: _bold.copyWith(fontSize: 28)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PurchaseDesk extends StatelessWidget {
  const _PurchaseDesk({required this.size, required this.onChoose});
  final int size;
  final ValueChanged<PurchaseWay> onChoose;

  @override
  Widget build(BuildContext context) {
    String t(String ru, String zh) => _word(context, ru, zh);
    final ways = [
      (
        PurchaseWay.shop,
        t('Магазин', '应用内商城'),
        const WarehouseArt.hud(2, width: 66),
      ),
      (
        PurchaseWay.self,
        t('Куплю сам', '自己买'),
        const WarehouseArt.zone(5, width: 83),
      ),
      (
        PurchaseWay.manager,
        t('Менеджер', '找经理'),
        DragonRoleArt(Profession.buyer.index, 66),
      ),
    ];
    return Column(
      children: [
        _ShoeTicket(size),
        const SizedBox(height: 14),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (way, label, art) in ways) ...[
                if (way != PurchaseWay.shop) const SizedBox(width: 8),
                Expanded(
                  child: _Keycap(
                    id: 'lesson-${way.name}',
                    tap: () => onChoose(way),
                    inset: 4,
                    child: Column(
                      children: [
                        SizedBox(
                          height: 68,
                          child: FittedBox(fit: BoxFit.scaleDown, child: art),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          label,
                          textAlign: TextAlign.center,
                          style: _bold.copyWith(fontSize: 14),
                        ),
                        const SizedBox(height: 4),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _Perforation extends CustomPainter {
  const _Perforation();
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = warehouseGold;
    for (double y = 0; y < size.height; y += 9) {
      canvas.drawCircle(Offset(size.width, y), 3, paint);
    }
  }

  @override
  bool shouldRepaint(_Perforation oldDelegate) => false;
}
