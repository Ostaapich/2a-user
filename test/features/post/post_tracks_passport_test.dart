import 'dart:async';

import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:twoalogisticcabineuser/src/core/persistence/shared_preferences_provider.dart';
import 'package:twoalogisticcabineuser/src/features/post/data/post_recent_events.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogisticcabineuser/src/core/network/api_client.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_interface_style.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_skeleton.dart';
import 'package:twoalogisticcabineuser/src/features/post/data/post_api.dart';
import 'package:twoalogisticcabineuser/src/features/post/presentation/post_forms.dart';
import 'package:twoalogisticcabineuser/src/features/post/presentation/post_screen.dart';
import '../../helpers/pixso_render.dart';

const _overview = {
  'photoUsd': '3',
  'enabled': true,
  'codes': [
    {'id': 21, 'code': 'EX-1'},
  ],
};
const _track = {
  'id': 12,
  'trackNumber': 'YT7420186359218',
  'clientCodeId': 21,
  'createdAt': '2026-12-09T10:20:00Z',
  'declaration': [
    {
      'name': 'Кроссовки ASICS',
      'unitValueCny': 319,
      'quantity': 1,
      'productUrl': 'https://item.example.com/60812',
    },
  ],
};

class _Client extends Fake implements ApiClient {
  Completer<String>? translation;
  final queries = <PostRecord>[];
  final writes = <PostRecord>[];
  PostRecord overview = _overview;
  List<PostRecord> items = [_track];
  bool loseReply = false;
  bool fail = false;
  bool hasMore = false;
  Completer<void>? pending;
  Response<T> _response<T>(PostRecord data) => Response<T>(
    requestOptions: RequestOptions(path: '/client/post'),
    data: {'data': data} as T,
  );
  @override
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    expect(path, '/client/post');
    if (queryParameters == null) return _response<T>(overview);
    queries.add(queryParameters);
    if (pending != null) await pending!.future;
    if (fail) throw StateError('unavailable');
    return _response<T>({
      'items': items,
      'total': items.length + (hasMore ? 1 : 0),
      'hasMore': hasMore,
    });
  }

  @override
  Future<Response<T>> post<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    if (path == '/translate') {
      expect(data['direction'], 'ru-zh');
      return Response<T>(
        requestOptions: RequestOptions(path: path),
        data:
            {'translation': await (translation?.future ?? Future.value('商品'))}
                as T,
      );
    }
    expect(path, '/client/post');
    writes.add(data as PostRecord);
    if (loseReply) {
      items = [postRecord(data['track'])];
      throw DioException(
        requestOptions: RequestOptions(path: path),
        type: DioExceptionType.receiveTimeout,
      );
    }
    await Future<void>.delayed(const Duration(milliseconds: 90));
    if (data['action'] == 'passport') {
      overview = {
        ...overview,
        'passport': {
          'status': 'pending',
          'maskedInn': '••••••••9047',
          'maskedNumber': '•••• ••••01',
        },
      };
    }
    return _response<T>({'id': 1});
  }
}

