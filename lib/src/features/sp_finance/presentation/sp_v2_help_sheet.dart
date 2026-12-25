import 'sp_status_text.dart';
import 'package:flutter/material.dart';

import '../../../core/ui/app_colors.dart';
import '../../purchase_blanks/presentation/procurement_ui.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/utils/locale_text.dart';
import '../data/sp_v2_models.dart';
import 'sp_finance_ui.dart';

Future<void> showSpV2HelpSheet(BuildContext context) {
  return showSpFinanceModalSheet<void>(
    context: context,
    builder: (context) => const SpV2HelpSheet(),
  );
}

class SpV2HelpButton extends StatelessWidget {
  final VoidCallback onTap;

  const SpV2HelpButton({super.key, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return SpFinanceHeaderActionButton(
      onTap: onTap,
      tooltip: tr(context, ru: 'Справка', zh: '帮助'),
      child: CargoIcon(
        'procurementHelp',
        width: 20,
        height: 20,
        color: CargoDesign(context).ink,
      ),
    );
  }
}

class SpV2HelpSheet extends StatelessWidget {
  const SpV2HelpSheet({super.key});

  @override
  Widget build(BuildContext context) => SpFinanceModalSurface(
    icon: Icons.school_outlined,
    title: tr(context, ru: 'Как вести совместную покупку', zh: '如何组织团购'),
    contentPadding: const EdgeInsets.symmetric(horizontal: 16),
    showCloseButton: false,
    body: ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: EdgeInsets.zero,
      children: const [
        _HelpPrincipleCard(),
        SizedBox(height: 12),
        _QuickFlowCard(),
        SizedBox(height: 12),
        _PurchaseFieldsCard(),
        SizedBox(height: 12),
        _ItemsAndCustomersCard(),
        SizedBox(height: 12),
        _PricesAndProfitCard(),
        SizedBox(height: 12),
        _DeliveryAndExpensesCard(),
        SizedBox(height: 12),
        _PaymentsCard(),
        SizedBox(height: 12),
        _TracksPhotosShippingCard(),
        SizedBox(height: 12),
        _StatusesCard(),
        SizedBox(height: 12),
        _ScenariosCard(),
        SizedBox(height: 12),
        _FinalChecklistCard(),
      ],
    ),
    footer: FilledButton(
      style: procurementFilled(context),
      onPressed: () => Navigator.of(context).maybePop(),
      child: Text(tr(context, ru: 'Понятно', zh: '知道了')),
    ),
  );
}

class _HelpPrincipleCard extends StatelessWidget {
  const _HelpPrincipleCard();

  @override
  Widget build(BuildContext context) {
    return _HelpSectionCard(
      icon: Icons.route_rounded,
      title: tr(
        context,
        ru: 'Главная идея раздела',
        en: 'Main message of the section',
        be: 'Галоўная ідэя раздзела',
        zh: '本节主要信息',
      ),
      subtitle: tr(
        context,
        ru: 'СП — это не просто сборка, а полный процесс от заявки клиента до отправки ему товара.',
        en: 'A group buy covers the whole process from a customer’s request to shipping their items.',
        be: 'Сумесная закупка ахоплівае ўвесь працэс ад заяўкі кліента да адпраўкі тавару.',
        zh: '团购涵盖从客户申请到商品发货的全过程。',
      ),
      children: [
        _HelpBullet(
          tr(
            context,
            ru: 'Одна совместная покупка объединяет клиентов, товары, фото, треки, оплаты, расходы и отправки клиентам.',
            en: 'One joint purchase brings together customers, goods, photographs, parcels, fees, expenses, and shipping to customers.',
            be: 'Адна сумесная купля аб\'ядноўвае кліентаў, тавары, фота, трэкі, аплаты, выдаткі і адпраўкі кліентам.',
            zh: '一次联合采购将客户、货物、照片、包裹、费用、支出和向客户的运输汇集在一起。',
          ),
        ),
        _HelpBullet(
          tr(
            context,
            ru: 'Каждый товар лучше заводить отдельно под конкретного клиента: даже если ссылка одна, размеры/цвет/количество и оплата могут отличаться.',
            en: 'Add each item separately for each customer. Even with the same link, size, color, quantity or payment may differ.',
            be: 'Дадавайце кожны тавар асобна для кожнага кліента. Нават з адной спасылкай памер, колер, колькасць і аплата могуць адрознівацца.',
            zh: '请为不同客户分别添加商品。同一链接的尺寸、颜色、数量和付款情况可能不同。',
          ),
        ),
        _HelpBullet(
          tr(
            context,
            ru: 'Трек номер привязывается опционально: если он известен — укажите его, тогда товар будет связан со складским треком и фотоотчётами.',
            en: 'Tracking is optional. Enter the number if known to link the item to warehouse tracking and photo reports.',
            be: 'Трэк-нумар неабавязковы. Калі ведаеце яго, увядзіце для сувязі тавару са складскім трэкам і фотасправаздачамі.',
            zh: '运单号选填。填写后商品将关联仓库运单和照片报告。',
          ),
        ),
      ],
    );
  }
}

class _QuickFlowCard extends StatelessWidget {
  const _QuickFlowCard();

