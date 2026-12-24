part of 'journey_ui.dart';

class _RoutePaper extends CustomPainter {
  const _RoutePaper();
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xffcbe8e0), lessonPaper],
        ).createShader(rect),
    );
    // A dotted route in the margins echoes the chapter map.
    final w = size.width, h = size.height;
    final path = Path()
      ..moveTo(-10, h * .38)
      ..cubicTo(w * .42, h * .13, w * .43, h * 1.1, w * .82, h * .92)
      ..quadraticBezierTo(w, h * .82, w - 15, h * .25);
    final ink = Paint()
      ..color = const Color(0x2630806b)
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    for (final segment in path.computeMetrics()) {
      for (double d = 0; d < segment.length; d += 13) {
        canvas.drawPath(segment.extractPath(d, d + 5), ink);
      }
    }
    canvas.drawCircle(Offset(w - 15, h * .25), 5, ink);
  }

  @override
  bool shouldRepaint(_RoutePaper old) => false;
}

class _Keycap extends StatefulWidget {
  const _Keycap({
    required this.id,
    required this.tap,
    required this.child,
    this.hot = false,
    this.selected = false,
    this.inset = 12,
  });
  final String id;
  final Widget child;
  final VoidCallback tap;
  final bool hot, selected;
  final double inset;
  @override
  State<_Keycap> createState() => _KeycapState();
}

class _KeycapState extends State<_Keycap> {
  bool down = false;
  @override
  Widget build(BuildContext context) {
    final hot = widget.hot, active = widget.selected && !hot;
    final radius = BorderRadius.circular(16);
    return AnimatedContainer(
      duration: warehouseMotion(context, 80),
      transform: Matrix4.translationValues(0.0, down ? 3.0 : 0.0, 0.0),
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: active
                ? warehouseInk
                : hot
                ? const Color(0xffcc7b24)
                : const Color(0xffbed5cc),
            offset: Offset(0, down ? 0 : 3),
          ),
        ],
      ),
      child: Material(
        borderRadius: radius,
        color: active
            ? warehouseJade
            : hot
            ? warehouseGold
            : Colors.white,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: ValueKey(widget.id),
          onTap: widget.tap,
          onHighlightChanged: (v) {
            if (mounted) setState(() => down = v);
          },
          focusColor: const Color(0x5540b998),
          splashColor: const Color(0x3035bc8e),
          child: Ink(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: active
                    ? const [Color(0xff20846d), warehouseJade]
                    : hot
                    ? const [Color(0xffffe69b), warehouseGold]
                    : const [Colors.white, Color(0xfff9fdfb)],
              ),
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: widget.inset,
                  vertical: 8,
                ),
                child: IconTheme(
                  data: IconThemeData(
                    color: active ? Colors.white : warehouseJade,
                  ),
                  child: widget.child,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LabelStrip extends StatelessWidget {
  const _LabelStrip({required this.text, this.art});
  final String text;
  final Widget? art;
  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: warehouseInk,
      borderRadius: BorderRadius.circular(18),
    ),
    padding: const EdgeInsets.fromLTRB(10, 7, 14, 7),
    child: Row(
      children: [
        if (art != null) ...[art!, const SizedBox(width: 12)],
        Expanded(
          child: Text(text, style: _bold.copyWith(color: Colors.white)),
        ),
        const SizedBox(width: 6),
        for (final w in [2.0, 1.0, 3.0, 1.0, 2.0, 4.0])
          Container(
            color: const Color(0x9987cab6),
            width: w,
            height: 26,
            margin: const EdgeInsets.only(left: 2),
          ),
      ],
    ),
  );
}

class _Medal extends StatelessWidget {
  const _Medal({required this.icon, required this.text});
  final IconData icon;
  final String text;
  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      gradient: const LinearGradient(colors: [warehouseInk, warehouseJade]),
      borderRadius: BorderRadius.circular(22),
    ),
    padding: const EdgeInsets.all(16),
    child: Column(
      children: [
        TweenAnimationBuilder<double>(
          duration: warehouseMotion(context, 490),
          curve: Curves.easeOutBack,
          tween: Tween(begin: .35, end: 1),
          builder: (_, v, child) => Transform.scale(scale: v, child: child),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.auto_awesome_rounded, color: warehouseGold),
              const SizedBox(width: 14),
              Container(
                padding: const EdgeInsets.all(13),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: warehouseGold,
                  border: Border.all(width: 4, color: const Color(0xffffe6a2)),
                  boxShadow: const [
                    BoxShadow(offset: Offset(0, 4), color: Color(0xffb56424)),
                  ],
                ),
                child: Icon(icon, color: warehouseInk, size: 36),
              ),
              const SizedBox(width: 14),
              const Icon(Icons.auto_awesome_rounded, color: warehouseGold),
            ],
          ),
        ),
        const SizedBox(height: 13),
        Text(
          text,
          textAlign: TextAlign.center,
          style: _bold.copyWith(color: Colors.white, fontSize: 18),
        ),
      ],
    ),
  );
}

