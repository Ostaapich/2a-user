part of 'shift_game.dart';

class _SortingRound extends StatefulWidget {
  const _SortingRound({
    required this.stage,
    required this.photoFirst,
    required this.onDone,
    required this.onDecision,
  });

  final int stage;
  final bool photoFirst;
  final VoidCallback onDone;
  final ValueChanged<bool> onDecision;

  @override
  State<_SortingRound> createState() => _SortingRoundState();
}

enum _History { receivedToday, photoToday, inStorage, photoYesterday }

class _SortingRoundState extends State<_SortingRound> {
  int placed = 0;
  final selected = <int>{};
  bool retry = false, packed = false, tomorrow = false, done = false;

  String t(String ru, String zh) => tr(context, ru: ru, zh: zh);
  int get level => widget.stage - 1;
  int get total => 5 + level.clamp(0, 2);
  int get client => level % 3;
  int get day => 1 + level * 7 % 26;

  // The even positions belong to our client. Two other clients share
  // the conveyor, but never appear on this client's assembly slip.
  int cellFor(int item) {
    if (item.isEven) return client;
    final offset = ((item ~/ 2) + level ~/ 3).isEven ? 2 : 1;
    return (client + offset) % 3;
  }

  String code(int index) {
    final n = 12 + (level * 7) % 60;
    return ['B$n', 'B${n + 1}', 'D$n'][index];
  }

  String ticket(int item) => '#${301 + (level * 19) % 600 + item}';

  _History history(int item) {
    if (item.isOdd) {
      return item == 3 ? _History.receivedToday : _History.photoToday;
    }
    final first = widget.photoFirst
        ? _History.photoToday
        : _History.receivedToday;
    final other = widget.photoFirst
        ? _History.receivedToday
        : _History.photoToday;
    return switch (item ~/ 2) {
      0 => first,
      1 => _History.inStorage,
      2 => other,
      _ => _History.photoYesterday,
    };
  }

  // Rotate the tickets between shifts so the player reads the dates
  // rather than memorising checkbox positions.
  int itemFor(int index) =>
      2 * ((index + (level.isEven ? 0 : 1)) % orders.length);
  bool ready(int index) => switch (history(itemFor(index))) {
    _History.inStorage || _History.photoYesterday => true,
    _ => false,
  };

  Iterable<int> get orders => Iterable.generate((total + 1) ~/ 2);
  String get remaining =>
      orders.where((i) => !ready(i)).map((i) => ticket(itemFor(i))).join(' · ');