  @override
  Widget build(BuildContext context) {
    return _HelpSectionCard(
      icon: Icons.timeline_rounded,
      title: tr(
        context,
        ru: 'Быстрый сценарий работы',
        en: 'Quick scenario',
        be: 'Хуткі сцэнар працы',
        zh: '快速设想方案',
      ),
      subtitle: tr(
        context,
        ru: 'Если не хочется читать всё — начинайте по этой схеме.',
        en: 'If you don\'t want to read everything, start with this.',
        be: 'Калі не хочацца чытаць усё — пачынайце па гэтай схеме.',
        zh: '如果你不想看所有东西 就从这个开始',
      ),
      children: [
        _HelpStep(
          1,
          tr(
            context,
            ru: 'Создайте СП',
            en: 'Create group buy',
            be: 'Стварыце СП',
            zh: '创建组购买',
          ),
          tr(
            context,
            ru: 'Выберите валюту: юани, если закупаете в Китае, или рубли, если все цены уже в ₽.',
            en: 'Choose yuan for purchases in China or rubles if all prices are already in ₽.',
            be: 'Выберыце юані, калі купляеце ў Кітаі, або рублі, калі ўсе цэны ўжо ў ₽.',
            zh: '在中国采购时请选择人民币；如价格均以 ₽ 标示，请选择卢布。',
          ),
        ),
        _HelpStep(
          2,
          tr(
            context,
            ru: 'Добавьте товары клиентов',
            en: 'Add customer goods',
            be: 'Дадайце тавары кліентаў',
            zh: '添加客户商品',
          ),
          tr(
            context,
            ru: 'Для каждого клиента внесите товар, количество, ссылку/фото, параметры и цену выкупа.',
            en: 'For each customer, supply the goods, quantity, reference/photo, parameters and price of the purchase.',
            be: 'Для кожнага кліента ўнясіце тавар, колькасць, спасылку/фота, параметры і цану выкупу.',
            zh: '每个客户供应货物、数量、参考/照片、参数和购买价格。',
          ),
        ),
        _HelpStep(
          3,
          tr(
            context,
            ru: 'Укажите цену клиента',
            en: 'Show client price',
            be: 'Пакажыце цану кліента',
            zh: '显示客户价格',
          ),
          tr(
            context,
            ru: 'Можно вписать руками или массово рассчитать: без наценки, +%, фиксированная наценка.',
            en: 'Enter manually or set in bulk with no markup, a % markup or a fixed amount.',
            be: 'Увядзіце ўручную або разлічыце адразу для ўсіх без нацэнкі, з нацэнкай у % або на фіксаваную суму.',
            zh: '可手动输入或批量计算：不加价、按比例加价（%）或固定加价。',
          ),
        ),
        _HelpStep(
          4,
          tr(
            context,
            ru: 'Отмечайте выкуп',
            en: 'Mark the purchase',
            be: 'Адзначце выкуп',
            zh: '标记购买',
          ),
          tr(
            context,
            ru: 'После покупки нажимайте «Выкуплен». Если товар не купили — поставьте соответствующий статус.',
            en: 'Select “Purchased” after buying an item. Otherwise, set the appropriate status.',
            be: 'Пасля куплі націсніце «Выкуплены». Калі тавар не купілі, пазначце адпаведны статус.',
            zh: '购买后点击“已采购”。如未购买，请设置相应状态。',
          ),
        ),
        _HelpStep(
          5,
          tr(
            context,
            ru: 'Закройте приём товаров',
            en: 'Shut down the goods',
            be: 'Зачыніце прыём тавараў',
            zh: '关闭货物',
          ),
          tr(
            context,
            ru: 'Когда новые позиции уже не принимаются, нажмите «Закрыть приём».',
            en: 'When new positions are no longer accepted, click "Close the reception."',
            be: 'Калі новыя пазіцыі ўжо не прымаюцца, націсніце «Зачыніць прыём».',
            zh: '当新职位不再被接受时, 请单击“ 关闭接待 ” 。',
          ),
        ),
        _HelpStep(
          6,
          tr(
            context,
            ru: 'Привяжите треки',
            en: 'Tie up the parcels',
            be: 'Прывяжыце трэкі',
            zh: '把包裹绑起来',
          ),
          tr(
            context,
            ru: 'Если есть трек номер из Китая — укажите его в товаре. Это свяжет товар со складским треком.',
            en: 'If there\'s a track from China, point it in the product. It\'ll link the product to the warehouse track.',
            be: 'Калі ёсць трэк нумар з Кітая - пакажыце яго ў тавары. Гэта звяжа тавар са складскім трэкам.',
            zh: '如果有来自中国的铁轨,在产品中指向它, 它将把产品与仓库铁轨连接起来。',
          ),
        ),
        _HelpStep(
          7,
          tr(
            context,
            ru: 'Посчитайте доставку и расходы',
            en: 'Count delivery and expenses',
            be: 'Падлічыце дастаўку і выдаткі',
            zh: '计数交货和费用',
          ),
          tr(
            context,
            ru: 'После прибытия груза заполните вес, доставку СП, доставку клиенту и доп. расходы.',
            en: 'When the cargo arrives, fill in the weight, delivery of the group buy, delivery to the client, and additional costs.',
            be: 'Пасля прыбыцця грузу запоўніце вага, дастаўку СП, дастаўка кліенту і дадатковыя выдаткі.',
            zh: '当货物抵达、填满重量、交付集体购买、交付给客户以及额外费用时。',
          ),
        ),
        _HelpStep(
          8,
          tr(
            context,
            ru: 'Отмечайте оплаты',
            en: 'Note the payments',
            be: 'Адзначце аплаты',
            zh: '注 注',
          ),
          tr(
            context,
            ru: 'Товар, доставка и доп. расходы отмечаются отдельно — так видно, кто что уже оплатил.',
            en: 'Mark items, shipping and extra costs separately to see who has paid for what.',
            be: 'Пазначайце тавары, дастаўку і дадатковыя выдаткі асобна, каб бачыць, хто і за што заплаціў.',
            zh: '商品、运费和附加费分别标记，方便核对每人的付款。',
          ),
        ),
        _HelpStep(
          9,
          tr(
            context,
            ru: 'Отправьте клиентам',
            en: 'Send it to your clients',
            be: 'Адпраўце кліентам',
            zh: '寄给你的客户',
          ),
          tr(
            context,
            ru: 'В карточке клиента укажите ТК, трек отправки, статус и комментарий по выдаче.',
            en: 'In the client card, indicate the TC, dispatch track, status and comment on the extradition.',
            be: 'У картцы кліента пакажыце ТК, трэк адпраўкі, статус і каментар па выдачы.',
            zh: '在客户卡中,请注明TC、发送跟踪、状况和对引渡的评论。',
          ),
        ),
      ],
    );
  }
}

class _PurchaseFieldsCard extends StatelessWidget {
  const _PurchaseFieldsCard();

  @override
  Widget build(BuildContext context) {
    return _HelpSectionCard(
      icon: Icons.add_business_rounded,
      title: tr(
        context,
        ru: 'Создание СП и общие поля',
        en: 'Creation of SPs and common fields',
        be: 'Стварэнне СП і агульныя палі',
        zh: '创建战略计划和共同领域',
      ),
      subtitle: tr(
        context,
        ru: 'Эти настройки влияют на всю закупку.',
        en: 'These settings apply to the whole group buy.',
        be: 'Гэтыя налады ўплываюць на ўсю закупку.',
        zh: '这些设置适用于整个团购。',
      ),
      children: [
        _HelpField(
          tr(
            context,
            ru: 'Название СП',
            en: 'Name of group buy',
            be: 'Назва СП',
            zh: '组名称',
          ),
          tr(
            context,
            ru: 'Понятное имя для себя: дата, категория, сезон или продавец.',
            en: 'Understandable name: date, category, season or seller.',
            be: 'Зразумелае імя для сябе: дата, катэгорыя, сезон або прадавец.',
            zh: '可理解名称:日期、类别、季节或销售商。',
          ),
        ),
        _HelpField(
          tr(
            context,
            ru: 'Комментарий',
            en: 'Comment',
            be: 'Каментар',
            zh: '注释',
          ),
          tr(
            context,
            ru: 'Любая внутренняя заметка: условия, сроки, особенности выкупа.',
            en: 'Internal notes about terms, deadlines or purchase details.',
            be: 'Унутраная нататка пра ўмовы, тэрміны і асаблівасці выкупу.',
            zh: '内部备注，可填写条件、期限或采购细节。',
          ),
        ),
        _HelpField(
          tr(context, ru: 'Валюта', en: 'Currency', be: 'Валюта', zh: '货币货币'),
          tr(
            context,
            ru: 'Глобальная валюта цен товара. CNY — цены выкупа и клиента вводятся в юанях. RUB — сразу в рублях.',
            en: 'The global currency of commodity prices. CNY is the price of the purchase and the customer is introduced in the renminbi.',
            be: 'Глабальная валюта цэн тавару. CNY - цэны выкупу і кліента ўводзяцца ў юанях. RUB - адразу ў рублях.',
            zh: '市值是购买价格,客户引入人民币。',
          ),
        ),
        _HelpField(
          tr(
            context,
            ru: 'Курс юаня',
            en: 'Yuan exchange rate',
            be: 'Курс юаня',
            zh: '汇兑汇率',
          ),
          tr(
            context,
            ru: 'Нужен только для CNY. По нему приложение переводит товары в ₽ для оплат и финансов.',
            en: 'Only required for CNY. Used to convert prices to ₽ for payments and accounting.',
            be: 'Патрэбны толькі для CNY. Праграма пералічвае цэны ў ₽ для аплаты і ўліку.',
            zh: '仅 CNY 需要。按此汇率将商品价格换算为 ₽ 用于付款和记账。',
          ),
        ),
        _HelpField(
          tr(
            context,
            ru: 'Статус СП',
            en: 'Group buy status',
            be: 'Статус СП',
            zh: '组合购买状态',
          ),
          tr(
            context,
            ru: 'Показывает этап процесса: приём товаров, выкуп, путь, разбор, расчёт, сбор оплат, отправка.',
            en: 'Shows the stage of the process: receipt of goods, purchase, route, clearance, calculation, collection, shipment.',
            be: 'Паказвае этап працэсу: прыём тавараў, выкуп, шлях, разбор, разлік, збор аплат, адпраўка.',
            zh: '显示过程的阶段:收到货物、购买、路线、清关、计算、收集、装运。',
          ),
        ),
        _HelpField(
          tr(
            context,
            ru: 'Приём товаров',
            en: 'Reception of goods',
            be: 'Прыём тавараў',
            zh: '接收货物',
          ),
          tr(
            context,
            ru: 'Когда приём закрыт, новые товары в эту СП добавлять нельзя. Используйте после дедлайна заказов.',
            en: 'When the reception is closed, you can\'t add new items to this group buy. Use them after deline orders.',
            be: 'Калі прыём зачынены, новыя тавары ў гэтую СП дадаваць нельга. Выкарыстоўвайце пасля дэдлайну заказаў.',
            zh: '当接待处关闭时, 您不能在此组购买中添加新项目 。 请在指定命令后使用它们 。',
          ),
        ),
        _HelpNotice(
          tr(context, ru: 'Совет', en: 'Tip', be: 'Парада', zh: '提示'),
          tr(
            context,
            ru: 'Валюту лучше выбирать сразу правильно. Если уже внесли много товаров, смена логики валюты может запутать расчёты.',
            en: 'Choose the currency before adding items. Changing it later can make the calculations harder to follow.',
            be: 'Выберыце валюту перад даданнем тавараў. Калі потым змяніць яе, можна заблытацца ў разліках.',
            zh: '请在添加商品前选好币种，以免后续更改造成计算混乱。',
          ),
          Icons.lightbulb_rounded,
        ),
      ],
    );
  }
}

