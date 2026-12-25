import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../../core/media/authenticated_media.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_config.dart';
import '../../../core/utils/file_download_helper.dart';
import '../../../core/utils/locale_text.dart';
import '../../profile/presentation/cargo_profile_ui.dart';
import '../data/sp_catalog_xlsx.dart';
import '../data/sp_organizer_models.dart';
import '../data/sp_organizer_repository.dart';
import 'sp_finance_ui.dart';
import 'sp_workflow_ui.dart';

Future<void> showSpCatalogExport(
  BuildContext context,
  SpOrganizerRepository repository,
  ApiClient api, {
  required String? category,
  required String categoryName,
  required String query,
  required int filteredCount,
}) async {
  final language = AppCopy.languageOf(context);
  var filtered = false;
  var busy = false;
  var failed = false;
  var done = false;
  var total = 0;
  final canFilter = category != null || query.trim().isNotEmpty;
  await showSpFinanceModalSheet<void>(
    context: context,
    builder: (sheet) => StatefulBuilder(
      builder: (context, update) {
        String t(String ru, String zh) => tr(context, ru: ru, zh: zh);
        final filename = t('Каталог_СП.xlsx', '采购商品目录.xlsx');
        Future<void> save() async {
          update(() {
            busy = true;
            failed = false;
          });
          try {
            final identity = await api.getMediaCacheIdentity();
            final products = <SpOrganizerProduct>[];
            var page = 1;
            while (true) {
              final response = await repository.getCatalogPage(
                category: filtered ? category : null,
                query: filtered ? query : '',
                page: page,
                limit: 100,
              );
              products.addAll(response.items);
              if (!response.hasMore || !sheet.mounted) break;
              page++;
            }
            final photos = <SpCatalogPicture>[];
            Future<void> append(String? url, int row, int column) async {
              if (url == null || url.isEmpty) return;
              late final Uint8List bytes;
              try {
                bytes = await loadMediaBytes(
                  api,
                  ApiConfig.getMediaThumbnailUrl(
                    url,
                    size: 180,
                    preserveAspectRatio: true,
                  ),
                );
              } catch (_) {
                bytes = await loadMediaBytes(api, url);
              }
              final converted = await _exportPhoto(bytes);
              photos.add((row: row, column: column, bytes: converted));
            }

            for (final (index, product) in products.indexed) {
              if (!sheet.mounted) return;
              final primary =
                  product.primaryMedia?.url ?? product.media.firstOrNull?.url;
              await append(primary, index + 1, 0);
              await append(product.qrImageUrl, index + 1, 12);
              final others = product.media
                  .map((item) => item.url)
                  .where((url) => url != primary)
                  .toSet();
              for (final (image, url) in others.indexed) {
                await append(url, index + 1, 13 + image);
              }
            }
            if (!sheet.mounted ||
                await api.getMediaCacheIdentity() != identity) {
              return;
            }
            final bytes = buildSpCatalogXlsx(
              products,
              photos,
              chinese: language == 'zh',
              languageCode: language,
            );
            if (!sheet.mounted) return;
            if (!await downloadFile(bytes: bytes, fileName: filename)) {
              throw StateError('Workbook not saved');
            }
            if (sheet.mounted) {
              update(() {
                done = true;
                total = products.length;
              });
            }
          } catch (_) {
            if (sheet.mounted) update(() => failed = true);
          } finally {
            if (sheet.mounted) update(() => busy = false);
          }
        }

        return PopScope(
          canPop: !busy,
          child: SpFinanceModalSurface(
            title: done
                ? t('Excel готов', 'Excel 已生成')
                : t('Экспорт каталога в Excel', '将目录导出为 Excel'),
            icon: Icons.table_chart_outlined,
            showCloseButton: false,
            contentPadding: const EdgeInsets.symmetric(horizontal: 16),
            body: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 12,
                children: [
                  if (done)
                    CargoProfileCard(
                      children: [
                        SpWorkflowRow(
                          title: filename,
                          subtitle: tr(
                            context,
                            ru: '$total товаров',
                            en: '$total goods',
                            be: '$total тавараў',
                            zh: '$total 件商品',
                          ),
                          icon: 'procurementBlank',
                        ),
                      ],
                    )
                  else ...[
                    if (canFilter)
                      SpWorkflowSegments(
                        options: [
                          (false, t('Весь каталог', '全部商品')),
                          (true, t('По фильтру', '按筛选')),
                        ],
                        selected: filtered,
                        onSelected: (value) {
                          if (!busy) update(() => filtered = value);
                        },
                      ),
                    CargoProfileCard(
                      children: [
                        SpWorkflowRow(
                          title: filtered
                              ? '$categoryName · $filteredCount'
                              : t('Весь каталог', '全部商品'),
                          subtitle: filtered
                              ? t('Активный фильтр каталога', '当前目录筛选')
                              : t(
                                  'Категории и товары без категории',
                                  '类别及未分类商品',
                                ),
                          icon: 'procurementFilter',
                        ),
                        const CargoProfileDivider(),
                        SpWorkflowRow(
                          title: t('Цены из СП', '采购价格'),
                          subtitle: t(
                            'Последние цены выкупа и для клиента с валютой',
                            '最近采购价、客户价和货币',
                          ),
                          icon: 'sp22Wallet',
                        ),
                        const CargoProfileDivider(),
                        SpWorkflowRow(
                          title: t('Фото', '图片'),
                          subtitle: t(
                            'Дополнительные изображения и QR, если есть',
                            '附加图像和二维码（如有）',
                          ),
                          icon: 'procurementPhoto',
                        ),
                      ],
                    ),
                    if (busy)
                      const Center(child: CircularProgressIndicator())
                    else if (failed)
                      CargoProfileCard(
                        children: [
                          SpWorkflowRow(
                            title: t('Файл ещё не скачан', '文件尚未下载'),
                            subtitle: t(
                              'Повторите выгрузку, чтобы получить каталог с фотографиями.',
                              '请重试导出包含图片的目录。',
                            ),
                            icon: 'procurementPhoto',
                          ),
                        ],
                      )
                    else
                      Text(
                        t(
                          'Изображения будут внутри файла .xlsx.',
                          '图片将嵌入 .xlsx 文件。',
                        ),
                      ),
                  ],
                ],
              ),
            ),
            footer: SpWorkflowButton(
              done
                  ? t('Готово', '完成')
                  : failed
                  ? t('Повторить экспорт', '重试导出')
                  : t('Скачать .xlsx с фото', '下载带图片的 .xlsx'),
              onPressed: busy
                  ? null
                  : done
                  ? () => Navigator.of(sheet).pop()
                  : save,
            ),
          ),
        );
      },
    ),
  );
}

Future<Uint8List> _exportPhoto(Uint8List source) async {
  final codec = await ui.instantiateImageCodec(
    source,
    targetWidth: 180,
    targetHeight: 180,
    allowUpscaling: false,
  );
  try {
    final image = (await codec.getNextFrame()).image;
    try {
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) throw StateError('Image encoding failed');
      return data.buffer.asUint8List();
    } finally {
      image.dispose();
    }
  } finally {
    codec.dispose();
  }
}
