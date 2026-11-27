import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../../core/ui/agent_palette.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/ui/cargo_design.dart';
import '../../../core/ui/app_toast.dart';
import '../../../core/utils/clipboard_helper.dart';
import '../../../core/utils/locale_text.dart';
import '../../profile/data/profile_provider.dart';
import '../../training/presentation/training_target.dart';
import '../data/current_cny_rate_provider.dart';
import 'warehouse_address_checker.dart';
import 'warehouse_address_copy_banner.dart';

class CargoHomeIdentity extends StatelessWidget {
  const CargoHomeIdentity({
    super.key,
    required this.name,
    required this.bonus,
    required this.onProfile,
    required this.onBonus,
    this.keepBonusOnOneLine = false,
  });

  final String name;
  final String bonus;
  final VoidCallback onProfile;
  final VoidCallback onBonus;
  final bool keepBonusOnOneLine;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    const bonusWidth = 132.0;
    const gap = 10.0;
    final caption = tr(context, ru: 'Доставка из Китая', zh: '中国发货');
    final captionStyle = design.text(
      15,
      FontWeight.w600,
      color: design.secondary,
      lineHeight: 19,
    );
    final nameStyle = design.text(36, FontWeight.w900, lineHeight: 45);
    final oneLineBonus =
        keepBonusOnOneLine && MediaQuery.textScalerOf(context).scale(21) <= 21;
    final bonusAmount = Text(
      bonus,
      maxLines: oneLineBonus ? 1 : null,
      style: design.text(21, FontWeight.w900, lineHeight: 26),
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 12, 0, 8),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final nameWidth = (constraints.maxWidth - gap - bonusWidth).clamp(
            0.0,
            double.infinity,
          );
          final namePainter = _measureText(context, name, nameStyle, nameWidth);
          final stacked = namePainter.minIntrinsicWidth > nameWidth;
          final singleLine = namePainter.computeLineMetrics().length == 1;
          namePainter.dispose();

          final profile = Semantics(
            button: true,
            label: tr(context, ru: 'Открыть профиль', zh: '打开个人资料'),
            child: InkWell(
              onTap: onProfile,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(caption, style: captionStyle),
                  Text(
                    name,
                    style: singleLine
                        ? nameStyle
                        : nameStyle.copyWith(height: 1),
                  ),
                ],
              ),
            ),
          );
          final bonusCard = SizedBox(
            width: bonusWidth,
            child: Material(
              color: design.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(color: design.border),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onBonus,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 60),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    child: Row(
                      children: [
                        CargoIcon('bonus', width: 15, color: design.ink),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                tr(context, ru: 'Бонусные кг', zh: '奖励公斤'),
                                style: design.text(
                                  11.5,
                                  FontWeight.w700,
                                  color: design.secondary,
                                  lineHeight: 14,
                                ),
                              ),
                              const SizedBox(height: 2),
                              if (oneLineBonus)
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerLeft,
                                  child: bonusAmount,
                                )
                              else
                                bonusAmount,
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );

          if (stacked) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                profile,
                const SizedBox(height: gap),
                Align(alignment: Alignment.centerRight, child: bonusCard),
              ],
            );
          }

          final captionPainter = _measureText(
            context,
            caption,
            captionStyle,
            nameWidth,
          );
          final captionHeight = captionPainter.height;
          captionPainter.dispose();
          return Row(
            crossAxisAlignment: singleLine
                ? CrossAxisAlignment.start
                : CrossAxisAlignment.center,
            children: [
              Expanded(child: profile),
              const SizedBox(width: gap),
              Padding(
                padding: EdgeInsets.only(top: singleLine ? 0 : captionHeight),
                child: bonusCard,
              ),
            ],
          );
        },
      ),
    );
  }

  TextPainter _measureText(
    BuildContext context,
    String value,
    TextStyle style,
    double width,
  ) => TextPainter(
    text: TextSpan(text: value, style: style),
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
    locale: Localizations.maybeLocaleOf(context),
  )..layout(maxWidth: width);
}

class CargoHomeSectionError extends StatelessWidget {
  const CargoHomeSectionError({
    super.key,
    required this.message,
    required this.onRetry,
    this.retryLabel,
  });

