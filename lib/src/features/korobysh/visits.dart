import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_client.dart';
import '../../core/utils/error_utils.dart';
import '../../core/utils/locale_text.dart';
import '../clients/application/client_codes_controller.dart';
import 'client_warehouse.dart';
import 'game/live_scene.dart';
import 'game/journey_ui.dart' show NeighbourSorting;
import 'game/progress.dart';
import 'game/warehouse_art.dart';
import 'game/scene.dart' show StageLight;
import 'visits_api.dart';

part 'visits_hall.dart';
part 'visits_gate.dart';
part 'visits_map.dart';
part 'visits_route.dart';

const _mist = Color(0xffddf2ea),
    _forest = Color(0xff185c52),
    _ink = Color(0xff163d36),
    _mint = Color(0xffdaf4e9),
    _paper = Color(0xfff2f7f4);
const _title = TextStyle(
  fontFamily: 'Gilroy',
  fontFamilyFallback: ['PingFang SC', 'Noto Sans SC', 'STHeiti'],
  fontWeight: FontWeight.w800,
  fontSize: 20,
  color: _ink,
);
const _copy = TextStyle(
  fontWeight: FontWeight.w500,
  fontSize: 15,
  height: 1.3,
  color: Color(0xff45605a),
);

// The same public alias has the same nickname in the list, hall and postcards.
String _nickname(BuildContext context, String alias) {
  const names = [
    ('Мятный', '薄荷', 'Mint', 'Мятны'),
    ('Нефритовый', '翡翠', 'Jade', 'Нефрытавы'),
    ('Янтарный', '琥珀', 'Amber', 'Бурштынавы'),
    ('Лунный', '月光', 'Lunar', 'Месяцовы'),
    ('Золотой', '黄金', 'Golden', 'Залаты'),
    ('Огненный', '火焰', 'Fiery', 'Вогненны'),
    ('Снежный', '白雪', 'Snowy', 'Снежны'),
    ('Медный', '赤铜', 'Copper', 'Медны'),
    ('Звёздный', '星光', 'Starry', 'Зорны'),
    ('Солнечный', '阳光', 'Sunny', 'Сонечны'),
    ('Ночной', '夜行', 'Night', 'Начны'),
    ('Алый', '绯红', 'Scarlet', 'Пунсовы'),
    ('Морской', '海洋', 'Marine', 'Марскі'),
    ('Лазурный', '天蓝', 'Azure', 'Блакітны'),
    ('Персиковый', '蜜桃', 'Peach', 'Персікавы'),
    ('Облачный', '云朵', 'Cloud', 'Хмарны'),
  ];
  const roles = [
    ('экспресс', '快车', 'Express', 'экспрэс'),
    ('дракон', '小龙', 'Dragon', 'цмок'),
    ('курьер', '快递员', 'Courier', 'кур’ер'),
    ('капитан', '船长', 'Captain', 'капітан'),
    ('борт', '货机', 'Plane', 'борт'),
    ('пилот', '飞行员', 'Pilot', 'пілот'),
    ('рейс', '航班', 'Flight', 'рэйс'),
    ('шкипер', '舵手', 'Skipper', 'шкіпер'),
    ('навигатор', '领航员', 'Navigator', 'штурман'),
    ('дельфин', '海豚', 'Dolphin', 'дэльфін'),
    ('ястреб', '苍鹰', 'Hawk', 'ястраб'),
    ('компас', '指南针', 'Compass', 'компас'),
    ('парус', '帆船', 'Sail', 'ветразь'),
    ('ветер', '清风', 'Wind', 'вецер'),
    ('метеор', '流星', 'Meteor', 'метэор'),
    ('маяк', '灯塔', 'Lighthouse', 'маяк'),
  ];
  final id = int.parse(alias, radix: 16);
  final adjective = names[id % names.length];
  final role = roles[(id >> 4) % roles.length];
  final number = (id >> 8) % 100;
  final suffix = number.toString().padLeft(2, '0');
  return tr(
    context,
    ru: '${adjective.$1} ${role.$1}\u00a0·\u00a0$suffix',
    en: '${adjective.$3} ${role.$3} · $suffix',
    be: '${adjective.$4} ${role.$4} · $suffix',
    zh: '${adjective.$2}${role.$2} · $suffix',
  );
}