  @override
  void didUpdateWidget(_SortingRound oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.stage != oldWidget.stage ||
        widget.photoFirst != oldWidget.photoFirst) {
      placed = 0;
      selected.clear();
      retry = packed = tomorrow = done = false;
    }
  }

  void put(int bin, int expected) {
    if (!mounted || placed != expected || placed >= total) return;
    setState(() {
      retry = bin != cellFor(placed);
      if (!retry) placed++;
    });
    widget.onDecision(!retry);
  }

  void toggle(int index) {
    if (packed) return;
    setState(() {
      if (!selected.remove(index)) selected.add(index);
      retry = retry && selected.any((i) => !ready(i));
    });
  }

  void pack() {
    if (packed) return;
    setState(() {
      packed = orders.every((i) => selected.contains(i) == ready(i));
      retry = !packed;
    });
    widget.onDecision(packed);
  }

  void turnPage() {
    if (!mounted || !packed || tomorrow) return;
    setState(() {
      tomorrow = true;
      retry = false;
    });
  }

  void assemble() {
    if (!packed || done) return;
    widget.onDecision(tomorrow);
    if (!tomorrow) {
      setState(() => retry = true);
      return;
    }
    done = true;
    widget.onDone();
  }

  String historyLabel(_History event) => switch (event) {
    _History.receivedToday => t('Приняли сегодня', '今天已入库'),
    _History.photoToday => t('Фотоотчёт готов сегодня', '今天已完成拍照报告'),
    _History.inStorage => t('Приняли вчера', '昨天已入库'),
    _History.photoYesterday => t('Фотоотчёт готов вчера', '昨天已完成拍照报告'),
  };

  String get message {
    if (placed < total) {
      if (retry) {
        final right = code(cellFor(placed));
        return tr(
          context,
          ru: 'Чуть не подарили соседу тапочки! На коробке $right. Ищи тот же код на полке.',
          en: 'We almost gave the neighbor slippers on box $right.',
          be: 'Трохі не падаравалі суседу тапачкі! На скрынцы $right. Шукай той жа код на паліцы.',
          zh: '差点把拖鞋送给邻居啦！找和箱子上 $right 一样的货格。',
        );
      }
      return t(
        'Все коробки вперемешку! Сверь код клиента. Нажми на нужную ячейку или перетащи туда коробку.',
        '入库、拍照和库存的包裹混在一起啦！按客户编号拖入货格，也可以点货格。',
      );
    }
    if (!packed) {
      if (retry && selected.any((i) => !ready(i))) {
        return t(
          'Сними отметки с коробок со знаком «!». Проверь, когда их приняли или вернули с фото.',
          '取消勾选带「!」的包裹，看看入库或拍照日期。',
        );
      }
      if (retry) {
        return t(
          'Кто-то остался на полке! Ищи все коробки без сегодняшней приёмки или фото.',
          '货架上还有漏选的！找出今天没有入库或拍照的所有包裹。',
        );
      }
      return tr(
        context,
        ru: 'Клиент ${code(client)} спешит! Касанием или свайпом вправо выбери всё, что доступно сегодня. После приёмки или фото ждём следующего дня.',
        en: 'The client ${code(client)} is in a hurry, either by touching it or by wiping it right, pick whatever is available today, after the reception or the photo waits for the next day.',
        be: 'Кліент ${code(client)} спяшаецца! Датыканнем або свайпам направа выберы ўсё, што даступна сёння. Пасля прыёмкі або фота чакаем наступнага дня.',
        zh: '客户 ${code(client)} 着急啦！点选或右滑今天能打包的所有包裹。入库或拍照后要等到第二天。',
      );
    }
    if (tomorrow) {
      return t(
        'Полночь! По времени Китая уже новый день. Теперь добавь остальные коробки. Ждать 24 часа не нужно.',
        '午夜啦！按中国时间已是第二天。可以加入剩下的包裹了，不用等满24小时。',
      );
    }
    if (retry) {
      return t(
        'До полуночи ещё минута! Листни календарь влево или нажми «Завтра».',
        '还没到午夜！向左滑动日历或点「明天」。',
      );
    }
    return t(
      'После приёмки или фото нужно время на раскладку по ячейкам. Даже если мы уже справились, добавлять можно только завтра.',
      '入库或拍照后，需要时间把包裹放入客户的货格。即使已经放好了，也要等到明天才能加入打包单。',
    );
  }

  Widget shelves() {
    final turn = placed;
    final label = code(cellFor(turn));
    final parcel = _Parcel(label);
    final event = history(turn);
    final photo =
        event == _History.photoToday || event == _History.photoYesterday;
    return _Board(
      child: Column(
        children: [
          Row(
            children: [
              WarehouseArt.zone(
                photo
                    ? 3
                    : event == _History.inStorage
                    ? 2
                    : 0,
                width: 46,
              ),
              const SizedBox(width: 8),
              Expanded(child: Text(historyLabel(event), style: _title)),
              const SizedBox(width: 5),
              Text('${turn + 1}/$total', style: _title),
            ],
          ),
          const SizedBox(height: 10),
          Semantics(
            label: tr(
              context,
              ru: 'Посылка ${ticket(turn)}, клиент $label',
              en: 'Package ${ticket(turn)}, customer $label',
              be: 'Пасылка ${ticket(turn)}, кліент $label',
              zh: '包裹 ${ticket(turn)}，客户 $label',
            ),
            excludeSemantics: true,
            liveRegion: true,
            child: Draggable<int>(
              key: const ValueKey('shift-parcel'),
              data: turn,
              maxSimultaneousDrags: 1,
              dragAnchorStrategy: pointerDragAnchorStrategy,
              feedback: Transform.translate(
                offset: const Offset(-55, -86),
                child: Material(type: MaterialType.transparency, child: parcel),
              ),
              childWhenDragging: Opacity(opacity: .2, child: parcel),
              child: TweenAnimationBuilder<double>(
                key: ValueKey(turn),
                tween: Tween(begin: 1, end: 0),
                curve: Curves.easeOutCubic,
                duration: warehouseMotion(context, 230),
                builder: (_, d, child) => Transform.translate(
                  offset: Offset(-58 * d, -6 * d),
                  child: Transform.rotate(angle: -.12 * d, child: child),
                ),
                child: parcel,
              ),
            ),
          ),
          Text(ticket(turn), style: _title),
          const SizedBox(height: 12),
          Row(
            children: [
              for (int i = 0; i < 3; i++) ...[
                if (i > 0) const SizedBox(width: 5),
                Expanded(
                  child: DragTarget<int>(
                    onAcceptWithDetails: (d) => put(i, d.data),
                    builder: (_, candidates, _) => _Cell(
                      key: ValueKey('shift-cell-$i'),
                      active: candidates.isNotEmpty,
                      label: code(i),
                      filled: Iterable.generate(
                        turn,
                        cellFor,
                      ).where((cell) => cell == i).length,
                      tap: () => put(i, turn),
                    ),
                  ),
                ),
              ],
            ],
          ),
          Container(
            height: 8,
            decoration: const BoxDecoration(
              color: Color(0xffdd8130),
              border: Border(
                bottom: BorderSide(width: 3, color: Color(0xffad5527)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget order(int index) {
    final chosen = selected.contains(index);
    final blocked = retry && chosen && !ready(index);
    final item = itemFor(index);
    final event = history(item);
    final photo =
        event == _History.photoToday || event == _History.photoYesterday;
    final detail = switch (event) {
      _History.photoToday ||
      _History.photoYesterday => t('Приняли позавчера', '前天已入库'),
      _ => t('Без фотоотчёта', '无需拍照'),
    };
    final title = historyLabel(event);
    final id = ticket(item);
    final warning = photo
        ? t('С фото вернулась сегодня. В сборку завтра.', '今天刚拍好照，明天才可打包。')
        : t('Сегодня только приняли. В сборку завтра.', '今天刚入库，明天才可打包。');
    final color = blocked
        ? const Color(0xff9d351c)
        : chosen
        ? Colors.white
        : warehouseInk;
    var slide = 0.0;
    return GestureDetector(
      excludeFromSemantics: true,
      onHorizontalDragDown: (d) => slide = d.globalPosition.dx,
      onHorizontalDragEnd: (d) {
        slide = d.globalPosition.dx - slide;
        if ((!chosen && slide >= 20) || (chosen && slide <= -20)) toggle(index);
      },
      child: Semantics(
        label: '$id. $title. $detail${blocked ? '. $warning' : ''}',
        checked: chosen,
        excludeSemantics: true,
        onTap: () => toggle(index),
        child: Material(
          color: blocked
              ? const Color(0xffffe5db)
              : chosen
              ? warehouseJade
              : Colors.white,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            key: ValueKey('shift-pick-$index'),
            onTap: () => toggle(index),
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.all(9),
              child: Row(
                children: [
                  WarehouseArt.zone(photo ? 3 : 0, width: 36),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '$id · $title',
                          style: _title.copyWith(fontSize: 14, color: color),
                        ),
                        Text(
                          blocked ? warning : detail,
                          style: _title.copyWith(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: color,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 5),
                  Icon(
                    blocked
                        ? Icons.error_outline_rounded
                        : chosen
                        ? Icons.check_circle_rounded
                        : Icons.circle_outlined,
                    color: color,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget slip() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _Board(
        child: Column(
          children: [
            Text(
              tr(
                context,
                ru: 'Ячейка ${code(client)}',
                en: 'Cell ${code(client)}',
                be: 'Ячэйка ${code(client)}',
                zh: '货格 ${code(client)}',
              ),
              style: _title,
            ),
            for (final i in orders) ...[const SizedBox(height: 7), order(i)],
          ],
        ),
      ),
      const SizedBox(height: 10),
      _ShiftAction(
        id: 'ship-today',
        label: tr(
          context,
          ru: 'В сборку сегодня · ${selected.length}',
          en: 'To be assembled today · ${selected.length}',
          be: 'У зборку сёння · ${selected.length}',
          zh: '今天加入打包单 · ${selected.length}',
        ),
        icon: Icons.inventory_2_outlined,
        onTap: pack,
      ),
    ],
  );

  Widget calendar() {
    final date = day + (tomorrow ? 1 : 0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Board(
          child: Column(
            children: [
              Text(t('Время Китая', '中国时间'), style: _title),
              const SizedBox(height: 12),
              GestureDetector(
                onHorizontalDragEnd: (d) {
                  if ((d.primaryVelocity ?? 0) <= 0) turnPage();
                },
                child: AnimatedSwitcher(
                  duration: warehouseMotion(context),
                  child: _CalendarDay(
                    key: ValueKey(date),
                    date: tr(
                      context,
                      ru: '$date декабря',
                      en: '$date December',
                      be: '$date сьнежня',
                      zh: '12月$date日',
                    ),
                    tomorrow: tomorrow,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                tr(
                  context,
                  ru: 'Уже в сборке · ${selected.length}',
                  en: 'Already in shipment · ${selected.length}',
                  be: 'Ужо ў зборцы · ${selected.length}',
                  zh: '已加入打包单 · ${selected.length}',
                ),
                style: _title,
              ),
              Text(
                tr(
                  context,
                  ru: 'В ячейке · $remaining',
                  en: 'In box · $remaining',
                  be: 'У вочках · $remaining',
                  zh: '货格中 · $remaining',
                ),
                style: _title,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        if (!tomorrow) ...[
          _ShiftAction(
            id: 'tomorrow',
            label: t('Завтра', '明天'),
            icon: Icons.event_rounded,
            onTap: turnPage,
          ),
          const SizedBox(height: 6),
        ],
        _ShiftAction(
          id: 'assemble',
          label: t('Добавить остальные в сборку', '把剩下的加入打包单'),
          icon: Icons.inventory_2_outlined,
          onTap: assemble,
          primary: tomorrow,
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _PhaseTitle(
        placed < total
            ? t('Ячейки клиентов', '客户货格')
            : packed
            ? t('День сборки', '打包日期')
            : t('Сборка на сегодня', '今天的打包单'),
      ),
      const SizedBox(height: 8),
      _Guide(message, retry: retry),
      const SizedBox(height: 12),
      if (placed < total) shelves() else if (!packed) slip() else calendar(),
    ],
  );
}
