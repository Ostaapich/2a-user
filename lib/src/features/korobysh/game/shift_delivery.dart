part of 'shift_game.dart';

enum _Phase { receipt, photo, decision, redirect, belt, reply }

/// Two independent cases. A delivery mark is evidence from the courier,
/// not an inbound scan. All identifiers are generated for this game only.
class _DeliveryRound extends StatefulWidget {
  const _DeliveryRound({
    super.key,
    required this.stage,
    required this.misrouted,
    required this.onDone,
    this.parcel,
    this.onStepChanged,
    this.onDecision,
  });

  final int stage;
  final JourneyParcel? parcel;
  final bool misrouted;
  final VoidCallback onDone;
  final VoidCallback? onStepChanged;
  final ValueChanged<bool>? onDecision;

  @override
  State<_DeliveryRound> createState() => _DeliveryRoundState();
}

class _DeliveryRoundState extends State<_DeliveryRound> {
  _Phase phase = _Phase.receipt;
  int scanned = 0;
  double swipe = 0;
  bool retry = false, done = false;

  String t(String ru, String zh) => tr(context, ru: ru, zh: zh);
  bool get wrongDock => widget.misrouted;
  bool get rerouteLesson => widget.parcel != null && wrongDock;
  int get level => widget.parcel?.variant ?? widget.stage - 1;
  int get seed => level * 7 + (wrongDock ? 0 : 1);
  int get house => widget.parcel?.house ?? 12 + (level * 11) % 70;
  int get gate => widget.parcel?.gate ?? 2 + level % 5;
  int get seenHouse => house + (wrongDock && level.isEven ? 1 : 0);
  int get seenGate => gate + (wrongDock && level.isOdd ? 1 : 0);
  // A wrong delivery recurs every third journey. Rotate its slots on
  // successive occurrences too, independently of which branch is active.
  int get slip =>
      widget.parcel == null ? (seed * 2 + 1) % 3 : (level + level ~/ 3) % 3;
  int get dock =>
      widget.parcel == null ? (level + 2) % 3 : (level ~/ 3 + 2) % 3;
  int get total => 3 + level.clamp(0, 2);
  int get place => widget.parcel == null
      ? total - 1 - (level % 2)
      : (2 + level + level ~/ 3) % total;
  bool get found => scanned > place;
  String get track => code(0);
  String code(int n) {
    if (widget.parcel case final parcel?) {
      final increment = const [1, 10, 100, -1, -10][level % 5];
      return parcel.trackWithOffset(n * increment);
    }
    final suffix = 1023 + seed * 37 % 8100;
    return 'SF ${721 + seed % 60} ${suffix + n}';
  }

  String address(int h, int g) => tr(
    context,
    ru: 'Чайная, $h · ворота $g',
    en: 'Tea, $h · Gate $g',
    be: 'Чайны, $h · вароты $g',
    zh: '茶叶路$h号 · $g号门',
  );

  void check(bool valid, _Phase next) {
    if (done) return;
    // Opening the report after the scan is just navigation.
    if (phase != _Phase.belt) widget.onDecision?.call(valid);
    setState(() {
      retry = !valid;
      if (valid) phase = next;
    });
    if (valid) widget.onStepChanged?.call();
  }

  void scan(bool ours, int turn) {
    if (!mounted || done || phase != _Phase.belt || found || turn != scanned) {
      return;
    }
    setState(() {
      retry = ours != (scanned == place);
      if (!retry) scanned++;
    });
    widget.onDecision?.call(!retry);
    if (found) widget.onStepChanged?.call();
  }

  void answer(bool correct) {
    if (done || phase != _Phase.reply) return;
    widget.onDecision?.call(correct);
    if (!correct) {
      setState(() => retry = true);
      return;
    }
    done = true;
    widget.onDone();
  }

  String get title => switch (phase) {
    _Phase.receipt => t('Квитанция курьера', '签收凭证'),
    _Phase.photo => t('Снимок курьера', '快递员的照片'),
    _Phase.decision => t('По следам курьера', '追踪快递'),
    _Phase.redirect => t('Куда перевезти?', '应该改送到哪儿？'),
    _Phase.belt => t('Лента приёмки', '入库传送带'),
    _Phase.reply => t('Что скажем клиенту?', '怎么回复客户？'),
  };

