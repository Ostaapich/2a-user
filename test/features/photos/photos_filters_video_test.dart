import '../../helpers/keyboard_acceptance.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:twoalogisticcabineuser/src/core/network/api_client.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_cached_media_image.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_input_decoration.dart';
import 'package:twoalogisticcabineuser/src/features/clients/application/client_codes_controller.dart';
import 'package:twoalogisticcabineuser/src/features/photos/data/photos_provider.dart';
import 'package:twoalogisticcabineuser/src/features/photos/domain/photo_item.dart';
import 'package:twoalogisticcabineuser/src/features/photos/presentation/photo_date_sheet.dart';
import 'package:twoalogisticcabineuser/src/features/photos/presentation/photo_viewer_screen.dart';
import 'package:twoalogisticcabineuser/src/features/photos/presentation/photos_screen.dart';

class _Api extends ApiClient {
  _Api({this.includePhoto = false});

  final bool includePhoto;
  final queries = <Map<String, dynamic>>[];
  DioExceptionType? failure;
  @override
  Future<String?> getToken() async => null;
  @override
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    queries.add(Map.of(queryParameters ?? {}));
    if (failure case final type?) {
      throw DioException(
        requestOptions: RequestOptions(path: path),
        type: type,
      );
    }
    final noMatches = queryParameters?['search'] == 'MISSING';
    return Response<T>(
      requestOptions: RequestOptions(path: path),
      statusCode: 200,
      data:
          {
                'total': noMatches
                    ? 0
                    : includePhoto
                    ? 2
                    : 1,
                'data': [
                  if (!noMatches && includePhoto)
                    {
                      'id': 'photo:11',
                      'url': '/report.jpg',
                      'mimeType': 'image/jpeg',
                      'trackNumber': 'TRACK-PHOTO',
                      'createdAt': '2026-11-09T11:00:00Z',
                    },
                  if (!noMatches)
                    {
                      'id': 'video:12',
                      'url': '/report.mp4',
                      'mimeType': 'video/mp4',
                      'trackNumber': 'TRACK-VIDEO',
                      'createdAt': '2026-11-09T10:00:00Z',
                    },
                ],
              }
              as T,
    );
  }
}

Future<void> _tick(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 5)),
    );
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Widget _app(_Api api, {String lang = 'ru', double textScale = 1}) =>
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        apiClientProvider.overrideWithValue(api),
        activeClientCodeProvider.overrideWithValue('TEST'),
        photosRealtimeBridgeProvider.overrideWith((ref) {}),
      ],
      child: MaterialApp(
        theme: ThemeData(
          fontFamily: 'Gilroy',
          brightness: lang == 'zh' ? Brightness.dark : Brightness.light,
        ),
        locale: Locale(lang),
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        supportedLocales: const [Locale('ru'), Locale('zh')],
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: const Scaffold(body: PhotosScreen()),
      ),
    );

