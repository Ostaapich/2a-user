part of 'journey_ui.dart';

/// Keep the complete journey separate from drills tied to physical stations.
/// The gate is the only destination without a parcel zone.
List<Lesson> drillsFor(Zone? zone) => switch (zone) {
  null => const [Lesson.terminal],
  Zone.receiving => const [Lesson.receiving, Lesson.tracking, Lesson.noCode],
  Zone.sorting => const [Lesson.sorting, Lesson.cart],
  Zone.storage => const [Lesson.storage, Lesson.night, Lesson.assembly],
  Zone.photo => const [Lesson.photo, Lesson.request],
  Zone.packing => const [Lesson.packing, Lesson.density],
  Zone.dispatch => const [Lesson.dispatch, Lesson.road, Lesson.weigh],
  Zone.returns => const [Lesson.defect],
};

IconData _sign(Lesson l) => switch (l) {
  Lesson.desk => Icons.storefront_rounded,
  Lesson.item => Icons.shopping_bag_rounded,
  Lesson.address => Icons.location_on_rounded,
  Lesson.seller => Icons.receipt_long_rounded,
  Lesson.tracking => Icons.manage_search_rounded,
  Lesson.request => Icons.add_a_photo_rounded,
  Lesson.terminal => Icons.local_shipping_rounded,
  Lesson.receiving => Icons.qr_code_scanner_rounded,
  Lesson.noCode => Icons.person_search_rounded,
  Lesson.photo => Icons.camera_alt_rounded,
  Lesson.defect => Icons.compare_rounded,
  Lesson.sorting => Icons.grid_view_rounded,
  Lesson.cart => Icons.shopping_cart_rounded,
  Lesson.storage => Icons.shelves,
  Lesson.night => Icons.dark_mode_rounded,
  Lesson.assembly => Icons.playlist_add_check_rounded,
  Lesson.packing => Icons.inventory_2_rounded,
  Lesson.density => Icons.fit_screen_rounded,
  Lesson.dispatch => Icons.rv_hookup_rounded,
  Lesson.road => Icons.route_rounded,
  Lesson.weigh => Icons.scale_rounded,
  Lesson.home => Icons.home_rounded,
  Lesson.finish => Icons.emoji_events_rounded,
};

class ZoneDrills extends StatelessWidget {
  const ZoneDrills({super.key, required this.zone, required this.open});
  final Zone? zone;
  final ValueChanged<Lesson> open;

  @override
  Widget build(BuildContext context) {
    final drills = drillsFor(zone);
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 6, 10, 9),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, step) in drills.indexed)
            _Stop(
              step: step,
              primary: i == 0,
              action: () => open(step),
              id: 'drill-${step.name}',
            ),
        ],
      ),
    );
  }
}