ThemeData _theme() => ThemeData(
  colorScheme: ColorScheme.fromSeed(
    seedColor: _forest,
  ).copyWith(primary: _forest, surface: Colors.white, onSurface: _ink),
  scaffoldBackgroundColor: _paper,
  fontFamily: 'Gilroy',
  fontFamilyFallback: const ['PingFang SC', 'Noto Sans SC', 'STHeiti'],
  filledButtonTheme: FilledButtonThemeData(
    style: FilledButton.styleFrom(
      minimumSize: const Size(0, 48),
      textStyle: const TextStyle(
        fontFamily: 'Gilroy',
        fontFamilyFallback: ['PingFang SC', 'Noto Sans SC', 'STHeiti'],
        fontWeight: FontWeight.w700,
        fontSize: 16,
      ),
    ),
  ),
);

Future<void> showWarehouseVisits(
  BuildContext context, {
  required GameProgress game,
  WarehouseGate? gate,
  required VoidCallback helped,
}) async {
  // The warehouse outlives both visit routes. Keep late acknowledgements tied
  // to the original player, even if they have already gone back home.
  final container = ProviderScope.containerOf(context, listen: false);
  final scope = container.read(warehouseScopeProvider);
  final code = container.read(activeClientCodeIdProvider);
  if (scope == null || code == null) return;
  final api = VisitsApi(container.read(apiClientProvider), code);
  bool current() =>
      context.mounted &&
      container.read(warehouseScopeProvider) == scope &&
      container.read(activeClientCodeIdProvider) == code;
  await Navigator.of(context).push<void>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => Theme(
        data: _theme(),
        child: _Visits(
          game: game,
          helped: helped,
          gate: gate,
          api: api,
          current: current,
        ),
      ),
    ),
  );
}

String _failure(BuildContext context, Object error) {
  String t(String ru, String zh) => tr(context, ru: ru, zh: zh);
  final status = error is DioException ? error.response?.statusCode : null;
  final body = error is DioException ? error.response?.data : null;
  if (status == 404 && body is Map && body['code'] == 'client_code_not_found') {
    return t(
      'Этот код клиента недоступен. Выберите другой код в кабинете.',
      '该客户编号不可用，请在个人中心选择其他编号。',
    );
  }
  return switch (status) {
    400 => t('Обновите список складов и попробуйте снова.', '请刷新仓库列表后重试。'),
    403 => t(
      'Нет доступа к визитам. Проверьте выбранный код клиента.',
      '无权访问。请检查所选的客户编号。',
    ),
    404 || 503 => t('Визиты пока недоступны. Зайдите позже.', '暂时无法访问，请稍后再试。'),
    409 => t(
      'Ворота уже изменились. Проверьте их состояние.',
      '大门已更新，请查看当前状态。',
    ),
    410 => t('Ворота закрыты. Выберите другой склад.', '大门已关闭，请选择其他仓库。'),
    429 => t('Слишком много попыток. Попробуйте чуть позже.', '操作过于频繁，请稍后再试。'),
    _ => ErrorUtils.getErrorInfo(error).getMessage(context),
  };
}

class _Visits extends StatefulWidget {
  const _Visits({
    required this.game,
    required this.helped,
    required this.api,
    required this.current,
    this.gate,
  });
  final WarehouseGate? gate;
  final GameProgress game;
  final VoidCallback helped;
  final VisitsApi api;
  final bool Function() current;

  @override
  State<_Visits> createState() => _VisitsState();
}

class _VisitsState extends State<_Visits> {
  Timer? _midnight;
  VisitsApi get _api => widget.api;
  VisitBook? _book;
  String? _error;
  bool _busy = false;
  bool _refreshAfterLoad = false;

