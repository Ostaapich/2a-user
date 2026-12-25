part of 'journey_ui.dart';

class _ComparePair extends StatefulWidget {
  const _ComparePair({
    required this.parcel,
    required this.onDone,
    this.onReplacementArrived,
  });
  final JourneyParcel parcel;
  final VoidCallback onDone;
  final VoidCallback? onReplacementArrived;
  @override
  State<_ComparePair> createState() => _ComparePairState();
}

class _ComparePairState extends _Worktop<_ComparePair> {
  Set<String> get expected => widget.parcel.mismatches;
  final found = <String>{};
  final checked = <String>{};
  final action = GlobalKey();
  bool arrived = false, missed = false;
  bool get ready => found.isNotEmpty && found.containsAll(expected);

  void mark(String id) {
    if (busy || arrived || ready) return;
    _floorClick(context);
    setState(() {
      missed = false;
      if (expected.contains(id)) {
        found.add(id);
      } else {
        checked.add(id);
      }
    });
    if (ready || checked.contains(id)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final target = action.currentContext;
        if (target != null) {
          Scrollable.ensureVisible(
            target,
            alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
            duration: warehouseMotion(context, 190),
          );
        }
      });
    }
  }

  void confirmMatch() {
    if (expected.isEmpty) {
      widget.onDone();
    } else {
      _floorClick(context);
      setState(() => missed = true);
    }
  }

  void exchange() {
    if (!ready || busy) return;
    _floorClick(context);
    play(860, () {
      setState(() => arrived = true);
      widget.onReplacementArrived?.call();
    });
  }

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).height < 700;
    final replacing = motion.value >= .5;
    final dx = replacing
        ? 1 - Curves.easeOutCubic.transform((motion.value - .5) * 2)
        : -Curves.easeInCubic.transform(motion.value * 2);
    final detail = arrived
        ? word('Замена на складе. Теперь всё совпадает!', '换货已到仓，这次完全一致！')
        : busy
        ? word('Продавец отправил замену', '卖家已寄出换货')
        : ready
        ? word('Покажем фото продавцу и договоримся о замене.', '给卖家看照片，协商换货。')
        : missed
        ? word('Есть отличие. Проверь ещё раз.', '有差异，请再核对一次。')
        : found.isNotEmpty
        ? word('Есть ещё отличие.', '还有一处不同。')
        : checked.isNotEmpty
        ? word('Отмеченное совпало.', '已勾选的项目一致。')
        : word('Сверь цвет, модель и размер.', '核对颜色、款号和尺码。');
    Widget pane(Widget child) => Expanded(child: Center(child: child));
    Widget delivery(Widget child) => pane(
      ClipRect(
        child: FractionalTranslation(
          translation: Offset(dx, 0),
          child: SizedBox(
            width: double.infinity,
            child: Center(child: child),
          ),
        ),
      ),
    );
    Widget row(Widget left, Widget right, Widget center) => Row(
      children: [
        pane(left),
        SizedBox(width: 28, child: Center(child: center)),
        delivery(right),
      ],
    );
    Widget line(String id, String order, String actual, {bool shoes = false}) {
      final hit = found.contains(id);
      final color = arrived
          ? warehouseJade
          : hit
          ? const Color(0xffa84412)
          : warehouseInk;
      final label = _bold.copyWith(fontSize: 15, color: color);
      final matched = arrived || checked.contains(id);
      Widget item(String text, bool white) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (shoes)
            SizedBox(
              height: compact ? 24 : 42,
              child: FittedBox(child: _Sneaker(white: white)),
            ),
          Text(text, style: label, textAlign: TextAlign.center),
        ],
      );
      final status = matched
          ? Icons.check_rounded
          : hit
          ? Icons.close_rounded
          : Icons.more_horiz_rounded;
      return AnimatedContainer(
        duration: warehouseMotion(context, 140),
        margin: const EdgeInsets.only(top: 4),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          color: arrived
              ? const Color(0xffc6eed6)
              : hit
              ? const Color(0xffffe6c3)
              : matched
              ? warehouseSky
              : const Color(0xfff4f7ed),
        ),
        child: Material(
          color: Colors.transparent,
          child: Semantics(
            button: true,
            selected: hit && !arrived,
            value: matched
                ? word('Совпадает', '一致')
                : hit
                ? word('Отличается', '不一致')
                : null,
            child: GestureDetector(
              onHorizontalDragEnd: ready ? null : (_) => mark(id),
              child: InkWell(
                key: ValueKey('lesson-compare-$id'),
                onTap: ready ? null : () => mark(id),
                borderRadius: BorderRadius.circular(10),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 44),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: row(
                      item(order, false),
                      item(
                        replacing ? order : actual,
                        !replacing && widget.parcel.wrongColor,
                      ),
                      AnimatedSwitcher(
                        duration: warehouseMotion(context),
                        child: DecoratedBox(
                          key: ValueKey(status),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: arrived
                                ? warehouseJade
                                : hit
                                ? const Color(0xffb54717)
                                : warehouseSky,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(3),
                            child: Icon(
                              status,
                              size: 19,
                              color: arrived || hit
                                  ? Colors.white
                                  : warehouseJade,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    final heading = _bold.copyWith(color: warehouseGold, fontSize: 14);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ConsoleShell(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: row(
                  Text(
                    word('Заказ', '订单'),
                    style: heading,
                    textAlign: TextAlign.center,
                  ),
                  Text(
                    replacing ? word('Замена', '换货') : word('На фото', '照片'),
                    style: heading,
                    textAlign: TextAlign.center,
                  ),
                  const Icon(
                    Icons.compare_arrows_rounded,
                    color: warehouseGold,
                    size: 20,
                  ),
                ),
              ),
              for (final id in _choices(widget.parcel.variant, [
                'color',
                'model',
                'size',
              ]))
                if (!ready || found.contains(id))
                  switch (id) {
                    'color' => line(
                      id,
                      word('Чёрные', '黑色'),
                      widget.parcel.wrongColor
                          ? word('Белые', '白色')
                          : word('Чёрные', '黑色'),
                      shoes: true,
                    ),
                    'model' => line(
                      id,
                      tr(
                        context,
                        ru: 'Модель ${widget.parcel.model}',
                        en: 'Model ${widget.parcel.model}',
                        be: 'Мадэль ${widget.parcel.model}',
                        zh: '款号 ${widget.parcel.model}',
                      ),
                      tr(
                        context,
                        ru: 'Модель ${widget.parcel.sentModel}',
                        en: 'Model ${widget.parcel.sentModel}',
                        be: 'Мадэль ${widget.parcel.sentModel}',
                        zh: '款号 ${widget.parcel.sentModel}',
                      ),
                    ),
                    _ => line(
                      id,
                      'EU ${widget.parcel.shoeSize}',
                      'EU ${widget.parcel.sentSize}',
                    ),
                  },
              Padding(
                padding: const EdgeInsets.fromLTRB(6, 6, 6, 2),
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    detail,
                    style: _bold.copyWith(color: Colors.white, fontSize: 14),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
              if (ready || found.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: FilledButton.icon(
                    key: ValueKey(
                      arrived
                          ? 'lesson-next'
                          : ready
                          ? 'lesson-return'
                          : 'lesson-match',
                    ),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 46),
                      backgroundColor: warehouseGold,
                      foregroundColor: warehouseInk,
                      disabledBackgroundColor: warehouseSky,
                      disabledForegroundColor: warehouseInk,
                    ),
                    onPressed: arrived
                        ? widget.onDone
                        : busy
                        ? null
                        : ready
                        ? exchange
                        : confirmMatch,
                    icon: Icon(
                      arrived
                          ? Icons.arrow_forward_rounded
                          : ready
                          ? Icons.swap_horiz_rounded
                          : Icons.check_rounded,
                      size: 20,
                    ),
                    label: Text(
                      arrived
                          ? word('В тележку', '放入推车')
                          : busy
                          ? word('В пути', '运输中')
                          : ready
                          ? word('Согласовать возврат', '协商退换')
                          : word('Всё совпадает', '全部一致'),
                      style: _bold.copyWith(fontSize: 15),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
            ],
          ),
        ),
        SizedBox.shrink(key: action),
      ],
    );
  }
}