class _ItemsAndCustomersCard extends StatelessWidget {
  const _ItemsAndCustomersCard();

  @override
  Widget build(BuildContext context) {
    return _HelpSectionCard(
      icon: Icons.shopping_bag_rounded,
      title: tr(
        context,
        ru: 'Товары и клиенты',
        en: 'Goods and clients',
        be: 'Тавары і кліенты',
        zh: '货物和客户',
      ),
      subtitle: tr(
        context,
        ru: 'Главная вкладка для ежедневной работы организатора.',
        en: 'The organizer’s main tab for daily tasks.',
        be: 'Асноўная ўкладка для штодзённай працы арганізатара.',
        zh: '团长日常工作的主要页面。',
      ),
      children: [
        _HelpField(
          tr(context, ru: 'Клиент', en: 'Client', be: 'Кліент', zh: '客户'),
          tr(
            context,
            ru: 'Можно выбрать существующего или создать нового прямо при добавлении товара.',
            en: 'Select an existing customer or create one when adding an item.',
            be: 'Пры даданні тавару можна выбраць кліента або стварыць новага.',
            zh: '添加商品时可选择已有客户或新建客户。',
          ),
        ),
        _HelpField(
          tr(
            context,
            ru: 'Контакты клиента',
            en: 'Client contact',
            be: 'Кантакты кліента',
            zh: '客户联系',
          ),
          tr(
            context,
            ru: 'ФИО, телефон, Telegram, WhatsApp, WeChat нужны, чтобы быстро написать или позвонить клиенту.',
            en: 'FIO, phone, Telegram, WhatsApp, WeChat are needed to quickly write or call a client.',
            be: 'ПІБ, тэлефон, Telegram, WhatsApp, WeChat патрэбныя, каб хутка напісаць або патэлефанаваць кліенту.',
            zh: '需要FIO、电话、电报、WhessApp、WeChat等快速写作或致电客户。',
          ),
        ),
        _HelpField(
          tr(
            context,
            ru: 'Что купить',
            en: 'What to Buy',
            be: 'Што купіць',
            zh: '买什么',
          ),
          tr(
            context,
            ru: 'Короткое название товара, чтобы быстро понимать позицию в списке.',
            en: 'A short name for the item to quickly understand the position on the list.',
            be: 'Кароткая назва тавару, каб хутка разумець пазіцыю ў спісе.',
            zh: '用于快速了解列表位置的项目的简称 。',
          ),
        ),
        _HelpField(
          tr(
            context,
            ru: 'Количество',
            en: 'Quantity',
            be: 'Колькасць',
            zh: '终止原因 原因 终止原因',
          ),
          tr(
            context,
            ru: 'Сколько штук этого товара нужно клиенту. Влияет на сумму товара и распределение по количеству.',
            en: 'How many pieces of this product a customer needs, affects the amount of the product and the distribution by quantity.',
            be: 'Колькі штук гэтага тавару трэба кліенту. Уплывае на суму тавару і размеркаванне па колькасці.',
            zh: '顾客需要多少件这种产品,影响到产品的数量和数量分配。',
          ),
        ),
        _HelpField(
          tr(
            context,
            ru: 'Ссылка на товар',
            en: 'Product link',
            be: 'Спасылка на тавар',
            zh: '产品链接',
          ),
          tr(
            context,
            ru: 'Ссылка кликабельна — можно открыть карточку продавца для проверки.',
            en: 'The reference is clickable — you can open the vendor\'s card for checking.',
            be: 'Спасылка клікабельная - можна адкрыць картку прадаўца для праверкі.',
            zh: '参考文件可以点击——你可以打开供应商卡进行检查。',
          ),
        ),
        _HelpField(
          tr(
            context,
            ru: 'Изображения товара',
            en: 'Images of the goods',
            be: 'Выявы тавару',
            zh: '货物图象',
          ),
          tr(
            context,
            ru: 'Фото из WeChat/магазина. Помогают не потерять, какой товар заказал клиент.',
            en: 'Photo from WeChat/shop, helping to keep up with the customer\'s purchase order.',
            be: 'Фота з WeChat / крамы. Дапамагаюць не страціць, які тавар замовіў кліент.',
            zh: '照片来自WeChat/shop, 帮助与客户定购单同步。',
          ),
        ),
        _HelpField(
          tr(
            context,
            ru: 'Данные продавца / параметры',
            en: 'Vendor data / parameters',
            be: 'Дадзеныя прадаўца / параметры',
            zh: '供应商数据/参数',
          ),
          tr(
            context,
            ru: 'Размер, цвет, модель, объём, продавец, комментарии из переписки.',
            en: 'Size, color, model, volume, seller, comments from correspondence.',
            be: 'Памер, колер, мадэль, аб\'ём, прадавец, каментары з перапіскі.',
            zh: '大小、颜色、型号、体积、销售商、通信评论。',
          ),
        ),
        _HelpField(
          tr(
            context,
            ru: 'Комментарий',
            en: 'Comment',
            be: 'Каментар',
            zh: '注释',
          ),
          tr(
            context,
            ru: 'Внутренняя заметка по товару: что уточнить, что заменить, что проверить.',
            en: 'Internal note on the goods: to specify what to replace, what to check.',
            be: 'Унутраная нататка па тавару: што ўдакладніць, што замяніць, што праверыць.',
            zh: '货物内部注释: 指定要替换的、 要检查的 。',
          ),
        ),
        _HelpField(
          tr(
            context,
            ru: 'Статус товара',
            en: 'Status of goods',
            be: 'Статус тавару',
            zh: '货物状况',
          ),
          tr(
            context,
            ru: 'Отдельный статус позиции: запрошен, выкуплен, в пути, прибыл, отправлен клиенту и т.д.',
            en: 'Individual status of position: requested, purchased, en route, arrived, sent to the client, etc.',
            be: 'Асобны статус пазіцыі: запытаны, выкуплены, у шляху, прыбыў, адпраўлены кліенту і г.д.',
            zh: '个人状况:要求、购买、途中、抵达、发送客户等。',
          ),
        ),
        _HelpField(
          tr(
            context,
            ru: 'Перенести на клиента',
            en: 'Transfer to client',
            be: 'Перанесці на кліента',
            zh: '转到客户端',
          ),
          tr(
            context,
            ru: 'Если товар случайно завели не на того клиента, в редактировании можно поменять клиента.',
            en: 'If the goods were accidentally delivered to the wrong client, the editing could change the customer.',
            be: 'Калі тавар выпадкова завялі не на таго кліента, у рэдагаванні можна памяняць кліента.',
            zh: '如果货物不小心交付给错误的客户,编辑就会改变客户。',
          ),
        ),
      ],
    );
  }
}