  bool get _current => mounted && widget.current();
  String t(String ru, String zh) => tr(context, ru: ru, zh: zh);
  String _dragon(String alias) => _nickname(context, alias);

  @override
  void initState() {
    super.initState();
    unawaited(_refresh());
  }

  @override
  void dispose() {
    _midnight?.cancel();
    super.dispose();
  }

  void _toast(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _refresh() => _load(() => _api.book());

  Future<void> _load(
    Future<VisitBook> Function() request, {
    bool write = false,
  }) async {
    if (_busy || !_current) return;
    _refreshAfterLoad = false;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final book = await request();
      if (!mounted || !_current) return;
      _book = book;
      widget.gate?._acceptBook(book);
      _midnight?.cancel();
      if (book.day != null) {
        final tomorrow = DateTime.parse(
          '${book.day}T00:00:00+08:00',
        ).add(const Duration(days: 1));
        final delay = tomorrow.difference(DateTime.now());
        if (!delay.isNegative && delay.inDays < 2) {
          _midnight = Timer(delay + const Duration(seconds: 1), () {
            if (_current && ModalRoute.of(context)?.isCurrent == true) {
              unawaited(_refresh());
            }
          });
        }
      }
    } catch (error) {
      if (!mounted || !_current) return;
      _book = null;
      _error = _failure(context, error);
      // A response may be lost after a committed write. Never repeat it.
      if (write) {
        try {
          final book = await _api.book();
          if (!mounted || !_current) return;
          _book = book;
          widget.gate?._acceptBook(book);
          final status = error is DioException
              ? error.response?.statusCode
              : null;
          _toast(
            status != null && status >= 400 && status < 500
                ? _error!
                : t(
                    'Проверьте результат в обновлённой гостевой книге.',
                    '请查看已刷新的留言簿以确认结果。',
                  ),
          );
          _error = null;
        } catch (_) {
          if (!mounted || !_current) return;
          _error = t(
            'Не удалось проверить изменения. Обновите гостевую книгу.',
            '无法确认更改，请刷新留言簿。',
          );
        }
      }
    } finally {
      if (_current) {
        setState(() => _busy = false);
        if (_refreshAfterLoad) unawaited(_refresh());
      }
    }
  }

