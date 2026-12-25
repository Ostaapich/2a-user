import 'package:flutter/material.dart';
import 'package:twoalogisticcabineuser/src/core/utils/locale_text.dart';

import 'catalog.dart';
import 'progress.dart';
import 'wallet_panel.dart';

const _paper = Color(0xfff6faf8);
const _pine = Color(0xff153f38);
const _leaf = Color(0xff1e6758);
const _copper = Color(0xff945122);
const _muted = Color(0xff506965);
const _line = Color(0xffdce8e1);
const _title = TextStyle(
  fontWeight: FontWeight.w800,
  color: _pine,
  height: 1.2,
);

class WarehouseStore extends StatefulWidget {
  const WarehouseStore({
    super.key,
    required this.initialDepartment,
    required this.game,
    this.dragon,
    this.onShowWarehouse,
    required this.changed,
    required this.playGame,
    required this.operations,
    required this.picture,
  });

  final Department initialDepartment;
  final GameProgress game;
  final Widget? dragon;
  final VoidCallback? onShowWarehouse;
  final VoidCallback changed;
  final ValueChanged<int> playGame;
  final Widget operations;
  final Widget Function(Goods) picture;

  @override
  State<WarehouseStore> createState() => _StoreState();
}

class _StoreState extends State<WarehouseStore> {
  late Department selected = widget.initialDepartment;
  bool viewing = false;
  String t(String ru, String zh) => tr(context, ru: ru, zh: zh);

  String category(Department dept) => switch (dept) {
    Department.food => t('Еда', '食品'),
    Department.wear => t('Одежда', '服饰'),
    Department.upgrades => t('Техника', '设备'),
    Department.design => t('Интерьер', '装饰'),
    Department.games => t('Игры', '游戏'),
    Department.operations => t('Склад', '仓库运营'),
  };

  String action(Goods item) {
    if (!widget.game.owns(item)) return t('Купить', '购买');
    final active = widget.game.uses(item);
    return switch (item.department) {
      Department.games => t('Играть', '开始游戏'),
      Department.wear => active ? t('Снять', '脱下') : t('Надеть', '穿上'),
      Department.food =>
        active ? t('Убрать из меню', '移出菜单') : t('Добавить в меню', '加入菜单'),
      Department.design =>
        active ? t('Вернуть базовый вид', '恢复默认样式') : t('Применить', '应用'),
      _ => active ? t('Отключить', '停用') : t('Включить', '启用'),
    };
  }

