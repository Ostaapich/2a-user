part of 'journey_ui.dart';

String _parcelMass(BuildContext context, JourneyParcel parcel) =>
    '${parcel.massTenths ~/ 10}${_word(context, ',', '.')}${parcel.massTenths % 10}';

extension _Tasks on _LessonBoardState {
  (String?, List<Widget>) task() {
    Widget next(String label) => choice('next', label, pass, hot: true);
    Widget correct(
      String id,
      String text,
      bool ok,
      String hint, {
      IconData? icon,
    }) => choice(id, text, () => ok ? pass() : feedback(hint), icon: icon);
    Widget shipment(String label, int index) =>
        card(label, art: WarehouseArt.zone(index, width: 70));
    Widget racks() => _Racks(
      task: step,
      parcel: parcel,
      onDone: pass,
      onSortingRound: widget.onSortingRound,
      onRackHint: widget.game.skillMode == SkillMode.beginner
          ? null
          : widget.onRackHint,
    );
    final way = route.way;
    final size = parcel.shoeSize;
    final story = !widget.practice;
    final mass = _parcelMass(context, parcel);
    final contents = switch (parcel.extra) {
      ParcelExtra.none => t('Кроссовки', '运动鞋'),
      ParcelExtra.backpack => t('Кроссовки и рюкзак', '运动鞋和背包'),
      ParcelExtra.tea => t('Кроссовки и чай', '运动鞋和茶叶'),
    };
    switch (step) {
      case Lesson.desk:
        return (
          t('Везём кроссовки из Китая! Как купим пару?', '从中国买双运动鞋吧！选哪种购买方式？'),
          [
            _PurchaseDesk(
              size: size,
              onChoose: (w) {
                route.way = w;
                pass();
              },
            ),
          ],
        );
      case Lesson.item:
        return (
          switch (way) {
            PurchaseWay.shop => tr(
              context,
              ru: 'Нашли модель по запросу на русском! Выбери одну чёрную пару, размер $size.',
              en: 'Found a match for your Russian search! Select one black pair in size $size.',
              be: 'Знайшлі мадэль па запыце на рускай! Выберы адну чорную пару, памер $size.',
              zh: '商城支持俄语搜索。请选一双黑色$size码的运动鞋。',
            ),
            PurchaseWay.self => tr(
              context,
              ru: 'На площадке проверь вариант у продавца до оплаты. Ищем одну чёрную пару, размер $size.',
              en: 'We\'re looking for one black couple, $size.',
              be: 'На пляцоўцы правер варыянт у прадаўца да аплаты. Шукаем адну чорную пару, памер $size.',
              zh: '付款前和卖家确认款式。要一双黑色$size码运动鞋。',
            ),
            PurchaseWay.manager => tr(
              context,
              ru: 'Ссылка в бланке. Укажи менеджеру одну чёрную пару, размер $size.',
              en: 'I want you to tell the manager one black couple, size $size.',
              be: 'Спасылка ў бланку. Пакажы менеджэру адну чорную пару, памер $size.',
              zh: '代购单需要链接、数量、颜色和尺码。请选一双黑色$size码运动鞋，提交经理报价。',
            ),
          },
          [_ShoeOrder(target: size, onDone: pass)],
        );
      case Lesson.address:
        return (
          tr(
            context,
            ru: 'Укажи адрес склада и код ${parcel.code}. По коду склад узнает твою посылку.',
            en: 'Give me the warehouse address and code ${parcel.code}. The warehouse will recognize your package by code.',
            be: 'Пакажы адрас складу і код ${parcel.code}. Па коды склад даведаецца тваю пасылку.',
            zh: '填写仓库地址和编号 ${parcel.code}，方便仓库识别你的包裹。',
          ),
          [
            shipment(
              tr(
                context,
                ru: 'Чайная, ${parcel.house} · ворота ${parcel.gate}',
                en: 'Tea, ${parcel.house} · Gate ${parcel.gate}',
                be: 'Чайны, ${parcel.house} · вароты ${parcel.gate}',
                zh: '茶叶路${parcel.house}号 · ${parcel.gate}号门',
              ),
              0,
            ),
            choice(
              'code',
              tr(
                context,
                ru: 'Добавить ${parcel.code} к адресу',
                en: 'Add ${parcel.code} to address',
                be: 'Дадаць ${parcel.code} да адрасу',
                zh: '地址加上 ${parcel.code}',
              ),
              pass,
              hot: true,
            ),
            choice('omit', t('Уже отправили без кода', '已寄出，漏填了编号'), () {
              route.missingCode = true;
              pass();
            }),
          ],
        );
      case Lesson.seller:
        return (
          way == PurchaseWay.manager
              ? t(
                  'Сверь заказ перед оплатой. После выкупа продавец упакует пару и выдаст трек.',
                  '先核对经理报价，再确认付款。卖家发货后会提供运单号。',
                )
              : t(
                  'Покупка оформлена. Продавцу ещё нужно упаковать пару и передать её курьеру. Когда появится трек?',
                  '下单后卖家还要打包交给快递。运单号什么时候出现？',
                ),
          [
            _ShoeTicket(size),
            if (way == PurchaseWay.manager)
              next(t('Подтвердить расчёт', '确认报价'))
            else ...[
              correct(
                'pay',
                t('Сразу при оплате', '付款时立即出现'),
                false,
                t(
                  'Чек подтверждает оплату. Для трека нужна отправка.',
                  '支付凭证只能证明付款，发货后才有运单号。',
                ),
              ),
              next(t('При отправке продавцом', '卖家发货时')),
            ],
          ],
        );
      case Lesson.tracking:
        return (
          parcel.compareTracks
              ? tr(
                  context,
                  ru: 'Продавец прислал трек ${parcel.track}. Найди его среди похожих накладных.',
                  en: 'The salesman sent track ${parcel.track}. Find it among similar bills.',
                  be: 'Прадавец даслаў трэк ${parcel.track}. Знайдзі яго сярод падобных накладных.',
                  zh: '卖家的运单号是 ${parcel.track}。从相近的运单中找到它。',
                )
              : t(
                  'Найди трек на накладной и нажми на него. При самовыкупе его нужно добавить в кабинет.',
                  '在运单上点选快递单号。自购时需将它添加到账户。',
                ),
          [
            _ScanDesk(
              parcel: parcel,
              missing: route.missingCode,
              tracking: true,
              onDone: pass,
            ),
          ],
        );
      case Lesson.request:
        if (widget.practice) {
          // Practice asks how to request a photo at the given delivery stage.
          final received = variation.isOdd;
          final status = received
              ? t('Уже на складе', '已入库')
              : t('Едет на склад', '送往仓库');
          return (
            t(
              'Хочешь сверить пару до отправки. Посмотри статус трека. Как запросить фото?',
              '发货前想核对一下鞋子。看看运单状态，该怎么申请拍照？',
            ),
            [
              shipment('$status · ${parcel.track}', 3),
              correct(
                'yes',
                t('В карточке трека', '在运单详情中申请'),
                !received,
                t(
                  'Коробку уже приняли. С новым запросом поможет сотрудник.',
                  '已入库，请联系工作人员申请补拍。',
                ),
              ),
              correct(
                'staff',
                t('Через сотрудника', '联系工作人员'),
                received,
                t(
                  'Коробка ещё в пути. Можно оформить запрос прямо в карточке трека.',
                  '还没入库，可直接在运单详情中申请。',
                ),
              ),
            ],
          );
        }
        return (
          t(
            'Пока коробка в пути, можно запросить фото. Доступные виды и цену покажет агент. После приёмки для нового запроса нужна помощь сотрудника.',
            '入库前可申请拍照。可选类型和价格由代理设置。入库后如需申请请联系工作人员。',
          ),
          [
            shipment(
              tr(
                context,
                ru: 'В пути · ${parcel.track}',
                en: 'On the way · ${parcel.track}',
                be: 'У дарозе · ${parcel.track}',
                zh: '运输中 · ${parcel.track}',
              ),
              3,
            ),
            choice('yes', t('Сверить пару с заказом', '核对鞋子与订单'), () {
              route.requested = true;
              pass();
            }, hot: true),
            choice('no', t('Распакую дома', '到家再拆'), () {
              route.requested = false;
              pass();
            }),
          ],
        );
      case Lesson.terminal:
        return (
          null,
          [
            DeliveryLesson(
              onWin: pass,
              stage: variation + 1,
              parcel: parcel,
              onStepChanged: resetScroll,
            ),
          ],
        );
      case Lesson.receiving:
        return (
          t(
            'Курьер доставил коробку. Проведи по штрихкоду или нажми на него. Найди владельца по коду.',
            '快递员已送达。滑过或轻点条码，按编号找到收件人。',
          ),
          [_ScanDesk(parcel: parcel, missing: route.missingCode, onDone: pass)],
        );
      case Lesson.noCode:
        return (
          t(
            'Без кода коробка попала в NO CODE. Перетащи её к треку из заказа или нажми на совпадение.',
            '包裹缺少编号。拖到订单中对应的运单号，或点选匹配项。',
          ),
          [racks()],
        );
      case Lesson.photo:
        return (
          t(
            'Сними общий вид и ярлык с размером. Смахни, чтобы сменить ракурс.',
            '滑动切换角度，拍下全貌和尺码标签。发货前和订单核对。',
          ),
          [
            _Camera(
              parcel: parcel,
              onDone: pass,
              onPhotoTaken: widget.onPhotoTaken,
            ),
          ],
        );
      case Lesson.defect:
        return (
          t(
            'Сверь фото с заказом. Отметь отличия или подтверди совпадение.',
            '对照订单和照片，标出差异或确认一致。',
          ),
          [
            _ComparePair(
              parcel: parcel,
              onDone: pass,
              onReplacementArrived: widget.onReplacementArrived,
            ),
          ],
        );
      case Lesson.sorting:
        return (
          t(
            'Распредели три коробки по рядам. Перетащи каждую в свой отсек или нажми на номер.',
            '按排号分拣三个包裹。拖入对应的临时分拣格或点选编号。',
          ),
          [racks()],
        );
      case Lesson.cart:
        return (
          widget.game.skillMode != SkillMode.beginner
              ? t(
                  'Забери отмеченные коробки, затем вези их к флагу. Веди пальцем или нажимай на клетки.',
                  '先取标出的包裹，再送到旗子处。可以滑动或点相邻格。',
                )
              : route.requested
              ? tr(
                  context,
                  ru: 'После фото везём ${parcel.code} к флажку. Веди тележку пальцем или нажимай на клетки.',
                  en: 'After the photo, we take ${parcel.code} to the flag.',
                  be: 'Пасля фота вязём ${parcel.code} да сцяжка. Вядзі каляску пальцам або націскай на клеткі.',
                  zh: '拍照后推车上有不同排的包裹。绕开障碍，把 ${parcel.code} 送到指定货架。',
                )
              : t(
                  'Попробуй доехать до флага за пять ходов. Веди пальцем или нажимай на клетки.',
                  '试试五步内推到旗子处。滑动或点相邻格都行。',
                ),
          [
            _Cart(
              onDone: pass,
              row: parcel.row,
              variation: variation,
              skill: widget.game.skillMode,
            ),
          ],
        );
      case Lesson.storage:
        return (
          t(
            'Найди код с коробки. Нажми на ячейку или перетащи в неё коробку.',
            '每位客户都有自己的货位。拖到对应编号或点选货位。',
          ),
          [racks()],
        );
      case Lesson.night:
        if (widget.practice) {
          final yesterday = variation.isOdd;
          final event = switch (variation % 3) {
            0 => t('Коробку приняли', '包裹已入库'),
            1 => t('Фото готовы', '已完成拍照'),
            _ => t('Запрос фото отменили', '已取消拍照'),
          };
          return (
            t(
              'Когда этот трек впервые можно добавить в сборку? Считаем дни по Китаю.',
              '这票货最早哪天可以合箱？按中国时间计算。',
            ),
            [
              shipment(
                yesterday
                    ? tr(
                        context,
                        ru: '$event вчера',
                        en: '$event yesterday',
                        be: '$event учора',
                        zh: '昨天$event',
                      )
                    : tr(
                        context,
                        ru: '$event сегодня',
                        en: '$event Today',
                        be: '$event сёння',
                        zh: '今天$event',
                      ),
                2,
              ),
              correct(
                'now',
                t('Сегодня', '今天'),
                yesterday,
                t(
                  'Склад ещё раскладывает товар. Добавить его можно завтра.',
                  '仓库还在分货，明天才能合箱。',
                ),
              ),
              correct(
                'sleep',
                t('Завтра', '明天'),
                !yesterday,
                t(
                  'В Китае уже наступил следующий день. Можно собрать сегодня.',
                  '已经跨过午夜，今天就能合箱。',
                ),
              ),
            ],
          );
        }
        return (
          t(
            route.requested
                ? 'Сегодня сделали фото. Товар ещё нужно вернуть в ячейку. Когда его можно добавить в сборку по времени Китая?'
                : 'Сегодня приняли посылку. Развозим коробки по ячейкам. Когда можно добавить товар в сборку по времени Китая?',
            route.requested
                ? '今天拍完照，还要放回货位。按中国时间，哪天可以合箱？'
                : '今天入库，还要分配货位。按中国时间，哪天可以合箱？',
          ),
          [
            _Night(morning: turn > 0),
            if (turn == 0)
              ..._choices(variation, [
                correct(
                  'now',
                  t('Собрать сегодня', '今天合箱'),
                  false,
                  t('Смена ещё идёт. Дождись завтрашнего дня.', '还在上架，等到明天吧。'),
                ),
                choice('sleep', t('Дождаться утра', '快进到次日'), tick),
              ])
            else
              next(t('Создать сборку', '创建合箱')),
          ],
        );
      case Lesson.assembly:
        return (
          parcel.availableExtra == ParcelExtra.backpack
              ? t(
                  'Положи кроссовки в коробку. Рюкзак берём?',
                  '把运动鞋放进箱子。背包可选，茶叶今天才入库。',
                )
              : t(
                  'Положи кроссовки в коробку. Добавим чай?',
                  '把运动鞋放进箱子。要加茶叶吗？背包今天才入库。',
                ),
          [
            _BundleBench(
              parcel: parcel,
              onDone: (extra) {
                route.extra = extra;
                pass();
              },
            ),
          ],
        );
      case Lesson.packing:
        return (
          story
              ? t(
                  'Помоги соседям с упаковкой или пропусти.',
                  '要帮邻居吗？为三件货物选择包装。',
                )
              : t(
                  'Перетащи груз с ленты в упаковку или нажми на неё.',
                  '把货物拖进包装，或轻点包装。',
                ),
          [
            _PackStation(variation: variation, onDone: pass),
            if (story)
              TextButton.icon(
                key: const ValueKey('lesson-skip-packing'),
                style: TextButton.styleFrom(
                  foregroundColor: warehouseInk,
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(48, 44),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: () {
                  route.skipHelping();
                  pass();
                },
                icon: const Icon(Icons.skip_next_rounded),
                label: Text(t('К своей посылке', '继续寄自己的包裹'), style: _bold),
              ),
          ],
        );
      case Lesson.density:
        final litres = parcel.litres;
        return (
          tr(
            context,
            ru: '$contents · $mass кг, $litres л. Подвинь стенку или выбери коробку без пустот.',
            en: '$contents · $mass kg, $litres l. Move the wall or choose the box without void.',
            be: '$contents · $mass кг, $litres л. Пасунь сценку або выберы скрынку без пустот.',
            zh: '$contents · $mass 公斤，$litres 升。拖动箱壁或选合适的尺寸。',
          ),
          [_VolumeBench(parcel: parcel, onDone: pass)],
        );
      case Lesson.dispatch:
        return (
          t(
            'Перетащи грузы в кузов или нажимай на клетки. Заполни кузов без пробелов.',
            '拖动货物或点选格子，把车厢装满。',
          ),
          [
            _LoadTruck(
              variation: variation,
              onDone: pass,
              skill: widget.game.skillMode,
            ),
          ],
        );
      case Lesson.road:
        return (
          null,
          [
            _game(
              CarrierGame(
                journey: true,
                stage: variation + 1,
                onWin: pass,
                haptics: widget.game.hapticsEnabled,
              ),
            ),
          ],
        );
      case Lesson.weigh:
        return (
          null,
          [
            _game(
              WeighingGame(
                journey: true,
                parcel: parcel,
                stage: variation + 1,
                onWin: pass,
              ),
            ),
          ],
        );
      case Lesson.home:
        final missed = parcel.wrongAtHome(requested: route.requested);
        final white = missed && parcel.wrongColor;
        final color = white ? t('Белые', '白色') : t('Чёрные', '黑色');
        final receivedSize = missed ? parcel.sentSize : parcel.shoeSize;
        final model = missed ? parcel.sentModel : parcel.model;
        return (
          turn == 0
              ? t('Потяни ленту вправо или нажми на крышку.', '向右拉开胶带或轻点箱盖。')
              : tr(
                  context,
                  ru: '$contents · $mass кг · ${parcel.litres} л',
                  zh: '$contents · $mass 公斤 · ${parcel.litres} 升',
                  en: '$contents · $mass kg · ${parcel.litres} L',
                  be: '$contents · $mass кг · ${parcel.litres} л',
                ),
          [
            if (turn == 0)
              _OpenParcel(
                onDone: () {
                  if (!mounted || turn != 0) return;
                  tick();
                  widget.onParcelOpened?.call();
                },
              )
            else ...[
              card(
                tr(
                  context,
                  ru: '$color · EU $receivedSize · Модель $model',
                  en: '$color · EU $receivedSize · Model $model',
                  be: '$color · EU $receivedSize · Мадэль $model',
                  zh: '$color · EU $receivedSize · 款号 $model',
                ),
                art: _Sneaker(white: white),
              ),
              Text(
                parcel.mismatches.isEmpty
                    ? t('Всё совпало с заказом!', '全部符合订单！')
                    : !missed
                    ? t(
                        'Замена подошла. Хорошо, что проверили пару ещё в Китае!',
                        '换来的鞋合脚！幸好发货前核对了商品。',
                      )
                    : tr(
                        context,
                        ru: 'Нам прислали не ту пару. Заказали чёрные, EU $size, модель ${parcel.model}. Фото помогло бы сверить заказ до отправки.',
                        en: 'We were sent by the wrong couple, ordered by the blacks, EU $size, model ${parcel.model}.',
                        be: 'Нам даслалі не тую пару. Заказалі чорныя, EU $size, мадэль ${parcel.model}. Фота дапамагло б звярыць заказ да адпраўкі.',
                        zh: '卖家发错了。原订单是黑色 EU $size，款号 ${parcel.model}。发货前可以通过照片核对。',
                      ),
                style: _small,
              ),
              next(t('Завершить маршрут', '完成路线')),
            ],
          ],
        );
      case Lesson.finish:
        final left = Lesson.values
            .where((l) => l != Lesson.finish && !route.mastered(l))
            .length;
        final delivery = route.runs == 1
            ? t(
                'За доставку — 20 XP и праздничный образ!',
                '首次送达，获得20点经验和新春装扮！',
              )
            : t('Посылка дома!', '包裹到家！');
        final followUp = parcel.extra != ParcelExtra.none
            ? t('Загляни в альбом.', '快去看看收藏册。')
            : parcel.availableExtra == ParcelExtra.backpack
            ? t('Рюкзак остался на полке.', '背包留在仓库货架上。')
            : t('Чай остался на полке.', '茶叶留在仓库货架上。');
        return (
          '$delivery $followUp',
          [
            _Medal(
              icon: Icons.emoji_events_rounded,
              text: left == 0
                  ? t('Золотой образ открыт!', '金色装扮已解锁！')
                  : tr(
                      context,
                      ru: 'До золота · $left на карте',
                      en: 'Until gold · $left on the map',
                      be: 'Да золата · $left на карце',
                      zh: '再练 $left 项解锁金色装扮',
                    ),
            ),
            choice(
              'album',
              t('Посмотреть наклейки', '查看贴纸'),
              widget.onAlbum,
              hot: true,
            ),
            choice('return', t('Вернуться на склад', '返回仓库'), widget.onClose),
          ],
        );
    }
  }

  Widget _game(Widget board) => Container(
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(
      color: panel,
      borderRadius: BorderRadius.circular(19),
    ),
    child: board,
  );
}
