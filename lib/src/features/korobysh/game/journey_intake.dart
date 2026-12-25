part of 'journey_ui.dart';

/// The barcode and the order number are different targets on the same label.
class _ScanDesk extends StatefulWidget {
  const _ScanDesk({
    required this.parcel,
    required this.missing,
    required this.onDone,
    this.tracking = false,
  });
  final JourneyParcel parcel;
  final bool missing, tracking;
  final VoidCallback onDone;
  @override
  State<_ScanDesk> createState() => _ScanDeskState();
}

class _ScanDeskState extends _Worktop<_ScanDesk> {
  bool scanned = false;
  String? hint;
  double distance = 0;
  JourneyParcel get parcel => widget.parcel;
  String get owner => widget.missing ? 'NO CODE' : parcel.code;

  late final destinations = _choices(parcel.variant, [
    'K-${parcel.decoys.first}',
    owner,
    widget.missing ? parcel.code : 'NO CODE',
  ]);

  void read() {
    if (busy || scanned) return;
    _floorClick(context);
    hint = null;
    play(440, () {
      if (widget.tracking) {
        widget.onDone();
        return;
      }
      setState(() {
        scanned = true;
        busy = false;
      });
    });
  }

  void warn(String message) {
    if (busy || scanned) return;
    _floorClick(context);
    setState(() => hint = message);
  }

  void send(String id) {
    if (busy || !scanned) return;
    if (id == owner) {
      busy = true;
      widget.onDone();
    } else {
      _floorClick(context);
      setState(
        () => hint = widget.missing
            ? word('Кода нет. Отложи коробку в NO CODE.', '没有编号，请移至 NO CODE。')
            : word('Код есть на этикетке. Проверь все цифры.', '核对标签上编号的每一位。'),
      );
    }
  }

