import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:twoalogisticcabineuser/src/core/utils/locale_text.dart';

import 'carrier_avatar.dart';
import 'scene.dart';
import 'warehouse_art.dart';

part 'carrier_radio.dart';

/// Fictional dispatch chat. The only side effect is the normal game win.
class CarrierGame extends StatefulWidget {
  const CarrierGame({
    super.key,
    required this.stage,
    required this.onWin,
    this.onPrecision,
    required this.haptics,
    this.journey = false,
    this.patience = 4,
  });

  final int stage, patience;
  final VoidCallback onWin;
  final ValueChanged<int>? onPrecision;
  final bool haptics;
  final bool journey;

  @override
  State<CarrierGame> createState() => _CarrierGameState();
}

enum _Topic { stop, delay, eta, rush, tea }

typedef _Message = ({_Topic topic, int patience, bool repeat});

class _CarrierGameState extends State<CarrierGame> {
  final _log = <_Message>[];
  final _facts = <_Topic>{};
  Timer? _timer;
  _Message? _pending;
  late int _patience = widget.patience;
  int _retry = 0, _corrections = 0;
  bool _tea = false, _won = false;
  int? _historyAt;
  double _logSwipe = 0;
  String t(String ru, String zh) => tr(context, ru: ru, zh: zh);

  // Each response contains a clue. The client needs a checkpoint, an
  // explanation and an estimate, even if the driver gets impatient.
  List<(String, String, String)> get _trips => [
    (t('Казань', '喀山'), t('туман', '大雾'), t('завтра утром', '明早')),
    (t('Омск', '鄂木斯克'), t('смена водителя', '换司机'), t('в пятницу', '周五')),
    (t('Уфа', '乌法'), t('очередь на разгрузку', '排队卸货'), t('вечером', '傍晚')),
    (t('Пермь', '彼尔姆'), t('снегопад', '大雪'), t('в субботу', '周六')),
    (t('Тюмень', '秋明'), t('ремонт моста', '桥梁施工'), t('в воскресенье', '周日')),
    (
      t('Владимир', '弗拉基米尔'),
      t('прокол колеса', '轮胎漏气'),
      t('после обеда', '午饭后'),
    ),
  ];
  int get _trip => (widget.stage * 5 - 5 + _retry) % _trips.length;
  bool get _brief => _facts.length == 3 && _pending == null;
  bool get _angry => _patience == 0 && _pending == null && !_brief;
  int get _calls => _log.where((m) => m.topic != _Topic.tea).length;

  String _ask(_Topic topic) => switch (topic) {
    _Topic.stop => t('Какой город проехали?', '刚过了哪个城市？'),
    _Topic.delay => t('Что задержало машину?', '路上遇到什么了？'),
    _Topic.eta => t('Когда ждём в Москве?', '预计何时到莫斯科？'),
    _Topic.rush => t('Ну где там груз?!', '到底到哪儿啦？！'),
    _Topic.tea => t('Сделаем перерыв на чай?', '歇会儿，喝口茶？'),
  };