  Future<void> _open({VisitCard? card, DailyPlayer? player}) async {
    if (_busy || !_current) return;
    setState(() => _busy = true);
    GuestHall hall;
    try {
      hall = await (card == null ? _api.visit(player!) : _api.visitBack(card));
    } catch (error) {
      if (!mounted || !_current) return;
      setState(() => _busy = false);
      _toast(_failure(context, error));
      await _refresh();
      return;
    }
    if (!mounted || !_current) return;
    setState(() => _busy = false);
    if (ModalRoute.of(context)?.isCurrent != true) return;
    final owner = widget;
    var confirmed = hall.helped;
    void confirm(GuestHall result) {
      // A resume check and the original help request may both succeed.
      if (confirmed || !result.helped || !owner.current()) return;
      confirmed = true;
      if (result.earnings case final earnings?) {
        owner.game.reconcile(earnings);
      }
      owner.helped();
      if (mounted && ModalRoute.of(context)?.isCurrent == true) {
        // Back may have fetched the board before the unload committed.
        if (_busy) {
          _refreshAfterLoad = true;
        } else {
          unawaited(_refresh());
        }
      }
    }

    final reason = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => Theme(
          data: _theme(),
          child: _HallPage(
            hall: hall,
            api: owner.api,
            current: owner.current,
            helped: confirm,
          ),
        ),
      ),
    );
    if (!mounted || !_current) return;
    if (reason != null) {
      // A revoked visit or explicit Home button exits both visit screens.
      Navigator.of(context).pop();
      if (reason.isNotEmpty) _toast(reason);
      return;
    }
    await _refresh();
  }

  Future<void> _confirm(
    String title,
    String body,
    String button,
    Future<VisitBook> Function() change,
  ) async {
    final yes = await showDialog<bool>(
      context: context,
      useRootNavigator: false,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(t('Отмена', '取消')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(button),
          ),
        ],
      ),
    );
    if (_current && yes == true) await _load(change, write: true);
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
    valueListenable: widget.game.earningsRevision,
    builder: (context, _, _) => _board(context),
  );

  Widget _board(BuildContext context) {
    final book = _book;
    final count = book?.players.where((p) => p.helped).length ?? 0;
    final players = book?.players ?? const <DailyPlayer>[];
    final empty = players.isEmpty;
    final next = players.where((p) => !p.helped).firstOrNull;
    final cards = book?.cards ?? const <VisitCard>[];
    final game = widget.game;
    final reward = game.remainingCoins.clamp(0, GameProgress.visitReward);
    final route = book?.day == null
        ? t(
            'Подборка складов пока недоступна. Загляните позже.',
            '暂时无法获取仓库列表，请稍后再试。',
          )
        : empty
        ? t(
            'Здесь появятся до 10 игроков вашего агента. Подборка меняется каждый день.',
            '这里每天最多会显示 10 位同一代理的邻居。',
          )
        : game.remainingMonth <= 0
        ? t(
            'Лимит за месяц достигнут. Можно помогать за открытки.',
            '已达到本月金币上限，仍可帮忙并寄出明信片。',
          )
        : reward == 0
        ? t(
            'Лимит за день достигнут. Можно помогать за открытки.',
            '已达到每日金币上限，仍可帮忙并寄出明信片。',
          )
        : count == players.length
        ? t(
            'Все фургоны разгружены. Завтра вас ждёт новый маршрут.',
            '货车已全部卸完，明天再来走新路线吧。',
          )
        : reward == 1
        ? t(
            'До лимита осталась 1 монета. Помогите соседу разгрузить фургон.',
            '距离上限还差 1 枚金币。帮邻居卸货吧。',
          )
        : t(
            'Помогайте разгружать фургоны. За каждый склад из подборки можно получить до 2 монет.',
            '帮邻居卸货，每个入选仓库最多可获得 2 枚金币。',
          );
    return Scaffold(
      backgroundColor: _paper,
      appBar: _VisitHeader(
        title: t('В гости', '拜访朋友'),
        busy: _busy,
        refresh: empty ? null : _refresh,
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 580),
            child: RefreshIndicator(
              onRefresh: _refresh,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.only(bottom: 28),
                children: [
                  ColoredBox(
                    color: const Color(0xffbbe5cb),
                    child: Column(
                      children: [
                        _RouteMap(
                          next: next,
                          empty: empty,
                          busy: _busy,
                          onVisit: next == null || _busy
                              ? null
                              : () => _open(player: next),
                        ),
                        const DecoratedBox(
                          decoration: BoxDecoration(
                            color: _paper,
                            borderRadius: BorderRadius.vertical(
                              top: Radius.circular(26),
                            ),
                          ),
                          child: SizedBox(width: double.infinity, height: 16),
                        ),
                      ],
                    ),
                  ),
                  if (_error case final message?)
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: _Panel(
                        children: [
                          Text(message, style: _copy),
                          TextButton.icon(
                            onPressed: _busy ? null : _refresh,
                            icon: const Icon(Icons.refresh),
                            label: Text(t('Обновить', '刷新')),
                          ),
                        ],
                      ),
                    )
                  else if (book == null)
                    for (final w in [190.0, 260.0, 200.0])
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Container(
                          height: 26,
                          width: w,
                          margin: const EdgeInsets.fromLTRB(20, 4, 16, 10),
                          decoration: BoxDecoration(
                            color: const Color(0xffe2eee6),
                            borderRadius: BorderRadius.circular(9),
                          ),
                        ),
                      )
                  else ...[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  t('Соседи на сегодня', '今日邻居'),
                                  style: _title.copyWith(
                                    fontSize: 22,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ),
                              if (!empty) ...[
                                const SizedBox(width: 8),
                                Semantics(
                                  label: t('Разгружено складов', '已卸货的仓库'),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: _mint,
                                      borderRadius: BorderRadius.circular(18),
                                    ),
                                    child: Text(
                                      '$count / ${players.length}',
                                      style: _title.copyWith(
                                        color: _forest,
                                        fontSize: 15,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(route, style: _copy),
                        ],
                      ),
                    ),
                    if (empty)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 2, 16, 6),
                        child: _EmptyStop(refresh: _busy ? null : _refresh),
                      )
                    else
                      for (final (index, player) in players.indexed)
                        _VisitStop(
                          number: index + 1,
                          name: _dragon(player.alias),
                          player: player,
                          last: index == players.length - 1,
                          reward: reward,
                          visit: _busy ? null : () => _open(player: player),
                        ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 17, 20, 10),
                      child: Text(t('Гостевая книга', '留言簿'), style: _title),
                    ),
                    if (cards.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 16),
                        child: _EmptyLetter(),
                      )
                    else
                      for (final card in cards)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: _postcard(card),
                        ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _postcard(VisitCard card) {
    final name = _dragon(card.alias);
    return _Panel(
      key: ValueKey(card.id),
      color: card.incoming ? const Color(0xfffff4de) : Colors.white,
      children: [
        Row(
          children: [
            const WarehouseArt.hud(1, width: 40),
            const SizedBox(width: 8),
            Expanded(child: Text(name, style: _title.copyWith(fontSize: 17))),
            IconButton(
              tooltip: t('Заблокировать игрока', '屏蔽玩家'),
              onPressed: _busy
                  ? null
                  : () => _confirm(
                      t('Заблокировать игрока?', '屏蔽玩家？'),
                      tr(
                        context,
                        ru: 'Вы с игроком «$name» больше не сможете ходить друг к другу в гости. Это касается всех ваших кодов у этого агента.',
                        en: 'You and the $name player can no longer visit each other. This concerns all your codes with this agent.',
                        be: 'Вы з гульцом "$name" больш не зможаце хадзіць адзін да аднаго ў госці. Гэта тычыцца ўсіх вашых кодаў у гэтага агента.',
                        zh: '你和 $name 将无法再互访。此设置适用于该代理下的所有客户编号。',
                      ),
                      t('Заблокировать', '屏蔽'),
                      () => _api.block(card),
                    ),
              icon: const Icon(Icons.block_outlined, size: 20),
            ),
          ],
        ),
        Text(card.day, style: _copy.copyWith(fontSize: 13)),
        const SizedBox(height: 6),
        Text(
          card.sorted
              ? card.incoming
                    ? t(
                        '«Все три коробки на местах! Спасибо за смену!»',
                        '“三个包裹都归位了！谢谢你一起值班！”',
                      )
                    : t(
                        'Вы разгрузили фургон и разложили три коробки',
                        '你卸了货，还分拣了三个包裹',
                      )
              : card.incoming
              ? t('«Вдвоём любая коробка легче!»', '“两个人搬箱子更轻松！”')
              : t('Вы помогли с разгрузкой', '你帮忙卸了货'),
          style: _copy,
        ),
        if (card.thanked)
          Text(
            card.incoming
                ? t('Вы поблагодарили друга', '你已发送感谢')
                : t('Вас поблагодарили за помощь', '朋友感谢了你的帮助'),
            style: const TextStyle(color: _forest, fontWeight: FontWeight.w700),
          ),
        if (card.incoming && !card.thanked)
          TextButton.icon(
            onPressed: _busy
                ? null
                : () => _load(() => _api.thank(card), write: true),
            icon: const Icon(Icons.favorite_border),
            label: Text(t('Поблагодарить', '发送感谢')),
          ),
        if (card.canReturn)
          OutlinedButton(
            onPressed: _busy ? null : () => _open(card: card),
            child: Text(t('Навестить в ответ', '回访')),
          ),
      ],
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({super.key, required this.children, this.color = Colors.white});
  final List<Widget> children;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    margin: const EdgeInsets.only(bottom: 12),
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(22),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    ),
  );
}