void main() {
  setUpAll(() async {
    await loadKeyboardAcceptanceFonts();
    await initializeDateFormatting('ru');
    await initializeDateFormatting('zh');
  });

  testWidgets('typing and clearing before debounce keeps the gallery mounted', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final api = _Api();
    await tester.pumpWidget(_app(api));
    await _tick(tester);
    final field = find.byType(TextField);
    await tester.tap(field);
    await tester.pumpAndSettle();
    final grid = tester.widget<SliverGrid>(find.byType(SliverGrid));
    final initial = api.queries.length;
    for (final input in ['T', 'TR', 'TRA', 'TRACK']) {
      await tester.enterText(field, input);
      await tester.pump(const Duration(milliseconds: 45));
      expect(tester.widget<SliverGrid>(find.byType(SliverGrid)), same(grid));
    }
    await tester.tap(find.byTooltip('Очистить поиск'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byTooltip('Очистить поиск'), findsNothing);
    expect(api.queries, hasLength(initial));
    expect(tester.widget<SliverGrid>(find.byType(SliverGrid)), same(grid));
    await tester.enterText(field, ' TRACK ');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pump();
    expect(api.queries.last['search'], 'TRACK');
    await tester.pump(const Duration(milliseconds: 400));
    expect(api.queries, hasLength(initial + 1));
    await tester.pumpWidget(const SizedBox.shrink());
    await _tick(tester);
  });

  testWidgets('archive previews follow tile size and device pixel ratio', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    addTearDown(tester.view.reset);
    final api = _Api(includePhoto: true);
    for (final ratio in [2.0, 3.0]) {
      tester.view.devicePixelRatio = ratio;
      tester.view.physicalSize = const Size(360, 800) * ratio;
      await tester.pumpWidget(_app(api));
      await _tick(tester);
      final finder = find.byType(AppCachedMediaImage);
      final preview = tester.widget<AppCachedMediaImage>(finder);
      final pixels = tester.getSize(finder) * ratio;
      expect(preview.thumbnailSize, 720);
      expect(preview.coverDecode, (
        width: pixels.width.ceil(),
        height: pixels.height.ceil(),
        maxSide: 420,
      ));
    }
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('archive photos use the shared fullscreen viewer', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(_app(_Api(includePhoto: true)));
    await _tick(tester);
    await tester.tap(
      find.byWidgetPredicate(
        (widget) =>
            widget is Semantics &&
            widget.properties.label == 'Открыть фотоотчёт',
      ),
    );
    await _tick(tester);
    final finder = find.byType(PhotoViewerScreen);
    final viewer = tester.widget<PhotoViewerScreen>(finder);
    final route = ModalRoute.of(tester.element(finder));
    expect(route, isA<MaterialPageRoute<void>>());
    expect((route! as MaterialPageRoute<void>).fullscreenDialog, isTrue);
    expect(viewer.reportLightbox, isFalse);
    expect(viewer.item.trackingNumber, 'TRACK-PHOTO');
    expect(
      viewer.allPhotos?[viewer.initialIndex!].trackingNumber,
      'TRACK-PHOTO',
    );
    await tester.pumpWidget(const SizedBox());
    await _tick(tester);
    expect(tester.takeException(), isNull);
  });

  testWidgets('photo report actions follow the selected shipment', (t) async {
    final photos = [
      PhotoItem(
        url: '',
        date: DateTime(2026, 11, 20),
        trackingNumber: 'DEMO-01',
      ),
      PhotoItem(
        url: '',
        date: DateTime(2026, 11, 18),
        assemblyNumber: 'AC-205',
      ),
    ];
    await t.pumpWidget(
      ProviderScope(
        overrides: [apiClientProvider.overrideWithValue(_Api())],
        child: MaterialApp(
          home: Builder(
            builder: (context) {
              return Scaffold(
                body: TextButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => PhotoViewerScreen(
                        item: photos.first,
                        allPhotos: photos,
                        reportLightbox: true,
                      ),
                    ),
                  ),
                  child: const Text('Открыть'),
                ),
              );
            },
          ),
        ),
      ),
    );
    await t.tap(find.text('Открыть'));
    await _tick(t);
    expect(find.text('Трек: DEMO-01'), findsOneWidget);
    expect(find.text('1 / 2'), findsOneWidget);
    expect(find.byTooltip('Сохранить файл'), findsOneWidget);
    expect(find.byTooltip('Поделиться файлом'), findsOneWidget);
    await t.drag(find.byType(PageView), const Offset(-600, 0));
    await _tick(t);
    expect(find.text('ID сборки: AC-205'), findsOneWidget);
    expect(find.text('2 / 2'), findsOneWidget);
    await t.drag(find.byType(PageView), const Offset(600, 0));
    await _tick(t);
    expect(find.text('Трек: DEMO-01'), findsOneWidget);
    await t.tap(find.byTooltip('Закрыть просмотр'));
    await _tick(t);
    expect(find.byType(PhotoViewerScreen), findsNothing);
    expect(t.takeException(), isNull);
  });
  for (final width in [320.0, 390.0, 440.0]) {
    testWidgets('photos filters and video-only report at $width', (t) async {
      SharedPreferences.setMockInitialValues({});
      t.view.physicalSize = Size(width, 1000);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final api = _Api();
      await t.pumpWidget(_app(api));
      await _tick(t);
      final frame = find.byType(AppOutlinedInputFrame);
      expect(frame, findsOneWidget);
      expect(t.widget<AppOutlinedInputFrame>(frame).height, 46);
      final calendar = find.byTooltip('Выбрать дату');
      expect(t.getSize(calendar), const Size(84, 46));
      expect(t.getCenter(frame).dy, t.getCenter(calendar).dy);
      expect(api.queries, isNotEmpty);
      final video = find.byWidgetPredicate(
        (w) => w is Semantics && w.properties.label == 'Открыть видеоотчёт',
      );
      expect(video, findsOneWidget);
      if (width == 440) {
        expect(t.getRect(frame), const Rect.fromLTWH(16, 115, 316, 46));
        expect(t.getRect(calendar), const Rect.fromLTWH(340, 115, 84, 46));
        expect(t.getRect(video), const Rect.fromLTWH(16, 210, 199, 208));
      }
      expect(api.queries.last['includeVideos'], true);
      await t.enterText(find.byType(TextField), 'TRACK');
      await t.pump(const Duration(milliseconds: 400));
      await _tick(t);
      expect(api.queries.last['search'], 'TRACK');
      await t.tap(find.byTooltip('Очистить поиск'));
      await _tick(t);
      expect(api.queries.last['search'], isNull);
      await t.tap(calendar);
      await _tick(t);
      expect(find.byType(PhotoDateSheet), findsOneWidget);
      await t.tap(
        find.descendant(
          of: find.byType(PhotoDateSheet),
          matching: find.text('1'),
        ),
      );
      await t.tap(find.text('Показать'));
      await _tick(t);
      expect(api.queries.last['date'], isNotNull);
      expect(find.byTooltip('Сбросить дату'), findsOneWidget);
      expect(find.text('9 ноября 2026'), findsNothing);
      await t.tap(find.byTooltip('Сбросить дату'));
      await _tick(t);
      expect(api.queries.last['date'], isNull);
      await t.enterText(find.byType(TextField), 'MISSING');
      await t.pump(const Duration(milliseconds: 400));
      await _tick(t);
      expect(find.text('Ничего не найдено'), findsOneWidget);
      await t.tap(find.text('Сбросить фильтры'));
      await _tick(t);
      expect(api.queries.last['search'], isNull);
      expect(video, findsOneWidget);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      await _tick(t);
    });
  }

  testWidgets('gallery distinguishes offline from timeouts and retries', (
    t,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final api = _Api()..failure = DioExceptionType.connectionError;
    await t.pumpWidget(_app(api));
    await _tick(t);
    expect(find.text('Нет подключения к интернету'), findsOneWidget);
    api.failure = DioExceptionType.receiveTimeout;
    await t.tap(find.text('Повторить'));
    await _tick(t);
    expect(find.text('Сервер не ответил вовремя'), findsOneWidget);
    api.failure = null;
    await t.tap(find.text('Повторить'));
    await _tick(t);
    expect(find.text('TRACK-VIDEO'), findsOneWidget);
  });

  testWidgets('dark gallery and calendar fit Chinese text at 320', (t) async {
    SharedPreferences.setMockInitialValues({});
    t.view.physicalSize = const Size(320, 700);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(_app(_Api(), lang: 'zh', textScale: 1.3));
    await _tick(t);
    expect(find.text('照片报告'), findsOneWidget);
    expect(find.text('2026年11月9日'), findsOneWidget);
    await t.tap(find.byTooltip('选择日期'));
    await _tick(t);
    expect(find.text('照片报告日期'), findsOneWidget);
    expect(find.text('显示').hitTestable(), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
