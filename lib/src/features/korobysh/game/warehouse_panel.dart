import 'package:flutter/material.dart';
import 'package:twoalogisticcabineuser/src/core/utils/locale_text.dart';
import 'package:twoalogisticcabineuser/src/features/tracks/domain/track_item.dart';
import 'warehouse_art.dart';
import 'warehouse_ticket.dart';
import 'zones.dart';

class ZoneLabels {
  const ZoneLabels(this.context);
  final BuildContext context;

  String t(String ru, String zh) => tr(context, ru: ru, zh: zh);

  String name(Zone z) => switch (z) {
    Zone.receiving => t('Приёмка', '收货'),
    Zone.sorting => t('Сортировка', '分拣'),
    Zone.storage => t('Хранение', '存储'),
    Zone.photo => t('Фотоотчёты', '拍照报告'),
    Zone.packing => t('Упаковка', '打包'),
    Zone.dispatch => t('Отгрузка', '发货'),
    Zone.returns => t('Возвраты', '退货'),
  };

  String info(Zone z, bool empty) {
    if (empty && z != Zone.sorting) {
      return t('Сейчас здесь нет посылок.', '此区域暂无包裹。');
    }
    return switch (z) {
      Zone.receiving => t('Ждём курьера с посылками.', '等待快递员送达，仓库尚未签收。'),
      Zone.sorting =>
        empty
            ? t(
                "Сегодня новых посылок нет. Ранее принятые — в хранении.",
                "今天没有新包裹，之前入库的包裹已上架。",
              )
            : t(
                'Приняты сегодня. Добавить в сборку можно завтра по времени Китая.',
                '今天入库，按中国时间明天可加入打包。',
              ),
      Zone.storage => t('На стеллажах до передачи в сборку.', '货物已上架，等待提交打包。'),
      Zone.photo => t(
        'Здесь снимают посылки для ваших фотоотчётов.',
        '工作人员按照您的要求拍照。',
      ),
      Zone.packing => t(
        'Посылки переданы на сборку и упаковку.',
        '包裹已交给仓库进行打包。',
      ),
      Zone.dispatch => t(
        'Упаковка завершена. Ждём перевозчика.',
        '打包完成，等待承运商提货。',
      ),
      Zone.returns => t('Запрошен возврат продавцу.', '已申请退回卖家。'),
    };
  }
}

class WarehousePanel extends StatefulWidget {
  const WarehousePanel({
    super.key,
    required this.panelHeight,
    required this.zone,
    required this.select,
    required this.drills,
    this.gate,
    required this.inventory,
    required this.name,
    required this.info,
    required this.product,
  });
  final Widget? gate;
  final Widget drills;
  final double panelHeight;
  final Zone? zone;
  final ValueChanged<Zone?> select;
  final Map<Zone, List<TrackItem>> inventory;
  final String Function(Zone) name, info;
  final String Function(TrackItem) product;
  @override
  State<WarehousePanel> createState() => _WarehousePanelState();
}

class _WarehousePanelState extends State<WarehousePanel> {
  static const pageSize = 15;
  int shown = pageSize;
  List<GlobalKey>? _stripKeys;
  List<GlobalKey> get _zoneKeys =>
      _stripKeys ??= List.generate(Zone.values.length + 1, (_) => GlobalKey());
  // Keep both gate actions visible below the scene on shorter phones.
  bool get singleRow =>
      widget.panelHeight < 310 ||
      (widget.gate != null && widget.panelHeight < 400);

  @override
  void initState() {
    super.initState();
    if (singleRow) _revealZone();
  }