  String get message {
    if (retry) {
      return switch (phase) {
        _Phase.receipt => t(
          'Это другая коробка! Сверь цифры в конце.',
          '这是另一个包裹！差一位都不行，再对一下尾号。',
        ),
        _Phase.photo => t(
          'Сверь дом и ворота. У соседей точно такая же крыша!',
          '核对楼号和门号，隔壁的屋顶一模一样！',
        ),
        _Phase.decision =>
          wrongDock
              ? t(
                  'На нашей ленте её нет. Надо выяснить у курьера, где он её оставил.',
                  '包裹没上我们的传送带，得找快递员确认送到了哪里。',
                )
              : t(
                  'Ворота наши. Проверь очередь на сканирование.',
                  '快递员认出了我们的门。叫他回来前先查收货队列吧。',
                ),
        _Phase.redirect => t(
          'Так коробка снова уедет к соседям! Проверь адрес склада и номер ворот.',
          '这样又送错了！再看看仓库地址和门号。',
        ),
        _Phase.belt =>
          scanned == place
              ? t('Стой, это наша! Смахни вправо.', '等等，这是我们的！向右滑。')
              : t('Трек другой. Смахни коробку влево.', '单号不同，把这个包裹向左滑。'),
        _Phase.reply when rerouteLesson => t(
          'Курьер исправил ошибку, но сканирования ещё не было.',
          '快递员已改送到正确的仓库，但仓库还没扫码。',
        ),
        _Phase.reply =>
          wrongDock
              ? t(
                  'Курьер только обещал забрать коробку. Сканирования ещё не было.',
                  '快递员只说会去取件，仓库还没扫码。',
                )
              : t(
                  'Сканер только что нашёл наш трек. Вспомни, где стояла коробка.',
                  '刚刚扫到了这个单号。还记得包裹刚才在哪儿吗？',
                ),
      };
    }
    return switch (phase) {
      _Phase.receipt => t(
        'В Taobao «Доставлено». Найди квитанцию по треку.',
        '淘宝已签收，按运单号找到签收凭证。',
      ),
      _Phase.photo => t(
        'Сверь дом и ворота на фото с нашим складом.',
        '快递员在这里卸了货。照片里的楼号和门号都对吗？',
      ),
      _Phase.decision when rerouteLesson => t(
        'На фото другой адрес. Где искать коробку?',
        '照片上的地址不对。接下来去哪儿找？',
      ),
      _Phase.decision =>
        wrongDock
            ? t(
                'На фото чужие ворота. Где искать коробку?',
                '照片里不是我们的门。接下来去哪儿找？',
              )
            : t(
                'Адрес верный, а скана пока нет. Что проверим первым?',
                '地址正确，但仓库还没有扫码记录。先查什么？',
              ),
      _Phase.redirect => t(
        'Курьер на связи. «Ой, оставил у соседей! Куда теперь везти?» Выбери наши ворота.',
        '快递员说「哎呀，送到隔壁了！该往哪儿送？」选出我们的门。',
      ),
      _Phase.belt =>
        found
            ? t(
                'Пик! Склад видит трек только после сканирования.',
                '滴！仓库扫码后才有记录，淘宝在排队之前就显示签收了。',
              )
            : t(
                'Чужую коробку смахни влево, свою вправо.',
                '核对运单号。别人的包裹左滑，自己的右滑。',
              ),
      _Phase.reply when rerouteLesson => t(
        '«Забрал у соседей, привёз к вам!» — пишет курьер. Сканер пока молчит. Что скажем клиенту?',
        '快递员说「已从隔壁取回，送到你们仓库了！」还没扫码。怎么回复客户？',
      ),
      _Phase.reply =>
        wrongDock
            ? t(
                '«Заберу у соседей и привезу к вам», — ответил курьер. Что мы уже точно знаем?',
                '快递员说「我去隔壁取回再送过来。」现在能确认什么？',
              )
            : t(
                'Клиент видит трек в кабинете. Почему отметка Taobao появилась раньше?',
                '客户已经看到入库记录了。为什么淘宝更早显示签收？',
              ),
    };
  }

