part of 'visits.dart';

class _VisitHeader extends StatelessWidget implements PreferredSizeWidget {
  const _VisitHeader({required this.title, required this.busy, this.refresh});
  final String title;
  final bool busy;
  final VoidCallback? refresh;
  @override
  Size get preferredSize => const Size.fromHeight(58);

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: _mist,
    child: SafeArea(
      bottom: false,
      child: Column(
        children: [
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 580),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    children: [
                      BackButton(
                        color: warehouseInk,
                        style: IconButton.styleFrom(
                          backgroundColor: Colors.white.withValues(alpha: .92),
                          fixedSize: const Size.square(44),
                          iconSize: 21,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            title,
                            style: _title.copyWith(
                              fontSize: 23,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ),
                      if (refresh != null)
                        IconButton(
                          tooltip: tr(
                            context,
                            ru: 'Обновить гостевую книгу',
                            zh: '刷新留言簿',
                          ),
                          icon: const Icon(Icons.refresh_rounded),
                          color: warehouseInk,
                          onPressed: busy ? null : refresh,
                          style: IconButton.styleFrom(
                            backgroundColor: Colors.white.withValues(
                              alpha: .85,
                            ),
                            fixedSize: const Size.square(44),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (busy)
            const LinearProgressIndicator(
              minHeight: 2,
              color: warehouseJade,
              backgroundColor: _mist,
            )
          else
            const SizedBox(height: 2),
        ],
      ),
    ),
  );
}

class _VisitStop extends StatelessWidget {
  const _VisitStop({
    required this.number,
    required this.name,
    required this.player,
    required this.last,
    required this.reward,
    required this.visit,
  });
  final int number, reward;
  final String name;
  final DailyPlayer player;
  final bool last;
  final VoidCallback? visit;
  @override
  Widget build(BuildContext context) {
    String t(String ru, String zh) => tr(context, ru: ru, zh: zh);
    final done = player.helped;
    return Stack(
      alignment: Alignment.centerLeft,
      children: [
        if (!last || number > 1)
          Positioned(
            left: 30,
            top: 0,
            bottom: 0,
            child: FractionallySizedBox(
              heightFactor: number == 1 || last ? 0.5 : 1,
              alignment: number == 1
                  ? Alignment.bottomCenter
                  : Alignment.topCenter,
              child: Container(width: 3, color: const Color(0xffbcdbcc)),
            ),
          ),
        Positioned(
          left: 16,
          child: Container(
            width: 31,
            height: 31,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: done ? warehouseJade : const Color(0xffffdf94),
              border: Border.all(color: Colors.white, width: 2),
              shape: BoxShape.circle,
            ),
            child: done
                ? const Icon(Icons.check_rounded, color: Colors.white, size: 19)
                : Text('$number', style: _title.copyWith(fontSize: 14)),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(57, 5, 14, 5),
          child: Material(
            color: done ? const Color(0xffdfefe7) : Colors.white,
            borderRadius: BorderRadius.circular(19),
            child: InkWell(
              key: ValueKey('visit-${player.id}'),
              borderRadius: BorderRadius.circular(19),
              onTap: visit,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(11, 10, 7, 10),
                child: Row(
                  children: [
                    WarehouseArt.hud(
                      done ? 3 : 0,
                      width: MediaQuery.sizeOf(context).width > 360 ? 54 : 38,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
                            style: _title.copyWith(fontSize: 16, height: 1.18),
                          ),
                          const SizedBox(height: 4),
                          Wrap(
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 6,
                            children: [
                              Text(
                                done
                                    ? t('Разгружено', '已卸货')
                                    : t('В гости', '去拜访'),
                                style: _copy.copyWith(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              if (!done && reward > 0)
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const WarehouseArt.hud(4, width: 19),
                                    Text(
                                      ' +$reward',
                                      style: _title.copyWith(
                                        color: const Color(0xff965112),
                                        fontSize: 14,
                                      ),
                                    ),
                                  ],
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.chevron_right_rounded,
                      color: warehouseJade,
                      size: 21,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _EmptyStop extends StatelessWidget {
  const _EmptyStop({required this.refresh});
  final VoidCallback? refresh;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
    decoration: BoxDecoration(
      gradient: const LinearGradient(colors: [warehouseInk, Color(0xff196b5e)]),
      borderRadius: BorderRadius.circular(21),
      boxShadow: const [
        BoxShadow(
          color: Color(0x20153431),
          blurRadius: 14,
          offset: Offset(0, 6),
        ),
      ],
    ),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                tr(context, ru: 'У соседей пока закрыто', zh: '邻居还没开门'),
                style: _title.copyWith(fontSize: 18, color: Colors.white),
              ),
              const SizedBox(height: 5),
              Text(
                tr(
                  context,
                  ru: 'Загляните позже или пригласите гостей через «Ворота» на складе.',
                  zh: '请稍后再来，或在仓库的“大门”处迎接访客。',
                ),
                style: _copy.copyWith(
                  color: const Color(0xffd1f3e6),
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 12),
              _TravelButton(
                id: 'visit-demo',
                label: tr(context, ru: 'В гости к мастеру Чэню', zh: '拜访陈师傅'),
                onPressed: () => showModalBottomSheet<void>(
                  context: context,
                  isScrollControlled: true,
                  useSafeArea: true,
                  backgroundColor: _paper,
                  builder: (_) => const _DemoVisit(),
                ),
                withTruck: false,
              ),
              const SizedBox(height: 4),
              TextButton(
                key: const ValueKey('refresh-neighbours'),
                style: TextButton.styleFrom(foregroundColor: Colors.white),
                onPressed: refresh,
                child: Text(tr(context, ru: 'Проверить снова', zh: '重新检查')),
              ),
            ],
          ),
        ),
        if (MediaQuery.sizeOf(context).width >= 365) ...[
          const SizedBox(width: 10),
          const WarehouseArt.zone(5, width: 99),
        ],
      ],
    ),
  );
}

/// A fictional visit has no API, wallet or reference to the active account.
class _DemoVisit extends StatefulWidget {
  const _DemoVisit();
  @override
  State<_DemoVisit> createState() => _DemoVisitState();
}

class _DemoVisitState extends State<_DemoVisit> {
  int attempt = 0;
  bool done = false;
  @override
  Widget build(BuildContext context) {
    String t(String ru, String zh) => tr(context, ru: ru, zh: zh);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const DragonRoleArt(1, 56),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(t('Склад мастера Чэня', '陈师傅的仓库'), style: _title),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                  icon: const Icon(Icons.close_rounded, color: _forest),
                ),
              ],
            ),
            Text(
              t(
                'Вымышленный сосед · Тренировка без монет и отправки открыток',
                '虚拟邻居 · 练习不发放金币或寄送明信片',
              ),
              style: _copy,
            ),
            const SizedBox(height: 14),
            if (!done)
              NeighbourSorting(
                variant: attempt,
                onDone: () {
                  if (mounted) setState(() => done = true);
                },
              )
            else ...[
              const Center(child: WarehouseArt.zone(5, width: 124)),
              Text(
                t(
                  '«Все три коробки на месте! Успеваем к отправке. Спасибо!»',
                  '“三箱都放好了！赶上发车了，谢谢！”',
                ),
                style: _title,
              ),
              const SizedBox(height: 14),
              _TravelButton(
                id: 'demo-return',
                label: t('Вернуться к соседям', '返回邻居列表'),
                onPressed: () => Navigator.pop(context),
              ),
              TextButton(
                onPressed: () => setState(() {
                  attempt++;
                  done = false;
                }),
                child: Text(t('Ещё раз', '再来一次')),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _EmptyLetter extends StatelessWidget {
  const _EmptyLetter();
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(19),
    child: ColoredBox(
      color: Colors.white,
      child: Column(
        children: [
          LayoutBuilder(
            builder: (_, box) => Row(
              children: List.generate(
                (box.maxWidth / 16).floor(),
                (i) => Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: Transform(
                      transform: Matrix4.skewX(-.56),
                      child: ColoredBox(
                        color: i.isEven
                            ? const Color(0xff7ad5b7)
                            : warehouseGold,
                        child: const SizedBox(height: 5),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Transform.rotate(
                  angle: -.13,
                  child: const Icon(
                    Icons.markunread_rounded,
                    color: warehouseJade,
                    size: 36,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    tr(
                      context,
                      ru: 'После разгрузки здесь появятся открытки и благодарности.',
                      zh: '卸货后，这里会显示明信片和感谢消息。',
                    ),
                    style: _copy,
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
