import 'dart:async';
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_skeleton.dart';
import 'package:twoalogisticcabineuser/src/core/network/api_client.dart';
import 'package:twoalogisticcabineuser/src/core/network/api_config.dart';
import 'dart:ui' as ui;
import '../../helpers/pixso_render.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:twoalogisticcabineuser/src/features/help/presentation/help_ui.dart';
import 'package:twoalogisticcabineuser/src/features/photos/presentation/photo_viewer_screen.dart';
import 'package:twoalogisticcabineuser/src/features/news/data/news_provider.dart';
import 'package:twoalogisticcabineuser/src/features/news/domain/news_item.dart';
import 'package:twoalogisticcabineuser/src/features/news/presentation/news_detail_screen.dart';
import 'package:twoalogisticcabineuser/src/features/news/presentation/news_list_screen.dart';
import 'package:twoalogisticcabineuser/src/features/rules/data/rules_provider.dart';
import 'package:twoalogisticcabineuser/src/features/rules/domain/rule_item.dart';
import 'package:twoalogisticcabineuser/src/features/rules/presentation/rule_detail_screen.dart';
import 'package:twoalogisticcabineuser/src/features/rules/presentation/rules_screen.dart';
import 'package:twoalogisticcabineuser/src/features/tariffs/data/tariffs_provider.dart';
import 'package:twoalogisticcabineuser/src/features/tariffs/presentation/tariffs_screen.dart';

const _title =
    'Подробная инструкция по оформлению международной доставки, проверке товаров и получению посылки на складе';
const _content =
    '## Подготовка\n\nПроверьте адрес склада и код клиента перед оформлением заказа.\n\n## Получение\n\n1. Проверьте количество мест.\n2. Сохраните документы.\n\nИнформация должна оставаться доступной полностью.';
final _news = NewsItem(
  slug: '1',
  title: _title,
  excerpt: 'Краткая инструкция по получению и проверке посылок.',
  content: _content,
  publishedAt: DateTime(2026, 11, 9),
);
const _rule = RuleItem(
  slug: '1',
  title: _title,
  excerpt: 'Условия приёмки, хранения и выдачи.',
  content: _content,
  order: 1,
);

class _AuditPhotoApi extends ApiClient {
  _AuditPhotoApi(this.bytes);

  final List<int> bytes;

  @override
  Future<String> getMediaCacheIdentity() async => 'pixso-visual-fixture';

  @override
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async => Response<T>(
    data: bytes as T,
    statusCode: 200,
    requestOptions: RequestOptions(path: path),
  );

  @override
  Future<Response<T>> getWithProgress<T>(
    String path, {
    Options? options,
    required ProgressCallback onReceiveProgress,
  }) => get<T>(path, options: options);
}