String _result(BuildContext c, Lesson step, Journey route) {
  final (ru, zh) = switch (step) {
    Lesson.desk || Lesson.item || Lesson.seller => (
      'Теперь продавец подготовит товар к отправке. Трек появится после передачи курьеру.',
      '卖家将备货，交给快递员后可查询运单号。',
    ),
    Lesson.address when route.missingCode => (
      'Без кода склад может отложить посылку в NO CODE. Добавь свой код к адресу.',
      '没有客户编号可能会成为无主件，记得在地址中填写编号。',
    ),
    Lesson.address => (
      'Код в адресе поможет найти владельца коробки.',
      '地址中的编号有助于识别包裹主人。',
    ),
    Lesson.tracking => (
      'Именно трек связывает коробку с заказом. Добавь его в кабинет до приёмки.',
      '运单号能关联订单与包裹，请在入库前添加。',
    ),
    Lesson.terminal => (
      'Отметка курьера означает доставку. В кабинете приёмка появится после сканирования.',
      '签收是快递送达。仓库扫描后才显示入库。',
    ),
    Lesson.receiving when route.missingCode => (
      'Коробка без кода. Чтобы найти владельца, склад сверит трек с заказом.',
      '包裹没有客户编号，仓库需要用订单中的运单号确认收件人。',
    ),
    Lesson.receiving || Lesson.noCode => (
      'Владелец найден! Если нет кода, пригодится подтверждение с треком из заказа.',
      '找到主人了！无编号时可用订单物流凭证认领。',
    ),
    Lesson.sorting || Lesson.cart => (
      'Ряд найден. Дальше у каждой коробки своя ячейка.',
      '已找到货架排，下一步分配货位。',
    ),
    Lesson.storage || Lesson.night || Lesson.assembly => (
      'После приёмки, завершения или отмены фото сборка доступна на следующий день по Китаю.',
      '入库、完成或取消拍照后，按中国时间次日可合箱。',
    ),
    Lesson.request => (
      'До приёмки запроси фото в карточке трека. После приёмки обратись к сотруднику.',
      '入库前可在运单详情中申请拍照，入库后请联系工作人员。',
    ),
    Lesson.home when !route.requested => (
      'Без снимков ошибка может открыться только дома. Запрашивай фото до приёмки.',
      '不拍照可能到家才发现问题，请在入库前申请。',
    ),
    Lesson.photo || Lesson.defect => (
      'Фото до отправки помогает вовремя обсудить замену с продавцом.',
      '发货前核对照片，方便及时联系卖家换货。',
    ),
    Lesson.packing => (
      'Все три груза защищены. Создание сборки и отгрузка происходят в разное время.',
      '三件都已保护好。创建合箱后还需要打包才能发货。',
    ),
    Lesson.density => (
      'Точно по размеру! Чем меньше воздуха в коробке, тем выше плотность.',
      '刚好装满！空隙越少，密度越高。',
    ),
    Lesson.dispatch => (
      'Все места в кузове. Можно передавать груз перевозчику.',
      '装车完成，可以交给承运商了。',
    ),
    Lesson.road => (
      'Маршрут проверен. Уточняй последнее место, задержку и прогноз прибытия.',
      '已核实路线、延误和预计到达时间。',
    ),
    Lesson.weigh => (
      'Сравнивай вес с одинаковой упаковкой и без лишней тары.',
      '比较重量时，请确保包装相同并扣除多余皮重。',
    ),
    Lesson.home ||
    Lesson.finish => ('Рейс завершён. Коробка дошла до дома!', '旅程完成，包裹已到家！'),
  };
  return _word(c, ru, zh);
}
