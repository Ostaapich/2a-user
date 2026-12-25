import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/ui/app_skeleton.dart';
import '../../../core/utils/locale_text.dart';
import '../../tariffs/data/tariffs_provider.dart';
import 'auth_pixso.dart';

class AuthPublicTariffs extends ConsumerWidget {
  const AuthPublicTariffs({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tariffs = ref.watch(publicDefaultTariffsProvider);
    final palette = AuthPalette.of(context);
    final actionRadius = BorderRadius.circular(palette.bubble ? 17 : 8);
    final rows = _tariffsInDisplayOrder(
      tariffs.value ?? const <UserDeliveryTariff>[],
    );
    final preview = rows.where((t) => _kgMinimum(t) != null).take(3).toList();
    final hint = tariffs.hasError
        ? tr(
            context,
            ru: 'Тарифы загрузятся после подключения к интернету.',
            zh: '联网后将加载运价。',
          )
        : rows.isEmpty && !tariffs.isLoading
        ? tr(context, ru: 'Доступных тарифов пока нет.', zh: '暂无可用运价。')
        : tr(
            context,
            ru: 'Ставка зависит от категории, веса или плотности груза.',
            zh: '费率取决于品类、重量或货物密度。',
          );

    return AuthCard(
      padding: EdgeInsets.zero,
      borderOnForeground: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            child: Row(
              spacing: 8,
              children: [
                Expanded(
                  child: Text(
                    tr(context, ru: 'Тарифы доставки', zh: '配送运价'),
                    style: authText(context, 16, 21),
                  ),
                ),
                if (rows.isNotEmpty)
                  Semantics(
                    button: true,
                    child: InkWell(
                      borderRadius: actionRadius,
                      onTap: () => showAuthSheet<void>(
                        context,
                        (_) => _TariffSheet(rows),
                      ),
                      child: Ink(
                        decoration: BoxDecoration(
                          color: palette.bubble
                              ? palette.subdued
                              : palette.inset,
                          borderRadius: actionRadius,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(8),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            spacing: 4,
                            children: [
                              Text(
                                tr(context, ru: 'Все тарифы', zh: '全部运价'),
                                style: authText(context, 13, 17),
                              ),
                              const AuthGlyph('next', size: 15),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (palette.bubble)
            Divider(
              height: 8,
              thickness: 1,
              indent: 12,
              endIndent: 12,
              color: palette.border,
            )
          else
            CustomPaint(
              key: const ValueKey('auth-tariff-perforation'),
              size: const Size(double.infinity, 8),
              painter: _TariffPerforation(palette.border, palette.background),
            ),
          if (tariffs.isLoading && rows.isEmpty)
            Padding(
              padding: const EdgeInsets.all(10),
              child: AppSkeleton(
                label: tr(context, ru: 'Загружаем тарифы…', zh: '正在加载运价…'),
                kind: SkeletonKind.tiles,
                count: 1,
                height: 52,
                framed: false,
              ),
            )
          else if (preview.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: IntrinsicHeight(
                child: Row(
                  children: [
                    for (var i = 0; i < preview.length; i++) ...[
                      if (i > 0)
                        Center(
                          child: Container(
                            color: palette.border,
                            width: 1,
                            height: 28,
                          ),
                        ),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(5, 4, 5, 8),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            spacing: 2,
                            children: [
                              Text(
                                _name(context, preview[i]),
                                style: authText(
                                  context,
                                  12,
                                  16,
                                  weight: FontWeight.w700,
                                  color: palette.muted,
                                ),
                              ),
                              Text(
                                _pricePerKg(context, _kgMinimum(preview[i])!),
                                style: authText(context, 14, 18),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 11),
            child: Text(
              hint,
              style: authText(
                context,
                12,
                16,
                color: palette.muted,
                weight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<UserDeliveryTariff> _tariffsInDisplayOrder(
    List<UserDeliveryTariff> rows,
  ) {
    final selected = <UserDeliveryTariff>[];
    for (final names in const [
      ['сборный груз', '拼箱'],
      ['одежда', '服装'],
      ['обувь', '鞋'],
      ['спец.тариф', 'спецтариф', 'моно-товар', 'монотовар'],
      ['зарядные станции', 'батареи'],
      ['квадроциклы', 'мотоциклы'],
      ['авиа', '空运'],
    ]) {
      for (final tariff in rows) {
        final title = '${tariff.name} ${tariff.nameZh ?? ''}'.toLowerCase();
        if (!selected.contains(tariff) && names.any(title.contains)) {
          selected.add(tariff);
          break;
        }
      }
    }
    return [...selected, ...rows.where((tariff) => !selected.contains(tariff))];
  }
}

String _name(BuildContext context, UserDeliveryTariff tariff) =>
    isZh(context) && tariff.nameZh?.trim().isNotEmpty == true
    ? tariff.nameZh!
    : tariff.name;

double? _kgMinimum(UserDeliveryTariff tariff) {
  if (tariff.isDensityBased) return tariff.minimumDensityPricePerKg;
  final weights = tariff.weightTiers
      .map((tier) => tier.pricePerKg)
      .where((price) => price > 0);
  if (weights.isNotEmpty) return weights.reduce((a, b) => a < b ? a : b);
  return tariff.baseCost > 0 ? tariff.baseCost : null;
}

String _pricePerKg(BuildContext context, double kg) {
  final format = NumberFormat('0.00', AppCopy.languageOf(context));
  return tr(
    context,
    ru: 'от\u202f${format.format(kg)}\u202f\$/кг',
    en: 'from \$${format.format(kg)}/kg',
    be: 'ад ${format.format(kg)} \$/кг',
    zh: '${format.format(kg)}\$/kg 起',
  );
}

class _TariffSheet extends StatelessWidget {
  const _TariffSheet(this.tariffs);
  final List<UserDeliveryTariff> tariffs;

  @override
  Widget build(BuildContext context) {
    final palette = AuthPalette.of(context);
    return AuthSheet(
      title: tr(context, ru: 'Тарифы доставки', zh: '配送运价'),
      icon: 'delivery',
      bodyMaxHeight: 350,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          Text(
            tr(
              context,
              ru: 'Итоговая ставка зависит от товара, веса и плотности груза.',
              zh: '最终费率取决于商品、重量和货物密度。',
            ),
            style: authText(
              context,
              13,
              18,
              color: palette.muted,
              weight: FontWeight.w600,
            ),
          ),
          AuthCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (var i = 0; i < tariffs.length; i++) ...[
                  if (i > 0)
                    Divider(height: 1, thickness: 1, color: palette.border),
                  ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 55),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 9,
                      ),
                      child: Row(
                        key: ValueKey('auth-public-tariff-${tariffs[i].id}'),
                        spacing: 12,
                        children: [
                          Expanded(
                            child: Text(
                              _name(context, tariffs[i]),
                              style: authText(context, 15, 19),
                            ),
                          ),
                          if (_kgMinimum(tariffs[i]) case final double price)
                            SizedBox(
                              width: 110,
                              child: Text(
                                _pricePerKg(context, price),
                                textAlign: TextAlign.right,
                                style: authText(context, 15, 19),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
      footer: AuthButton(
        tr(context, ru: 'Закрыть', zh: '关闭'),
        kind: AuthButtonKind.outline,
        onPressed: () => Navigator.pop(context),
      ),
    );
  }
}

class _TariffPerforation extends CustomPainter {
  const _TariffPerforation(this.border, this.background);
  final Color border;
  final Color background;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = border;
    for (var x = 12.0; x < size.width - 12; x += 7) {
      canvas.drawLine(
        Offset(x, 4),
        Offset((x + 4).clamp(x, size.width - 12), 4),
        paint..strokeWidth = 1,
      );
    }
    paint.color = background;
    canvas.drawCircle(const Offset(0, 4), 4, paint);
    canvas.drawCircle(Offset(size.width, 4), 4, paint);
  }

  @override
  bool shouldRepaint(_TariffPerforation oldDelegate) =>
      oldDelegate.border != border || oldDelegate.background != background;
}

class AuthCapabilities extends StatelessWidget {
  const AuthCapabilities({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = AuthPalette.of(context);
    Widget benefit(String icon, String label) {
      final content = Padding(
        padding: EdgeInsets.symmetric(
          horizontal: palette.bubble ? 8 : 10,
          vertical: palette.bubble ? 4 : 6,
        ),
        child: Row(
          spacing: palette.bubble ? 5 : 7,
          children: [
            AuthBadge(
              icon,
              size: 25,
              iconSize: 17,
              radius: 7,
              fill: palette.bubble ? palette.subdued : palette.inset,
              color: palette.ink,
            ),
            Expanded(
              child: Text(
                label,
                style: authText(context, 13, 17, weight: FontWeight.w700),
              ),
            ),
          ],
        ),
      );
      if (!palette.bubble) return content;
      return DecoratedBox(
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: BorderRadius.circular(17),
          border: Border.all(color: palette.border),
        ),
        child: content,
      );
    }

    Widget pair(Widget left, Widget right) => Row(
      spacing: palette.bubble ? 8 : 0,
      children: [
        Expanded(child: left),
        if (!palette.bubble)
          Container(width: 1, height: 22, color: palette.border),
        Expanded(child: right),
      ],
    );
    final benefits = Column(
      spacing: palette.bubble ? 5 : 0,
      children: [
        pair(
          benefit(
            'photo',
            tr(context, ru: 'Бесплатный фотоотчёт', zh: '免费照片报告'),
          ),
          benefit(
            'translate',
            tr(context, ru: 'Удобный переводчик', zh: '便捷翻译'),
          ),
        ),
        if (!palette.bubble)
          Divider(height: 1, thickness: 1, color: palette.border),
        pair(
          benefit('users', tr(context, ru: 'Совместные закупки', zh: '联合采购')),
          benefit(
            'wallet',
            tr(context, ru: 'Помощь с пополнением', zh: '充值协助'),
          ),
        ),
        if (!palette.bubble)
          Divider(height: 1, thickness: 1, color: palette.border),
        benefit(
          'gift',
          tr(
            context,
            ru: 'Реферальная и партнёрская программы',
            zh: '推荐与合作伙伴计划',
          ),
        ),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 6,
      children: [
        Text(
          tr(context, ru: 'Возможности приложения', zh: '应用功能'),
          style: authText(context, 17, 22),
        ),
        if (palette.bubble)
          benefits
        else
          AuthCard(padding: EdgeInsets.zero, child: benefits),
      ],
    );
  }
}