void main() {
  setUpAll(() async {
    await (FontLoader(
      'MaterialIcons',
    )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
    await (FontLoader('CupertinoIcons')..addFont(
          rootBundle.load('packages/cupertino_icons/assets/CupertinoIcons.ttf'),
        ))
        .load();
    await initializeDateFormatting('ru');
    await initializeDateFormatting('zh');
    await loadPixsoFonts();
  });
  final frames = {
    'rules': '10:32932',
    'rule-detail': '10:33036',
    'news': '10:33139',
    'news-detail': '10:33180',
    'tariffs': '10:33469',
  };
  final pages = <String, Widget>{
    'news': const NewsListScreen(),
    'news-detail': const NewsDetailScreen(slug: '1'),
    'rules': const RulesScreen(),
    'rule-detail': const RuleDetailScreen(slug: '1'),
    'tariffs': const TariffsScreen(),
  };
  for (final scenario in [
    (440.0, 1.0, 'ru'),
    (390.0, 1.0, 'ru'),
    (320.0, 1.6, 'ru'),
    (390.0, 1.0, 'zh'),
    (320.0, 1.6, 'zh'),
  ]) {
    final (width, scale, locale) = scenario;
    for (final entry in pages.entries) {
      testWidgets('${entry.key} at ${width.toInt()}px $locale scale=$scale', (
        tester,
      ) async {
        tester.view.physicalSize = Size(width, 1000);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final boundary = GlobalKey();
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              newsListProvider.overrideWith((_) async => [_news, _news]),
              newsItemProvider('1').overrideWith((_) async => _news),
              rulesListProvider.overrideWith((_) async => [_rule]),
              ruleItemProvider('1').overrideWith((_) async => _rule),
              userTariffsProvider.overrideWith(
                (_) async => const UserTariffsData(
                  deliveryTariffs: [
                    UserDeliveryTariff(
                      id: 1,
                      name: 'Тариф для обычных грузов',
                      baseCost: 2,
                      weightTiers: [
                        UserWeightTier(
                          minWeight: 10,
                          maxWeight: 20,
                          pricePerKg: 2,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
            child: MaterialApp(
              locale: Locale(locale),
              supportedLocales: const [Locale('ru'), Locale('zh')],
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              theme: ThemeData(
                fontFamily: 'Gilroy',
                colorScheme: const ColorScheme.light(
                  primary: Color(0xFFF26F23),
                  secondary: Color(0xFFFFA552),
                ),
              ),
              home: MediaQuery(
                data: MediaQueryData(
                  size: Size(width, 1000),
                  textScaler: TextScaler.linear(scale),
                ),
                child: RepaintBoundary(
                  key: boundary,
                  child: Scaffold(
                    backgroundColor: const Color(0xFFF1EFE9),
                    body: entry.value,
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 800));
        await tester.pump();
        expect(tester.takeException(), isNull);
        if (width == 440) {
          await savePixsoRender(tester, boundary, frames[entry.key]!);
        }
        if (!entry.key.endsWith('detail') && width == 440) {
          final header = find.byType(HelpPageHeader);
          expect(tester.getSize(header), const Size(408, 46));
          expect(tester.getTopLeft(header).dx, 16);
        }
        if (entry.key.endsWith('detail')) {
          final fullTitle = tester.widget<Text>(find.text(_title).first);
          expect(fullTitle.maxLines, isNull);
          expect(fullTitle.overflow, isNot(TextOverflow.ellipsis));
        }
        final output = Platform.environment['REMEDIATION_RENDER_DIR'];
        if (output != null) {
          await tester.runAsync(() async {
            final image =
                await (boundary.currentContext!.findRenderObject()!
                        as RenderRepaintBoundary)
                    .toImage();
            final png = await image.toByteData(format: ui.ImageByteFormat.png);
            await Directory(output).create(recursive: true);
            await File(
              '$output/${entry.key}-${width.toInt()}-$locale-${scale.toStringAsFixed(1)}.png',
            ).writeAsBytes(png!.buffer.asUint8List());
            image.dispose();
          });
        }
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 5));
      });
    }
  }
  testWidgets(
    'news cover opens the article lightbox and closes back to reading',
    (tester) async {
      final boundary = GlobalKey();
      tester.view.physicalSize = const Size(440, 956);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final fixture = Platform.environment['PIXSO09_PHOTO'];
      final api = fixture == null
          ? null
          : _AuditPhotoApi(File(fixture).readAsBytesSync());
      Future<void> settleImage() async {
        if (api == null) {
          await tester.pumpAndSettle();
          return;
        }
        for (var attempt = 0; attempt < 4; attempt++) {
          await tester.pump(const Duration(milliseconds: 100));
          await tester.runAsync(() async {
            await Future<void>.delayed(const Duration(milliseconds: 35));
          });
        }
        await tester.pump();
      }

      final item = NewsItem(
        slug: 'photo',
        title: 'Как склад упаковывает хрупкие товары',
        excerpt: 'Что учесть при выборе упаковки для посуды.',
        content:
            'При сборке укажите, что груз хрупкий. Склад подберёт подходящую упаковку с учётом товара и количества мест.\n\nСтоимость упаковки можно посмотреть в тарифах и учесть в калькуляторе.',
        imageUrl: api == null
            ? 'https://example.invalid/warehouse.jpg'
            : ApiConfig.getMediaUrl('/uploads/pixso09.jpg'),
        publishedAt: DateTime(2026, 11, 20),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            newsItemProvider(item.slug).overrideWith((_) async => item),
            if (api != null) apiClientProvider.overrideWithValue(api),
          ],
          child: MaterialApp(
            theme: ThemeData.dark(),
            builder: (_, child) =>
                RepaintBoundary(key: boundary, child: child!),
            home: Scaffold(
              backgroundColor: const Color(0xFF1A1917),
              body: NewsDetailScreen(slug: item.slug),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final cover = find.bySemanticsLabel('Открыть фотографию');
      expect(tester.getSize(cover).height, 228);
      await settleImage();
      await savePixsoRender(tester, boundary, '10:33214');
      await tester.tap(cover);
      await settleImage();
      final viewer = find.byType(PhotoViewerScreen);
      expect(tester.widget<PhotoViewerScreen>(viewer).articlePhoto, isTrue);
      expect(ModalRoute.of(tester.element(viewer))?.opaque, isFalse);
      expect(find.byType(BackdropFilter), findsOneWidget);
      expect(find.text(item.title), findsNWidgets(2));
      if (api != null) {
        expect(find.byIcon(Icons.broken_image_outlined), findsNothing);
      }
      await savePixsoRender(tester, boundary, '10:36261');
      await tester.tap(find.byTooltip('Закрыть просмотр'));
      await tester.pumpAndSettle();
      expect(viewer, findsNothing);
      expect(find.text(item.title), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  for (final (screen, loading, failure, empty) in [
    (
      const NewsListScreen(),
      'Загружаем новости',
      'Не удалось загрузить новости',
      'Пока нет новостей',
    ),
    (
      const TariffsScreen(),
      'Загружаем тарифы',
      'Не удалось загрузить тарифы',
      'Тарифы не настроены',
    ),
    (
      const RulesScreen(),
      'Загружаем правила',
      'Не удалось загрузить правила',
      'Правила не найдены',
    ),
  ]) {
    testWidgets('$screen goes from loading through error to empty on retry', (
      tester,
    ) async {
      final boundary = GlobalKey();
      tester.view.physicalSize = const Size(440, 956);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final (loadingFrame, errorFrame, emptyFrame) = switch (screen) {
        NewsListScreen() => ('10:33395', '10:33429', '10:33363'),
        TariffsScreen() => ('10:33658', '10:33692', '10:34755'),
        _ => ('rules-loading', '10:33325', 'rules-empty'),
      };
      final pending = Completer<void>();
      var attempts = 0;
      Future<T> request<T>(T blank) async {
        if (++attempts == 1) await pending.future;
        return blank;
      }

      await tester.pumpWidget(
        ProviderScope(
          retry: (_, _) => null,
          overrides: [
            newsListProvider.overrideWith((_) => request(<NewsItem>[])),
            rulesListProvider.overrideWith((_) => request(<RuleItem>[])),
            userTariffsProvider.overrideWith(
              (_) => request(const UserTariffsData()),
            ),
          ],
          child: MaterialApp(
            theme: ThemeData(fontFamily: 'Gilroy'),
            builder: (_, child) =>
                RepaintBoundary(key: boundary, child: child!),
            home: Scaffold(
              backgroundColor: const Color(0xFFF1EFE9),
              body: screen,
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.byType(AppSkeleton), findsOneWidget);
      expect(
        tester.widget<AppSkeleton>(find.byType(AppSkeleton)).label,
        loading,
      );
      await savePixsoRender(tester, boundary, loadingFrame);
      pending.completeError(StateError('synthetic transport failure'));
      await tester.pumpAndSettle();
      expect(find.text(failure), findsOneWidget);
      await savePixsoRender(tester, boundary, errorFrame);
      expect(find.textContaining('synthetic transport failure'), findsNothing);
      await tester.tap(find.text('Повторить'));
      await tester.pumpAndSettle();
      expect(find.text(empty), findsOneWidget);
      await savePixsoRender(tester, boundary, emptyFrame);
      expect(attempts, 2);
      expect(tester.takeException(), isNull);
    });
  }
}