class _Stop extends StatelessWidget {
  const _Stop({
    this.map = false,
    required this.id,
    required this.step,
    required this.action,
    this.primary = false,
    this.done = false,
  });
  final Lesson step;
  final String id;
  final VoidCallback action;
  final bool primary, done, map;
  @override
  Widget build(BuildContext context) {
    final fg = primary ? Colors.white : warehouseInk;
    final item = Padding(
      padding: const EdgeInsets.only(top: 5),
      child: Material(
        color: primary
            ? warehouseJade
            : map
            ? Colors.white
            : const Color(0xffe2f1e9),
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: ValueKey(id),
          onTap: action,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(11, 7, 10, 7),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 32),
              child: Row(
                children: [
                  Icon(
                    _sign(step),
                    size: 22,
                    color: primary ? const Color(0xffa5edd5) : warehouseJade,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _title(context, step),
                      style: _bold.copyWith(fontSize: 15, color: fg),
                    ),
                  ),
                  const SizedBox(width: 6),

                  Icon(
                    Icons.play_circle_fill_rounded,
                    color: primary ? warehouseGold : warehouseJade,
                    size: 26,
                    semanticLabel: _word(context, 'Сыграть', '开始'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    if (!map) return item;
    return Stack(
      alignment: Alignment.centerLeft,
      children: [
        Positioned(
          top: 0,
          bottom: 0,
          left: 23,
          child: Container(width: 2, color: const Color(0xffb3d6c8)),
        ),
        Positioned(
          left: 12,
          child: Semantics(
            label: done ? _word(context, 'Пройдено', '已完成') : null,
            selected: primary,
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: primary
                    ? warehouseGold
                    : done
                    ? warehouseJade
                    : const Color(0xffd4e7df),
                border: Border.all(color: warehousePaper, width: 2),
              ),
              child: SizedBox.square(
                dimension: 24,
                child: Icon(
                  done
                      ? Icons.check_rounded
                      : primary
                      ? Icons.play_arrow_rounded
                      : Icons.circle,
                  size: done || primary ? 16 : 7,
                  color: done && !primary ? Colors.white : warehouseInk,
                ),
              ),
            ),
          ),
        ),
        Padding(padding: const EdgeInsets.only(left: 54), child: item),
      ],
    );
  }
}

class RouteLink extends StatelessWidget {
  const RouteLink({super.key, required this.game, required this.open});
  final GameProgress game;
  final VoidCallback open;
  @override
  Widget build(BuildContext context) {
    final j = game.journey;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Material(
        color: warehouseInk,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: const ValueKey('journey-open'),
          onTap: open,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                DragonRoleArt(j.step.role.index, 56),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        j.started && !j.finished
                            ? '${_word(context, 'Продолжить', '继续')} · ${_title(context, j.step)}'
                            : _title(context, Lesson.desk),
                        style: _bold.copyWith(color: Colors.white),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        j.finished
                            ? _word(context, 'Сыграть ещё раз', '再玩一次')
                            : '${j.step.chapter + 1}/5  ·  ${chapterLabel(context, j.step.chapter)}',
                        style: _small.copyWith(
                          color: warehouseGold,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.play_circle_fill_rounded,
                  color: warehouseGold,
                  size: 32,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A compact route running across the header, leaving the whole stage visible.
class LessonHeader extends StatelessWidget {
  const LessonHeader({
    super.key,
    required this.step,
    required this.close,
    required this.map,
    required this.practice,
    this.daily = false,
    this.station,
  });
  final Lesson step;
  final VoidCallback close, map;
  final bool practice;
  final bool daily;
  final String? station;
  @override
  Widget build(BuildContext context) {
    String t(String ru, String zh) => _word(context, ru, zh);
    Widget button(String id, String hint, IconData icon, VoidCallback tap) {
      final gold = id == 'map';
      return DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: gold
                ? const [Color(0xffffe8a1), warehouseGold]
                : const [Color(0xff326961), Color(0xff22564f)],
          ),
          boxShadow: [
            BoxShadow(
              color: gold ? const Color(0xffbc7322) : const Color(0xff082e28),
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: IconButton(
          key: ValueKey('journey-$id'),
          tooltip: hint,
          onPressed: tap,
          style: IconButton.styleFrom(
            foregroundColor: gold ? warehouseInk : Colors.white,
            minimumSize: const Size.square(44),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          icon: Icon(icon, size: 23),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
      child: Row(
        children: [
          button(
            'close',
            t('Вернуться на склад', '返回仓库'),
            Icons.close_rounded,
            close,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FittedBox(
                  alignment: Alignment.centerLeft,
                  fit: BoxFit.scaleDown,
                  child: Text(
                    station ?? chapterLabel(context, step.chapter),
                    style: _bold.copyWith(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                if (practice)
                  Text(
                    daily
                        ? t('Смена мастера Чэня', '陈师傅的值班任务')
                        : t('Задание зоны', '区域任务'),
                    style: _small.copyWith(color: warehouseGold, fontSize: 13),
                  )
                else
                  Row(
                    children: [
                      Text(
                        tr(
                          context,
                          ru: 'Глава ${step.chapter + 1}/5',
                          en: 'Chapter ${step.chapter + 1}/5',
                          be: 'Кіраўнік ${step.chapter + 1}/5',
                          zh: '旅程 ${step.chapter + 1}/5',
                        ),
                        style: _bold.copyWith(
                          color: warehouseGold,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(width: 10),
                      for (var i = 0; i < 5; i++)
                        Expanded(
                          child: AnimatedContainer(
                            duration: warehouseMotion(context),
                            margin: const EdgeInsets.only(right: 3),
                            height: 5,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(6),
                              color: step == Lesson.finish || i < step.chapter
                                  ? const Color(0xff73dfbb)
                                  : i == step.chapter
                                  ? warehouseGold
                                  : const Color(0xff48716b),
                            ),
                          ),
                        ),
                    ],
                  ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          button(
            'map',
            daily
                ? t('Дневник склада', '仓库日记')
                : practice
                ? t('Задания', '区域任务')
                : t('Карта маршрута', '路线图'),
            daily ? Icons.auto_stories_rounded : Icons.map_rounded,
            map,
          ),
        ],
      ),
    );
  }
}

Future<Lesson?> chooseLesson(
  BuildContext c,
  Journey journey, {
  required Lesson active,
  List<Lesson>? scope,
}) => showModalBottomSheet<Lesson>(
  context: c,
  isScrollControlled: true,
  constraints: const BoxConstraints(maxWidth: 520),
  useSafeArea: true,
  backgroundColor: warehousePaper,
  clipBehavior: Clip.antiAlias,
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(25)),
  ),
  builder: (context) {
    String t(String ru, String zh) => _word(context, ru, zh);
    final chapters = scope != null
        ? {active.chapter: scope}
        : {
            for (var i = 0; i < 5; i++)
              i: Lesson.values
                  .where((l) => l.chapter == i && l != Lesson.finish)
                  .toList(),
          };
    final compact = MediaQuery.sizeOf(context).height < 410;
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * .88,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ColoredBox(
            color: warehouseInk,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
              child: Row(
                children: [
                  const Icon(Icons.map_rounded, color: warehouseGold, size: 24),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      scope == null
                          ? t('Карта маршрута', '路线图')
                          : t('Задания зоны', '区域任务'),
                      style: _bold.copyWith(fontSize: 19, color: Colors.white),
                    ),
                  ),
                  const CloseButton(color: Colors.white),
                ],
              ),
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!compact)
                    Text(
                      t(
                        'Выбери остановку. Прогресс маршрута сохранится.',
                        '选择一站，不会改变路线进度。',
                      ),
                      style: _small,
                    ),
                  for (final MapEntry(key: i, value: stops)
                      in chapters.entries) ...[
                    if (scope == null)
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Row(
                          children: [
                            Container(
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: active.chapter == i
                                    ? warehouseGold
                                    : const Color(0xffdaede3),
                              ),
                              child: DragonRoleArt(i, 48),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                chapterLabel(context, i),
                                style: _bold.copyWith(fontSize: 18),
                              ),
                            ),
                            Text(
                              '${stops.where(journey.mastered).length} / ${stops.length}',
                              style: _small.copyWith(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    for (final l in stops)
                      _Stop(
                        id: 'practice-${l.name}',
                        map: true,
                        step: l,
                        primary: l == active,
                        done: journey.mastered(l),
                        action: () => Navigator.pop(context, l),
                      ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  },
);
