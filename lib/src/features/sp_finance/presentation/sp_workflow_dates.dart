import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/ui/cargo_design.dart';
import '../../../core/utils/error_utils.dart';
import '../../../core/utils/locale_text.dart';
import '../../profile/presentation/cargo_profile_ui.dart';
import '../data/sp_v2_models.dart';
import '../data/sp_v2_repository.dart';
import 'sp_finance_ui.dart';
import 'sp_workflow_ui.dart';

Future<bool?> showSpWorkflowDates(
  BuildContext context,
  SpV2Repository repository,
  SpV2Purchase purchase,
) {
  var start = DateUtils.dateOnly(
    purchase.startedAt?.toLocal() ?? DateTime.now(),
  );
  var planned = purchase.plannedCompletionAt;
  var saving = false;
  String? error;
  return showSpFinanceModalSheet<bool>(
    context: context,
    builder: (sheet) => StatefulBuilder(
      builder: (context, update) {
        final design = CargoDesign(context);
        String t(String ru, String zh) => tr(context, ru: ru, zh: zh);
        String dateText(DateTime date) =>
            DateFormat.yMMMMd(isZh(context) ? 'zh' : 'ru').format(date);
        Future<void> pick(bool plan) async {
          final today = DateUtils.dateOnly(DateTime.now());
          final result = await showDatePicker(
            context: context,
            initialDate: plan ? planned ?? start : start,
            firstDate: plan ? start : DateTime(2000),
            lastDate: DateTime(today.year + (plan ? 10 : 1), 12, 31),
          );
          if (!sheet.mounted || result == null) return;
          update(() {
            if (plan) {
              planned = result;
            } else {
              start = result;
              if (planned?.isBefore(result) == true) planned = null;
            }
          });
        }

        return SpFinanceModalSurface(
          title: t('Даты СП', '采购日期'),
          icon: Icons.calendar_today_outlined,
          showCloseButton: false,
          contentPadding: const EdgeInsets.symmetric(horizontal: 16),
          body: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 12,
              children: [
                CargoProfileCard(
                  children: [
                    SpWorkflowRow(
                      title: t('Дата начала', '开始日期'),
                      subtitle: dateText(start),
                      icon: 'sp22Calendar',
                      onTap: saving ? null : () => pick(false),
                    ),
                    const CargoProfileDivider(),
                    SpWorkflowRow(
                      title: t('Плановое окончание', '计划完成日期'),
                      subtitle: planned == null
                          ? t('Указать при необходимости', '选填')
                          : dateText(planned!),
                      icon: 'sp22Calendar',
                      onTap: saving ? null : () => pick(true),
                    ),
                    if (planned != null) ...[
                      const CargoProfileDivider(),
                      SpWorkflowRow(
                        title: t('Очистить плановую дату', '清除计划日期'),
                        onTap: saving
                            ? null
                            : () => update(() => planned = null),
                      ),
                    ],
                    const CargoProfileDivider(),
                    SpWorkflowRow(
                      title: t('Фактическое завершение', '实际完成日期'),
                      subtitle: purchase.completedAt == null
                          ? t('Заполнится при завершении СП', '采购完成时填写')
                          : dateText(purchase.completedAt!.toLocal()),
                      icon: 'sp22Calendar',
                    ),
                  ],
                ),
                Text(
                  t(
                    'Плановое окончание — ориентир для организатора.',
                    '计划日期供组织者参考。',
                  ),
                  style: design.text(
                    13,
                    FontWeight.w600,
                    color: design.secondary,
                    lineHeight: 18,
                  ),
                ),
                if (error != null)
                  Text(
                    error!,
                    style: design.text(
                      13,
                      FontWeight.w700,
                      color: cargoProfileDanger(context),
                    ),
                  ),
              ],
            ),
          ),
          footer: SpWorkflowButton(
            t('Сохранить даты', '保存日期'),
            onPressed: saving
                ? null
                : () async {
                    update(() {
                      saving = true;
                      error = null;
                    });
                    try {
                      await repository.updatePurchaseDates(
                        purchase.id,
                        startedAt: start,
                        plannedCompletionAt: planned,
                      );
                      if (sheet.mounted) Navigator.of(sheet).pop(true);
                    } catch (failure) {
                      if (sheet.mounted) {
                        update(() {
                          saving = false;
                          error = ErrorUtils.getErrorInfo(
                            failure,
                          ).getMessage(sheet);
                        });
                      }
                    }
                  },
          ),
        );
      },
    ),
  );
}