  // Only move the strip. The full scene and the parcel list stay in place.
  void _revealZone() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !singleRow) return;
      final item =
          _zoneKeys[widget.zone?.index ?? Zone.values.length].currentContext;
      if (item == null) return;
      Scrollable.of(item, axis: Axis.horizontal).position.ensureVisible(
        item.findRenderObject()!,
        alignment: .5,
        duration: warehouseMotion(context),
        curve: Curves.easeOutCubic,
      );
    });
  }

  @override
  void didUpdateWidget(covariant WarehousePanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (singleRow &&
        (oldWidget.zone != widget.zone ||
            oldWidget.panelHeight != widget.panelHeight)) {
      _revealZone();
    }
    if (oldWidget.zone != widget.zone ||
        oldWidget.inventory != widget.inventory) {
      shown = pageSize;
    }
  }

  @override
  Widget build(BuildContext context) {
    final WarehousePanel(:zone, :inventory, :name, :info, :product, :select) =
        widget;
    String t(String ru, String zh) => tr(context, ru: ru, zh: zh);
    final z = zone;
    final rows = inventory[z] ?? <TrackItem>[];
    final visible = rows.take(shown);
    final assemblies = visible
        .map((e) => e.assembly?.number.trim())
        .whereType<String>()
        .where((number) => number.isNotEmpty)
        .toSet();

    final title = switch (z) {
      null => t('Общие ворота', '仓库大门'),
      _ => name(z),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          container: true,
          explicitChildNodes: true,
          label: t('Зоны склада', '仓库分区'),
          child: LayoutBuilder(
            builder: (context, box) {
              final spacious = widget.panelHeight > 355;
              final cols = box.maxWidth >= 700 ? 8 : 4;
              const gap = 8.0;
              final width = singleRow
                  ? 82.0
                  : (box.maxWidth - (cols - 1) * gap) / cols;
              final buttons = Wrap(
                spacing: gap,
                runSpacing: 9,
                children: [
                  for (final v in [...Zone.values, null])
                    SizedBox(
                      key: singleRow
                          ? _zoneKeys[v?.index ?? Zone.values.length]
                          : null,
                      width: width,
                      child: _ZoneKey(
                        zone: v,
                        title: switch (v) {
                          null => t('Ворота', '大门'),
                          Zone.photo => t('Фото', '拍照'),
                          _ => name(v),
                        },
                        fullName: v == null
                            ? t('Общие ворота', '仓库大门')
                            : name(v),
                        count: inventory[v]?.length ?? 0,
                        selected: v == z,
                        spacious: spacious,
                        onTap: () => select(v),
                      ),
                    ),
                ],
              );
              if (!singleRow) return buttons;
              return SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.only(bottom: 2),
                child: buttons,
              );
            },
          ),
        ),
        SizedBox(height: singleRow ? 7 : 12),
        Semantics(
          liveRegion: true,
          child: TweenAnimationBuilder<double>(
            key: ValueKey(z),
            duration: warehouseMotion(context, 230),
            curve: Curves.easeOutCubic,
            tween: Tween(begin: 7, end: 0),
            builder: (_, distance, child) =>
                Transform.translate(offset: Offset(0, distance), child: child),
            child: z == null && widget.gate != null
                ? Column(children: [widget.gate!, widget.drills])
                : WarehouseTicket(
                    zone: z,
                    title: title,
                    count: rows.length,
                    subtitle: z == null
                        ? t(
                            'Здесь встречаем гостей и курьеров. Посылки из фургона едут на приёмку.',
                            '这里接待客人和快递员，包裹下车后将送往收货区。',
                          )
                        : info(z),
                    assemblies: assemblies.isEmpty
                        ? null
                        : t(
                            assemblies.length == 1
                                ? 'Сборка ${assemblies.single}'
                                : 'Сборки ${assemblies.join(", ")}',
                            '打包单 ${assemblies.join(", ")}',
                          ),
                    children: [
                      // Keep the first tracking number in view on short phones.
                      if (singleRow && visible.isNotEmpty)
                        WarehouseParcel(
                          title: product(visible.first),
                          code: visible.first.code,
                        ),
                      widget.drills,
                      for (final item in visible.skip(singleRow ? 1 : 0))
                        WarehouseParcel(title: product(item), code: item.code),
                      if (rows.length > shown)
                        TextButton(
                          onPressed: () => setState(() => shown += pageSize),
                          style: TextButton.styleFrom(
                            foregroundColor: warehouseJade,
                          ),
                          child: Text(t('Показать ещё', '查看更多')),
                        ),
                    ],
                  ),
          ),
        ),
      ],
    );
  }
}

class _ZoneKey extends StatelessWidget {
  const _ZoneKey({
    required this.zone,
    required this.title,
    required this.fullName,
    required this.count,
    required this.selected,
    required this.spacious,
    required this.onTap,
  });

  final Zone? zone;
  final String title, fullName;
  final int count;
  final bool selected, spacious;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    const corners = BorderRadius.all(Radius.circular(15));
    final duration = warehouseMotion(context);
    final label = zone == null
        ? fullName
        : tr(
            context,
            ru: '$fullName, посылок $count',
            en: '$fullName, packages $count',
            be: '$fullName, пасылак $count',
            zh: '$fullName，$count 件包裹',
          );
    return Semantics(
      key: ValueKey('tab-${zone?.name ?? "gate"}'),
      selected: selected,
      button: true,
      label: label,
      onTap: onTap,
      excludeSemantics: true,
      child: AnimatedContainer(
        duration: duration,
        curve: Curves.easeOutCubic,
        decoration: BoxDecoration(
          borderRadius: corners,
          color: selected ? warehouseJade : Colors.white,
          boxShadow: [
            BoxShadow(
              offset: const Offset(0, 2),
              color: selected ? warehouseInk : const Color(0xffd3e2dc),
            ),
          ],
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onTap,
            borderRadius: corners,
            child: Stack(
              alignment: Alignment.topCenter,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 8, 4, 6),
                  child: Column(
                    children: [
                      AnimatedSlide(
                        duration: duration,
                        curve: Curves.easeOutBack,
                        offset: selected ? const Offset(0, -.065) : Offset.zero,
                        child: WarehouseArt.zone(
                          zone?.index ?? 7,
                          width: spacious ? 68 : 51,
                        ),
                      ),
                      const SizedBox(height: 4),
                      SizedBox(
                        height: spacious ? 18 : 16,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            title,
                            style: TextStyle(
                              fontSize: spacious ? 14 : 13,
                              height: 1.15,
                              color: selected ? Colors.white : warehouseInk,
                              fontWeight: selected
                                  ? FontWeight.w900
                                  : FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (count > 0)
                  Positioned(
                    right: 3,
                    top: 3,
                    child: DecoratedBox(
                      decoration: ShapeDecoration(
                        shape: const StadiumBorder(),
                        color: selected ? warehouseGold : warehouseInk,
                      ),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          minWidth: 19,
                          maxWidth: 51,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 2,
                          ),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              '$count',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w900,
                                height: 1.2,
                                color: selected ? warehouseInk : Colors.white,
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
        ),
      ),
    );
  }
}
