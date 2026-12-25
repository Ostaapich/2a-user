import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/ui/cargo_design.dart';
import '../../../core/utils/locale_text.dart';
import '../data/invoice_payment_gift.dart';

const giftAssetRoot = 'assets/images/payment_gifts/';

String invoiceGiftQuantity(BuildContext context, InvoiceGiftOption option) =>
    NumberFormat(
      '0.###',
      Localizations.localeOf(context).languageCode,
    ).format(option.value);

String invoiceGiftTitle(
  BuildContext context,
  InvoiceGiftOption option, {
  bool compact = false,
}) {
  final locale = Localizations.localeOf(context).languageCode;
  final qty = invoiceGiftQuantity(context, option);
  final rate = NumberFormat('0.00', locale).format(option.value);
  return switch (option.kind) {
    InvoiceGiftKind.discount => tr(
      context,
      ru: '−$rate USD за кг',
      be: '−$rate USD за кг',
      en: '-$rate USD/kg',
      zh: '每公斤减 $rate 美元',
    ),
    InvoiceGiftKind.bonusKg => tr(
      context,
      ru: compact
          ? '+$qty кг'
          : option.value % 10 == 1 && option.value % 100 != 11
          ? '+$qty бонусный кг'
          : '+$qty бонусных кг',
      en: compact ? '+$qty kg' : '+$qty bonus kg',
      be: compact
          ? '+$qty кг'
          : option.value % 10 == 1 && option.value % 100 != 11
          ? '+$qty бонусны кг'
          : '+$qty бонусных кг',
      zh: compact ? '+$qty 公斤' : '奖励 $qty 公斤',
    ),
    InvoiceGiftKind.insurance => tr(
      context,
      ru: compact
          ? 'Бесплатная\nстраховка'
          : 'Бесплатная страховка до $qty\u00a0¥',
      en: compact ? 'Free\ninsurance' : 'Free insurance up to $qty ¥',
      be: compact ? 'Бясплатная\nстрахоўка' : 'Бясплатная страхоўка да $qty ¥',
      zh: compact ? '免费货物保险' : '免费货物保险（最高 $qty 元）',
    ),
  };
}

class InvoiceGiftNotice extends StatelessWidget {
  const InvoiceGiftNotice({super.key, required this.gift});

  final InvoicePaymentGift gift;

