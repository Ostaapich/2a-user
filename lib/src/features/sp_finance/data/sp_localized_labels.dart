const spStatusLabels = <String, (String, String, String, String)>{
  'draft': ('Черновик', '草稿', 'Draft', 'Чарнавік'),
  'open': ('Принимает товары', '接收商品', 'Accepting items', 'Прыём тавараў'),
  'closed_for_items': (
    'Приём закрыт',
    '已停止接收',
    'Closed to new items',
    'Прыём закрыты',
  ),
  'purchasing': ('Выкуп', '采购中', 'Purchasing', 'Выкуп'),
  'purchased': ('Выкуплено', '已采购', 'Purchased', 'Выкуплена'),
  'in_transit': ('В пути', '运输中', 'In transit', 'У дарозе'),
  'arrived_msk': (
    'Прибыло в МСК',
    '已到莫斯科',
    'Arrived in Moscow',
    'Прыбыло ў Маскву',
  ),
  'sorting': ('Разбор товаров', '商品分拣', 'Sorting items', 'Сартаванне тавараў'),
  'calculating': (
    'Расчёт доставки',
    '计算运费',
    'Calculating shipping',
    'Разлік дастаўкі',
  ),
  'collecting_payments': (
    'Сбор оплат',
    '收款中',
    'Collecting payments',
    'Збор аплат',
  ),
  'shipping_to_customers': (
    'Отправка клиентам',
    '发货给客户',
    'Shipping to customers',
    'Адпраўка кліентам',
  ),
  'completed': ('Завершено', '已完成', 'Completed', 'Завершана'),
  'cancelled': ('Отменено', '已取消', 'Cancelled', 'Скасавана'),
  'requested': ('Запрошен', '已申请', 'Requested', 'Запытаны'),
  'need_info': (
    'Нужны данные',
    '需要信息',
    'Information needed',
    'Патрэбныя даныя',
  ),
  'approved': ('Подтверждён', '已确认', 'Confirmed', 'Пацверджаны'),
  'not_purchased': ('Не выкуплен', '未采购', 'Not purchased', 'Не выкуплены'),
  'arrived': ('Прибыл', '已到达', 'Arrived', 'Прыбыў'),
  'sorted': ('Разобран', '已分拣', 'Sorted', 'Адсартаваны'),
  'ready_to_ship': (
    'Готов к отправке',
    '待发货',
    'Ready to ship',
    'Гатовы да адпраўкі',
  ),
  'sent_to_customer': (
    'Отправлен клиенту',
    '已发给客户',
    'Sent to customer',
    'Адпраўлены кліенту',
  ),
  'delivered': ('Доставлен', '已送达', 'Delivered', 'Дастаўлены'),
  'goods_payment': ('Оплата товаров', '商品付款', 'Item payment', 'Аплата тавараў'),
  'delivery_payment': (
    'Оплата доставки',
    '运费付款',
    'Shipping payment',
    'Аплата дастаўкі',
  ),
  'extra_payment': ('Доплата', '补款', 'Additional payment', 'Даплата'),
  'planned': ('Ожидает оплаты', '待付款', 'Awaiting payment', 'Чакае аплаты'),
  'paid': ('Оплачено', '已付款', 'Paid', 'Аплачана'),
  'pending': (
    'Ожидает обработки',
    '待处理',
    'Awaiting processing',
    'Чакае апрацоўкі',
  ),
  'new': ('Новый', '新建', 'New', 'Новы'),
  'in_warehouse': ('На складе', '在仓库', 'At warehouse', 'На складзе'),
  'in_assembly': ('На сборке', '集运处理中', 'Being consolidated', 'На зборцы'),
  'shipped': ('Отправлен', '已发货', 'Shipped', 'Адпраўлены'),
  'ready': ('Готово к отправке', '待发货', 'Ready to ship', 'Гатова да адпраўкі'),
  'sent': ('Отправлено', '已发货', 'Sent', 'Адпраўлена'),
};

String spDisplayStatus(String value, String language, {String? fallback}) {
  final label = spStatusLabels[value];
  if (label == null) return fallback ?? value.replaceAll('_', ' ').trim();
  return switch (language) {
    'zh' => label.$2,
    'en' => label.$3,
    'be' => label.$4,
    _ => fallback ?? label.$1,
  };
}

// Earlier exports supply Russian labels instead of status codes.
String spExportStatus(String original, String language) {
  if (language == 'ru') return original;
  for (final entry in spStatusLabels.entries) {
    if (entry.value.$1 == original || entry.key == original)
      return spDisplayStatus(entry.key, language);
  }
  return switch (original) {
    'Выкуплен' => spDisplayStatus('purchased', language),
    'Отменён' => spDisplayStatus('cancelled', language),
    _ => original,
  };
}