class _PricesAndProfitCard extends StatelessWidget {
  const _PricesAndProfitCard();

  @override
  Widget build(BuildContext context) {
    return _HelpSectionCard(
      icon: Icons.payments_rounded,
      title: tr(
        context,
        ru: 'Цены, наценка и прибыль',
        en: 'Prices, margins and profits',
        be: 'Кошты, нацэнка і прыбытак',
        zh: '价格、利润率和利润',
      ),
      subtitle: tr(
        context,
        ru: 'Раздел поддерживает разные модели заработка организатора.',
        en: 'Organizers can use different ways to earn a profit.',
        be: 'Арганізатар можа выбіраць розныя спосабы заробку.',
        zh: '支持多种团长盈利方式。',
      ),
      children: [
        _HelpField(
          tr(
            context,
            ru: 'Цена выкупа за 1 шт.',
            en: 'Purchase price for 1 item',
            be: 'Цана выкупу за 1 шт.',
            zh: '1 件采购价',
          ),
          tr(
            context,
            ru: 'Сколько реально стоит одна единица товара для организатора.',
            en: 'The actual cost per item for the organizer.',
            be: 'Фактычны кошт адной адзінкі тавару для арганізатара.',
            zh: '团长实际支付的商品单价。',
          ),
        ),
        _HelpField(
          tr(
            context,
            ru: 'Цена клиента за 1 шт.',
            en: 'Customer price for 1 item',
            be: 'Цана для кліента за 1 шт.',
            zh: '1 件客户价',
          ),
          tr(
            context,
            ru: 'Сколько клиент должен заплатить за одну единицу товара.',
            en: 'How much must a customer pay for one item of goods?',
            be: 'Колькі кліент павінен заплаціць за адну адзінку тавару.',
            zh: '顾客要花多少钱买一件货?',
          ),
        ),
        _HelpField(
          tr(
            context,
            ru: 'Массовый расчёт цен',
            en: 'Mass price calculation',
            be: 'Масавы разлік цэн',
            zh: '质量价格计算',
          ),
          tr(
            context,
            ru: 'Кнопка «Рассчитать цены клиента»: можно поставить цену клиента равной выкупу, +%, или +фиксированную сумму.',
            en: 'Use “Calculate customer prices” to set the purchase price or add a % or fixed markup.',
            be: 'Кнопка «Разлічыць цэны кліента» дазваляе пакінуць цану выкупу або дадаць нацэнку ў % ці фіксаваную суму.',
            zh: '点击“计算客户价格”，可使用采购价，或按比例（%）或固定金额加价。',
          ),
        ),
        _HelpFormula(
          tr(
            context,
            ru: 'Сумма товара',
            en: 'Item total',
            be: 'Сума за тавар',
            zh: '商品总额',
          ),
          tr(
            context,
            ru: 'Цена клиента × количество. Для CNY итог переводится в ₽ по курсу СП.',
            en: 'Customer price × quantity. CNY totals are converted to ₽ at the group purchase rate.',
            be: 'Цана для кліента × колькасць. Сума ў CNY пераводзіцца ў ₽ па курсе сумеснай закупкі.',
            zh: '客户单价 × 数量。CNY 总额按团购汇率换算成 ₽。',
          ),
        ),
        _HelpFormula(
          tr(
            context,
            ru: 'Доход на товаре',
            en: 'Item profit',
            be: 'Прыбытак ад тавару',
            zh: '商品利润',
          ),
          tr(
            context,
            ru: '(Цена клиента − цена выкупа) × количество.',
            en: '(Customer price − purchase price) × quantity.',
            be: '(Цана для кліента − цана выкупу) × колькасць.',
            zh: '（客户单价 − 采购单价）× 数量。',
          ),
        ),
        _HelpScenario(
          title: tr(
            context,
            ru: 'Скрытая наценка в товаре',
            en: 'Hidden margin in the product',
            be: 'Схаваная нацэнка ў тавары',
            zh: '产品中的隐藏边距',
          ),
          text: tr(
            context,
            ru: 'Товар стоит 100 ¥, клиенту показываете 130 ¥. Разница 30 ¥ × количество будет прибылью.',
            en: 'An item costs 100 ¥ and sells for 130 ¥. Profit is 30 ¥ times quantity.',
            be: 'Тавар каштуе 100 ¥, цана для кліента — 130 ¥. Прыбытак складае 30 ¥ за кожную адзінку.',
            zh: '商品成本为 100 ¥，客户价为 130 ¥。利润为 30 ¥ 乘以数量。',
          ),
        ),
        _HelpScenario(
          title: tr(
            context,
            ru: 'Без наценки на товар',
            en: 'No price on the goods',
            be: 'Без нацэнкі на тавар',
            zh: '货物无价价',
          ),
          text: tr(
            context,
            ru: 'Цена клиента = цена выкупа. Тогда доход можно зафиксировать через доставку клиенту или отдельную комиссию, если вы её включили в цену.',
            en: 'The price of the customer is the price of the purchase. Then the income can be recorded through delivery to the client or a separate commission if you have included it in the price.',
            be: 'Кошт кліента = кошт выкупу. Тады даход можна зафіксаваць праз дастаўку кліенту або асобную камісію, калі вы яе ўключылі ў цану.',
            zh: '客户的价格是购买价格,然后收入可以通过交付给客户或另外的佣金加以记录,如果您已经将收入列入价格。',
          ),
        ),
      ],
    );
  }
}

class _DeliveryAndExpensesCard extends StatelessWidget {
  const _DeliveryAndExpensesCard();