  String _answer(_Message m) {
    final (stop, delay, eta) = _trips[_trip];
    if (m.patience == 0) {
      return t(
        'Ай-я! Я везу груз или веду подкаст? Рацию выключаю!',
        '哎呀！我在拉货还是做播客？关机啦！',
      );
    }
    if (m.topic == _Topic.tea) {
      return t(
        'Се се, Сахарок! Чай без сахара. Ты и так тут.',
        '谢谢，小方糖！茶里不用放糖，有你就够甜了。',
      );
    }
    if (m.repeat) {
      if (widget.journey) {
        return t(
          'Сахарок, я уже ответил! Загляни в переписку.',
          '小方糖，已经说过啦！看看聊天记录。',
        );
      }
      return m.patience > 1
          ? t('Я уже отвечал, Сахарок. Листай вверх!', '刚说过啦，小方糖。往上翻！')
          : t('Выше. Глазками.', '往上看。');
    }
    final hint = switch (m.topic) {
      _Topic.stop => stop,
      _Topic.delay => delay,
      _Topic.eta => eta,
      _ => null,
    };
    if (hint == null) {
      return switch (m.patience) {
        >= 3 => t(
          'Едет, Сахарок! Пока пишу тебе, быстрее едет только мой палец.',
          '在路上呢！回你消息的时候，只有手指跑得快。',
        ),
        2 => t('Всё едет. Чего пристал?', '在走呢，别催啦！'),
        _ => t('Едет.', '在走。'),
      };
    }
    if (m.patience <= 1) return '$hint.';
    if (m.patience <= 2) {
      return switch (m.topic) {
        _Topic.stop => tr(
          context,
          ru: 'За спиной — $stop.',
          en: 'Behind your back is $stop.',
          be: 'За спіной - $stop.',
          zh: '刚过$stop。',
        ),
        _Topic.delay => tr(
          context,
          ru: 'Причина — $delay.',
          en: 'The reason is $delay.',
          be: 'Прычына — $delay.',
          zh: '因为$delay。',
        ),
        _ => tr(
          context,
          ru: 'Примерно $eta.',
          en: 'About $eta.',
          be: 'Прыкладна $eta.',
          zh: '大约$eta。',
        ),
      };
    }
    return switch (m.topic) {
      _Topic.stop => tr(
        context,
        ru: 'Последняя отметка — $stop. На стоянке чай крепче, чем связь!',
        en: 'The last mark is $stop. Tea is stronger than communications in the parking lot!',
        be: 'Апошняя адзнака - $stop. На стаянцы чай мацней, чым сувязь!',
        zh: '刚过$stop。服务区的茶比信号还浓！',
      ),
      _Topic.delay => tr(
        context,
        ru: 'Нас задержали. В путевом листе пишу «$delay». Груз цел!',
        en: 'We\'ve been detained, and I\'m writing $delay',
        be: 'Нас затрымалі. У шляховым лісце пішу «$delay». Груз цэл!',
        zh: '路上耽搁了，记录写的是「$delay」。货没事！',
      ),
      _ => tr(
        context,
        ru: 'По плану будем в Москве $eta. Это прогноз, Сахарок, не клятва!',
        en: 'Expected in Moscow on $eta. Just an estimate, sweetie, not a promise!',
        be: 'Па плане будзем у Маскве $eta. Гэта прагноз, Сахарок, не клятва!',
        zh: '预计$eta到莫斯科。小方糖，这是预估，可不是保证！',
      ),
    };
  }

  void _send(_Topic topic) {
    if (_pending != null ||
        _brief ||
        _angry ||
        _won ||
        (topic == _Topic.tea && _tea)) {
      return;
    }
    final repeats = _facts.contains(topic);
    final tea = topic == _Topic.tea;
    final count = _calls;
    final delay = tea ? 650 : 460 + count.clamp(0, 5) * 360;
    if (widget.haptics) HapticFeedback.selectionClick();
    final cost = repeats ? 2 : (count == 0 && topic != _Topic.rush ? 0 : 1);
    final after = tea
        ? (_patience + 2).clamp(0, 4)
        : (_patience - cost).clamp(0, 4);
    final message = (topic: topic, patience: after, repeat: repeats);
    setState(() => _pending = message);
    _timer = Timer(Duration(milliseconds: delay), () {
      if (!mounted) return;
      setState(() {
        _pending = null;
        _log.add(message);
        _patience = after;
        if (tea) _tea = true;
        if (after > 0 && topic != _Topic.rush && !tea) _facts.add(topic);
      });
    });
  }

