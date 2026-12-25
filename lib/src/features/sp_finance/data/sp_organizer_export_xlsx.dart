import 'sp_localized_labels.dart';
import 'dart:typed_data';

import 'package:excel/excel.dart' as xls;

import 'sp_organizer_export_models.dart';
import 'sp_workflow_repository.dart';

Uint8List buildSpOrganizerPurchaseXlsx(
  SpOrganizerPurchaseExport export, {
  required String languageCode,
  SpWorkflow? workflow,
}) {
  String label(String ru, String zh) => spExportLabel(ru, languageCode, zh: zh);
  final excel = xls.Excel.createExcel();
  final summarySheet = excel[label('Сводка', '汇总')];
  final itemsSheet = excel[label('Товары', '商品')];

  void summaryRow(String ru, String zh, Object? value) {
    summarySheet.appendRow([
      xls.TextCellValue(label(ru, zh)),
      _cellValue(value, 'text'),
    ]);
  }

  summaryRow('Закупка', '采购', export.purchase['title']?.toString() ?? '');
  summaryRow(
    'Статус',
    '状态',
    spExportStatus(
      export.purchase['statusLabel']?.toString() ?? '',
      languageCode,
    ),
  );
  summaryRow('Валюта', '币种', export.purchase['currency']?.toString() ?? '');
  summaryRow(
    'Товаров',
    '商品数',
    export.summary['itemsCount'] ?? export.totalRows,
  );
  summaryRow('Клиентов', '客户数', export.summary['customersCount'] ?? 0);
  summaryRow(
    'К оплате, ₽',
    '应付, ₽',
    workflow == null
        ? export.summary['totalDueRub'] ?? 0
        : (workflow.total('goodsDue') +
                  workflow.total('deliveryDue') +
                  workflow.total('workDue')) /
              100,
  );
  summaryRow(
    'Оплачено, ₽',
    '已付, ₽',
    workflow == null
        ? export.summary['paidRub'] ?? 0
        : (workflow.total('goodsPaid') +
                  workflow.total('deliveryPaid') +
                  workflow.total('workPaid')) /
              100,
  );
  summaryRow(
    'Расчётная прибыль, ₽',
    '预计利润, ₽',
    workflow == null
        ? export.summary['totalProfitRub'] ?? 0
        : (workflow.earnings['expected'] as num?)?.toDouble() == null
        ? null
        : spWorkflowInt(workflow.earnings, 'expected') / 100,
  );

  itemsSheet.appendRow(
    export.columns
        .map((column) => xls.TextCellValue(column.labelFor(languageCode)))
        .toList(growable: false),
  );
  for (final row in export.rows) {
    final values = export.columns
        .map(
          (column) => _cellValue(
            column.key == 'status' && row[column.key] is String
                ? spExportStatus(row[column.key] as String, languageCode)
                : row[column.key],
            column.type,
          ),
        )
        .toList(growable: false);
    assert(values.length == export.columns.length);
    itemsSheet.appendRow(values);
  }
  for (var index = 0; index < export.columns.length; index += 1) {
    final label = export.columns[index].labelFor(languageCode);
    final width = (label.length + 4).clamp(12, 28).toDouble();
    itemsSheet.setColumnWidth(index, width);
  }
  summarySheet.setColumnWidth(0, 26);
  summarySheet.setColumnWidth(1, 28);

  if (workflow != null) {
    final zh = languageCode == 'zh';
    final clients = excel[label('Клиенты', '客户')];
    final payments = excel[label('Оплаты', '付款')];
    void headers(xls.Sheet sheet, List<String> labels) {
      sheet.appendRow(
        labels
            .map((text) => xls.TextCellValue(spExportLabel(text, languageCode)))
            .toList(),
      );
      for (var i = 0; i < labels.length; i++) {
        sheet.setColumnWidth(i, i == 0 ? 30 : 20);
      }
    }

    headers(
      clients,
      zh
          ? ['客户', '商品应付', '商品实付', '运费应付', '运费实付', '运费余额', '服务费', '服务费实付']
          : [
              'Клиент',
              'Товары, ₽',
              'За товары получено, ₽',
              'Доставка, ₽',
              'За доставку получено, ₽',
              'Остаток по доставке, ₽',
              'Работа, ₽',
              'За работу получено, ₽',
            ],
    );
    headers(
      payments,
      zh
          ? ['客户', '日期', '类型', '实收，₽']
          : ['Клиент', 'Дата', 'Вид оплаты', 'Получено, ₽'],
    );
    for (final row in workflow.customers) {
      final due = spWorkflowInt(row, 'deliveryDue');
      final paid = spWorkflowInt(row, 'deliveryPaid');
      clients.appendRow([
        xls.TextCellValue(row['name'] as String? ?? ''),
        for (final amount in [
          spWorkflowInt(row, 'goodsDue'),
          spWorkflowInt(row, 'goodsPaid'),
          due,
          paid,
          due - paid,
          spWorkflowInt(row, 'workDue'),
          spWorkflowInt(row, 'workPaid'),
        ])
          xls.DoubleCellValue(amount / 100),
      ]);
    }
    for (final row in workflow.receipts) {
      final kind = switch (row['kind']) {
        'goods' => label('Товары', '商品'),
        'delivery' => label('Доставка', '运费'),
        _ => label('Работа', '服务费'),
      };
      payments.appendRow([
        xls.TextCellValue(
          workflow.customer(spWorkflowInt(row, 'customerId'))?['name']
                  as String? ??
              '',
        ),
        xls.TextCellValue(row['date'] as String? ?? ''),
        xls.TextCellValue(kind),
        xls.DoubleCellValue(spWorkflowInt(row, 'amount') / 100),
      ]);
    }
  }
  excel.delete('Sheet1');
  final bytes = excel.encode();
  if (bytes == null || bytes.isEmpty) {
    throw StateError('SP export workbook encoding failed');
  }
  return Uint8List.fromList(bytes);
}

xls.CellValue _cellValue(Object? value, String type) {
  if (value == null) return xls.TextCellValue('');
  if (type == 'integer') {
    if (value is num) return xls.IntCellValue(value.toInt());
    final parsed = int.tryParse(value.toString());
    return parsed == null
        ? xls.TextCellValue(value.toString())
        : xls.IntCellValue(parsed);
  }
  if (type == 'money' || type == 'decimal') {
    if (value is num) return xls.DoubleCellValue(value.toDouble());
    final parsed = double.tryParse(value.toString().replaceAll(',', '.'));
    return parsed == null
        ? xls.TextCellValue(value.toString())
        : xls.DoubleCellValue(parsed);
  }
  return xls.TextCellValue(value.toString());
}