  @override
  Widget build(BuildContext context) {
    return _HelpSectionCard(
      icon: Icons.local_shipping_rounded,
      title: tr(
        context,
        ru: 'Доставка и доп. расходы',
        en: 'Delivery and maintenance',
        be: 'Дастаўка і дадатковыя выдаткі',
        zh: '交付和维护',
      ),
      subtitle: tr(
        context,
        ru: 'Это самый важный блок после прибытия груза и разбора по клиентам.',
        en: 'Use this section once the cargo arrives and the items are sorted by customer.',
        be: 'Гэта галоўны раздзел пасля прыбыцця грузу і сартавання па кліентах.',
        zh: '到货并按客户分拣后，主要使用此部分。',
      ),
      children: [
        _HelpField(
          tr(
            context,
            ru: 'Фактический вес',
            en: 'Actual weight',
            be: 'Фактычная вага',
            zh: '实际加权数',
          ),
          tr(
            context,
            ru: 'Реальный вес товара после разбора. Нужен для честного распределения доставки по весу.',
            en: 'The real weight of the product after the examination is needed for an honest distribution by weight.',
            be: 'Рэальны вага тавару пасля разбору. Патрэбен для сумленнага размеркавання дастаўкі па вазе.',
            zh: '检验后产品的实际重量是诚实按重量分配所需的。',
          ),
        ),
        _HelpField(
          tr(
            context,
            ru: 'Доставка оплачена СП',
            en: 'Delivery paid for by group buy',
            be: 'Дастаўка аплачана СП',
            zh: '按集体购买支付交付额',
          ),
          tr(
            context,
            ru: 'Себестоимость доставки для организатора: сколько реально заплатили за этот товар или долю товара.',
            en: 'The actual shipping cost the organizer paid for this item or share.',
            be: 'Кошт дастаўкі для арганізатара — фактычная аплата за тавар або яго долю.',
            zh: '团长实际支付的商品运费或该商品分摊的运费。',
          ),
        ),
        _HelpField(
          tr(
            context,
            ru: 'Доставка клиенту',
            en: 'Delivery to client',
            be: 'Дастаўка кліенту',
            zh: '向客户交付',
          ),
          tr(
            context,
            ru: 'Сколько клиент должен оплатить за доставку. Эта сумма идёт в долг клиента.',
            en: 'How much the client has to pay for the delivery, that\'s what the client owes.',
            be: 'Колькі кліент павінен аплаціць за дастаўку. Гэтая сума ідзе ў доўг кліента.',
            zh: '客户要付多少货 客户欠的就是这些',
          ),
        ),
        _HelpFormula(
          tr(
            context,
            ru: 'Доход на доставке',
            en: 'Delivery income',
            be: 'Даход на дастаўцы',
            zh: '交付收入',
          ),
          tr(
            context,
            ru: 'Доставка клиенту − доставка оплачена СП.',
            en: 'Shipping charged to the customer − shipping paid by the organizer.',
            be: 'Дастаўка для кліента − дастаўка, аплачаная арганізатарам.',
            zh: '客户运费 − 团购方已付运费。',
          ),
        ),
        _HelpField(
          tr(
            context,
            ru: 'Массовый расчёт доставки',
            en: 'Mass delivery calculation',
            be: 'Масавы разлік дастаўкі',
            zh: '质量交付计算',
          ),
          tr(
            context,
            ru: 'Можно указать общую сумму, которую СП оплатил, и общую сумму, которую хотите выставить клиентам.',
            en: 'Enter the total paid for the group buy and the total to charge customers.',
            be: 'Увядзіце агульную суму, якую заплацілі за закупку, і суму, якую хочаце выставіць кліентам.',
            zh: '可填写团购实际支付的总额和向客户收取的总额。',
          ),
        ),
        _HelpBullet(
          tr(
            context,
            ru: 'Распределение по весу — лучший вариант, если товары перевзвешены.',
            en: 'Allocate costs by weight if the items have been reweighed.',
            be: 'Калі тавары пераважылі, лепш размеркаваць выдаткі паводле вагі.',
            zh: '商品已复称时，建议按重量分摊。',
          ),
        ),
        _HelpBullet(
          tr(
            context,
            ru: 'Поровну по клиентам — когда организатор делит доставку одинаково между участниками.',
            en: 'Split shipping equally when each customer pays the same share.',
            be: 'Пароўну паміж кліентамі, калі ўсе ўдзельнікі плацяць за дастаўку аднолькава.',
            zh: '如参与者平摊运费，请选择按客户均分。',
          ),
        ),
        _HelpBullet(
          tr(
            context,
            ru: 'Поровну по товарам — когда каждая позиция получает одинаковую долю.',
            en: 'Split equally by item to assign the same share to each line.',
            be: 'Падзяліце пароўну паміж таварамі, каб кожная пазіцыя атрымала аднолькавую долю.',
            zh: '按商品均分，每行承担相同份额。',
          ),
        ),
        _HelpBullet(
          tr(
            context,
            ru: 'По количеству штук — когда важно количество единиц товара.',
            en: 'Split by quantity when the number of units matters.',
            be: 'Паводле колькасці, калі важная колькасць адзінак тавару.',
            zh: '如需按件数分摊，请选择按数量。',
          ),
        ),
        _HelpField(
          tr(
            context,
            ru: 'Доп. расходы',
            en: 'Sub-cost',
            be: 'Дадатковыя расходы',
            zh: '亚成本',
          ),
          tr(
            context,
            ru: 'Бензин, терминал, переупаковка, доставка по городу и другие расходы сверх основной доставки.',
            en: 'Petrol, terminal, repacking, city delivery and other costs beyond major delivery.',
            be: 'Бензін, тэрмінал, пераупакоўка, дастаўка па горадзе і іншыя выдаткі звыш асноўнай дастаўкі.',
            zh: '汽油、终端、重新包装、城市交付和其他主要交付以外的费用。',
          ),
        ),
        _HelpBullet(
          tr(
            context,
            ru: 'Доп. расходы можно распределить поровну, по весу, по количеству товаров или по сумме товаров.',
            en: 'Split extra costs equally, by weight, by quantity or by item value.',
            be: 'Дадатковыя выдаткі можна падзяліць пароўну, паводле вагі, колькасці або кошту тавараў.',
            zh: '附加费可均分，也可按重量、数量或商品金额分摊。',
          ),
        ),
        _HelpNotice(
          tr(context, ru: 'Важно', en: 'Important', be: 'Важна', zh: '注意'),
          tr(
            context,
            ru: 'Доп. расходы — это долг клиентов. В текущем расчёте прибыли они считаются как возмещение расходов, а не как отдельная прибыль.',
            en: 'Customers owe the extra costs. The profit calculation treats these amounts as reimbursements.',
            be: 'Дадатковыя выдаткі павінны пакрыць кліенты. Пры разліку прыбытку гэтыя сумы ўлічваюцца як кампенсацыя выдаткаў.',
            zh: '额外费用由客户承担。计算利润时，这些款项按费用补偿处理，不计为额外利润。',
          ),
          Icons.warning_amber_rounded,
        ),
      ],
    );
  }
}

class _PaymentsCard extends StatelessWidget {
  const _PaymentsCard();

  @override
  Widget build(BuildContext context) {
    return _HelpSectionCard(
      icon: Icons.fact_check_rounded,
      title: tr(
        context,
        ru: 'Оплаты: товар, доставка, доп. расходы',
        en: 'Payment: goods, delivery, charges',
        be: 'Аплаты: тавар, дастаўка, дап. выдаткі',
        zh: '支付:货物、交货、收费',
      ),
      subtitle: tr(
        context,
        ru: 'Оплаты разделены специально, потому что клиенты часто платят частями.',
        en: 'Payments are specifically divided because customers often pay in instalments.',
        be: 'Аплаты падзеленыя спецыяльна, таму што кліенты часта плацяць часткамі.',
        zh: '由于客户往往分期付款,因此付款是专门分开的。',
      ),
      children: [
        _HelpField(
          tr(
            context,
            ru: 'Товар оплачен',
            en: 'Goods paid for',
            be: 'Тавар аплачаны',
            zh: '已付货款的货物',
          ),
          tr(
            context,
            ru: 'Отмечает оплату именно за товары клиента.',
            en: 'Marks the customer’s items as paid.',
            be: 'Пазначае аплату менавіта за тавары кліента.',
            zh: '仅标记客户的商品已付款。',
          ),
        ),
        _HelpField(
          tr(
            context,
            ru: 'Доставка оплачена',
            en: 'Delivery paid for',
            be: 'Дастаўка аплачана',
            zh: '已付交付额',
          ),
          tr(
            context,
            ru: 'Отмечает оплату доставки отдельно от товара.',
            en: 'Marks shipping as paid separately from the item.',
            be: 'Пазначае аплату дастаўкі асобна ад тавару.',
            zh: '独立标记运费付款，不影响商品付款。',
          ),
        ),
        _HelpField(
          tr(
            context,
            ru: 'Доп. расходы оплачены',
            en: 'Sub-costs paid',
            be: 'Дадатковыя расходы аплачаны',
            zh: '支付的次费用',
          ),
          tr(
            context,
            ru: 'Отмечает оплату распределённых расходов: терминал, бензин, упаковка и т.д.',
            en: 'Notes distribution costs: terminal, petrol, packaging, etc.',
            be: 'Адзначае аплату размеркаваных выдаткаў: тэрмінал, бензін, ўпакоўка і г.д.',
            zh: '批注分发费用:终端、汽油、包装等',
          ),
        ),
        _HelpField(
          tr(
            context,
            ru: 'Вкладка Клиенты',
            en: 'Customers tab',
            be: 'Укладка «Кліенты»',
            zh: '客户选项卡',
          ),
          tr(
            context,
            ru: 'Удобно отметить сразу все товары/доставку клиента как оплаченные.',
            en: 'Mark all items or shipping for a customer as paid in one step.',
            be: 'Можна адразу пазначыць усе тавары або дастаўку кліента аплачанымі.',
            zh: '可一次性将客户的全部商品或运费标为已付。',
          ),
        ),
        _HelpField(
          tr(
            context,
            ru: 'Вкладка Финансы',
            en: 'Finances tab',
            be: 'Укладка «Фінансы»',
            zh: '财务选项卡',
          ),
          tr(
            context,
            ru: 'Показывает начислено, оплачено и остаток по товарам, доставке и расходам.',
            en: 'Shows the accrual, payment and balance of goods, deliveries and expenses.',
            be: 'Паказвае налічана, аплачана і рэшту па таварах, дастаўцы і расходах.',
            zh: '显示货物、交付和支出的权责发生制、付款和余额。',
          ),
        ),
        _HelpScenario(
          title: tr(
            context,
            ru: 'Классический сценарий',
            en: 'Classic scenario',
            be: 'Класічны сцэнар',
            zh: '经典情景',
          ),
          text: tr(
            context,
            ru: 'Сначала клиент оплачивает товар. После прибытия и расчёта веса вы выставляете доставку и отмечаете вторую оплату.',
            en: 'First, the customer pays the goods, and once you arrive and calculate the weight, you post the delivery and mark the second payment.',
            be: 'Спачатку кліент аплачвае тавар. Пасля прыбыцця і разліку вагі вы выстаўляеце дастаўку і адзначаеце другую аплату.',
            zh: '首先,顾客支付货物, 一旦你到达并计算重量, 你发货并标记第二付款。',
          ),
        ),
      ],
    );
  }
}