  @override
  Widget build(BuildContext context) {
    final prize = gift.prize;
    if (prize == null || !(gift.hasResult || gift.applied)) {
      return const SizedBox.shrink();
    }
    final design = CargoDesign(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final color = dark ? const Color(0xffdbefe3) : const Color(0xff1c5849);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: dark ? const Color(0xff30473c) : const Color(0xffe8f5ee),
        borderRadius: BorderRadius.circular(19),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        child: Row(
          spacing: 9,
          children: [
            Icon(
              gift.applied ? Icons.check_rounded : Icons.card_giftcard,
              size: 19,
              color: color,
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    invoiceGiftTitle(context, prize),
                    style: design.text(14, FontWeight.w800, color: color),
                  ),
                  Text(
                    gift.applied
                        ? switch (prize.kind) {
                            InvoiceGiftKind.discount => tr(
                              context,
                              ru: 'Скидка применена',
                              zh: '折扣已生效',
                            ),
                            InvoiceGiftKind.bonusKg => tr(
                              context,
                              ru: 'Бонусы начислены',
                              zh: '奖励已到账',
                            ),
                            InvoiceGiftKind.insurance => tr(
                              context,
                              ru: 'Страховка действует',
                              zh: '保险已生效',
                            ),
                          }
                        : tr(
                            context,
                            ru: 'После подтверждения оплаты',
                            zh: '付款确认后生效',
                          ),
                    style: design.text(12, FontWeight.w500, color: color),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class InvoiceGiftWheel extends StatelessWidget {
  const InvoiceGiftWheel({
    super.key,
    required this.options,
    required this.angle,
    this.landingAngle,
  });

  final List<InvoiceGiftOption> options;
  final Animation<double> angle;
  final double? landingAngle;

  static const _sectors = [
    Color(0xff4a653f),
    Color(0xff8e3757),
    Color(0xff594480),
    Color(0xff285e73),
    Color(0xffa57537),
    Color(0xff255762),
  ];

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: options
          .map((option) => invoiceGiftTitle(context, option))
          .join(', '),
      image: true,
      excludeSemantics: true,
      child: MediaQuery.withNoTextScaling(
        child: AspectRatio(
          aspectRatio: 358 / 355,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(31),
            child: FittedBox(
              child: SizedBox(
                width: 358,
                height: 355,
                child: Stack(
                  children: [
                    const Positioned.fill(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Color(0xff252446), Color(0xff161e36)],
                          ),
                        ),
                      ),
                    ),
                    const Positioned.fill(
                      child: CustomPaint(painter: _GiftWheelBackdrop()),
                    ),
                    Positioned(
                      left: 8.5,
                      top: 20,
                      width: 341,
                      height: 341,
                      child: Image.asset('${giftAssetRoot}wheel_rim.png'),
                    ),
                    Positioned.fill(
                      child: CustomPaint(
                        painter: _GiftWheelRivets(
                          angle,
                          landingAngle,
                          options.length,
                        ),
                      ),
                    ),
                    Positioned(
                      left: 38.5,
                      top: 42,
                      width: 281,
                      height: 281,
                      child: AnimatedBuilder(
                        animation: angle,
                        child: Stack(
                          children: [
                            Positioned.fill(
                              child: CustomPaint(
                                painter: _GiftSectors([
                                  for (var i = 0; i < options.length; i++)
                                    _sectors[i % _sectors.length],
                                ]),
                              ),
                            ),
                            for (var i = 0; i < options.length; i++)
                              _sectorLabel(context, options[i], i),
                          ],
                        ),
                        builder: (context, child) =>
                            Transform.rotate(angle: angle.value, child: child),
                      ),
                    ),
                    Positioned(
                      left: 131,
                      top: 138.6,
                      width: 96,
                      height: 96,
                      child: Image.asset('${giftAssetRoot}wheel_medallion.png'),
                    ),
                    Positioned(
                      left: 146,
                      top: 149.6,
                      width: 66,
                      height: 66,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: const Color(0xff342744),
                          border: Border.all(
                            color: const Color(0xffdbad7f),
                            width: 2,
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      left: 162.3,
                      top: 166.6,
                      width: 33.4,
                      height: 33.4,
                      child: Image.asset('${giftAssetRoot}wheel_gift.png'),
                    ),
                    Positioned(
                      left: 170,
                      top: 24,
                      width: 18.5,
                      height: 19.5,
                      child: AnimatedBuilder(
                        animation: angle,
                        child: Image.asset('${giftAssetRoot}wheel_pointer.png'),
                        builder: (context, child) {
                          // The tip flicks as each sector divider passes under it.
                          final phase =
                              (angle.value * options.length / (2 * math.pi) +
                                  .5) %
                              1;
                          final kick = (1 - phase / .40).clamp(0.0, 1.0);
                          return Transform.rotate(
                            angle: -.36 * kick * kick,
                            alignment: Alignment.topCenter,
                            child: child,
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _sectorLabel(
    BuildContext context,
    InvoiceGiftOption option,
    int index,
  ) {
    final a = -math.pi / 2 + 2 * math.pi * index / options.length;
    final narrow = options.length > 6;
    final width = narrow ? 56.0 : 82.0;
    return Positioned(
      left: 140.5 + math.cos(a) * 98 - width / 2,
      top: 140.5 + math.sin(a) * 98 - 25,
      height: 50,
      width: width,
      child: AnimatedBuilder(
        animation: angle,
        builder: (context, child) =>
            Transform.rotate(angle: -angle.value, child: child),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 3,
          children: [
            Icon(
              switch (option.kind) {
                InvoiceGiftKind.discount => Icons.sell_outlined,
                InvoiceGiftKind.bonusKg => Icons.card_giftcard,
                InvoiceGiftKind.insurance => Icons.verified_user_outlined,
              },
              color: const Color(0xfff6d7ad),
              size: narrow ? 13 : 16,
            ),
            Text(
              invoiceGiftTitle(context, option, compact: true),
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'Gilroy',
                color: Colors.white,
                height: 1.1,
                fontSize: narrow ? 10 : 13.7,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GiftSectors extends CustomPainter {
  const _GiftSectors(this.colors);
  final List<Color> colors;

  @override
  void paint(Canvas canvas, Size size) {
    if (colors.isEmpty) return;
    final sweep = 2 * math.pi / colors.length;
    final arc = Offset.zero & size;
    final paint = Paint();
    for (var i = 0; i < colors.length; i++) {
      paint.color = colors[i];
      canvas.drawArc(
        arc,
        -math.pi / 2 - sweep / 2 + sweep * i,
        sweep + 0.001,
        true,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_GiftSectors oldDelegate) =>
      oldDelegate.colors.length != colors.length;
}

class _GiftWheelBackdrop extends CustomPainter {
  const _GiftWheelBackdrop();

  @override
  void paint(Canvas canvas, Size size) {
    const center = Offset(179, 182.5);
    final paint = Paint()..color = const Color(0x1affcb95);
    canvas.drawCircle(center, 169, paint);
    paint
      ..color = const Color(0xffedb984)
      ..strokeWidth = 0.9;
    for (final star in const [
      Offset(21, 266),
      Offset(24, 56),
      Offset(335, 58),
      Offset(338, 284),
      Offset(305, 24),
    ]) {
      canvas.drawLine(star.translate(-3, 0), star.translate(3, 0), paint);
      canvas.drawLine(star.translate(0, -3), star.translate(0, 3), paint);
    }
  }

  @override
  bool shouldRepaint(_GiftWheelBackdrop oldDelegate) => false;
}

class _GiftWheelRivets extends CustomPainter {
  _GiftWheelRivets(this.angle, this.landingAngle, this.count)
    : super(repaint: angle);

  final Animation<double> angle;
  final double? landingAngle;
  final int count;

  @override
  void paint(Canvas canvas, Size size) {
    const center = Offset(179, 182.5);
    final paint = Paint();
    final remaining = (landingAngle ?? double.infinity) - angle.value;
    final sweep = 2 * math.pi / math.max(1, count);
    final glow = (1 - remaining / (sweep * .45)).clamp(0.0, 1.0);
    if (glow > 0) {
      final arc = Rect.fromCircle(center: center, radius: 145);
      final start = -math.pi / 2 - sweep / 2 - remaining;
      paint
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7
        ..color = Color.lerp(
          const Color(0x00fff0bf),
          const Color(0xfffff0bf),
          glow,
        )!;
      canvas.drawArc(arc, start, sweep, false, paint);
      paint.style = PaintingStyle.fill;
    }
    for (var index = 0; index < 18; index++) {
      final position = index * math.pi / 9;
      final point = center + Offset.fromDirection(position, 147);
      final wave = (1 + math.cos(3 * (position - angle.value))) / 2;
      final light = angle.value == 0 ? 0.0 : math.max(glow, wave * wave);
      final base = index.isEven
          ? const Color(0xffffdfaa)
          : const Color(0xffad774d);
      paint.color = Color.lerp(base, const Color(0xfffff6d2), light)!;
      canvas.drawCircle(point, 1.7 + 1.4 * light, paint);
    }
  }

  @override
  bool shouldRepaint(_GiftWheelRivets oldDelegate) =>
      oldDelegate.angle != angle ||
      oldDelegate.count != count ||
      oldDelegate.landingAngle != landingAngle;
}