  void _again() {
    setState(() {
      _historyAt = null;
      _retry++;
      _review = false;
      _picks.fillRange(0, 3, 0);
      _log.clear();
      _facts.clear();
      _tea = false;
      _patience = widget.patience;
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Widget _bubble(String body, {bool mine = false}) => Align(
    alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
    child: Container(
      margin: EdgeInsets.only(
        top: 7,
        left: mine ? 24 : 0,
        right: mine ? 0 : 24,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: mine ? warehouseJade : warehousePaper,
        borderRadius: BorderRadius.circular(16).copyWith(
          bottomRight: mine ? const Radius.circular(3) : null,
          bottomLeft: mine ? null : const Radius.circular(3),
        ),
      ),
      child: Text(
        body,
        style: TextStyle(
          color: mine ? Colors.white : warehouseInk,
          fontSize: 15,
          height: 1.22,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
  );

  Widget _action(
    String key,
    String title,
    IconData icon,
    VoidCallback tap, {
    Color color = warehouseSky,
    bool disabled = false,
  }) {
    if (widget.journey) {
      return _RadioButton(
        id: key,
        title: title,
        icon: icon,
        tap: disabled ? null : tap,
        color: color,
      );
    }
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: FilledButton(
        key: ValueKey('carrier-$key'),
        style: FilledButton.styleFrom(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          minimumSize: const Size(0, 45),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          backgroundColor: color,
          foregroundColor: warehouseInk,
          disabledBackgroundColor: const Color(0xff344349),
          disabledForegroundColor: muted,
        ),
        onPressed: disabled ? null : tap,
        child: Row(
          children: [
            Icon(icon, size: 19),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  height: 1.2,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  final _picks = [0, 0, 0];
  bool _review = false;
  int _right(int field) {
    if (!widget.journey) {
      return (widget.stage + _retry + 2 * field + _trip ~/ 2) % 3;
    }
    // Rotate the correct positions as well as the facts for each route.
    final round = widget.stage - 1 + _retry;
    return (1 + round + (round.isEven ? 2 : 1) * field) % 3;
  }

  void _deliver() {
    if (_won || !_brief) return;
    if (_picks.indexed.any((e) => e.$2 != _right(e.$1))) {
      setState(() {
        _corrections++;
        _review = true;
      });
      return;
    }
    _won = true;
    widget.onPrecision?.call(300 ~/ (_calls + _corrections + _retry));
    widget.onWin();
  }

  bool get _reportErrors =>
      _review && _picks.indexed.any((e) => e.$2 != _right(e.$1));

  List<Widget> _report() {
    final labels = [
      t('Проехали', '已过'),
      t('Задержка', '原因'),
      t('В Москве', '预计抵达'),
    ];
    final trips = _trips;
    final icons = [
      Icons.pin_drop_outlined,
      Icons.traffic_outlined,
      Icons.schedule_rounded,
    ];
    String value(int i) {
      final offset = (_picks[i] - _right(i)) % 3;
      final (place, reason, time) = trips[(_trip + offset) % trips.length];
      return switch (i) {
        0 => place,
        1 => reason,
        _ => time,
      };
    }

    return [
      if (widget.journey)
        Semantics(
          liveRegion: true,
          child: Text(
            _reportErrors
                ? t('Сверь с чатом отмеченные строки.', '请核对聊天记录，修改标出的内容。')
                : t('Меняй ответы нажатием на строку.', '点击每行切换答案。'),
            style: _radioLabel.copyWith(
              color: _reportErrors ? warehouseGold : jade,
            ),
          ),
        )
      else
        _intro(
          t(
            'Соберите сводку для клиента. Касайтесь строк, чтобы менять ответы.',
            '为客户整理简报。点按每行切换选项。',
          ),
        ),
      for (int i = 0; i < 3; i++)
        _action(
          'field-$i',
          '${labels[i]} · ${value(i)}',
          _review && _picks[i] != _right(i)
              ? Icons.error_outline_rounded
              : icons[i],
          () {
            setState(() => _picks[i] = (_picks[i] + 1) % 3);
          },
          color: _review && _picks[i] != _right(i)
              ? const Color(0xffffd5b9)
              : warehouseSky,
        ),
      if (!widget.journey && _reportErrors)
        Semantics(
          liveRegion: true,
          child: _intro(
            t(
              'Сверьтесь с чатом. Поправьте отмеченные строки.',
              '请核对聊天记录，修改标出的内容。',
            ),
          ),
        ),
      _action(
        'deliver',
        t('Проверить сводку', '核对简报'),
        Icons.fact_check_outlined,
        _deliver,
        color: warehouseGold,
      ),
    ];
  }

  Widget _intro(String text) => Padding(
    padding: const EdgeInsets.only(top: 10, bottom: 2),
    child: Text(
      text,
      style: const TextStyle(
        fontWeight: FontWeight.w600,
        fontSize: 14,
        color: ink,
        height: 1.22,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final pending = _pending;
    final mood = switch (_patience) {
      4 => t('На связи', '在线'),
      3 => t('Пока спокоен', '心平气和'),
      2 => t('Уже ворчит', '开始抱怨'),
      1 => t('На пределе', '快没耐心了'),
      _ => t('Вне сети', '离线'),
    };
    final color = _patience > 2
        ? jade
        : _patience > 1
        ? warehouseGold
        : const Color(0xffff997d);
    final turn = _log.lastOrNull;
    if (widget.journey) {
      return _radio(
        mood: mood,
        color: color,
        showMessage: (index) => setState(() => _historyAt = index),
      );
    }
    final history = _log.take(
      _log.length - (pending == null && turn != null ? 1 : 0),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            CarrierAvatar(patience: _patience),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    t('Мастер Чэнь', '陈师傅'),
                    style: const TextStyle(
                      color: ink,
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  Text(
                    mood,
                    style: TextStyle(
                      color: color,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            Semantics(
              label: tr(
                context,
                ru: 'Терпение $_patience из 4',
                en: 'Patience $_patience out of 4',
                be: 'Цярпенне $_patience з 4',
                zh: '耐心 $_patience / 4',
              ),
              child: Column(
                children: [
                  const Icon(
                    Icons.favorite_rounded,
                    size: 18,
                    color: Color(0xffff997d),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      for (int i = 0; i < 4; i++)
                        AnimatedContainer(
                          duration: warehouseMotion(context),
                          height: 7,
                          width: 12,
                          margin: const EdgeInsets.all(1.5),
                          decoration: BoxDecoration(
                            color: i < _patience ? color : Colors.white24,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        _intro(
          t(
            'Узнайте город, причину задержки и срок. Не дайте Чэню выключить рацию!',
            '问出地点、延误原因和到达时间。别让陈师傅关掉对讲机！',
          ),
        ),
        const SizedBox(height: 7),
        Material(
          color: background,
          borderRadius: BorderRadius.circular(18),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 6, 10, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Icon(Icons.forum_rounded, size: 16, color: jade),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        t('Переписка', '对话'),
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: jade,
                        ),
                      ),
                    ),
                    Text(
                      tr(
                        context,
                        ru: 'Сведения  ${_facts.length}/3',
                        en: 'Information ${_facts.length}/3',
                        be: 'Звесткі  ${_facts.length}/3',
                        zh: '线索  ${_facts.length}/3',
                      ),
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: warehouseGold,
                      ),
                    ),
                  ],
                ),
                if (history.isNotEmpty)
                  ExpansionTile(
                    key: const ValueKey('carrier-history'),
                    title: Text(
                      t('Ранее в чате', '聊天记录'),
                      style: const TextStyle(color: muted, fontSize: 14),
                    ),
                    tilePadding: EdgeInsets.zero,
                    dense: true,
                    iconColor: jade,
                    collapsedIconColor: muted,
                    children: [
                      for (final m in history) ...[
                        _bubble(_ask(m.topic), mine: true),
                        _bubble(_answer(m)),
                      ],
                    ],
                  ),
                if (pending != null) ...[
                  _bubble(_ask(pending.topic), mine: true),
                  Semantics(
                    liveRegion: true,
                    child: _bubble(t('Чэнь печатает…', '陈师傅正在输入…')),
                  ),
                  const SizedBox(height: 6),
                  LinearProgressIndicator(
                    color: jade,
                    backgroundColor: hairline,
                    borderRadius: BorderRadius.circular(4),
                    value: MediaQuery.disableAnimationsOf(context) ? .5 : null,
                  ),
                ] else if (turn != null) ...[
                  _bubble(_ask(turn.topic), mine: true),
                  Semantics(liveRegion: true, child: _bubble(_answer(turn))),
                ] else
                  _bubble(
                    t(
                      'Ни хао, Сахарок! Тут чай остывает, а у тебя уже три вопроса?',
                      '你好呀，小方糖！茶还没喝，你就有三个问题啦？',
                    ),
                  ),
              ],
            ),
          ),
        ),
        if (_angry) ...[
          _intro(
            t(
              'Чэнь ушёл пить чай. В новом рейсе задавайте разные вопросы и дайте ему передохнуть.',
              '陈师傅喝茶去了。下一趟别重复催问，记得让他休息一下。',
            ),
          ),
          _action(
            'retry',
            t('Новый рейс', '换一趟'),
            Icons.refresh_rounded,
            _again,
            color: warehouseGold,
          ),
        ] else if (_brief)
          ..._report()
        else ...[
          for (final topic in const [
            _Topic.stop,
            _Topic.delay,
            _Topic.eta,
            _Topic.rush,
          ])
            _action(
              topic.name,
              _ask(topic),
              _facts.contains(topic)
                  ? Icons.check_circle_outline
                  : switch (topic) {
                      _Topic.stop => Icons.pin_drop_outlined,
                      _Topic.delay => Icons.traffic_outlined,
                      _Topic.eta => Icons.schedule_rounded,
                      _ => Icons.campaign_rounded,
                    },
              () => _send(topic),
              disabled: pending != null,
              color: topic == _Topic.rush
                  ? const Color(0xffffd4ba)
                  : _facts.contains(topic)
                  ? const Color(0xff9fd9c0)
                  : warehouseSky,
            ),
          if (!_tea && _patience < 4)
            _action(
              'tea',
              _ask(_Topic.tea),
              Icons.local_cafe_outlined,
              () => _send(_Topic.tea),
              disabled: pending != null,
              color: warehouseGold,
            ),
        ],
      ],
    );
  }
}