class _TracksPhotosShippingCard extends StatelessWidget {
  const _TracksPhotosShippingCard();

  @override
  Widget build(BuildContext context) {
    return _HelpSectionCard(
      icon: Icons.inventory_2_rounded,
      title: tr(
        context,
        ru: 'Треки, фото и отправка клиентам',
        en: 'Parcels, photos, and e-mails to clients',
        be: 'Трэкі, фота і адпраўка кліентам',
        zh: '包裹、照片和发给客户的电子邮件',
      ),
      subtitle: tr(
        context,
        ru: 'Связь товара со складом и финальная выдача клиенту.',
        en: 'Linking the goods to the warehouse and final delivery to the client.',
        be: 'Сувязь тавару са складам і фінальная выдача кліенту.',
        zh: '将货物与仓库连接起来,最后交付给客户。',
      ),
      children: [
        _HelpField(
          tr(
            context,
            ru: 'Трек номер',
            en: 'Tracking number',
            be: 'Трэк нумар',
            zh: '跟踪编号',
          ),
          tr(
            context,
            ru: 'Можно указать в товаре после выкупа. Если трек есть в системе, товар связывается со складским треком.',
            en: 'If there\'s a track in the system, the product connects to the warehouse track.',
            be: 'Можна паказаць у тавары пасля выкупу. Калі трэк ёсць у сістэме, тавар звязваецца са складскім трэкам.',
            zh: '如果系统有轨迹 产品就会连接到仓库轨迹',
          ),
        ),
        _HelpField(
          tr(
            context,
            ru: 'Фото товара',
            en: 'Photo of the product',
            be: 'Фота тавару',
            zh: '产品照片',
          ),
          tr(
            context,
            ru: 'Фото, добавленные организатором, хранятся в карточке товара.',
            en: 'Photos added by the organizer are stored in the item details.',
            be: 'Фота арганізатара захоўваюцца ў картцы тавару.',
            zh: '团长上传的照片保存在商品详情中。',
          ),
        ),
        _HelpField(
          tr(
            context,
            ru: 'Фотоотчёты склада',
            en: 'Photo reports of the warehouse',
            be: 'Фотаздымкі склада',
            zh: '仓库照片报告',
          ),
          tr(
            context,
            ru: 'Если товар связан с треком, можно ориентироваться на фотоотчёты склада по этому треку.',
            en: 'If the product is connected to the track, you can direct it to the warehouse\'s photo reports on this track.',
            be: 'Калі тавар звязаны з трэкам, можна арыентавацца на фотазвіты складу па гэтым трэку.',
            zh: '如果产品与铁轨连接,您可以将它传送到该铁轨上的仓库照片报告上。',
          ),
        ),
        _HelpField(
          tr(
            context,
            ru: 'Отправка клиенту',
            en: 'Sending to client',
            be: 'Адпраўка кліенту',
            zh: '发送到客户端',
          ),
          tr(
            context,
            ru: 'В карточке клиента можно указать ТК, трек отправления, стоимость и комментарий.',
            en: 'The client card may include TC, dispatch track, value and comment.',
            be: 'У картцы кліента можна паказаць ТК, трэк адпраўлення, кошт і каментар.',
            zh: '客户卡可包括TC、发送跟踪、价值和评论。',
          ),
        ),
        _HelpField(
          tr(
            context,
            ru: 'Статус отправки',
            en: 'Status of dispatch',
            be: 'Статус адпраўкі',
            zh: '发出情况',
          ),
          tr(
            context,
            ru: 'Черновик, готово к отправке, отправлено, доставлено или отменено.',
            en: 'Draft, ready to ship, shipped, delivered or cancelled.',
            be: 'Чарнавік, гатова да адпраўкі, адпраўлена, дастаўлена або скасавана.',
            zh: '草稿、待发货、已发货、已送达或已取消。',
          ),
        ),
      ],
    );
  }
}

class _StatusesCard extends StatelessWidget {
  const _StatusesCard();

  @override
  Widget build(BuildContext context) {
    return _HelpSectionCard(
      icon: Icons.flag_rounded,
      title: tr(
        context,
        ru: 'Статусы',
        en: 'Status',
        be: 'Статусы',
        zh: '状况现状状况状况',
      ),
      subtitle: tr(
        context,
        ru: 'Статусы не меняют деньги сами по себе, но помогают контролировать процесс.',
        en: 'Statuses help track progress. They do not change amounts automatically.',
        be: 'Статусы дапамагаюць сачыць за працэсам і самі па сабе не змяняюць сумы.',
        zh: '状态便于跟进进度，不会自动更改金额。',
      ),
      children: [
        _HelpSmallTitle(
          tr(
            context,
            ru: 'Статусы СП',
            en: 'Group purchase statuses',
            be: 'Статусы сумеснай закупкі',
            zh: '团购状态',
          ),
        ),
        _HelpStatusWrap(
          statuses: SpV2PurchaseStatusInfo.all.map(
            (status) =>
                spStatusText(context, status.code, fallback: status.label),
          ),
        ),
        const SizedBox(height: 10),
        _HelpSmallTitle(
          tr(
            context,
            ru: 'Статусы товара',
            en: 'Item statuses',
            be: 'Статусы тавару',
            zh: '商品状态',
          ),
        ),
        _HelpStatusWrap(
          statuses: SpV2ItemStatusInfo.all.map(
            (status) =>
                spStatusText(context, status.code, fallback: status.label),
          ),
        ),
        const SizedBox(height: 10),
        _HelpSmallTitle(
          tr(
            context,
            ru: 'Статусы отправки клиенту',
            en: 'Customer shipment statuses',
            be: 'Статусы адпраўкі кліенту',
            zh: '客户发货状态',
          ),
        ),
        _HelpStatusWrap(
          statuses: SpV2ShipmentStatusInfo.all.map(
            (status) =>
                spStatusText(context, status.code, fallback: status.label),
          ),
        ),
        const SizedBox(height: 10),
        _HelpNotice(
          tr(
            context,
            ru: 'Рекомендация',
            en: 'Recommendation',
            be: 'Рэкамендацыя',
            zh: '建议',
          ),
          tr(
            context,
            ru: 'Меняйте статусы сразу после действия: выкупили — «Выкуплен», груз едет — «В пути», разобрали — «Разобран». Так меньше путаницы с клиентами.',
            en: 'Update the status after each step. Choose “Purchased” after purchase, “In transit” when shipping and “Sorted” after sorting to keep customers informed.',
            be: 'Змяняйце статус пасля кожнага дзеяння. Пасля выкупу выберыце «Выкуплены», у дарозе — «У дарозе», пасля сартавання — «Разабраны». Так кліентам будзе прасцей сачыць за замовай.',
            zh: '每一步完成后请及时更新状态。采购后选“已采购”，运输时选“运输中”，分拣后选“已分拣”，方便客户了解进度。',
          ),
          Icons.task_alt_rounded,
        ),
      ],
    );
  }
}