Future<GlobalKey> _open(
  WidgetTester tester,
  _Client api, {
  AppInterfaceStyle style = AppInterfaceStyle.strict,
  bool passport = false,
  bool fromShipment = false,
  double width = 390,
  bool zh = false,
}) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final capture = GlobalKey();
  tester.view.devicePixelRatio = 1;
  final wide = width >= 760;
  tester.view.physicalSize = Size(
    width,
    wide ? (width >= 1120 ? 900 : 1112) : 844,
  );
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        postAccountProvider.overrideWithValue((1, 'test')),
        postOverviewProvider.overrideWith((ref) async => api.overview),
        apiClientProvider.overrideWithValue(api),
      ],
      child: MaterialApp(
        theme: ThemeData(extensions: [AppInterfaceTheme(style)]),
        locale: Locale(zh ? 'zh' : 'ru'),
        supportedLocales: const [Locale('ru'), Locale('zh')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        builder: (context, child) => RepaintBoundary(
          key: capture,
          child: MediaQuery(
            data: MediaQuery.of(context).copyWith(
              padding: wide
                  ? EdgeInsets.zero
                  : const EdgeInsets.only(top: 26, bottom: 15),
            ),
            child: child!,
          ),
        ),
        home: passport
            ? PostPassportScreen(fromShipment: fromShipment)
            : const PostScreen(initialTab: 'tracks'),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return capture;
}

void _expectPassportSelection({bool fromShipment = false}) {
  final selected = find.byWidgetPredicate(
    (widget) => widget is Semantics && widget.properties.selected == true,
  );
  Finder active(String tab) => find.ancestor(
    of: find.byKey(ValueKey('post.nav.$tab')),
    matching: selected,
    matchRoot: true,
  );
  expect(find.byKey(const ValueKey('post.nav.more')), findsNothing);
  expect(active('profile'), fromShipment ? findsNothing : findsOneWidget);
  expect(active('shipments'), fromShipment ? findsOneWidget : findsNothing);
}

Future<void> _type(WidgetTester tester, String key, String value) async {
  final field = find.byKey(ValueKey(key));
  await tester.ensureVisible(field);
  await tester.enterText(field, value);
  await tester.pumpAndSettle();
}

List<PostRecord> _rows() => [
  _track,
  {
    ..._track,
    'trackNumber': 'YT7420186356477',
    'receivedAt': '2026-12-11T01:30:00Z',
    'declaration': [
      {'name': 'Портативная колонка'},
    ],
  },
  {
    ..._track,
    'trackNumber': 'YT7420186352485',
    'shipmentId': 'id',
    'declaration': [
      {'name': 'Спортивные кроссовки'},
    ],
  },
];

void main() {
  testWidgets('Manual Chinese title wins over a late translation', (
    tester,
  ) async {
    final api = _Client()..translation = Completer<String>();
    await _open(tester, api);
    await tester.tap(find.text('Добавить трек'));
    await tester.pumpAndSettle();
    await _type(tester, 'post.track.name.0', 'Чашка');
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    await _type(tester, 'post.track.native.0', '茶杯');
    api.translation!.complete('杯子');
    await tester.pumpAndSettle();
    expect(find.text('茶杯'), findsOneWidget);
    expect(find.text('杯子'), findsNothing);
    expect(api.writes, isEmpty);
  });

  testWidgets(
    'Incomplete local draft survives reopening and clears after saving',
    (tester) async {
      final api = _Client()
        ..items = []
        ..loseReply = true;
      await _open(tester, api);
      Future<void> tap(Finder target) async {
        await tester.ensureVisible(target);
        await tester.tap(target);
        await tester.pumpAndSettle();
      }

      await tap(find.text('Добавить трек'));
      await _type(tester, 'post.track.number', 'CN555');
      await _type(tester, 'post.track.price.0', '12,');
      await tap(find.text('Сохранить черновик'));
      expect(api.writes, isEmpty);
      expect(find.textContaining('Черновик сохранён'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tap(find.text('Добавить трек'));
      await tap(find.text('Восстановить черновик'));
      expect(find.text('CN555'), findsOneWidget);
      expect(find.text('12,'), findsOneWidget);
      await _type(tester, 'post.track.name.0', 'Чашка');
      await _type(tester, 'post.track.price.0', '12,50');
      await tap(find.byKey(const ValueKey('post.track.submit')));
      expect(api.writes.single['track']['trackNumber'], 'CN555');
      expect(
        api.queries.any(
          (q) => q['clientCodeId'] == 21 && q['search'] == 'CN555',
        ),
        isTrue,
      );
      await tap(find.text('Добавить трек'));
      expect(find.text('Восстановить черновик'), findsNothing);
    },
  );

  testWidgets(
    'Store suggestion requires explicit confirmation and split quantity',
    (tester) async {
      final api = _Client()
        ..items = [
          {
            ..._track,
            'declaration': null,
            'suggestedDeclaration': [
              {
                'name': 'Чашка',
                'nativeName': '茶杯',
                'unitValueCny': 19.5,
                'quantity': '',
                'productUrl': 'https://example.test/cup',
              },
            ],
          },
        ];
      await _open(tester, api);
      await tester.tap(find.text(_track['trackNumber'] as String).first);
      await tester.pumpAndSettle();
      final edit = find.text('Проверить данные из Store');
      await tester.ensureVisible(edit);
      await tester.tap(edit);
      await tester.pumpAndSettle();
      expect(find.text('Чашка'), findsOneWidget);
      expect(find.text('茶杯'), findsOneWidget);
      expect(find.text('https://example.test/cup'), findsOneWidget);
      final button = find.byKey(const ValueKey('post.track.submit'));
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(api.writes, isEmpty);
      expect(find.text('От 1 до 1000'), findsOneWidget);
    },
  );

  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadPixsoFonts);
  for (final width in [390.0, 834.0, 1440.0]) {
    testWidgets(
      'POST tracks keep rows on refresh and hide them for a new filter at $width',
      (tester) async {
        final api = _Client()..pending = Completer<void>();
        final boundary = await _open(tester, api, width: width);
        expect(find.byType(AppSkeleton), findsWidgets);
        await savePixsoRender(
          tester,
          boundary,
          'post-tracks-loading-${width.toInt()}',
        );
        api.pending!.complete();
        await tester.pumpAndSettle();
        final product = find.text('Кроссовки ASICS');
        expect(product, findsWidgets);

        api.pending = Completer<void>();
        final refresh = tester
            .widget<RefreshIndicator>(find.byType(RefreshIndicator).first)
            .onRefresh();
        await tester.pump();
        expect(product, findsWidgets);
        expect(find.byType(AppSkeleton), findsNothing);
        api.pending!.complete();
        await refresh;
        await tester.pumpAndSettle();

        api.pending = Completer<void>();
        await tester.tap(find.text('На складе').first);
        await tester.pump();
        expect(product, findsNothing);
        expect(find.byType(AppSkeleton), findsWidgets);
        api.items = [];
        api.pending!.complete();
        await tester.pumpAndSettle();
        expect(find.byType(AppSkeleton), findsNothing);
        expect(product, findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('Only filter waiting tracks on a complete list at $width', (
      tester,
    ) async {
      final api = _Client()..items = _rows();
      await _open(tester, api, width: width);
      final waiting = find.text('Ожидаем');
      final available = find.text('Портативная колонка');
      final shipped = find.text('Спортивные кроссовки');
      expect(
        tester.getSize(
          find.ancestor(of: waiting, matching: find.byType(FilledButton)),
        ),
        Size(116, width == 390 ? 42 : 38),
      );
      final badge = find
          .ancestor(
            of: find.text('Ожидаем на складе').first,
            matching: find.byType(Container),
          )
          .first;
      final expected = switch (width) {
        390 => const Rect.fromLTWH(101, 340, 136, 25),
        834 => const Rect.fromLTWH(186, 357, 136, 25),
        _ => const Rect.fromLTWH(346, 365, 136, 25),
      };
      final bounds = tester.getRect(badge);
      if (kIsWeb) {
        // With the browser test font the badge grows to fit the label.
        expect(bounds.left, expected.left);
        expect(bounds.width, greaterThanOrEqualTo(expected.width));
        expect(bounds.height, greaterThanOrEqualTo(expected.height));
        expect(bounds.top, greaterThan(tester.getBottomLeft(waiting).dy));
        expect(bounds.bottom, lessThan(tester.getTopLeft(available).dy));
      } else {
        expect(bounds, expected);
      }
      await tester.tap(waiting);
      await tester.pumpAndSettle();
      expect(find.text('Кроссовки ASICS'), findsWidgets);
      expect(available, findsNothing);
      expect(shipped, findsNothing);
      await tester.tap(find.text('Все'));
      await tester.pumpAndSettle();
      expect(available, findsOneWidget);
      expect(shipped, findsOneWidget);
      await tester.tap(waiting);
      await tester.pumpAndSettle();
      if (width > 390) {
        await _type(tester, 'post.tracks.query', 'YT742');
        await tester.pump(const Duration(milliseconds: 350));
        await tester.pumpAndSettle();
        expect(api.queries.last['search'], 'YT742');
        expect(available, findsOneWidget);
        expect(waiting, findsNothing);
        await tester.tap(find.byTooltip('Очистить поиск'));
        await tester.pumpAndSettle();
        expect(api.queries.last.containsKey('search'), isFalse);
        await tester.tap(waiting);
        await tester.pumpAndSettle();
      }
      api.hasMore = true;
      await tester
          .widget<RefreshIndicator>(find.byType(RefreshIndicator).first)
          .onRefresh();
      await tester.pumpAndSettle();
      expect(waiting, findsNothing);
      expect(available, findsOneWidget);
      api.hasMore = false;
      final next = find.byTooltip('Дальше');
      await tester.ensureVisible(next);
      await tester.tap(next);
      await tester.pumpAndSettle();
      expect(api.queries.last['page'], 2);
      expect(waiting, findsNothing);
      final previous = find.byTooltip('Назад').last;
      await tester.ensureVisible(previous);
      await tester.tap(previous);
      await tester.pumpAndSettle();
      expect(api.queries.last['page'], 1);
      expect(waiting, findsOneWidget);
      expect(available, findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets('Waiting tracks can be cleared from an empty Chinese list', (
    tester,
  ) async {
    final api = _Client()..items = _rows().skip(1).toList();
    await _open(tester, api, width: 320, zh: true);
    await tester.tap(find.text('待入库'));
    await tester.pumpAndSettle();
    expect(find.text('暂无待入库的运单'), findsOneWidget);
    await tester.tap(find.text('全部'));
    await tester.pumpAndSettle();
    expect(find.text('Портативная колонка'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  for (final (
        style,
        width,
        listId,
        detailId,
        formId,
        passportId,
        editorId,
        savedId,
      )
      in [
        (
          AppInterfaceStyle.strict,
          1440.0,
          204734,
          204899,
          205019,
          206694,
          206786,
          206900,
        ),
        (
          AppInterfaceStyle.bubble,
          1440.0,
          211970,
          212135,
          212255,
          213930,
          214022,
          214136,
        ),
        (
          AppInterfaceStyle.strict,
          834.0,
          208387,
          208518,
          208638,
          210249,
          210341,
          210455,
        ),
        (
          AppInterfaceStyle.bubble,
          834.0,
          215623,
          215754,
          215874,
          217485,
          217577,
          217691,
        ),
      ]) {
    testWidgets('wide POST tracks, detail and form $style $width', (
      tester,
    ) async {
      final api = _Client()..items = _rows();
      final capture = await _open(tester, api, style: style, width: width);
      Future<void> render(int id) => savePixsoRender(
        tester,
        capture,
        id.toString(),
        environmentKey: 'POST_WIDE_RENDER_DIR',
      );
      await render(listId);
      final desktop = width == 1440;
      expect(find.text('Кроссовки ASICS'), findsNWidgets(desktop ? 2 : 1));
      if (desktop) {
        await tester.tap(find.text('Портативная колонка'));
        await tester.pumpAndSettle();
        expect(find.text('Портативная колонка'), findsNWidgets(2));
        await tester.tap(find.text('Кроссовки ASICS'));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.text('Кроссовки ASICS').last);
      await tester.pumpAndSettle();
      expect(find.text('Карточка трека'), findsOneWidget);
      await render(detailId);
      await tester.tap(find.text('Запросить фотоотчёт'));
      await tester.pumpAndSettle();
      expect(find.text('Оформить с фотоотчётом'), findsNothing);
      expect(find.text(r'$3,00'), findsOneWidget);
      await render(switch (detailId) {
        204899 => 205142,
        212135 => 212378,
        208518 => 208761,
        _ => 215997,
      });
      await tester.tap(find.text('Вернуться к треку'));
      await tester.pumpAndSettle();
      expect(api.writes, isEmpty);
      await tester.tap(find.text('Назад'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Добавить трек'));
      await tester.pumpAndSettle();
      await _type(tester, 'post.track.number', 'YT7420186359218');
      await _type(tester, 'post.track.name.0', 'Кроссовки ASICS');
      await _type(tester, 'post.track.price.0', '319,00');
      await render(formId);
      expect(api.writes, isEmpty);
      expect(tester.takeException(), isNull);
    });
    testWidgets(
      'wide POST passport from checkout keeps shipments selected $style $width',
      (tester) async {
        await _open(
          tester,
          _Client(),
          style: style,
          width: width,
          passport: true,
          fromShipment: true,
        );
        _expectPassportSelection(fromShipment: true);
        expect(tester.takeException(), isNull);
      },
    );
    testWidgets('wide POST passport $style $width', (tester) async {
      final api = _Client();
      final capture = await _open(
        tester,
        api,
        style: style,
        width: width,
        passport: true,
      );
      _expectPassportSelection();
      await savePixsoRender(
        tester,
        capture,
        passportId.toString(),
        environmentKey: 'POST_WIDE_RENDER_DIR',
      );
      await tester.tap(find.text('Заполнить данные'));
      await tester.pumpAndSettle();
      _expectPassportSelection();
      await _type(tester, 'post.passport.familyName', 'Петрова');
      await _type(tester, 'post.passport.givenName', 'Анна');
      await savePixsoRender(
        tester,
        capture,
        editorId.toString(),
        environmentKey: 'POST_WIDE_RENDER_DIR',
      );
      await tester.tap(find.text('Отмена'));
      await tester.pumpAndSettle();
      expect(find.text('Заполнить данные'), findsOneWidget);
      expect(api.writes, isEmpty);
      await tester.tap(find.text('Заполнить данные'));
      await tester.pumpAndSettle();
      for (final (id, value) in [
        ('familyName', 'Петрова'),
        ('givenName', 'Анна'),
        ('middleName', 'Сергеевна'),
        ('inn', '123456789047'),
        ('series', '0000'),
        ('number', '000001'),
        ('issuedOn', '16.06.2018'),
      ]) {
        await _type(tester, 'post.passport.$id', value);
      }
      await tester.ensureVisible(find.byType(Checkbox));
      await tester.tap(find.byType(Checkbox));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Сохранить данные'));
      await tester.tap(find.text('Сохранить данные'));
      await tester.pumpAndSettle();
      _expectPassportSelection();
      expect(api.writes.single['consent'], isTrue);
      expect(find.text('•••• ••••01'), findsOneWidget);
      expect(find.text('000001'), findsNothing);
      await savePixsoRender(
        tester,
        capture,
        savedId.toString(),
        environmentKey: 'POST_WIDE_RENDER_DIR',
      );
      expect(tester.takeException(), isNull);
    });
  }
  for (final style in AppInterfaceStyle.values) {
    testWidgets(
      'Mobile track photo report has an explicit price and opens checkout only after arrival $style',
      (tester) async {
        final api = _Client();
        final key = await _open(tester, api, style: style);
        await tester.tap(find.text('Кроссовки ASICS'));
        await tester.pumpAndSettle();
        final button = find.text('Запросить фотоотчёт');
        await tester.ensureVisible(button);
        await tester.tap(button);
        await tester.pumpAndSettle();
        await savePixsoRender(
          tester,
          key,
          style == AppInterfaceStyle.bubble ? '222711' : '211662',
          environmentKey: 'POST_WIDE_RENDER_DIR',
        );
        expect(find.text(r'$3,00'), findsOneWidget);
        expect(find.text('Оформить с фотоотчётом'), findsNothing);
        expect(api.writes, isEmpty);
        expect(tester.takeException(), isNull);
      },
    );
    testWidgets('Photo report opens a draft with the received track $style', (
      tester,
    ) async {
      final api = _Client()
        ..items = [
          {..._track, 'receivedAt': '2026-12-11T01:30:00Z'},
        ];
      await _open(tester, api, style: style, width: 1440);
      await tester.tap(find.text('Запросить фотоотчёт'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Оформить с фотоотчётом'));
      await tester.pumpAndSettle();
      expect(find.text('Оформление отправки'), findsOneWidget);
      expect(find.text('Кроссовки ASICS'), findsOneWidget);
      expect(api.writes, isEmpty);
      expect(tester.takeException(), isNull);
    });
  }
  for (final style in AppInterfaceStyle.values) {
    testWidgets('server tracks, detail, search and availability $style', (
      tester,
    ) async {
      final api = _Client()..items = _rows();
      final capture = await _open(tester, api, style: style);
      await savePixsoRender(
        tester,
        capture,
        style == AppInterfaceStyle.bubble ? '34:221687' : '34:210686',
        environmentKey: 'POST_FORM_RENDER_DIR',
      );
      expect(find.text('Ожидаем на складе'), findsOneWidget);
      expect(find.text('В отправке'), findsOneWidget);
      await tester.tap(find.text('Кроссовки ASICS'));
      await tester.pumpAndSettle();
      expect(find.text('Карточка трека'), findsOneWidget);
      expect(find.text('¥ 319,00'), findsOneWidget);
      expect(find.text('Трек добавлен'), findsOneWidget);
      await tester.tap(find.byTooltip('Назад'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Поиск по трек-номеру'));
      await tester.pumpAndSettle();
      await _type(tester, 'post.tracks.query', 'YT742');
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      expect(api.queries.last['search'], 'YT742');
      await tester.tap(find.byTooltip('Назад'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('На складе').first);
      await tester.pumpAndSettle();
      expect(api.queries.last['available'], '1');
      expect(api.queries.last.containsKey('search'), isFalse);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'passport intro, invalid length, consent, one submission, masks $style',
      (tester) async {
        final api = _Client();
        final capture = await _open(tester, api, style: style, passport: true);
        await savePixsoRender(
          tester,
          capture,
          style == AppInterfaceStyle.bubble ? '34:223402' : '34:212323',
          environmentKey: 'POST_FORM_RENDER_DIR',
        );
        expect(find.byType(TextFormField), findsNothing);
        expect(find.text('Ещё'), findsOneWidget);
        await tester.tap(find.text('Заполнить данные'));
        await tester.pumpAndSettle();
        expect(find.text('Ещё'), findsNothing);
        for (final (id, value) in [
          ('familyName', 'Петрова'),
          ('givenName', 'Анна'),
          ('middleName', 'Сергеевна'),
          ('inn', '123'),
          ('series', '0000'),
          ('number', '000001'),
          ('issuedOn', '16.06.2018'),
        ]) {
          await _type(tester, 'post.passport.$id', value);
        }
        await tester.tap(find.text('Сохранить данные'));
        await tester.pumpAndSettle();
        expect(api.writes, isEmpty);
        await tester.tap(find.byType(Checkbox));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Сохранить данные'));
        await tester.pumpAndSettle();
        expect(find.text('Проверьте количество цифр в ИНН'), findsOneWidget);
        expect(api.writes, isEmpty);
        await _type(tester, 'post.passport.inn', '123456789012');
        await tester.tap(find.text('Сохранить данные'));
        await tester.pumpAndSettle();
        expect(find.text('Проверьте ИНН'), findsOneWidget);
        expect(api.writes, isEmpty);
        await _type(tester, 'post.passport.inn', '123456789047');
        await tester.tap(find.text('Сохранить данные'));
        await tester.tap(find.text('Сохранить данные'));
        await tester.pumpAndSettle();
        expect(api.writes.single['consent'], isTrue);
        expect(api.writes.single['passport']['issuedOn'], '2018-06-16');
        expect(find.text('На проверке'), findsOneWidget);
        expect(find.text('•••• ••••01'), findsOneWidget);
        expect(find.text('000001'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
    testWidgets(
      'duplicate number offers existing declaration without overwriting it $style',
      (tester) async {
        final api = _Client();
        final capture = await _open(tester, api, style: style);
        await tester.tap(find.text('Добавить трек'));
        await tester.pumpAndSettle();
        await _type(tester, 'post.track.number', 'YT7420186359218');
        await _type(tester, 'post.track.name.0', 'Кроссовки ASICS');
        await _type(tester, 'post.track.price.0', '319,00');
        await _type(
          tester,
          'post.track.url.0',
          'https://item.example.com/60812',
        );
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pumpAndSettle();
        await savePixsoRender(
          tester,
          capture,
          style == AppInterfaceStyle.bubble ? '34:222238' : '34:211207',
          environmentKey: 'POST_FORM_RENDER_DIR',
        );
        final button = find.byKey(const ValueKey('post.track.submit'));
        await tester.ensureVisible(button);
        await tester.tap(button);
        await tester.pumpAndSettle();
        expect(find.text('Этот трек уже добавлен'), findsOneWidget);
        expect(api.writes, isEmpty);
        await tester.tap(find.text('Открыть существующий трек'));
        await tester.pumpAndSettle();
        expect(find.text('Товар в треке'), findsOneWidget);
        expect(api.writes, isEmpty);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('compact Chinese track list retries and adds once', (
    tester,
  ) async {
    final api = _Client()
      ..fail = true
      ..items = [];
    await _open(
      tester,
      api,
      style: AppInterfaceStyle.bubble,
      width: 320,
      zh: true,
    );
    expect(find.text('unavailable'), findsNothing);
    api.fail = false;
    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('添加运单'));
    await tester.pumpAndSettle();
    await _type(tester, 'post.track.number', 'cn123');
    await _type(tester, 'post.track.name.0', 'Товар');
    await _type(tester, 'post.track.price.0', '12,50');
    final button = find.byKey(const ValueKey('post.track.submit'));
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(api.writes.single['track']['trackNumber'], 'CN123');
    expect(api.writes.single['track']['declaration'][0]['nativeName'], '商品');
    expect(api.writes.single['track']['declaration'][0]['unitValueCny'], 12.5);
    expect(tester.takeException(), isNull);
  });
}
