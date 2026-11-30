import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/ui/cargo_design.dart';
import '../../../core/ui/app_layout.dart';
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
    required this.onProfile,
  });

  final String name;
  final VoidCallback onProfile;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return Semantics(
      button: true,
      label: tr(context, ru: 'Открыть профиль', zh: '打开个人资料'),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onProfile,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 58),
            child: Padding(
              padding: const EdgeInsets.only(top: 8, bottom: 7),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: [
                  Text(
                    tr(context, ru: 'Доставка из Китая', zh: '中国发货'),
                    style: design.text(
                      11.5,
                      FontWeight.w600,
                      color: design.secondary,
                      lineHeight: 14,
                    ),
                  ),
                  Text(
                    name,
                    style: design.text(22, FontWeight.w800, lineHeight: 27),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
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

class CargoHomeStages extends StatelessWidget {
  const CargoHomeStages({
    super.key,
    required this.title,
    required this.stages,
    this.assembly = false,
  });

  final String title;
  final List<CargoStage> stages;
  final bool assembly;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: assembly ? 6 : 5,
      children: [
        Text(title, style: design.text(19, FontWeight.w800, lineHeight: 24)),
        LayoutBuilder(
          builder: (context, constraints) {
            final compact = constraints.maxWidth <= (assembly ? 340 : 320);
            return Container(
              decoration: design.box(
                color: assembly ? design.inset : design.muted,
                radius: assembly ? 13 : 12,
              ),
              clipBehavior: Clip.antiAlias,
              child: Stack(
                children: [
                  if (assembly)
                    Positioned(
                      left: 19,
                      right: 19,
                      top: 16,
                      height: 1,
                      child: ColoredBox(color: design.border),
                    ),
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final (index, stage) in stages.indexed)
                          Expanded(
                            child: Material(
                              type: MaterialType.transparency,
                              child: InkWell(
                                onTap: stage.count == null ? null : stage.onTap,
                                child: Stack(
                                  fit: StackFit.passthrough,
                                  children: [
                                    if (index > 0)
                                      Positioned(
                                        left: 0,
                                        top: assembly ? 24 : 10,
                                        bottom: assembly ? 9 : 10,
                                        width: 1,
                                        child: ColoredBox(color: design.border),
                                      ),
                                    assembly
                                        ? _AssemblySummary(
                                            stage: stage,
                                            compact: compact,
                                          )
                                        : _TrackSummary(
                                            stage: stage,
                                            compact: compact,
                                          ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}

class _TrackSummary extends StatelessWidget {
  const _TrackSummary({required this.stage, required this.compact});

  final CargoStage stage;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final count = stage.count;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 64),
      child: Padding(
        padding: EdgeInsets.fromLTRB(compact ? 10 : 13, 10, 11, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 3,
          children: [
            Row(
              spacing: 9,
              children: [
                CargoIcon(stage.icon, width: 15, height: 15, color: design.ink),
                Flexible(
                  child: Text(
                    stage.title,
                    style: design.text(
                      13.5,
                      FontWeight.w700,
                      color: design.secondary,
                      lineHeight: 17,
                    ),
                  ),
                ),
              ],
            ),
            Row(
              children: [
                Expanded(
                  child: _SummaryCount(count: count, color: design.ink),
                ),
                if (count != null)
                  CargoIcon('chevron', width: 6, color: design.ink),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _AssemblySummary extends StatelessWidget {
  const _AssemblySummary({required this.stage, required this.compact});

  final CargoStage stage;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final marker = SizedBox.square(
      dimension: 8,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: stage.count == null ? design.border : design.strongAccent,
          shape: BoxShape.circle,
          border: Border.all(color: design.border, width: 1.5),
        ),
      ),
    );
    final icon = CargoIcon(
      stage.icon,
      width: 15,
      height: 15,
      color: design.ink,
    );
    final title = FittedBox(
      fit: BoxFit.scaleDown,
      alignment: compact ? Alignment.center : Alignment.centerLeft,
      child: Text(
        stage.title,
        maxLines: 1,
        softWrap: false,
        style: design.text(
          compact ? 13 : 14,
          FontWeight.w800,
          lineHeight: compact ? 16 : 17,
        ),
      ),
    );
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: compact ? 107 : 87),
      child: Padding(
        padding: EdgeInsets.fromLTRB(compact ? 4 : 11, 12, compact ? 4 : 8, 8),
        child: Column(
          crossAxisAlignment: compact
              ? CrossAxisAlignment.center
              : CrossAxisAlignment.start,
          children: [
            if (compact)
              marker
            else
              Padding(padding: const EdgeInsets.only(left: 3), child: marker),
            const SizedBox(height: 6),
            if (compact) ...[
              icon,
              const SizedBox(height: 5),
              title,
            ] else
              Row(
                spacing: 6,
                children: [
                  icon,
                  Flexible(child: title),
                ],
              ),
            const SizedBox(height: 5),
            _SummaryCount(
              count: stage.count,
              color: design.ink,
              assembly: true,
              compact: compact,
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryCount extends StatelessWidget {
  const _SummaryCount({
    required this.count,
    required this.color,
    this.assembly = false,
    this.compact = false,
  });

  final int? count;
  final Color color;
  final bool assembly;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final value = count;
    if (value == null) {
      return Align(
        alignment: compact ? Alignment.center : Alignment.centerLeft,
        child: Container(
          width: 35,
          height: 12,
          margin: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            color: design.border,
            borderRadius: BorderRadius.circular(4),
          ),
        ),
      );
    }
    return Text(
      NumberFormat.decimalPattern(
        Localizations.localeOf(context).toLanguageTag(),
      ).format(value),
      textAlign: compact ? TextAlign.center : TextAlign.start,
      style: design.text(
        compact ? 23 : 24,
        assembly ? FontWeight.w800 : FontWeight.w900,
        color: color,
        lineHeight: 30,
      ),
    );
  }
}

class CargoHomeTrackActions extends StatelessWidget {
  const CargoHomeTrackActions({
    super.key,
    required this.onAddTrack,
    required this.onCreateAssembly,
  });

  final VoidCallback onAddTrack;
  final VoidCallback? onCreateAssembly;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth <= 320;
        final heading = design.text(
          compact ? 12.5 : 14,
          FontWeight.w800,
          lineHeight: compact ? 16 : 17,
        );
        Widget label(String icon, String title, Color color) => Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: compact ? 6 : 8,
          children: [
            CargoIcon(icon, width: 16, height: 16, color: color),
            Flexible(child: Text(title, textAlign: TextAlign.center)),
          ],
        );
        final padding = WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: compact ? 7 : 10, vertical: 8),
        );
        return Row(
          spacing: 8,
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: onAddTrack,
                style: design
                    .outline(height: 48, radius: 12)
                    .copyWith(
                      textStyle: WidgetStatePropertyAll(heading),
                      padding: padding,
                    ),
                child: label(
                  'homeAddTrack',
                  tr(context, ru: 'Добавить трек', zh: '添加运单'),
                  design.ink,
                ),
              ),
            ),
            Expanded(
              child: FilledButton(
                onPressed: onCreateAssembly,
                style: design
                    .filled(height: 48)
                    .copyWith(
                      textStyle: WidgetStatePropertyAll(heading),
                      padding: padding,
                      backgroundColor: WidgetStatePropertyAll(
                        onCreateAssembly == null
                            ? design.muted
                            : design.dark
                            ? design.strongAccent
                            : design.accent,
                      ),
                      foregroundColor: WidgetStatePropertyAll(
                        onCreateAssembly == null
                            ? design.secondary
                            : design.onAccent,
                      ),
                    ),
                child: label(
                  'homeCreateAssembly',
                  tr(context, ru: 'Создать сборку', zh: '创建合箱'),
                  onCreateAssembly == null ? design.secondary : design.onAccent,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class CargoHomeAction extends StatelessWidget {
  const CargoHomeAction({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onTap,
    required this.fill,
    required this.iconFill,
  });

  final String title;
  final String subtitle;
  final String icon;
  final VoidCallback onTap;
  final Color fill;
  final Color iconFill;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth <= 320;
        final tablet =
            !compact &&
            constraints.maxWidth <= 360 &&
            AppLayout.useSideNavigation(context);
        final height = compact
            ? 54.0
            : tablet
            ? 45.0
            : 52.0;
        final badge = compact
            ? 30.0
            : tablet
            ? 28.0
            : 32.0;
        final radius = BorderRadius.circular(13);
        return Material(
          color: fill,
          shape: RoundedRectangleBorder(
            borderRadius: radius,
            side: BorderSide(color: design.border),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            borderRadius: radius,
            onTap: onTap,
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: height),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: tablet || compact ? 10 : 12,
                  vertical: compact ? 6 : 7,
                ),
                child: Row(
                  spacing: compact || tablet ? 9 : 11,
                  children: [
                    Container(
                      width: badge,
                      height: badge,
                      decoration: BoxDecoration(
                        color: iconFill,
                        borderRadius: BorderRadius.circular(9),
                      ),
                      alignment: Alignment.center,
                      child: CargoIcon(
                        icon,
                        width: tablet || compact ? 18 : 19,
                        color: design.onAccent,
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: compact ? 0 : 1,
                        children: [
                          Text(
                            title,
                            style: design.text(
                              compact
                                  ? 14
                                  : tablet
                                  ? 13.5
                                  : 15.5,
                              FontWeight.w800,
                              lineHeight: compact
                                  ? 18
                                  : tablet
                                  ? 17
                                  : 19,
                            ),
                          ),
                          Text(
                            subtitle,
                            style: design.text(
                              compact
                                  ? 11
                                  : tablet
                                  ? 11
                                  : 12.5,
                              FontWeight.w600,
                              color: design.secondary,
                              lineHeight: compact
                                  ? 12
                                  : tablet
                                  ? 14
                                  : 16,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: EdgeInsets.only(right: compact ? 0 : 6),
                      child: CargoIcon(
                        'homeServiceNext',
                        width: compact ? 16 : 13,
                        height: compact ? 16 : 13,
                        color: design.ink,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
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
    return LayoutBuilder(
      builder: (context, constraints) => constraints.maxWidth <= 320
          ? _compactLabel(context, design, address, marking, phone)
          : _receiptLabel(context, design, address, marking, phone),
    );
  }

  Widget _receiptLabel(
    BuildContext context,
    CargoDesign design,
    String address,
    String marking,
    String phone,
  ) {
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
                      style: design.text(
                        constraints.maxWidth < 350 ? 15.5 : 18,
                        constraints.maxWidth < 350
                            ? FontWeight.w800
                            : FontWeight.w900,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                SizedBox(
                  width: ((constraints.maxWidth + 2) / 3).clamp(94.0, 136.0),
                  child: _codeBadge(context, design, compact: false),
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
                      _copyPhoneButton(context, design, phone, compact: false),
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

  Widget _compactLabel(
    BuildContext context,
    CargoDesign design,
    String address,
    String marking,
    String phone,
  ) {
    return Container(
      decoration: design.box(color: design.inset, radius: 15),
      padding: const EdgeInsets.fromLTRB(11, 10, 11, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            spacing: 8,
            children: [
              CargoIcon(
                'homeAssemblyWarehouse',
                width: 15,
                height: 15,
                color: design.ink,
              ),
              Expanded(
                child: Text(
                  tr(context, ru: 'Адрес склада в Китае', zh: '中国仓库地址'),
                  style: design.text(15, FontWeight.w800, lineHeight: 19),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Divider(height: 1, color: design.border),
          const SizedBox(height: 3),
          Align(
            alignment: Alignment.centerRight,
            child: SizedBox(
              width: 110,
              child: _codeBadge(context, design, compact: true),
            ),
          ),
          if (address.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              address,
              style: design.text(13, FontWeight.w700, lineHeight: 17),
            ),
            const SizedBox(height: 6),
            Text(
              marking,
              style: design.text(
                12,
                FontWeight.w600,
                lineHeight: 16,
                color: design.secondary,
              ),
            ),
            const SizedBox(height: 9),
            _addressActions(
              context,
              design,
              '$address$marking',
              phone,
              compact: true,
            ),
          ],
          if (phone.isNotEmpty) ...[
            const SizedBox(height: 9),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              runSpacing: 2,
              spacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tr(context, ru: 'Телефон склада', zh: '仓库电话'),
                      style: design.text(
                        11,
                        FontWeight.w600,
                        color: design.secondary,
                      ),
                    ),
                    Text(phone, style: design.text(14, FontWeight.w700)),
                  ],
                ),
                _copyPhoneButton(context, design, phone, compact: true),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _codeBadge(
    BuildContext context,
    CargoDesign design, {
    required bool compact,
  }) {
    return Container(
      constraints: BoxConstraints(minHeight: compact ? 47 : 66),
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 9 : 12,
        vertical: compact ? 5 : 10,
      ),
      decoration: BoxDecoration(
        color: design.accent,
        borderRadius: compact
            ? BorderRadius.circular(9)
            : const BorderRadius.only(bottomLeft: Radius.circular(14)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            tr(context, ru: 'Код клиента', zh: '客户代码'),
            style: design.text(
              compact ? 11 : 12,
              FontWeight.w700,
              color: design.onAccent,
            ),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              clientCode,
              maxLines: 1,
              softWrap: false,
              style: design.text(
                compact ? 16 : 21,
                FontWeight.w800,
                color: design.onAccent,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _copyPhoneButton(
    BuildContext context,
    CargoDesign design,
    String phone, {
    required bool compact,
  }) {
    final label = Text(tr(context, ru: 'Скопировать', zh: '复制'));
    return TrainingTarget(
      id: 'warehouse.copy-phone',
      child: compact
          ? OutlinedButton(
              style: design.outline(height: 44, fill: design.inset, radius: 10),
              onPressed: () => _copy(context, phone),
              child: label,
            )
          : TextButton(
              style: TextButton.styleFrom(
                foregroundColor: design.ink,
                minimumSize: const Size(0, 44),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                textStyle: design.text(13.5, FontWeight.w800, lineHeight: 17),
              ),
              onPressed: () => _copy(context, phone),
              child: label,
            ),
    );
  }

  Widget _addressActions(
    BuildContext context,
    CargoDesign design,
    String address,
    String phone, {
    bool compact = false,
  }) {
    final copyLabel = tr(context, ru: 'Скопировать адрес', zh: '复制地址');
    final checkLabel = tr(context, ru: 'Проверить', zh: '核对');
    final emphasis = compact || highlightCopy;
    final labelStyle = design.text(13.5, FontWeight.w800);
    final copyStyle =
        (emphasis
                ? design.filled(height: 44)
                : design.outline(fill: design.muted, radius: 10))
            .copyWith(
              textStyle: WidgetStatePropertyAll(labelStyle),
              padding: WidgetStatePropertyAll(
                EdgeInsets.symmetric(horizontal: 7, vertical: emphasis ? 8 : 6),
              ),
            );
    final checkStyle = design
        .outline(radius: 10)
        .copyWith(
          padding: WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: compact ? 8 : 13, vertical: 6),
          ),
        );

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
              width: 14,
              color: emphasis ? design.onAccent : design.ink,
            ),
            const SizedBox(width: 6),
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

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          Expanded(flex: 2, child: copyButton),
          Expanded(child: checkButton),
        ],
      ),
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
  const CargoHomeRates({super.key, required this.rate, required this.onRetry});
  final AsyncValue<CurrentCnyRate?> rate;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final data = rate.value;
    return Container(
      decoration: design.box(radius: 15),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth <= 320;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: _quote(
                        context,
                        tr(context, ru: 'Юань', zh: '人民币'),
                        '¥',
                        data?.rubPerCny,
                        compact,
                      ),
                    ),
                    VerticalDivider(
                      width: 1,
                      color: design.border,
                      indent: 13,
                      endIndent: 13,
                    ),
                    Expanded(
                      child: _quote(
                        context,
                        tr(context, ru: 'Доллар', zh: '美元'),
                        '\$',
                        data?.rubPerUsd,
                        compact,
                      ),
                    ),
                  ],
                ),
              ),
              if (rate.hasError)
                Padding(
                  padding: const EdgeInsets.fromLTRB(6, 0, 6, 4),
                  child: TextButton(
                    onPressed: onRetry,
                    child: Text(
                      tr(
                        context,
                        ru: 'Повторить загрузку курсов',
                        zh: '重新加载汇率',
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _quote(
    BuildContext context,
    String currency,
    String symbol,
    double? value,
    bool compact,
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
    return Semantics(
      label: currency,
      value: date != null && number != null
          ? DateFormat.yMd(locale).format(date)
          : tr(
              context,
              ru: rate.isLoading ? 'Обновляем курс' : 'Курс недоступен',
              zh: rate.isLoading ? '正在更新汇率' : '汇率不可用',
            ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(13, 10, 9, 10),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              number == null ? '$symbol —' : '1 $symbol = $number ₽',
              style: design.text(
                compact ? 19 : 21,
                FontWeight.w800,
                lineHeight: compact ? 24 : 26,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class CargoHomeCatalog extends StatelessWidget {
  const CargoHomeCatalog({super.key, required this.onOpen});

  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return Material(
      color: design.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: design.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 15, 12),
          child: Row(
            spacing: 12,
            children: [
              Container(
                width: 36,
                height: 36,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: design.accent,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: CargoIcon(
                  'menuStore',
                  width: 18.54,
                  height: 16.69,
                  color: design.onAccent,
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 1,
                    children: [
                      Text(
                        tr(context, ru: 'Каталог', zh: '商品目录'),
                        style: design.text(16, FontWeight.w800, lineHeight: 19),
                      ),
                      Text(
                        tr(
                          context,
                          ru: '1688, Таобао, Пойзон',
                          zh: '1688、淘宝、得物',
                        ),
                        style: design.text(
                          13.5,
                          FontWeight.w600,
                          color: design.secondary,
                          lineHeight: 16,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SizedBox(
                width: 15,
                height: 20,
                child: Center(
                  child: CargoIcon(
                    'chevron',
                    width: 6.32,
                    height: 10.69,
                    color: design.secondary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class CargoHomeServices extends StatelessWidget {
  const CargoHomeServices({
    super.key,
    required this.onSelfBuyout,
    required this.onTariffs,
  });

  final VoidCallback? onSelfBuyout;
  final VoidCallback onTariffs;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    Widget tile(
      String icon,
      String title,
      String subtitle,
      VoidCallback onTap,
    ) => Expanded(
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 68),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 6,
              children: [
                Row(
                  spacing: 7,
                  children: [
                    CargoIcon(icon, width: 15, color: design.ink),
                    Expanded(
                      child: Text(
                        title,
                        style: design.text(
                          14.5,
                          FontWeight.w800,
                          lineHeight: 18,
                        ),
                      ),
                    ),
                    CargoIcon('chevron', width: 6, color: design.ink),
                  ],
                ),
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
        ),
      ),
    );
    return Material(
      color: design.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(13),
        side: BorderSide(color: design.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (onSelfBuyout case final openSelfBuyout?) ...[
              tile(
                'selfBuyout',
                tr(context, ru: 'Самовыкуп', zh: '自助采购'),
                tr(
                  context,
                  ru: 'Помощь с Alipay и WeChat',
                  zh: '协助使用 Alipay 和微信',
                ),
                openSelfBuyout,
              ),
              VerticalDivider(
                width: 1,
                color: design.border,
                indent: 10,
                endIndent: 9,
              ),
            ],
            tile(
              'tariffs',
              tr(context, ru: 'Тарифы', zh: '运费'),
              tr(context, ru: 'Цены и калькулятор', zh: '价格与运费计算器'),
              onTariffs,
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
  const CargoHomeUpdates({
    super.key,
    required this.updates,
    required this.onNotifications,
  });

  final List<CargoHomeUpdate> updates;
  final VoidCallback onNotifications;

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
        const SizedBox(height: 10),
        OutlinedButton(
          onPressed: onNotifications,
          style: design.outline(height: 44, radius: 10),
          child: Text(tr(context, ru: 'Все уведомления', zh: '所有通知')),
        ),
      ],
    );
  }
}
