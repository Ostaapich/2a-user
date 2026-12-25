import 'sp_localized_labels.dart';
import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:excel/excel.dart' as xls;

import 'sp_organizer_models.dart';

typedef SpCatalogPicture = ({int row, int column, Uint8List bytes});

Uint8List buildSpCatalogXlsx(
  List<SpOrganizerProduct> products,
  List<SpCatalogPicture> photos, {
  required bool chinese,
  String? languageCode,
}) {
  String label(String ru) => spExportLabel(ru, languageCode ?? 'ru');
  final book = xls.Excel.createExcel();
  final name = chinese ? '商品' : label('Товары');
  book.rename('Sheet1', name);
  final sheet = book[name];
  final headers = chinese
      ? [
          '图片',
          '商品',
          '类别',
          '货号',
          '条形码',
          '平台',
          '链接',
          '描述',
          '状态',
          '采购价格',
          '客户价格',
          '货币',
          '二维码',
        ]
      : [
          'Фото',
          'Товар',
          'Категория',
          'Артикул',
          'Штрихкод',
          'Площадка',
          'Ссылка',
          'Описание',
          'Статус',
          'Цена выкупа',
          'Цена клиента',
          'Валюта',
          'QR',
        ].map(label).toList();
  final lastColumn = photos.fold(
    12,
    (max, photo) => photo.column > max ? photo.column : max,
  );
  sheet.appendRow([
    ...headers.map(xls.TextCellValue.new),
    for (var column = headers.length; column <= lastColumn; column++)
      xls.TextCellValue(
        chinese ? '图片 ${column - 11}' : '${label('Фото')} ${column - 11}',
      ),
  ]);

  final photoRows = photos.map((photo) => photo.row).toSet();
  for (final (index, product) in products.indexed) {
    final pricing = product.latestPrices;
    final currency = (pricing['purchase'] as Map?)?['currency']?.toString();
    final cn = currency == 'CNY';
    double? price(String key) {
      final value = pricing[key];
      return value is num
          ? value.toDouble()
          : double.tryParse(value?.toString() ?? '');
    }

    xls.CellValue? amount(String key) {
      final number = price(key);
      return number == null ? null : xls.DoubleCellValue(number);
    }

    xls.TextCellValue text(String? value) => xls.TextCellValue(value ?? '');
    sheet.appendRow([
      null,
      text(product.title),
      text(product.categoryName),
      text(product.marketplaceCode),
      text(product.barcode),
      text(
        product.sourceUrl == null
            ? null
            : Uri.tryParse(
                product.sourceUrl!,
              )?.host.replaceFirst(RegExp(r'^www\.'), ''),
      ),
      text(product.sourceUrl),
      text(product.description),
      text(
        product.isArchived
            ? (chinese ? '已归档' : label('В архиве'))
            : (chinese ? '有效' : label('Активен')),
      ),
      amount(cn ? 'purchasePriceYuan' : 'costPriceRub'),
      amount(cn ? 'clientPriceYuan' : 'clientPriceRub'),
      text(currency),
      null,
    ]);
    if (photoRows.contains(index + 1)) {
      sheet.setRowHeight(index + 1, 66);
    }
  }
  for (var column = 0; column <= lastColumn; column++) {
    sheet.setColumnWidth(column, column == 1 || column == 7 ? 28 : 15);
  }
  final bytes = book.encode();
  if (bytes == null) throw StateError('Could not prepare workbook');
  if (photos.isEmpty) return Uint8List.fromList(bytes);

  final zip = ZipDecoder().decodeBytes(bytes);
  final result = Archive();
  const worksheet = 'xl/worksheets/sheet1.xml';
  const mimePath = '[Content_Types].xml';
  void put(String path, String xml) {
    final bytes = utf8.encode(xml);
    result.addFile(ArchiveFile(path, bytes.length, bytes));
  }

  for (final file in zip.files) {
    if (file.name == worksheet) {
      final xml = utf8.decode(file.content as List<int>);
      put(
        worksheet,
        xml.replaceFirst(
          '</worksheet>',
          '<drawing xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships" r:id="rId1"/></worksheet>',
        ),
      );
    } else if (file.name == mimePath) {
      final xml = utf8.decode(file.content as List<int>);
      put(
        mimePath,
        xml.replaceFirst(
          '</Types>',
          '<Default Extension="png" ContentType="image/png"/><Override PartName="/xl/drawings/drawing1.xml" ContentType="application/vnd.openxmlformats-officedocument.drawing+xml"/></Types>',
        ),
      );
    } else {
      result.addFile(file);
    }
  }
  const relationships =
      'http://schemas.openxmlformats.org/package/2006/relationships';
  const office =
      'http://schemas.openxmlformats.org/officeDocument/2006/relationships';
  put(
    'xl/worksheets/_rels/sheet1.xml.rels',
    '<Relationships xmlns="$relationships"><Relationship Id="rId1" Type="$office/drawing" Target="../drawings/drawing1.xml"/></Relationships>',
  );
  final drawing = StringBuffer(
    '<xdr:wsDr xmlns:xdr="http://schemas.openxmlformats.org/drawingml/2006/spreadsheetDrawing" xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" xmlns:r="$office">',
  );
  final references = StringBuffer('<Relationships xmlns="$relationships">');
  for (final (index, photo) in photos.indexed) {
    final id = index + 1;
    final filename = 'image$id.png';
    result.addFile(
      ArchiveFile('xl/media/$filename', photo.bytes.length, photo.bytes),
    );
    references.write(
      '<Relationship Id="rId$id" Type="$office/image" Target="../media/$filename"/>',
    );
    drawing.write(
      '<xdr:oneCellAnchor><xdr:from><xdr:col>${photo.column}</xdr:col><xdr:colOff>38100</xdr:colOff>'
      '<xdr:row>${photo.row}</xdr:row><xdr:rowOff>38100</xdr:rowOff></xdr:from><xdr:ext cx="685800" cy="685800"/>'
      '<xdr:pic><xdr:nvPicPr><xdr:cNvPr id="$id" name="Photo $id"/><xdr:cNvPicPr/></xdr:nvPicPr>'
      '<xdr:blipFill><a:blip r:embed="rId$id"/><a:stretch><a:fillRect/></a:stretch></xdr:blipFill>'
      '<xdr:spPr><a:prstGeom prst="rect"><a:avLst/></a:prstGeom></xdr:spPr></xdr:pic><xdr:clientData/></xdr:oneCellAnchor>',
    );
  }
  put('xl/drawings/drawing1.xml', '${drawing.toString()}</xdr:wsDr>');
  put(
    'xl/drawings/_rels/drawing1.xml.rels',
    '${references.toString()}</Relationships>',
  );
  return Uint8List.fromList(ZipEncoder().encode(result)!);
}