class _ScenariosCard extends StatelessWidget {
  const _ScenariosCard();

  @override
  Widget build(BuildContext context) {
    return _HelpSectionCard(
      icon: Icons.account_tree_rounded,
      title: tr(
        context,
        ru: 'Частые варианты работы',
        en: 'Frequent work options',
        be: 'Частыя варыянты працы',
        zh: '频繁工作选项',
      ),
      subtitle: tr(
        context,
        ru: 'Раздел специально сделан гибким под разные схемы организаторов.',
        en: 'The section is specially made flexible under the different schemes of the organizers.',
        be: 'Раздзел спецыяльна зроблены гнуткім пад розныя схемы арганізатараў.',
        zh: '根据组织者的不同计划,这一节特别灵活。',
      ),
      children: [
        _HelpScenario(
          title: tr(
            context,
            ru: 'Один товар для разных клиентов',
            en: 'One product for different customers',
            be: 'Адзін тавар для розных кліентаў',
            zh: '针对不同客户的一种产品',
          ),
          text: tr(
            context,
            ru: 'Создайте отдельную позицию под каждого клиента. Так у каждого будет своя оплата, размер, цвет, количество, фото и доставка.',
            en: 'Create a separate position for each customer, so everyone will have their own payment, size, color, quantity, photo and delivery.',
            be: 'Стварыце асобную пазіцыю пад кожнага кліента. Так у кожнага будзе свая аплата, памер, колер, колькасць, фота і дастаўка.',
            zh: '为每个客户另设一个职位,让每个人都有自己的付款、规模、颜色、数量、照片和交货。',
          ),
        ),
        _HelpScenario(
          title: tr(
            context,
            ru: 'Один товар, но разные размеры',
            en: 'One item, but different size',
            be: 'Адзін тавар, але розныя памеры',
            zh: '一个项目, 但大小不同',
          ),
          text: tr(
            context,
            ru: 'В названии или параметрах укажите размер/цвет, а товар всё равно заводите отдельной строкой.',
            en: 'Enter the size and color in the name or options. Use a separate line for each item.',
            be: 'Укажыце памер і колер у назве або параметрах. Дадайце кожны тавар асобным радком.',
            zh: '在名称或规格中注明尺寸和颜色，每件商品单独录入一行。',
          ),
        ),
        _HelpScenario(
          title: tr(
            context,
            ru: 'Трек пока неизвестен',
            en: 'Track not yet known',
            be: 'Трэк пакуль невядомы',
            zh: '音轨未知',
          ),
          text: tr(
            context,
            ru: 'Оставьте поле трека пустым. Его можно добавить позже в редактировании товара.',
            en: 'Leave the track field empty. You can add it later in the editing of the product.',
            be: 'Пакіньце поле трэка пустым. Яго можна дадаць пазней у рэдагаванні тавару.',
            zh: '留空音轨字段。 您可以稍后在产品编辑中添加它 。',
          ),
        ),
        _HelpScenario(
          title: tr(
            context,
            ru: 'Не перевзвешиваете товары',
            en: 'Don\'t weigh goods',
            be: 'Не перазважваеце тавары',
            zh: '不要打重货',
          ),
          text: tr(
            context,
            ru: 'Используйте массовый расчёт доставки поровну по клиентам, товарам или количеству штук.',
            en: 'Use mass delivery calculations equally for customers, goods, or numbers of units.',
            be: 'Выкарыстоўвайце масавы разлік дастаўкі параўна па кліентах, таварах або колькасці штук.',
            zh: '对客户、货物或单位数量等量使用大规模交付计算法。',
          ),
        ),
        _HelpScenario(
          title: tr(
            context,
            ru: 'Перевзвешиваете после МСК',
            en: 'Weigh after the ICN',
            be: 'Пераузважваеце пасля МСК',
            zh: '紧跟国际竞争网络',
          ),
          text: tr(
            context,
            ru: 'Заполните фактический вес товаров и распределяйте доставку по весу — это самый понятный вариант для клиента.',
            en: 'Enter actual item weights and allocate shipping by weight. This is the clearest method for customers.',
            be: 'Увядзіце фактычную вагу тавараў і размеркуйце дастаўку паводле вагі. Гэта найбольш зразумелы варыянт для кліента.',
            zh: '填写商品实际重量并按重量分摊运费，便于客户理解。',
          ),
        ),
        _HelpScenario(
          title: tr(
            context,
            ru: 'Клиент оплатил всё сразу',
            en: 'The client paid for it all at once',
            be: 'Кліент аплаціў усё адразу',
            zh: '客户一次付清了全部',
          ),
          text: tr(
            context,
            ru: 'Отметьте товар, доставку и доп. расходы как оплаченные. Остаток по клиенту станет 0 ₽.',
            en: 'Mark items, shipping and extra costs as paid. The customer balance will be 0 ₽.',
            be: 'Пазначце тавар, дастаўку і дадатковыя выдаткі аплачанымі. Астатак кліента будзе 0 ₽.',
            zh: '将商品、运费和附加费标为已付。客户余额将变为 0 ₽。',
          ),
        ),
        _HelpScenario(
          title: tr(
            context,
            ru: 'Товар не выкупился',
            en: 'The goods have not been bought',
            be: 'Тавар не выкупіўся',
            zh: '货物尚未购买',
          ),
          text: tr(
            context,
            ru: 'Поставьте статус «Не выкуплен» или «Отменён». При необходимости уберите цену клиента/итог, чтобы не было долга.',
            en: 'Set the status "Negotiated" or "Cancelled." If necessary, remove the client\'s price/outcome so that there is no debt.',
            be: 'Пастаўце статус «Не выкуплены» або «Скасаваны». Пры неабходнасці прыбярыце цану кліента/вынік, каб не было доўгу.',
            zh: '设置状态为“ 谈判” 或“ 取消 ” 。 如有必要, 取消客户的价格/ 结果, 这样就不会有债务 。',
          ),
        ),
      ],
    );
  }
}

class _FinalChecklistCard extends StatelessWidget {
  const _FinalChecklistCard();