  Future<void> inspect(Goods item) async {
    if (viewing) return;
    viewing = true;
    final game = widget.game;
    final version = game.walletVersion;
    final owned = game.owns(item);
    final difference = game.visibleCoins == null
        ? null
        : game.coins - item.price;
    final title = goodsTitle(context, item);
    final canAct = owned || (difference != null && difference >= 0);
    final agreed = await showDialog<bool>(
      context: context,
      useRootNavigator: false,
      builder: (dialog) {
        void close(bool result) {
          if (ModalRoute.of(dialog)?.isCurrent == true) {
            Navigator.pop(dialog, result);
          }
        }

        return Dialog(
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 16,
          ),
          backgroundColor: _paper,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          clipBehavior: Clip.antiAlias,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 410),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Stack(
                    children: [
                      artwork(item),
                      Positioned(
                        top: 7,
                        right: 7,
                        child: IconButton(
                          icon: const Icon(Icons.close_rounded, size: 21),
                          style: IconButton.styleFrom(
                            backgroundColor: const Color(0xf7ffffff),
                            foregroundColor: _pine,
                            minimumSize: const Size(44, 44),
                          ),
                          tooltip: t('Закрыть', '关闭'),
                          onPressed: () => close(false),
                        ),
                      ),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(title, style: _title.copyWith(fontSize: 22)),
                        const SizedBox(height: 7),
                        Text(
                          goodsInfo(context, item),
                          style: const TextStyle(
                            color: _muted,
                            fontSize: 15,
                            height: 1.35,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 16),
                        if (!owned) ...[
                          Wrap(
                            spacing: 10,
                            runSpacing: 8,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              price(item),
                              Text(
                                difference == null
                                    ? t(
                                        'Проверьте баланс в кошельке',
                                        '请先在钱包中核对余额',
                                      )
                                    : canAct
                                    ? tr(
                                        context,
                                        ru: 'Останется $difference ${coinWord(difference)}',
                                        en: 'The remaining $difference ${coinWord(difference)}',
                                        be: 'Застанецца $difference ${coinWord(difference)}',
                                        zh: '购买后剩余 $difference',
                                      )
                                    : tr(
                                        context,
                                        ru: 'Нужно ещё ${-difference} ${coinWord(-difference)}',
                                        en: 'Need another ${-difference} ${coinWord(-difference)}',
                                        be: 'Трэба яшчэ ${-difference} ${coinWord(-difference)}',
                                        zh: '还差 ${-difference} 金币',
                                      ),
                                style: TextStyle(
                                  color: canAct ? _muted : _copper,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                          if (!canAct && difference != null) ...[
                            const SizedBox(height: 8),
                            Text(
                              t(
                                'Заработайте монеты в играх и за уход за Коробышем.',
                                '玩游戏并照顾小龙即可获得金币。',
                              ),
                              style: const TextStyle(
                                color: _muted,
                                height: 1.35,
                              ),
                            ),
                          ],
                          const SizedBox(height: 16),
                        ],
                        FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: _leaf,
                            foregroundColor: Colors.white,
                            disabledBackgroundColor: _line,
                            disabledForegroundColor: _muted,
                            minimumSize: const Size(0, 50),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(15),
                            ),
                          ),
                          onPressed: canAct ? () => close(true) : null,
                          child: Text(
                            action(item),
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 16,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
    viewing = false;
    if (!mounted || agreed != true || widget.game != game) return;
    if (owned && item.department == Department.games) {
      widget.playGame(item.slotIndex);
      return;
    }
    final before = game.level(Need.food);
    if (owned) {
      game.toggle(item);
    } else if (game.usesWallet) {
      final accepted = await purchaseFromWallet(
        context,
        game,
        item.name,
        version,
        widget.changed,
      );
      if (!mounted || !accepted || widget.game != game) return;
    } else if (!game.buy(item)) {
      return;
    }
    setState(() {});
    widget.changed();
    if (widget.dragon == null || item.department == Department.games) return;
    final gain = game.level(Need.food) - before;
    final active = game.uses(item);
    final message = switch (item.department) {
      Department.food when !owned =>
        gain > 0
            ? tr(
                context,
                ru: 'Сытость +$gain%\n$title в меню',
                en: 'Materiality +$gain%\n$title on the menu',
                be: 'Сытасць +$gain%\n$title у меню',
                zh: '小龙尝了新菜。饱腹度 +$gain% · 已加入菜单',
              )
            : t('Коробыш сыт. Десерт в меню', '小龙已经吃饱了。新菜已加入菜单'),
      Department.food =>
        active
            ? t('Коробыш ждёт угощение! Блюдо в меню', '小龙在等这道菜！已加入菜单')
            : t('Блюдо убрано из меню', '已从菜单移除'),
      Department.wear =>
        active
            ? t('Обновка к лицу!', '小龙正在试穿新装！')
            : t('Обновка вернулась в шкаф', '已收回衣柜'),
      Department.upgrades =>
        active
            ? t('Коробыш тестирует технику', '小龙正在检查设备')
            : t('Оборудование отключено', '设备已停用'),
      Department.design =>
        active
            ? t('Новый зал готов!', '小龙正在参观新大厅')
            : t('Вернули прежний интерьер', '已恢复原有装饰'),
      _ => title,
    };
    final show = widget.onShowWarehouse;
    ScaffoldMessenger.of(context)
      ..removeCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          key: const ValueKey('shop-reaction'),
          behavior: SnackBarBehavior.floating,
          backgroundColor: _pine,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          margin: const EdgeInsets.fromLTRB(12, 0, 12, 76),
          padding: const EdgeInsets.fromLTRB(10, 6, 4, 6),
          duration: const Duration(seconds: 4),
          content: Row(
            children: [
              SizedBox.square(
                dimension: 64,
                child: ClipOval(child: widget.dragon),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  message,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          action: show == null
              ? null
              : SnackBarAction(
                  textColor: const Color(0xffffd68c),
                  label: t('На склад', '去仓库'),
                  onPressed: () {
                    if (mounted) show();
                  },
                ),
        ),
      );
  }

  String coinWord(int n) => t(russianCoinWord(n), '金币');

  Widget artwork(Goods item) => AspectRatio(
    aspectRatio: 1.52,
    child: ExcludeSemantics(child: widget.picture(item)),
  );

  Widget price(Goods item) => Semantics(
    label: tr(
      context,
      ru: 'Цена в монетах ${item.price}',
      en: 'Price in coins ${item.price}',
      be: 'Кошт у манетах ${item.price}',
      zh: '价格 ${item.price} 金币',
    ),
    child: ExcludeSemantics(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CustomPaint(size: Size.square(21), painter: _Coin()),
          const SizedBox(width: 6),
          Text(
            '${item.price}',
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              color: _copper,
              fontSize: 16,
            ),
          ),
        ],
      ),
    ),
  );

  Widget entry(Goods item) {
    final owned = widget.game.owns(item);
    final game = item.department == Department.games;
    final active = widget.game.uses(item);
    final label = game
        ? t('Играть', '开始游戏')
        : active
        ? t('Выбрано', '使用中')
        : t('Куплено', '已购买');
    return Semantics(
      button: true,
      label:
          '${goodsTitle(context, item)}, ${owned ? label : "${item.price} ${coinWord(item.price)}"}',
      onTap: () => inspect(item),
      excludeSemantics: true,
      child: Material(
        color: Colors.white,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: owned && active && !game ? _leaf : _line),
        ),
        child: Stack(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                artwork(item),
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 10, 9, 7),
                  child: Text(
                    goodsTitle(context, item),
                    style: _title.copyWith(fontSize: 15),
                  ),
                ),
                const Spacer(),
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 1, 7, 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: owned
                            ? Text(
                                label,
                                style: const TextStyle(
                                  color: _leaf,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 14,
                                ),
                              )
                            : Align(
                                alignment: Alignment.centerLeft,
                                child: price(item),
                              ),
                      ),
                      Icon(
                        game && owned
                            ? Icons.play_arrow_rounded
                            : Icons.chevron_right_rounded,
                        size: 19,
                        color: owned ? _leaf : _muted,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            Positioned.fill(
              child: Material(
                type: MaterialType.transparency,
                child: InkWell(
                  key: ValueKey('goods-${item.name}'),
                  onTap: () => inspect(item),
                  splashColor: const Color(0x221e6758),
                  hoverColor: const Color(0x0d1e6758),
                  child: const SizedBox.expand(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget tab(Department dept) {
    final active = selected == dept;
    return Semantics(
      selected: active,
      label: dept == Department.operations ? t('Работа склада', '仓库运营') : null,
      child: TextButton(
        key: ValueKey('dept-${dept.name}'),
        onPressed: () => setState(() => selected = dept),
        style: TextButton.styleFrom(
          minimumSize: const Size(0, 44),
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 7),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          backgroundColor: active ? _pine : const Color(0xffe6f0eb),
          foregroundColor: active ? Colors.white : _pine,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(13),
          ),
        ),
        child: Text(
          category(dept),
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            height: 1.2,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final goods = Goods.of(selected);
    return ColoredBox(
      color: _paper,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, bounds) {
              final columns =
                  bounds.maxWidth >=
                      MediaQuery.textScalerOf(context).scale(85) * 3 + 12
                  ? 3
                  : 2;
              return Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final dept in Department.values)
                    SizedBox(
                      width: (bounds.maxWidth - (columns - 1) * 6) / columns,
                      child: tab(dept),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: 16),
          if (selected == Department.operations)
            widget.operations
          else
            for (int i = 0; i < goods.length; i += 2)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: entry(goods[i])),
                      const SizedBox(width: 10),
                      Expanded(
                        child: i + 1 < goods.length
                            ? entry(goods[i + 1])
                            : const SizedBox.shrink(),
                      ),
                    ],
                  ),
                ),
              ),
        ],
      ),
    );
  }
}

class _Coin extends CustomPainter {
  const _Coin();
  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final rect = Offset.zero & size;
    canvas.drawCircle(
      center + const Offset(0, 1),
      9.5,
      Paint()..color = const Color(0xffae5f22),
    );
    canvas.drawCircle(
      center,
      9.5,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xffffe695), Color(0xffffb735)],
        ).createShader(rect),
    );
    canvas.drawCircle(
      center,
      7,
      Paint()
        ..color = const Color(0xffca7e1f)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3,
    );
    canvas.drawPath(
      Path()
        ..moveTo(10.5, 6)
        ..lineTo(14, 10.5)
        ..lineTo(10.5, 15)
        ..lineTo(7, 10.5)
        ..close(),
      Paint()..color = _copper,
    );
  }

  @override
  bool shouldRepaint(_Coin oldDelegate) => false;
}
