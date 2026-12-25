import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'belarusian_copy.dart';
import 'english_copy.dart';

/// Install alongside the Flutter delegates on every 2A application root.
/// A standalone Flutter host without a 2A catalogue keeps the original
/// RU/ZH contract, even when its default Material locale is English.
class AppCopy {
  const AppCopy(this.language);
  final String language;
  static const delegate = _AppCopyDelegate();

  static String languageOf(BuildContext context) =>
      Localizations.of<AppCopy>(context, AppCopy)?.language ??
      (Localizations.localeOf(context).languageCode == 'zh' ? 'zh' : 'ru');
}

class _AppCopyDelegate extends LocalizationsDelegate<AppCopy> {
  const _AppCopyDelegate();

  @override
  bool isSupported(Locale locale) =>
      const {'ru', 'en', 'be', 'zh'}.contains(locale.languageCode);

  @override
  Future<AppCopy> load(Locale locale) =>
      SynchronousFuture(AppCopy(locale.languageCode));

  @override
  bool shouldReload(_AppCopyDelegate old) => false;
}

/// Literal UI copy uses the shared catalogue. Interpolated messages supply
/// [be] and [en] at the call site so user values are never parsed or translated.
String tr(
  BuildContext context, {
  required String ru,
  required String zh,
  String? be,
  String? en,
}) {
  return switch (AppCopy.languageOf(context)) {
    'zh' => zh,
    'en' => en ?? englishCopy[ru] ?? ru,
    'be' => be ?? belarusianCopy[ru] ?? ru,
    _ => ru,
  };
}

bool isZh(BuildContext context) => AppCopy.languageOf(context) == 'zh';

/// Match only known API labels. Keep custom labels and status codes intact.
String localizedStatusName(
  BuildContext context,
  String name, {
  String? chinese,
}) {
  final language = AppCopy.languageOf(context);
  if (language == 'ru') return name;
  if (language == 'zh' && chinese != null && chinese.trim().isNotEmpty) {
    return chinese;
  }
  final status = _statusLabels[name.trim().toLowerCase().replaceAll('ё', 'е')];
  if (status == null) return name;
  return switch (language) {
    'en' => status.en,
    'be' => status.be,
    'zh' => status.zh,
    _ => name,
  };
}

const _statusLabels = {
  'новый': (en: 'New', be: 'Новы', zh: '新建'),
  'создан': (en: 'Created', be: 'Створаны', zh: '已创建'),
  'ожидается': (en: 'Expected', be: 'Чакаецца', zh: '待到达'),
  'ожидает поступления': (
    en: 'Awaiting arrival',
    be: 'Чакае паступлення',
    zh: '待入库',
  ),
  'на складе': (en: 'At warehouse', be: 'На складзе', zh: '已到仓'),
  'получен': (en: 'Received', be: 'Атрыманы', zh: '已收到'),
  'принят на складе': (
    en: 'Received at warehouse',
    be: 'Прыняты на складзе',
    zh: '已入库',
  ),
  'на сборке': (en: 'Being consolidated', be: 'На зборцы', zh: '集运中'),
  'в сборке': (en: 'In shipment', be: 'У зборцы', zh: '已加入集运单'),
  'собран': (en: 'Consolidated', be: 'Сабраны', zh: '集运完成'),
  'в работе': (en: 'In progress', be: 'У працы', zh: '处理中'),
  'на проверке': (en: 'Under review', be: 'На праверцы', zh: '审核中'),
  'на упаковке': (en: 'Being packed', be: 'На ўпакоўцы', zh: '包装中'),
  'упакован': (en: 'Packed', be: 'Упакаваны', zh: '已包装'),
  'готов к отправке': (
    en: 'Ready to ship',
    be: 'Гатовы да адпраўкі',
    zh: '待发货',
  ),
  'отправлен': (en: 'Shipped', be: 'Адпраўлены', zh: '已发货'),
  'в пути': (en: 'In transit', be: 'У дарозе', zh: '运输中'),
  'на таможне': (en: 'At customs', be: 'На мытні', zh: '清关中'),
  'прибыл': (en: 'Arrived', be: 'Прыбыў', zh: '已到达'),
  'прибыл на терминал': (en: 'At terminal', be: 'На тэрмінале', zh: '已到达货运站'),
  'готов к выдаче': (en: 'Ready for pickup', be: 'Гатовы да выдачы', zh: '可提货'),
  'выдан': (en: 'Collected', be: 'Выдадзены', zh: '已提货'),
  'доставлен': (en: 'Delivered', be: 'Дастаўлены', zh: '已送达'),
  'завершен': (en: 'Completed', be: 'Завершаны', zh: '已完成'),
  'отменен': (en: 'Cancelled', be: 'Скасаваны', zh: '已取消'),
  'ожидает оплаты': (en: 'Awaiting payment', be: 'Чакае аплаты', zh: '待付款'),
  'ожидает подтверждения': (
    en: 'Awaiting confirmation',
    be: 'Чакае пацвярджэння',
    zh: '待确认',
  ),
  'частично оплачен': (
    en: 'Partially paid',
    be: 'Часткова аплачаны',
    zh: '已部分支付',
  ),
  'оплачен': (en: 'Paid', be: 'Аплачаны', zh: '已付款'),
  'не оплачен': (en: 'Unpaid', be: 'Не аплачаны', zh: '未付款'),
  'оплата на проверке': (
    en: 'Payment under review',
    be: 'Аплата на праверцы',
    zh: '付款审核中',
  ),
  'оплата отклонена': (
    en: 'Payment rejected',
    be: 'Аплата адхілена',
    zh: '付款已驳回',
  ),
  'аннулирован': (en: 'Voided', be: 'Ануляваны', zh: '已作废'),
  'отклонен': (en: 'Rejected', be: 'Адхілены', zh: '已驳回'),
  'выполнен': (en: 'Completed', be: 'Выкананы', zh: '已完成'),
  'архив': (en: 'Archived', be: 'Архіў', zh: '已归档'),
  'выкуплен': (en: 'Purchased', be: 'Выкуплены', zh: '已采购'),
  'ожидает выкупа': (en: 'Awaiting purchase', be: 'Чакае выкупу', zh: '待采购'),
  'в обработке': (en: 'Processing', be: 'У апрацоўцы', zh: '处理中'),
  'новая': (en: 'New', be: 'Новая', zh: '新建'),
  'отправлена': (en: 'Shipped', be: 'Адпраўлена', zh: '已发货'),
  'доставлена': (en: 'Delivered', be: 'Дастаўлена', zh: '已送达'),
  'собрана': (en: 'Consolidated', be: 'Сабрана', zh: '集运完成'),
  'отменена': (en: 'Cancelled', be: 'Скасавана', zh: '已取消'),
  'ожидает отправки': (
    en: 'Awaiting shipment',
    be: 'Чакае адпраўкі',
    zh: '待发货',
  ),
  'в ожидании': (en: 'Pending', be: 'У чаканні', zh: '等待中'),
};
