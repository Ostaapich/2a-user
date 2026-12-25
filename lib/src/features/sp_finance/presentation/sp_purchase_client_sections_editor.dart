import 'package:twoalogisticcabineuser/src/core/utils/locale_text.dart';
import 'package:flutter/material.dart';

import '../../../core/ui/app_colors.dart';
import '../data/sp_v2_models.dart';
import 'sp_finance_ui.dart';

class SpPurchaseClientSectionsEditor extends StatelessWidget {
  final SpV2ClientCardSections value;
  final ValueChanged<SpV2ClientCardSections> onChanged;

  const SpPurchaseClientSectionsEditor({
    super.key,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: SpFinanceUi.cardDecoration(context),
      padding: const EdgeInsets.fromLTRB(14, 16, 14, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              tr(
                context,
                ru: 'Разделы в карточке клиента',
                en: 'Divisions in the client card',
                be: 'Раздзелы ў картцы кліента',
                zh: '客户卡的分数',
              ),
              style: TextStyle(
                color: context.appInk,
                fontFamily: 'Gilroy',
                fontSize: 17,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              tr(
                context,
                ru: 'Выберите, какие рабочие блоки показывать внутри этой СП.',
                en: 'Select which work units to show inside this group buy.',
                be: 'Выберыце, якія працоўныя блокі паказваць унутры гэтай СП.',
                zh: '选择要在此组购买中显示的工作单位 。',
              ),
              style: TextStyle(
                color: context.appSecondaryInk,
                fontFamily: 'Gilroy',
                fontSize: 12.5,
                height: 1.25,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(height: 8),
          _SectionSwitch(
            key: const Key('sp-client-section-tariff'),
            title: tr(
              context,
              ru: 'Тариф',
              en: 'Shipping rate',
              be: 'Тарыф',
              zh: '航运费率',
            ),
            subtitle: tr(
              context,
              ru: 'Курс и параметры расчёта для клиента',
              en: 'Exchange rate and calculation parameters for client',
              be: 'Курс і параметры разліку для кліента',
              zh: '客户的汇率和计算参数',
            ),
            icon: Icons.calculate_rounded,
            value: value.showTariff,
            onChanged: (enabled) =>
                onChanged(value.copyWith(showTariff: enabled)),
          ),
          _SectionSwitch(
            key: const Key('sp-client-section-custom-price'),
            title: tr(
              context,
              ru: 'Своя цена для клиента',
              en: 'The client\'s price',
              be: 'Свой кошт для кліента',
              zh: '客户价格',
            ),
            subtitle: tr(
              context,
              ru: 'Цена товара, назначенная организатором',
              en: 'Price of goods designated by the organizer',
              be: 'Кошт тавару, прызначаная арганізатарам',
              zh: '组织者指定的货物价格',
            ),
            icon: Icons.sell_rounded,
            value: value.showCustomPrice,
            onChanged: (enabled) =>
                onChanged(value.copyWith(showCustomPrice: enabled)),
          ),
          _SectionSwitch(
            key: const Key('sp-client-section-finance'),
            title: tr(
              context,
              ru: 'Финансы',
              en: 'Finance',
              be: 'Фінансы',
              zh: '财务 财务',
            ),
            subtitle: tr(
              context,
              ru: 'Суммы, долги и отметки оплат клиента',
              en: 'Amounts, debts and charges',
              be: 'Сумы, даўгі і адзнакі аплат кліента',
              zh: '金额、债务和费用',
            ),
            icon: Icons.payments_rounded,
            value: value.showFinance,
            onChanged: (enabled) =>
                onChanged(value.copyWith(showFinance: enabled)),
          ),
          _SectionSwitch(
            key: const Key('sp-client-section-delivery'),
            title: tr(
              context,
              ru: 'Доставка до клиента',
              en: 'Delivery to client',
              be: 'Дастаўка к кліенту',
              zh: '向客户交付',
            ),
            subtitle: tr(
              context,
              ru: 'Отправка, трек и стоимость доставки от вас',
              en: 'Send, track and delivery cost from you',
              be: 'Адпраўка, трэк і кошт дастаўкі ад вас',
              zh: '发送、跟踪和交付费用',
            ),
            icon: Icons.local_shipping_rounded,
            value: value.showDelivery,
            onChanged: (enabled) =>
                onChanged(value.copyWith(showDelivery: enabled)),
          ),
        ],
      ),
    );
  }
}

class _SectionSwitch extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _SectionSwitch({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      toggled: value,
      label: '$title. $subtitle',
      child: Material(
        type: MaterialType.transparency,
        child: SwitchListTile.adaptive(
          contentPadding: const EdgeInsets.symmetric(horizontal: 2),
          secondary: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: context.brandPrimary.withValues(alpha: 0.09),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: context.brandInk, size: 20),
          ),
          title: Text(
            title,
            style: TextStyle(
              color: context.appInk,
              fontFamily: 'Gilroy',
              fontSize: 14,
              fontWeight: FontWeight.w900,
            ),
          ),
          subtitle: Text(
            subtitle,
            style: TextStyle(
              color: context.appSecondaryInk,
              fontFamily: 'Gilroy',
              fontSize: 12,
              height: 1.2,
              fontWeight: FontWeight.w600,
            ),
          ),
          value: value,
          activeTrackColor: context.brandPrimary.withValues(alpha: 0.55),
          activeThumbColor: context.brandPrimary,
          onChanged: onChanged,
        ),
      ),
    );
  }
}
