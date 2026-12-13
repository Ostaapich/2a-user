import 'package:flutter/material.dart';

import '../../../core/ui/app_skeleton.dart';
import '../../../core/ui/app_search_field.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/utils/error_utils.dart';
import '../../../core/utils/locale_text.dart';
import '../../profile/presentation/cargo_profile_ui.dart';
import '../data/sp_organizer_repository.dart';
import 'sp_finance_ui.dart';
import 'sp_procurement_widgets.dart';
import 'sp_workflow_ui.dart';

typedef SpCatalogCategory = ({String? value, String name});

Future<SpCatalogCategory?> showSpCatalogCategories(
  BuildContext context,
  SpOrganizerRepository repository, {
  required String? selected,
  required bool filter,
}) async {
  final controller = TextEditingController();
  Future<List<({int id, String name})>> options = repository
      .getProductCategories('');
  SpCatalogCategory? selection;
  try {
    return await showSpFinanceModalSheet<SpCatalogCategory>(
      context: context,
      waitForExit: true,
      builder: (sheet) => StatefulBuilder(
        builder: (context, update) {
          String t(String ru, String zh) => tr(context, ru: ru, zh: zh);
          void choose(SpCatalogCategory value) =>
              update(() => selection = value);
          final current = selection == null ? selected : selection!.value;
          final none = (value: 'none', name: t('Без категории', '无类别'));
          final all = (value: null, name: t('Все категории', '所有类别'));
          return SpFinanceModalSurface(
            title: filter
                ? t('Категории', '类别')
                : t('Категория товара', '商品类别'),
            icon: Icons.label_outline,
            showCloseButton: false,
            keyboardAware: true,
            contentPadding: const EdgeInsets.symmetric(horizontal: 16),
            body: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 12,
                children: [
                  AppSearchField(
                    controller: controller,
                    hintText: t('Название категории', '类别名称'),
                    cargo: true,
                    onChanged: (value) => update(
                      () => options = repository.getProductCategories(value),
                    ),
                  ),
                  FutureBuilder(
                    future: options,
                    builder: (context, snapshot) {
                      if (snapshot.connectionState != ConnectionState.done) {
                        return const AppSkeleton(kind: SkeletonKind.row);
                      }
                      if (snapshot.hasError) {
                        return SpWorkflowRow(
                          title: t('Повторить загрузку', '重试加载'),
                          subtitle: ErrorUtils.getErrorInfo(
                            snapshot.error!,
                          ).getMessage(context),
                          onTap: () => update(
                            () => options = repository.getProductCategories(
                              controller.text,
                            ),
                          ),
                        );
                      }
                      final rows = [
                        if (filter) all,
                        for (final row
                            in snapshot.data ??
                                const <({int id, String name})>[])
                          (value: row.id.toString(), name: row.name),
                        none,
                      ];
                      return CargoProfileCard(
                        children: [
                          for (final (index, row) in rows.indexed) ...[
                            if (index > 0) const CargoProfileDivider(),
                            SpWorkflowRow(
                              title: row.name,
                              selected: current == row.value,
                              trailing: current == row.value
                                  ? CargoIcon(
                                      'procurementCheck',
                                      width: 18,
                                      color: CargoDesign(context).accent,
                                    )
                                  : null,
                              onTap: () => choose(row),
                            ),
                          ],
                          if (!filter) ...[
                            const CargoProfileDivider(),
                            SpWorkflowRow(
                              title: t('Создать категорию', '创建类别'),
                              icon: 'sp22Plus',
                              onTap: () async {
                                final result = await _createCategory(
                                  context,
                                  repository,
                                );
                                if (sheet.mounted && result != null) {
                                  Navigator.of(sheet).pop(result);
                                }
                              },
                            ),
                          ],
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
            footer: SpWorkflowButton(
              filter
                  ? t('Показать товары', '显示商品')
                  : t('Выбрать категорию', '选择类别'),
              onPressed: selection == null
                  ? null
                  : () => Navigator.of(sheet).pop(selection),
            ),
          );
        },
      ),
    );
  } finally {
    controller.dispose();
  }
}

Future<SpCatalogCategory?> _createCategory(
  BuildContext context,
  SpOrganizerRepository repository,
) async {
  final controller = TextEditingController();
  var saving = false;
  String? error;
  try {
    return await showSpFinanceModalSheet<SpCatalogCategory>(
      context: context,
      waitForExit: true,
      builder: (sheet) => StatefulBuilder(
        builder: (context, update) {
          String t(String ru, String zh) => tr(context, ru: ru, zh: zh);
          return SpFinanceModalSurface(
            title: t('Новая категория', '新类别'),
            icon: Icons.label_outline,
            showCloseButton: false,
            keyboardAware: true,
            contentPadding: const EdgeInsets.symmetric(horizontal: 16),
            body: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 12,
                children: [
                  SpProcurementField(
                    controller: controller,
                    title: t('Название категории', '类别名称'),
                  ),
                  Text(
                    t(
                      'Категория появится в каталоге и фильтре.',
                      '类别将显示在目录和筛选中。',
                    ),
                  ),
                  if (error != null)
                    Text(
                      error!,
                      style: TextStyle(color: cargoProfileDanger(context)),
                    ),
                ],
              ),
            ),
            footer: SpWorkflowButton(
              t('Создать и выбрать', '创建并选择'),
              onPressed: saving
                  ? null
                  : () async {
                      final name = controller.text.trim();
                      if (name.isEmpty || name.length > 80) {
                        update(
                          () => error = t(
                            'Введите название до 80 символов.',
                            '请输入不超过 80 个字符的名称。',
                          ),
                        );
                        return;
                      }
                      update(() {
                        saving = true;
                        error = null;
                      });
                      try {
                        final result = await repository.createProductCategory(
                          name,
                        );
                        if (sheet.mounted) {
                          Navigator.of(sheet).pop((
                            value: result.id.toString(),
                            name: result.name,
                          ));
                        }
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
  } finally {
    controller.dispose();
  }
}
