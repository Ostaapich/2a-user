import 'package:flutter/widgets.dart';
import 'package:twoalogisticcabineuser/src/core/utils/locale_text.dart';

/// Lifetime totals for one client. The caller counts unique records, including
/// parcels that have already left the stage at which they were counted.
enum FreightSeries {
  /// Kilograms. Compare the actual total before rounding for display.
  weight([
    FreightBadge(1, 'Кило пошло!', '一公斤，走起！'),
    FreightBadge(10, 'Всего пара покупок', '就买了几样'),
    FreightBadge(25, 'Чемодан еле закрылся', '行李箱刚好合上'),
    FreightBadge(50, 'Тележку, пожалуйста!', '来辆手推车！'),
    FreightBadge(100, 'Центнер мелочей', '一百公斤小玩意儿'),
    FreightBadge(150, 'Несите вторую тележку!', '再来一辆手推车！'),
    FreightBadge(200, 'Два центнера счастья', '两百公斤的快乐'),
    FreightBadge(300, 'Дракон зовёт подмогу', '小龙喊来帮手'),
    FreightBadge(500, 'Полтонны «надо брать»', '半吨“买它！”'),
    FreightBadge(1000, 'Тонна удовольствия', '满满一吨的快乐'),
  ]),

  /// Unique tracking numbers the client added while awaiting arrival.
  tracks([
    FreightBadge(1, 'Жду посылку!', '坐等第一个包裹'),
    FreightBadge(3, 'Кто приедет первым?', '猜猜谁先到'),
    FreightBadge(5, 'Обновляю раз в минуту', '每分钟刷一次'),
    FreightBadge(10, 'Мне бы одну вещь…', '本来只想买一件'),
    FreightBadge(20, 'Номерок запишите', '单号记一下'),
    FreightBadge(50, 'Буфер обмена устал', '剪贴板要下班了'),
    FreightBadge(100, 'Это всё на подарки', '这些都是送人的'),
    FreightBadge(200, 'Треки вместо закладок', '收藏夹里全是单号'),
    FreightBadge(500, 'Гуру распродаж 11.11', '双十一购物达人'),
    FreightBadge(1000, 'Тысяча и один тап', '一千零一次点击'),
  ]),

  /// Distinct photo report requests, regardless of photos per request.
  photos([
    FreightBadge(1, 'Можно фото?', '能拍张照吗？'),
    FreightBadge(3, 'А теперь в профиль', '再来一张侧面照'),
    FreightBadge(5, 'Этикетку покрупнее', '标签来个特写'),
    FreightBadge(10, 'Улыбнитесь, коробки!', '箱子们，笑一个！'),
    FreightBadge(20, 'Шов вижу. А изнанку?', '针脚看到了，反面呢？'),
    FreightBadge(30, 'Паспортное фото кроссовка', '给运动鞋拍证件照'),
    FreightBadge(50, 'Режиссёр распаковки', '开箱导演'),
    FreightBadge(100, 'Сотня заявок в студию', '一百次拍照邀约'),
    FreightBadge(200, 'Главный по ракурсам', '取景角度大师'),
    FreightBadge(500, 'Киностудия на складе', '仓库里的摄影棚'),
  ]),

  /// Distinct dispatched assemblies, not the number of boxes in them.
  shipments([
    FreightBadge(1, 'В добрый путь!', '一路顺风！'),
    FreightBadge(3, 'Ещё одну и всё', '再发一批就收手'),
    FreightBadge(5, 'Ну ладно, ещё одну', '好吧，再来一批'),
    FreightBadge(10, 'Скотч всегда под рукой', '胶带随手就有'),
    FreightBadge(20, 'Коробки, на выход!', '箱子们，出发！'),
    FreightBadge(30, 'Мастер плотной укладки', '装箱拼图高手'),
    FreightBadge(50, 'Водитель уже свой', '司机都是老熟人'),
    FreightBadge(75, 'Гудок на прощание', '鸣笛送行'),
    FreightBadge(100, 'Сто раз в добрый путь', '第一百次送行'),
    FreightBadge(200, 'Дорогу каравану!', '车队来了！'),
  ]),

  /// Distinct tracks accepted at the warehouse, including past arrivals.
  received([
    FreightBadge(1, 'Склад, ни хао!', '仓库，你好！'),
    FreightBadge(3, 'Трио на полке', '货架三重奏'),
    FreightBadge(5, 'Дай пять, курьер!', '和快递员击个掌'),
    FreightBadge(10, 'Знакомый стук в ворота', '熟悉的敲门声'),
    FreightBadge(20, 'У меня тут своя полка', '我有专属货架了'),
    FreightBadge(50, 'Сканер поймал ритм', '扫码扫出节奏感'),
    FreightBadge(100, 'Сотый «пик» сканера', '第一百声嘀'),
    FreightBadge(200, 'Курьер машет издалека', '快递员远远就招手'),
    FreightBadge(500, 'Дайте сканеру отпуск', '让扫码枪放个假吧'),
    FreightBadge(1000, 'Тысяча встреч у ворот', '仓门口的一千次相遇'),
  ]);

  const FreightSeries(this.badges);
  final List<FreightBadge> badges;

  FreightBadge? next(num value) =>
      badges.where((badge) => !badge.reached(value)).firstOrNull;
}

class FreightBadge {
  const FreightBadge(this.target, this._ru, this._zh);

  final int target;
  final String _ru, _zh;

  String title(BuildContext context) => tr(context, ru: _ru, zh: _zh);

  bool reached(num value) => value.isFinite && value >= target;
}