String spExportLabel(String original, String language, {String? zh}) {
  if (language == 'zh' && zh != null && zh.isNotEmpty) return zh;
  final pair = _exportLabels[original];
  if (pair == null) return original;
  return switch (language) {
    'en' => pair.$1,
    'be' => pair.$2,
    _ => original,
  };
}

const _exportLabels = {
  'Сводка': ('Summary', 'Зводка'),
  'Товары': ('Items', 'Тавары'),
  'Клиенты': ('Customers', 'Кліенты'),
  'Оплаты': ('Payments', 'Аплаты'),
  'Закупка': ('Purchase', 'Закупка'),
  'Статус': ('Status', 'Статус'),
  'Валюта': ('Currency', 'Валюта'),
  'Товаров': ('Item count', 'Тавараў'),
  'Клиентов': ('Customer count', 'Кліентаў'),
  'К оплате, ₽': ('Amount due, ₽', 'Да аплаты, ₽'),
  'Оплачено, ₽': ('Paid, ₽', 'Аплачана, ₽'),
  'Расчётная прибыль, ₽': ('Estimated profit, ₽', 'Разліковы прыбытак, ₽'),
  'Клиент': ('Customer', 'Кліент'),
  'Товары, ₽': ('Items, ₽', 'Тавары, ₽'),
  'За товары получено, ₽': ('Received for items, ₽', 'Атрымана за тавары, ₽'),
  'Доставка, ₽': ('Shipping, ₽', 'Дастаўка, ₽'),
  'За доставку получено, ₽': (
    'Received for shipping, ₽',
    'Атрымана за дастаўку, ₽',
  ),
  'Остаток по доставке, ₽': ('Shipping balance, ₽', 'Рэшта за дастаўку, ₽'),
  'Работа, ₽': ('Service fee, ₽', 'Паслугі, ₽'),
  'За работу получено, ₽': (
    'Received for services, ₽',
    'Атрымана за паслугі, ₽',
  ),
  'Дата': ('Date', 'Дата'),
  'Вид оплаты': ('Payment type', 'Від аплаты'),
  'Получено, ₽': ('Received, ₽', 'Атрымана, ₽'),
  'Доставка': ('Shipping', 'Дастаўка'),
  'Работа': ('Services', 'Паслугі'),
  'ID товара': ('Item ID', 'ID тавару'),
  'Телефон': ('Phone', 'Тэлефон'),
  'Email': ('Email', 'Электронная пошта'),
  'Товар': ('Item', 'Тавар'),
  'Количество': ('Quantity', 'Колькасць'),
  'Цена выкупа за шт.': ('Purchase price per unit', 'Цана выкупу за адзінку'),
  'Цена клиента за шт.': ('Customer price per unit', 'Цана кліента за адзінку'),
  'Доставка клиенту, ₽': ('Shipping charged, ₽', 'Дастаўка кліенту, ₽'),
  'Себестоимость доставки, ₽': ('Shipping cost, ₽', 'Сабекошт дастаўкі, ₽'),
  'Доп. расходы, ₽': ('Extra costs, ₽', 'Дадатковыя выдаткі, ₽'),
  'Оплачено по товару, ₽': ('Paid for item, ₽', 'Аплачана за тавар, ₽'),
  'Остаток по товару, ₽': ('Item balance, ₽', 'Рэшта за тавар, ₽'),
  'Фактический вес, кг': ('Actual weight, kg', 'Фактычная вага, кг'),
  'Треки': ('Tracking numbers', 'Трэкі'),
  'Источник 2A': ('2A source', 'Крыніца 2A'),
  'Ссылка': ('Link', 'Спасылка'),
  'Комментарий': ('Comment', 'Каментарый'),
  'Фото': ('Photo', 'Фота'),
  'Категория': ('Category', 'Катэгорыя'),
  'Артикул': ('SKU', 'Артыкул'),
  'Штрихкод': ('Barcode', 'Штрыхкод'),
  'Площадка': ('Marketplace', 'Пляцоўка'),
  'Описание': ('Description', 'Апісанне'),
  'Цена выкупа': ('Purchase price', 'Цана выкупу'),
  'Цена клиента': ('Customer price', 'Цана кліента'),
  'В архиве': ('Archived', 'У архіве'),
  'Активен': ('Active', 'Актыўны'),
};