  Widget button(
    String id,
    String label,
    IconData icon,
    VoidCallback onTap, {
    bool primary = false,
    bool receipt = false,
  }) {
    final current = phase;
    return _DeliveryAction(
      id: id,
      label: label,
      icon: icon,
      primary: primary,
      receipt: receipt,
      onTap: () {
        if (mounted && !done && current == phase) onTap();
      },
    );
  }

  Widget pair(Widget left, Widget right, {bool reverse = false}) {
    if (reverse) (left, right) = (right, left);
    if (MediaQuery.textScalerOf(context).scale(15) > 20) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [left, right],
      );
    }
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: left),
          const SizedBox(width: 10),
          Expanded(child: right),
        ],
      ),
    );
  }

  List<Widget> get steps {
    final ours = address(house, gate);
    final actual = address(seenHouse, seenGate);
    final dockLabel = t('Наш склад', '我们的仓库');
    switch (phase) {
      case _Phase.receipt:
        return [
          _DeliveryStatus(
            zone: 7,
            label: t('Taobao · Доставлено', '淘宝 · 已签收'),
            detail: track,
          ),
          for (int i = 0; i < 3; i++)
            button(
              'receipt-$i',
              code(i - slip),
              Icons.receipt_long_outlined,
              () => check(i == slip, _Phase.photo),
              receipt: true,
            ),
        ];
      case _Phase.photo:
      case _Phase.decision:
        return [
          _DeliveryPaper(
            child: Column(
              children: [
                _CourierPhoto(house: seenHouse, gate: seenGate),
                const SizedBox(height: 3),
                _Address(
                  label: t('Курьер', '快递员'),
                  address: actual,
                  icon: Icons.camera_alt_outlined,
                ),
                const Divider(height: 1, color: warehouseSky),
                _Address(
                  label: dockLabel,
                  address: ours,
                  icon: Icons.warehouse_outlined,
                ),
              ],
            ),
          ),
          if (phase == _Phase.photo)
            pair(
              button(
                'same',
                t('Совпадают', '地址一致'),
                Icons.done_rounded,
                () => check(!wrongDock, _Phase.decision),
                primary: true,
              ),
              button(
                'different',
                t('Разные', '地址不同'),
                Icons.alt_route_rounded,
                () => check(wrongDock, _Phase.decision),
                primary: true,
              ),
              reverse: widget.parcel != null && (level ~/ 2).isOdd,
            )
          else
            pair(
              button(
                'queue',
                t('Очередь приёмки', '查看入库队列'),
                Icons.conveyor_belt,
                () => check(!wrongDock, _Phase.belt),
                primary: true,
              ),
              button(
                'clarify',
                t('Спросить курьера', '询问快递员'),
                Icons.chat_bubble_outline_rounded,
                () => check(wrongDock, _Phase.redirect),
                primary: true,
              ),
              reverse: widget.parcel != null && level % 5 >= 2,
            ),
        ];
      case _Phase.redirect:
        return [
          _DeliveryStatus(zone: 0, label: dockLabel, detail: ours),
          for (int i = 0; i < 3; i++)
            button(
              'dock-$i',
              address(
                house + ((i + 1) % 3 == dock ? 1 : 0),
                gate + ((i + 2) % 3 == dock ? 1 : 0),
              ),
              Icons.location_on_outlined,
              () => check(i == dock, _Phase.reply),
            ),
        ];
      case _Phase.belt:
        final turn = scanned;
        final onBelt = code(turn - place);
        return [
          GestureDetector(
            key: const ValueKey('shift-barcode'),
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onHorizontalDragStart: (_) => swipe = 0,
            onHorizontalDragUpdate: (d) => swipe += d.delta.dx,
            onHorizontalDragEnd: (d) {
              final speed = d.primaryVelocity ?? 0;
              if (swipe.abs() >= 26 || speed.abs() > 220) {
                scan(swipe.abs() >= 26 ? swipe > 0 : speed > 0, turn);
              }
            },
            child: _DeliveryPaper(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: warehouseInk,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      child: Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8,
                        children: [
                          Text(
                            t('Ищем трек', '目标运单'),
                            style: _title.copyWith(
                              fontSize: 14,
                              color: warehouseGold,
                            ),
                          ),
                          Text(
                            track,
                            style: _title.copyWith(
                              fontSize: 18,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  _Conveyor(remaining: found ? 0 : total - scanned),
                  if (found)
                    Text(
                      tr(
                        context,
                        ru: '$track · Принято',
                        en: '$track Adopted',
                        be: '$track · Прыняты',
                        zh: '$track · 已入库',
                      ),
                      textAlign: TextAlign.center,
                      style: _title,
                    )
                  else
                    Wrap(
                      alignment: WrapAlignment.spaceAround,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          tr(
                            context,
                            ru: 'На ленте · ${turn + 1}/$total',
                            en: 'On tape · ${turn + 1}/$total',
                            be: 'На стужцы · ${turn + 1}/$total',
                            zh: '传送带 · ${turn + 1}/$total',
                          ),
                          style: _title.copyWith(
                            fontSize: 14,
                            color: warehouseJade,
                          ),
                        ),
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SizedBox(
                              width: 142,
                              height: 28,
                              child: CustomPaint(painter: _Barcode(onBelt)),
                            ),
                            Text(onBelt, style: _title.copyWith(fontSize: 18)),
                          ],
                        ),
                      ],
                    ),
                  const SizedBox(height: 5),
                ],
              ),
            ),
          ),
          if (!found)
            pair(
              button(
                'other',
                t('Чужая', '其他包裹'),
                Icons.west_rounded,
                () => scan(false, turn),
                primary: true,
              ),
              button(
                'scan',
                t('Наша', '目标包裹'),
                Icons.east_rounded,
                () => scan(true, turn),
                primary: true,
              ),
            )
          else
            button(
              'report',
              t('Ответить клиенту', '回复客户'),
              Icons.chat_outlined,
              () => check(true, _Phase.reply),
              primary: true,
            ),
        ];
      case _Phase.reply:
        final answers = [
          button(
            'reported-scan',
            t(
              'Коробка ждала сканирования. Теперь мы её приняли.',
              '包裹刚才在排队等扫码，现在已入库。',
            ),
            Icons.inbox_outlined,
            () => answer(!wrongDock),
          ),
          button(
            'reported-redirect',
            widget.parcel != null
                ? t(
                    'Курьер перевёз коробку к нам. Ждём сканирования.',
                    '快递员已改送到我们仓库，正在等待扫码。',
                  )
                : t(
                    'Курьер привёз на другой склад. Ждём повторную доставку.',
                    '快递员送错仓库，正在等重新派送。',
                  ),
            Icons.local_shipping_outlined,
            () => answer(wrongDock),
          ),
        ];
        return [
          _DeliveryStatus(
            zone: wrongDock ? 7 : 0,
            label: track,
            detail: switch ((wrongDock, rerouteLesson)) {
              (false, _) => t('Склад принял посылку', '仓库已入库'),
              (true, true) => t('Ждём сканирования', '等待扫码'),
              (true, false) => t('Ждём повторную доставку', '等待重新派送'),
            },
          ),
          if (widget.parcel != null && level.isOdd)
            ...answers.reversed
          else
            ...answers,
        ];
    }
  }

  int get step => switch (phase) {
    _Phase.receipt => 1,
    _Phase.photo => 2,
    _Phase.decision => 3,
    _Phase.belt || _Phase.redirect => 4,
    _Phase.reply => 5,
  };

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 4),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 9,
      children: [
        MissionBrief(
          step: step,
          roleIndex: 1,
          title: _PhaseTitle(
            title,
            style: _title.copyWith(fontSize: 18, color: warehouseInk),
            scrollToStart: widget.onStepChanged == null,
          ),
          message: message,
          problem: retry,
        ),
        ...steps,
      ],
    ),
  );
}