  Widget label(String key, String text, VoidCallback tap) {
    final bars = CustomPaint(painter: _CodeBars(text));
    final compact = widget.tracking;
    return GestureDetector(
      onHorizontalDragStart: (_) => distance = 0,
      onHorizontalDragUpdate: (d) {
        if (distance.abs() > 54) return;
        distance += d.delta.dx;
        if (distance.abs() > 54) tap();
      },
      child: Semantics(
        button: true,
        label: compact ? null : word('Считать трек', '扫描运单号'),
        child: InkWell(
          key: ValueKey('lesson-$key'),
          onTap: tap,
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (compact)
                Ink(
                  decoration: BoxDecoration(
                    color: const Color(0xffeff4ed),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 9),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 44),
                    child: Row(
                      children: [
                        Expanded(child: SizedBox(height: 24, child: bars)),
                        const SizedBox(width: 9),
                        Expanded(
                          flex: 2,
                          child: Text(
                            text,
                            textAlign: TextAlign.end,
                            style: _bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              else
                Column(
                  children: [
                    SizedBox(height: 49, width: double.infinity, child: bars),
                    const SizedBox(height: 4),
                    Text(
                      text,
                      style: const TextStyle(
                        color: warehouseInk,
                        letterSpacing: 2,
                        fontWeight: FontWeight.w900,
                        fontSize: 16,
                      ),
                    ),
                  ],
                ),
              if (compact ? key == 'next' && busy : !scanned)
                Positioned.fill(
                  child: Align(
                    alignment: Alignment(-.94 + 1.88 * motion.value, 0),
                    child: Container(
                      width: 3,
                      decoration: const BoxDecoration(
                        color: Color(0xffed5534),
                        boxShadow: [
                          BoxShadow(
                            color: Color(0xafff6b48),
                            blurRadius: 9,
                            spreadRadius: 3,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final compare = widget.tracking && parcel.compareTracks;
    void anotherBox() =>
        warn(word('Другой трек. Сверь последние цифры.', '运单号不对，再核对一下尾号。'));
    final printed = widget.missing ? '—' : parcel.code;
    final order = '№ ${parcel.order}';
    final status =
        hint ??
        (scanned
            ? widget.missing
                  ? word('Нет совпадения и кода', '无匹配或编号')
                  : word('Совпадение найдено', '匹配成功')
            : widget.tracking
            ? compare
                  ? tr(
                      context,
                      ru: 'Заказ № ${parcel.order}',
                      zh: '订单号 ${parcel.order}',
                      en: 'Order № ${parcel.order}',
                      be: 'Заказ № ${parcel.order}',
                    )
                  : word('Накладная продавца', '卖家发货单')
            : word('Терминал приёмки', '收货终端'));
    final color = hint != null || scanned && widget.missing
        ? warehouseGold
        : const Color(0xff97f5cd);
    return _ConsoleShell(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 4, 6, 10),
            child: Row(
              children: [
                Icon(
                  scanned || hint != null
                      ? Icons.info_outline_rounded
                      : Icons.qr_code_scanner_rounded,
                  color: color,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      status,
                      style: _packingText.copyWith(color: color),
                    ),
                  ),
                ),
                for (final i in [0, 1, 2])
                  Container(
                    width: 5,
                    height: 6 + i * 3.0,
                    margin: const EdgeInsets.only(left: 3),
                    color: color,
                  ),
              ],
            ),
          ),
          Material(
            color: Colors.white,
            clipBehavior: Clip.antiAlias,
            borderRadius: BorderRadius.circular(11),
            child: Padding(
              padding: const EdgeInsets.all(9),
              child: Column(
                spacing: widget.tracking ? 4 : 9,
                children: [
                  if (widget.tracking)
                    ..._choices<Widget>(parcel.variant, [
                      if (compare) ...[
                        label('other-a', parcel.nearbyTracks.first, anotherBox),
                        label('other-b', parcel.nearbyTracks.last, anotherBox),
                      ] else ...[
                        label(
                          'order',
                          order,
                          () => warn(
                            word(
                              'Это заказ. В нём бывает несколько треков.',
                              '这是订单号，一个订单可有多个运单。',
                            ),
                          ),
                        ),
                        label(
                          'recipient',
                          printed,
                          () => warn(
                            widget.missing
                                ? word('Код клиента не указан.', '未填写客户编号。')
                                : word(
                                    'Здесь указывают код клиента.',
                                    '这里是客户编号。',
                                  ),
                          ),
                        ),
                      ],
                      label('next', parcel.track, read),
                    ])
                  else ...[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(order, style: _bold),
                        Text(printed, style: _bold),
                      ],
                    ),
                    label('scan', parcel.track, read),
                  ],
                ],
              ),
            ),
          ),
          if (scanned) ...[
            const SizedBox(height: 9),
            Row(
              children: [
                for (final id in destinations)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: _Keycap(
                        id: 'lesson-$id',
                        inset: 2,
                        tap: () => send(id),
                        child: Center(
                          child: Text(
                            id,
                            style: _packingText,
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _CodeBars extends CustomPainter {
  const _CodeBars(this.label);
  final String label;
  @override
  void paint(Canvas c, Size s) {
    final p = Paint()..color = warehouseInk;
    double x = 0;
    for (int i = 0; x < s.width - 6; i++) {
      final w = 1.0 + (label.codeUnitAt(i % label.length) + i * 17) % 5;
      c.drawRect(Rect.fromLTWH(x, 0, w, s.height), p);
      x += w + 1 + (i * 3 % 4);
    }
  }

  @override
  bool shouldRepaint(_CodeBars old) => old.label != label;
}

/// Reuse the training racks. No personal tracks or game save are needed.
class NeighbourSorting extends StatelessWidget {
  const NeighbourSorting({
    super.key,
    required this.variant,
    required this.onDone,
  });
  final int variant;
  final VoidCallback onDone;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        _word(
          context,
          'Нажми на ряд с номером на коробке или перетащи её туда.',
          '按箱子上的编号点击对应的货架，或直接拖过去。',
        ),
        style: _small,
      ),
      _Racks(
        task: Lesson.sorting,
        parcel: JourneyParcel.practice(variant),
        onDone: onDone,
      ),
    ],
  );
}

/// Three consignments in one short sorting run. The last goes on the trolley.
class _Racks extends StatefulWidget {
  const _Racks({
    required this.task,
    required this.onDone,
    required this.parcel,
    this.onSortingRound,
    this.onRackHint,
  });
  final ValueChanged<int>? onSortingRound;
  final VoidCallback? onRackHint;
  final Lesson task;
  final JourneyParcel parcel;
  final VoidCallback onDone;
  @override
  State<_Racks> createState() => _RacksState();
}

class _RacksState extends _Worktop<_Racks> {
  int round = 0;
  int? wrong;
  bool get rows => widget.task == Lesson.sorting;
  bool get claim => widget.task == Lesson.noCode;
  JourneyParcel get parcel => widget.parcel;
  int get rowIndex => parcel.sortingRows[round] - 1;
  String get tag => rows
      ? tr(
          context,
          ru: 'Ряд ${rowIndex + 1}',
          en: 'Several ${rowIndex + 1}',
          be: 'Шэраг ${rowIndex + 1}',
          zh: '第${rowIndex + 1}排',
        )
      : claim
      ? parcel.track
      : parcel.code;
  late final labels = _labels();
  int get target => rows ? rowIndex : labels.indexOf(tag);

  List<String> _labels() {
    if (rows) return [for (var i = 1; i <= 9; i++) '$i'];
    if (!claim) return [for (final digits in parcel.storageLabels) 'K-$digits'];
    return parcel.claimLabels;
  }

  void deliver(int i) {
    if (busy) return;
    _floorClick(context);
    if (i != target) {
      if (wrong == null) widget.onRackHint?.call();
      setState(() => wrong = i);
      return;
    }
    wrong = null;
    play(320, () {
      if (!rows || round == 2) {
        widget.onDone();
        return;
      }
      setState(() {
        busy = false;
        round++;
        motion.reset();
      });
      widget.onSortingRound?.call(round);
    });
  }

  Widget get cargo => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(
      color: warehouseGold,
      borderRadius: BorderRadius.circular(12),
      boxShadow: const [
        BoxShadow(offset: Offset(0, 3), color: Color(0xffbc7024)),
      ],
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        CustomPaint(size: const Size(44, 35), painter: _ParcelSkin(round)),
        const SizedBox(width: 7),
        Flexible(child: Text(tag, style: _bold)),
      ],
    ),
  );
  @override
  Widget build(BuildContext context) {
    final columns = claim
        ? 1
        : rows
        ? 3
        : parcel.rack.columns;
    final storage = widget.task == Lesson.storage;
    final largeRack = storage && columns == 3;
    final list = labels;
    final title = wrong != null
        ? claim
              ? word('Проверь все цифры', '核对每一位')
              : word('Сверь метку', '核对编号')
        : claim
        ? word('Без кода', '无编号')
        : rows
        ? '${round + 1} / 3'
        : tr(
            context,
            ru: 'Ячеек · ${list.length}',
            en: 'Cell · ${list.length}',
            be: 'Ячэек · ${list.length}',
            zh: '货位 · ${list.length}',
          );
    return _ConsoleShell(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 2, 4, 14),
            child: Row(
              children: [
                Expanded(
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      title,
                      style: _packingText.copyWith(
                        color: wrong != null ? warehouseGold : Colors.white,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Flexible(
                  flex: 2,
                  child: Draggable<int>(
                    key: const ValueKey('rack-cargo'),
                    data: round,
                    maxSimultaneousDrags: busy ? 0 : 1,
                    dragAnchorStrategy: pointerDragAnchorStrategy,
                    feedback: Material(
                      color: Colors.transparent,
                      child: Transform.translate(
                        offset: const Offset(-75, -63),
                        child: SizedBox(width: 162, child: cargo),
                      ),
                    ),
                    childWhenDragging: Opacity(opacity: .35, child: cargo),
                    child: Transform.scale(
                      scale: 1 - .23 * motion.value,
                      child: cargo,
                    ),
                  ),
                ),
              ],
            ),
          ),
          LayoutBuilder(
            builder: (_, box) => Wrap(
              spacing: 5,
              runSpacing: largeRack ? 4 : 6,
              children: [
                for (final (i, label) in list.indexed)
                  SizedBox(
                    width: (box.maxWidth - (columns - 1) * 5) / columns,
                    child: DragTarget<int>(
                      onAcceptWithDetails: (d) {
                        if (d.data == round) deliver(i);
                      },
                      builder: (_, over, _) {
                        final right = busy && i == target, mistake = wrong == i;
                        final fill = right
                            ? const Color(0xff84edb9)
                            : mistake
                            ? const Color(0xffffc5a5)
                            : over.isNotEmpty
                            ? warehouseGold
                            : const Color(0xffe6f1e9);
                        return Material(
                          color: fill,
                          borderRadius: BorderRadius.circular(8),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            key: ValueKey('lesson-cell-$i'),
                            onTap: () => deliver(i),
                            child: Container(
                              decoration: const BoxDecoration(
                                border: Border(
                                  top: BorderSide(
                                    color: Color(0xff779c96),
                                    width: 4,
                                  ),
                                  bottom: BorderSide(
                                    color: Color(0xffde9152),
                                    width: 5,
                                  ),
                                ),
                              ),
                              constraints: BoxConstraints(
                                minHeight: largeRack ? 48 : 52,
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                                vertical: 4,
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  if (right ||
                                      mistake ||
                                      (!rows && !largeRack)) ...[
                                    Icon(
                                      right
                                          ? Icons.check_circle_rounded
                                          : mistake
                                          ? Icons.close_rounded
                                          : claim
                                          ? Icons.receipt_long_rounded
                                          : Icons.inventory_2_rounded,
                                      size: 17,
                                      color: mistake ? _problem : warehouseJade,
                                    ),
                                    const SizedBox(width: 5),
                                  ],
                                  Flexible(
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                        label,
                                        maxLines: 1,
                                        style: _bold.copyWith(
                                          fontSize: rows ? 20 : 15,
                                          letterSpacing: claim ? 1 : 0,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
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