  final String message;
  final VoidCallback onRetry;
  final String? retryLabel;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return Container(
      constraints: const BoxConstraints(minHeight: 58),
      padding: const EdgeInsets.only(left: 14, right: 6),
      decoration: design.box(color: design.inset, radius: 12),
      child: Row(
        children: [
          Icon(Icons.sync_problem_rounded, size: 19, color: design.ink),
          const SizedBox(width: 10),
          Expanded(
            child: Text(message, style: design.text(14, FontWeight.w500)),
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 132),
            child: TextButton(
              onPressed: onRetry,
              style: TextButton.styleFrom(foregroundColor: design.ink),
              child: Text(
                retryLabel ?? tr(context, ru: 'Повторить', zh: '重试'),
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

typedef CargoStage = ({
  String title,
  String icon,
  int? count,
  VoidCallback onTap,
});

const _assemblyFaceInset = EdgeInsets.only(top: 12, right: 24);
const _assemblyMarkerCenter = Offset(20, 19);
const _assemblyMarkerSize = 9.0;

class CargoHomeStages extends StatelessWidget {
  const CargoHomeStages({
    super.key,
    required this.title,
    required this.stages,
    this.container = false,
  });

  final String title;
  final List<CargoStage> stages;
  final bool container;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(title, style: design.text(21, FontWeight.w800, lineHeight: 26)),
        const SizedBox(height: 5),
        LayoutBuilder(
          builder: (context, constraints) => Stack(
            children: [
              if (container)
                Positioned.fill(
                  child: switch (design.palette) {
                    final palette? => CargoIcon(
                      'container',
                      fit: BoxFit.fill,
                      colorMapper: _ContainerColors(palette),
                    ),
                    _ when design.dark => CustomPaint(
                      painter: _ContainerPainter(design),
                    ),
                    _ => const CargoIcon('container', fit: BoxFit.fill),
                  },
                ),
              if (container && stages.length > 1)
                Positioned(
                  left: _assemblyMarkerCenter.dx,
                  top: _assemblyMarkerCenter.dy - 0.5,
                  width:
                      (constraints.maxWidth - _assemblyFaceInset.right) *
                      (stages.length - 1) /
                      stages.length,
                  height: 1,
                  child: ColoredBox(color: design.border),
                ),
              Padding(
                padding: container ? _assemblyFaceInset : EdgeInsets.zero,
                child: DecoratedBox(
                  decoration: container
                      ? const BoxDecoration()
                      : design.box(color: design.muted, radius: 13),
                  child: IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var i = 0; i < stages.length; i++) ...[
                          if (!container && i > 0)
                            VerticalDivider(
                              width: 1,
                              thickness: 1,
                              color: design.border,
                              indent: 11,
                              endIndent: 11,
                            ),
                          Expanded(
                            child: _StageTile(
                              stage: stages[i],
                              container: container,
                              separatorBefore: container && i > 0,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _StageTile extends StatelessWidget {
  const _StageTile({
    required this.stage,
    required this.container,
    required this.separatorBefore,
  });
  final CargoStage stage;
  final bool container;
  final bool separatorBefore;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final count = stage.count;
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: count == null ? null : stage.onTap,
        child: Stack(
          children: [
            if (separatorBefore)
              Positioned(
                left: 0,
                top: 19,
                bottom: 11,
                width: 1,
                child: ColoredBox(color: design.border),
              ),
            if (container)
              Positioned(
                left: _assemblyMarkerCenter.dx - _assemblyMarkerSize / 2,
                top:
                    _assemblyMarkerCenter.dy -
                    _assemblyFaceInset.top -
                    _assemblyMarkerSize / 2,
                width: _assemblyMarkerSize,
                height: _assemblyMarkerSize,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: count == null ? design.border : design.strongAccent,
                    border: Border.all(color: design.border, width: 1.5),
                  ),
                ),
              ),
            Padding(
              padding: EdgeInsets.fromLTRB(
                container ? 11 : 14,
                container ? 15 : 10,
                container ? 6 : 11,
                5,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CargoIcon(stage.icon, width: 15, color: design.ink),
                      SizedBox(width: container ? 4 : 8),
                      Flexible(
                        child: Text(
                          stage.title,
                          style: design.text(
                            container ? 12.5 : 13.5,
                            FontWeight.w700,
                            color: design.secondary,
                            lineHeight: container ? 16 : 17,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const Spacer(),
                  Row(
                    children: [
                      Expanded(
                        child: count == null
                            ? Align(
                                alignment: Alignment.centerLeft,
                                child: Container(
                                  width: 35,
                                  height: 12,
                                  margin: const EdgeInsets.symmetric(
                                    vertical: 9,
                                  ),
                                  decoration: BoxDecoration(
                                    color: design.border,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                ),
                              )
                            : Text(
                                NumberFormat.decimalPattern().format(count),
                                style: design.text(
                                  24,
                                  FontWeight.w900,
                                  lineHeight: 30,
                                ),
                              ),
                      ),
                      if (count != null)
                        CargoIcon('chevron', width: 6, color: design.ink),
                    ],
                  ),
                ],
              ),
            ),
            SizedBox(height: container ? 71 : 66),
          ],
        ),
      ),
    );
  }
}

class _ContainerColors extends ColorMapper {
  const _ContainerColors(this.palette);

  final AgentPalette palette;

  @override
  Color substitute(
    String? id,
    String elementName,
    String attributeName,
    Color color,
  ) => switch (id) {
    'Верхняя плоскость' || 'Штанги и ручки двери' => palette.assemblyTop,
    'Торцевая дверь' => palette.assemblyEnd,
    'Лицевая панель' => palette.muted,
    _ => switch (color.toARGB32()) {
      0xFFCEC9BB => palette.border,
      0xFFF5F2EB => palette.assemblyTop,
      0xFFE7E4DA => palette.muted,
      _ => color,
    },
  };

  @override
  bool operator ==(Object other) =>
      other is _ContainerColors && other.palette == palette;

  @override
  int get hashCode => palette.hashCode;
}

class _ContainerPainter extends CustomPainter {
  const _ContainerPainter(this.design);
  final CargoDesign design;

  @override
  void paint(Canvas canvas, Size size) {
    final face = size.width - _assemblyFaceInset.right;
    final bottom = size.height;
    final paint = Paint();
    void polygon(List<Offset> points, Color color) {
      final path = Path()..addPolygon(points, true);
      canvas.drawPath(path, paint..color = color);
    }

    polygon([
      Offset(0, 11),
      Offset(22, 0),
      Offset(size.width, 0),
      Offset(size.width, bottom - 12),
      Offset(face, bottom),
      Offset(0, bottom),
    ], design.border);
    canvas.drawRect(
      Rect.fromLTRB(1, 12, face - 1, bottom - 1),
      paint..color = design.muted,
    );
    polygon([
      const Offset(4, 10),
      const Offset(23, 1),
      Offset(size.width - 4, 1),
      Offset(face, 10),
    ], design.inset);
    for (var x = 33.0; x < face - 10; x += 27) {
      canvas.drawLine(
        Offset(x, 8),
        Offset(x + 9, 4),
        paint..color = design.muted,
      );
    }
    for (final x in [face + 8, face + 16]) {
      canvas.drawLine(
        Offset(x, 14),
        Offset(x, bottom - 11),
        paint..color = design.inset,
      );
      canvas.drawLine(
        Offset(x - 1, bottom - 36),
        Offset(x + 3, bottom - 39),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_ContainerPainter oldDelegate) =>
      oldDelegate.design.muted != design.muted;
}

class CargoHomeAction extends StatelessWidget {
  const CargoHomeAction({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onTap,
    this.fill,
    this.iconFill,
    this.plainIcon = false,
    this.height = 56,
  });

  final String title;
  final String subtitle;
  final String icon;
  final VoidCallback onTap;
  final Color? fill;
  final Color? iconFill;
  final bool plainIcon;
  final double height;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final radius = BorderRadius.circular(plainIcon ? 12 : 13);
    return Material(
      color: fill ?? design.surface,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: design.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: height - 12),
            child: Row(
              children: [
                Container(
                  width: plainIcon ? 26 : 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: plainIcon
                        ? Colors.transparent
                        : iconFill ?? design.surface,
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Center(
                    child: CargoIcon(
                      icon,
                      width: 19,
                      color: iconFill == null ? design.ink : design.onAccent,
                    ),
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: design.text(
                          15.5,
                          FontWeight.w800,
                          lineHeight: 19,
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        subtitle,
                        style: design.text(
                          12.5,
                          FontWeight.w600,
                          color: design.secondary,
                          lineHeight: 16,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: CargoIcon('chevron', width: 6, color: design.ink),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class CargoWarehouseLabel extends StatelessWidget {
  const CargoWarehouseLabel({
    super.key,
    required this.agent,
    required this.clientCode,
    required this.highlightCopy,
  });

  final AgentInfo agent;
  final String clientCode;
  final bool highlightCopy;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final address = (agent.warehouseAddress ?? '')
        .replaceFirst(RegExp(r'\s*\(不要隐藏代码\s*[^)]*\)\s*$'), '')
        .trim();
    final phone = agent.warehousePhone?.trim() ?? '';
    final marking = '(不要隐藏代码 $clientCode)';
    final completeAddress = '$address$marking';

    return Container(
      decoration: design.box(),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (context, constraints) => Row(
              children: [
                const SizedBox(width: 13),
                Container(
                  width: 32,
                  height: 34,
                  decoration: BoxDecoration(
                    color: design.muted,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Center(
                    child: CargoIcon(
                      'warehouseLabel',
                      width: 18,
                      color: design.ink,
                    ),
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      tr(context, ru: 'Адрес склада в Китае', zh: '中国仓库地址'),
                      style: design.text(18, FontWeight.w900),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  width: ((constraints.maxWidth + 2) / 3).clamp(94.0, 136.0),
                  constraints: const BoxConstraints(minHeight: 66),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: design.accent,
                    borderRadius: const BorderRadius.only(
                      bottomLeft: Radius.circular(14),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tr(context, ru: 'Код клиента', zh: '客户代码'),
                        style: design.text(
                          12,
                          FontWeight.w700,
                          color: design.onAccent,
                        ),
                      ),
                      Text(
                        clientCode,
                        style: design.text(
                          22,
                          FontWeight.w900,
                          color: design.onAccent,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          CargoPerforation(background: design.background, height: 21),
          Padding(
            padding: const EdgeInsets.fromLTRB(13, 0, 13, 9),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (address.isNotEmpty) ...[
                  Container(
                    constraints: const BoxConstraints(minHeight: 52),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 13,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: design.inset,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text.rich(
                      TextSpan(
                        text: address,
                        children: [
                          TextSpan(
                            text: marking,
                            style: design.text(
                              13,
                              FontWeight.w500,
                              color: design.secondary,
                            ),
                          ),
                        ],
                      ),
                      style: design.text(14.5, FontWeight.w500),
                    ),
                  ),
                  const SizedBox(height: 9),
                  _addressActions(context, design, completeAddress, phone),
                ],
                if (phone.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Divider(height: 1, color: design.border),
                  Row(
                    children: [
                      const SizedBox(width: 5),
                      CargoIcon('warehousePhone', width: 15, color: design.ink),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              tr(context, ru: 'Телефон склада', zh: '仓库电话'),
                              style: design.text(
                                11.5,
                                FontWeight.w700,
                                color: design.secondary,
                              ),
                            ),
                            Text(
                              phone,
                              style: design.text(14, FontWeight.w800),
                            ),
                          ],
                        ),
                      ),
                      TrainingTarget(
                        id: 'warehouse.copy-phone',
                        child: TextButton(
                          style: TextButton.styleFrom(
                            foregroundColor: design.ink,
                            minimumSize: const Size(0, 44),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            textStyle: design.text(
                              13.5,
                              FontWeight.w800,
                              lineHeight: 17,
                            ),
                          ),
                          onPressed: () => _copy(context, phone),
                          child: Text(tr(context, ru: 'Скопировать', zh: '复制')),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _addressActions(
    BuildContext context,
    CargoDesign design,
    String address,
    String phone,
  ) {
    const gap = 8.0;
    const iconWidth = 14.0;
    const iconGap = 6.0;
    final copyLabel = tr(context, ru: 'Скопировать адрес', zh: '复制地址');
    final checkLabel = tr(context, ru: 'Проверить адрес', zh: '核对地址');
    final labelStyle = design.text(13.5, FontWeight.w800);
    final copyStyle =
        (highlightCopy
                ? design.filled(height: 44)
                : design.outline(fill: design.muted, radius: 10))
            .copyWith(
              textStyle: WidgetStatePropertyAll(labelStyle),
              padding: WidgetStatePropertyAll(
                EdgeInsets.symmetric(
                  horizontal: highlightCopy ? 9 : 7,
                  vertical: highlightCopy ? 8 : 6,
                ),
              ),
            );
    final checkStyle = design
        .outline(radius: 10)
        .copyWith(
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: 13, vertical: 6),
          ),
        );

    double labelWidth(String label) {
      final painter = TextPainter(
        text: TextSpan(text: label, style: labelStyle),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
        locale: Localizations.maybeLocaleOf(context),
      )..layout();
      final width = painter.width.ceilToDouble();
      painter.dispose();
      return width;
    }

    final copyButton = TrainingTarget(
      id: 'warehouse.copy-address',
      child: OutlinedButton(
        style: copyStyle,
        onPressed: () => _copy(context, address, address: true),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CargoIcon(
              'copy',
              width: iconWidth,
              color: highlightCopy ? design.onAccent : design.ink,
            ),
            const SizedBox(width: iconGap),
            Flexible(child: Text(copyLabel, textAlign: TextAlign.center)),
          ],
        ),
      ),
    );
    final checkButton = TrainingTarget(
      id: 'warehouse.check',
      child: OutlinedButton(
        style: checkStyle,
        onPressed: () => showWarehouseAddressChecker(
          context,
          expected: WarehouseAddressCheckData(
            clientCode: clientCode,
            address: address,
            phone: phone,
          ),
        ),
        child: Text(checkLabel, textAlign: TextAlign.center),
      ),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final copyMin =
            labelWidth(copyLabel) +
            iconWidth +
            iconGap +
            (copyStyle.padding?.resolve({})?.horizontal ?? 0);
        final checkMin =
            labelWidth(checkLabel) +
            (checkStyle.padding?.resolve({})?.horizontal ?? 0);
        final totalWidth = constraints.maxWidth - gap;
        if (totalWidth < copyMin + checkMin) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              copyButton,
              const SizedBox(height: gap),
              checkButton,
            ],
          );
        }

        final checkWidth = (totalWidth * 10 / 27).clamp(
          checkMin,
          totalWidth - copyMin,
        );
        return Row(
          children: [
            Expanded(child: copyButton),
            const SizedBox(width: gap),
            SizedBox(width: checkWidth, child: checkButton),
          ],
        );
      },
    );
  }

  Future<void> _copy(
    BuildContext context,
    String value, {
    bool address = false,
  }) async {
    final copied = await AppClipboard.copyText(value);
    if (!context.mounted) return;
    if (!copied) {
      AppToast.showCargo(
        context,
        tr(context, ru: 'Не удалось скопировать', zh: '复制失败'),
        message: tr(context, ru: 'Попробуйте ещё раз.', zh: '请重试。'),
        isError: true,
      );
    } else if (address) {
      await showWarehouseAddressCopyBanner(context);
    } else {
      AppToast.showCargo(
        context,
        tr(context, ru: 'Телефон склада скопирован', zh: '已复制仓库电话'),
      );
    }
  }
}

class CargoHomeRates extends StatelessWidget {
  const CargoHomeRates({
    super.key,
    required this.rate,
    required this.onRetry,
    required this.onTariffs,
    this.onSelfBuyout,
  });
  final AsyncValue<CurrentCnyRate?> rate;
  final VoidCallback onRetry;
  final VoidCallback onTariffs;
  final VoidCallback? onSelfBuyout;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final data = rate.value;
    return Container(
      decoration: design.box(radius: 17),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ColoredBox(
            color: design.strongAccent,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(15, 11, 15, 6),
              child: Text(
                tr(context, ru: 'Курсы валют', zh: '汇率'),
                style: design.text(
                  18,
                  FontWeight.w800,
                  color: design.onAccent,
                  lineHeight: 22,
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(13, 7, 13, 0),
            child: Column(
              children: [
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: _quote(context, 'CNY', '¥', data?.rubPerCny),
                      ),
                      VerticalDivider(width: 1, color: design.border),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(left: 17),
                          child: _quote(context, 'USD', '\$', data?.rubPerUsd),
                        ),
                      ),
                    ],
                  ),
                ),
                if (rate.hasError)
                  TextButton(
                    onPressed: onRetry,
                    child: Text(
                      tr(
                        context,
                        ru: 'Повторить загрузку курсов',
                        zh: '重新加载汇率',
                      ),
                    ),
                  ),
                const SizedBox(height: 9),
                Divider(height: 1, color: design.border),
                IntrinsicHeight(
                  child: Row(
                    children: [
                      if (onSelfBuyout != null) ...[
                        Expanded(
                          child: _service(
                            context,
                            'selfBuyout',
                            tr(context, ru: 'Самовыкуп', zh: '自助采购'),
                            tr(
                              context,
                              ru: 'Помощь с Alipay и WeChat',
                              zh: '协助使用 Alipay 和微信',
                            ),
                            onSelfBuyout!,
                          ),
                        ),
                        VerticalDivider(
                          width: 1,
                          indent: 10,
                          endIndent: 10,
                          color: design.border,
                        ),
                        const SizedBox(width: 12),
                      ],
                      Expanded(
                        child: _service(
                          context,
                          'tariffs',
                          tr(context, ru: 'Тарифы', zh: '运费'),
                          tr(context, ru: 'Цены и калькулятор', zh: '价格与运费计算器'),
                          onTariffs,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _quote(
    BuildContext context,
    String currency,
    String symbol,
    double? value,
  ) {
    final design = CargoDesign(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final number = value == null
        ? null
        : NumberFormat.decimalPatternDigits(
            locale: locale,
            decimalDigits: 2,
          ).format(value);
    final date = rate.value?.date;
    final label = date == null || number == null
        ? null
        : DateFormat.yMd(locale).format(date);
    return Tooltip(
      message:
          label ??
          tr(
            context,
            ru: rate.isLoading ? 'Обновляем курс' : 'Курс недоступен',
            zh: rate.isLoading ? '正在更新汇率' : '汇率不可用',
          ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$currency / RUB',
            style: design.text(11.5, FontWeight.w700, color: design.secondary),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              number == null ? '—' : '1 $symbol = $number ₽',
              style: design.text(23, FontWeight.w900),
            ),
          ),
        ],
      ),
    );
  }

  Widget _service(
    BuildContext context,
    String icon,
    String title,
    String subtitle,
    VoidCallback onTap,
  ) {
    final design = CargoDesign(context);
    return InkWell(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 68),
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CargoIcon(icon, width: 15, color: design.ink),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    title,
                    style: design.text(14.5, FontWeight.w800, lineHeight: 18),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(right: 5),
                  child: CargoIcon('chevron', width: 6, color: design.ink),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              style: design.text(
                11.5,
                FontWeight.w600,
                color: design.secondary,
                lineHeight: 14,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class CargoHomeUpdate {
  const CargoHomeUpdate({
    required this.icon,
    required this.title,
    required this.detail,
    required this.date,
    required this.buildTrigger,
  });
  final String icon;
  final String title;
  final String detail;
  final DateTime date;
  final Widget Function(Widget Function(VoidCallback) buildRow) buildTrigger;
}

class CargoHomeUpdates extends StatelessWidget {
  const CargoHomeUpdates({super.key, required this.updates});

  final List<CargoHomeUpdate> updates;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          tr(context, ru: 'Последние обновления', zh: '最新动态'),
          style: design.text(19, FontWeight.w800, lineHeight: 24),
        ),
        const SizedBox(height: 11),
        Stack(
          children: [
            if (updates.length > 1)
              Positioned(
                top: 25,
                bottom: 25,
                left: 15,
                width: 1,
                child: ColoredBox(color: design.border),
              ),
            Column(
              children: [
                for (final (index, update) in updates.indexed) ...[
                  if (index > 0)
                    Divider(indent: 44, color: design.border, height: 1),
                  update.buildTrigger(
                    (onTap) => InkWell(
                      onTap: onTap,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 53),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Row(
                            children: [
                              Container(
                                width: 30,
                                height: 30,
                                decoration: design.box(
                                  color: design.muted,
                                  radius: 9,
                                ),
                                child: Center(
                                  child: CargoIcon(
                                    update.icon,
                                    width: 15,
                                    color: design.ink,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      update.title,
                                      style: design.text(
                                        14.5,
                                        FontWeight.w800,
                                        lineHeight: 18,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            update.detail,
                                            style: design.text(
                                              12.5,
                                              FontWeight.w600,
                                              color: design.secondary,
                                              lineHeight: 16,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          DateFormat(
                                            'd MMM, HH:mm',
                                            locale,
                                          ).format(update.date.toLocal()),
                                          style: design.text(
                                            11.5,
                                            FontWeight.w600,
                                            color: design.secondary,
                                            lineHeight: 14,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.only(
                                  left: 16,
                                  right: 5,
                                ),
                                child: CargoIcon(
                                  'chevron',
                                  width: 6,
                                  color: design.ink,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ],
    );
  }
}