  @override
  Widget build(BuildContext context) {
    return _HelpSectionCard(
      icon: Icons.checklist_rounded,
      title: tr(
        context,
        ru: 'Чеклист перед завершением СП',
        en: 'Checklist before completing group buy',
        be: 'Чэкліст перад завяршэннем СП',
        zh: '完成组购买前的核对列表',
      ),
      subtitle: tr(
        context,
        ru: 'Проверьте это, чтобы не потерять деньги и не запутать клиентов.',
        en: 'Check it out so you don\'t lose money or confuse clients.',
        be: 'Праверце гэта, каб не страціць грошы і не заблытаць кліентаў.',
        zh: '检查一下 这样你就不会输钱 或混淆客户。',
      ),
      children: [
        _HelpBullet(
          tr(
            context,
            ru: 'У всех товаров указан клиент и понятное название.',
            en: 'All goods have a customer and an understandable name.',
            be: 'Ва ўсіх тавараў паказаны кліент і зразумелая назва.',
            zh: '所有货物都有客户和可以理解的名称。',
          ),
        ),
        _HelpBullet(
          tr(
            context,
            ru: 'Заполнены цена выкупа и цена клиента.',
            en: 'Both purchase and customer prices are set.',
            be: 'Цана выкупу і цана для кліента запоўнены.',
            zh: '已填写采购价和客户价。',
          ),
        ),
        _HelpBullet(
          tr(
            context,
            ru: 'Выкупленные товары отмечены как «Выкуплен».',
            en: 'Purchased items are marked “Purchased”.',
            be: 'Выкупленыя тавары пазначаны як «Выкуплены».',
            zh: '已购买的商品标为“已采购”。',
          ),
        ),
        _HelpBullet(
          tr(
            context,
            ru: 'Треки привязаны там, где они известны.',
            en: 'The parcels are tied where they\'re known.',
            be: 'Трэкі прывязаны там, дзе яны вядомыя.',
            zh: '包裹被绑在已知的地方',
          ),
        ),
        _HelpBullet(
          tr(
            context,
            ru: 'Фактический вес заполнен, если доставка делится по весу.',
            en: 'The actual weight is filled if the delivery is divided by weight.',
            be: 'Фактычная вага запоўнены, калі дастаўка дзеліцца па вазе.',
            zh: '如果交付货物除以重量,则填充实际重量。',
          ),
        ),
        _HelpBullet(
          tr(
            context,
            ru: 'Доставка СП и доставка клиенту заполнены или рассчитаны массово.',
            en: 'The delivery of the group buy and delivery to the client has been completed or calculated on a massive scale.',
            be: 'Дастаўка СП і дастаўка кліенту запоўненыя або разлічаны масава.',
            zh: '集体购买和交付给客户的交付已经完成或大规模计算。',
          ),
        ),
        _HelpBullet(
          tr(
            context,
            ru: 'Общие доп. расходы внесены и распределены понятным способом.',
            en: 'Shared extra costs have been entered and allocated clearly.',
            be: 'Агульныя дадатковыя выдаткі ўнесены і зразумела размеркаваны.',
            zh: '公共附加费已录入并按明确规则分摊。',
          ),
        ),
        _HelpBullet(
          tr(
            context,
            ru: 'По каждому клиенту видно: товары, доставка, доп. расходы, оплачено и остаток.',
            en: 'For each customer, the goods, delivery, maintenance, expenses, and balance are shown.',
            be: 'Па кожным кліенту відаць: тавары, дастаўка, дадатковыя выдаткі, аплачана і астатак.',
            zh: '每个客户的货品、交货、保养、支出和余额均列出。',
          ),
        ),
        _HelpBullet(
          tr(
            context,
            ru: 'Для отправленных клиентов указаны ТК и трек отправления.',
            en: 'The carrier and tracking number are listed for customers whose orders have shipped.',
            be: 'Для адпраўленых заказаў пазначаны перавозчык і трэк-нумар.',
            zh: '已发货客户的物流公司和运单号已填写。',
          ),
        ),
      ],
    );
  }
}

class _HelpSectionCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final List<Widget> children;

  const _HelpSectionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: SpFinanceUi.cardDecoration(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: context.brandPrimary.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Icon(icon, color: context.brandInk, size: 21),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: SpFinanceUi.sectionTitleStyle(
                        context,
                      ).copyWith(fontSize: 17),
                    ),
                    const SizedBox(height: 4),
                    Text(subtitle, style: SpFinanceUi.labelStyle(context)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ..._withSpacing(children),
        ],
      ),
    );
  }

  List<Widget> _withSpacing(List<Widget> widgets) {
    final result = <Widget>[];
    for (var index = 0; index < widgets.length; index += 1) {
      if (index > 0) result.add(const SizedBox(height: 8));
      result.add(widgets[index]);
    }
    return result;
  }
}

class _HelpStep extends StatelessWidget {
  final int number;
  final String title;
  final String text;

  const _HelpStep(this.number, this.title, this.text);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: SpFinanceUi.softDecoration(context),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: context.brandPrimary,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Center(
              child: Text(
                '$number',
                style: const TextStyle(
                  color: Colors.white,
                  fontFamily: 'Gilroy',
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: SpFinanceUi.sectionTitleStyle(
                    context,
                  ).copyWith(fontSize: 15),
                ),
                const SizedBox(height: 3),
                Text(text, style: SpFinanceUi.labelStyle(context)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HelpField extends StatelessWidget {
  final String name;
  final String description;

  const _HelpField(this.name, this.description);

  @override
  Widget build(BuildContext context) {
    return _HelpInlineCard(
      icon: Icons.label_important_rounded,
      title: name,
      text: description,
    );
  }
}

class _HelpBullet extends StatelessWidget {
  final String text;

  const _HelpBullet(this.text);

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Icon(Icons.circle, size: 7, color: context.brandInk),
        ),
        const SizedBox(width: 9),
        Expanded(child: Text(text, style: SpFinanceUi.labelStyle(context))),
      ],
    );
  }
}

class _HelpFormula extends StatelessWidget {
  final String title;
  final String text;

  const _HelpFormula(this.title, this.text);

  @override
  Widget build(BuildContext context) {
    return _HelpInlineCard(
      icon: Icons.functions_rounded,
      title: title,
      text: text,
      accent: const Color(0xFF2563EB),
    );
  }
}

class _HelpScenario extends StatelessWidget {
  final String title;
  final String text;

  const _HelpScenario({required this.title, required this.text});

  @override
  Widget build(BuildContext context) {
    return _HelpInlineCard(
      icon: Icons.play_circle_rounded,
      title: title,
      text: text,
      accent: const Color(0xFF16A34A),
    );
  }
}

class _HelpNotice extends StatelessWidget {
  final String title;
  final String text;
  final IconData icon;

  const _HelpNotice(this.title, this.text, this.icon);

  @override
  Widget build(BuildContext context) {
    return _HelpInlineCard(
      icon: icon,
      title: title,
      text: text,
      accent: const Color(0xFFF97316),
    );
  }
}

class _HelpInlineCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String text;
  final Color? accent;

  const _HelpInlineCard({
    required this.icon,
    required this.title,
    required this.text,
    this.accent,
  });

  @override
  Widget build(BuildContext context) {
    final color = accent ?? context.brandPrimary;
    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.065),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.10)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: context.appSurface(Colors.white).withValues(alpha: 0.86),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(icon, color: color, size: 17),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: context.appInk,
                    fontFamily: 'Gilroy',
                    fontSize: 13.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 3),
                Text(text, style: SpFinanceUi.labelStyle(context)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HelpSmallTitle extends StatelessWidget {
  final String text;

  const _HelpSmallTitle(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: SpFinanceUi.sectionTitleStyle(context).copyWith(fontSize: 15),
    );
  }
}

class _HelpStatusWrap extends StatelessWidget {
  final Iterable<String> statuses;

  const _HelpStatusWrap({required this.statuses});

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: statuses
          .map(
            (status) => Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: context.brandPrimary.withValues(alpha: 0.075),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: context.brandPrimary.withValues(alpha: 0.11),
                ),
              ),
              child: Text(
                status,
                style: TextStyle(
                  color: context.brandInk,
                  fontFamily: 'Gilroy',
                  fontSize: 12,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          )
          .toList(growable: false),
    );
  }
}
