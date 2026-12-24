import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:twoalogisticcabineuser/src/core/network/api_client.dart';
import 'package:twoalogisticcabineuser/src/core/persistence/shared_preferences_provider.dart';
import 'package:twoalogisticcabineuser/src/features/auth/data/auth_provider.dart';
import 'package:twoalogisticcabineuser/src/features/clients/application/client_codes_controller.dart';
import 'package:twoalogisticcabineuser/src/features/tracks/domain/photo_report_options.dart';
import 'package:twoalogisticcabineuser/src/features/tracks/presentation/add_tracks_dialog.dart';

class _Account extends AuthNotifier {
  @override
  AuthState build() => const AuthState(
    isLoggedIn: true,
    isLoading: false,
    clientId: 7,
    userDomain: 'test.invalid',
  );
}

// Both the Cargo home and Tracks list open this dialog. Keep the real tracking
// check, add-tracks repository, request serialization and receipt handling.
class _TrackApi extends Fake implements ApiClient {
  _TrackApi({this.standard, this.custom, this.change});
  String? standard;
  String? custom;
  final String? change;
  int loads = 0;
  final submissions = <Map<String, dynamic>>[];

  @override
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    expect(path, '/client/photo-report-options');
    expect(queryParameters, {'clientCode': 'A-001'});
    loads++;
    return Response<T>(
      statusCode: 200,
      requestOptions: RequestOptions(path: path),
      data:
          {
                'data': {
                  'supportsTrackBatch': true,
                  'standard': {
                    'enabled': standard != null,
                    'priceUsd': standard,
                  },
                  'custom': {'enabled': custom != null, 'priceUsd': custom},
                },
              }
              as T,
    );
  }

  @override
  Future<Response<T>> post<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    final body = data as Map<String, dynamic>;
    expect(body['clientCode'], 'A-001');
    final tracks = body['trackNumbers'] as List;
    final request = RequestOptions(path: path, data: body);
    if (path == '/client/tracks/tracking-check') {
      return Response<T>(
        statusCode: 200,
        requestOptions: request,
        data:
            {
                  'configured': true,
                  'checkAvailable': true,
                  'results': [
                    for (final code in tracks)
                      {'code': code, 'status': 'trackable'},
                  ],
                }
                as T,
      );
    }
    expect(path, '/client/tracks');
    final batch = body['batch'] as Map<String, dynamic>;
    submissions.add(batch);
    if (submissions.length == 1 && change != null) {
      throw DioException(
        requestOptions: request,
        type: DioExceptionType.badResponse,
        response: Response(
          statusCode: 409,
          requestOptions: request,
          data: {'code': change},
        ),
      );
    }
    return Response<T>(
      statusCode: 201,
      requestOptions: request,
      data:
          {
                'added': tracks.length,
                'photoReportsCreated': (batch['reports'] as List).length,
                'photoReportsSkipped': <String>[],
              }
              as T,
    );
  }
}

Future<void> _tap(WidgetTester tester, String label) async {
  final text = find.text(label).last;
  await tester.ensureVisible(text);
  await tester.pumpAndSettle();
  await tester.tap(text);
  await tester.pumpAndSettle();
}

Future<void> _open(
  WidgetTester tester,
  _TrackApi api, {
  String numbers = 'TRACK-A',
  bool zh = false,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(320, 844);
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        activeClientCodeProvider.overrideWithValue('A-001'),
        authProvider.overrideWith(_Account.new),
        sharedPreferencesProvider.overrideWithValue(prefs),
        apiClientProvider.overrideWithValue(api),
      ],
      child: MaterialApp(
        locale: Locale(zh ? 'zh' : 'ru'),
        supportedLocales: const [Locale('ru'), Locale('zh')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: Scaffold(
          body: Consumer(
            builder: (context, ref, _) => TextButton(
              onPressed: () => showAddTracksDialog(context, ref),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );
  await _tap(tester, 'open');
  await tester.enterText(find.byType(TextField), numbers);
  await tester.pump();
  await _tap(tester, zh ? '检查运单' : 'Проверить треки');
  await _tap(tester, zh ? '添加运单和拍照报告' : 'Добавить с фотоотчётом');
}

void main() {
  testWidgets('paid standard requires a selection and a price confirmation', (
    tester,
  ) async {
    final api = _TrackApi(standard: '2.35');
    await _open(tester, api);
    expect(find.text('Без фото'), findsOneWidget);
    expect(find.text('Стандартный · Бесплатно'), findsNothing);
    await _tap(tester, 'TRACK-A');
    await _tap(tester, 'Стандартный фотоотчёт');
    await _tap(tester, 'Выбрать');
    expect(find.text(r'Стандартный · $2,35'), findsOneWidget);
    final review = find.text('Проверить стоимость');
    await tester.ensureVisible(review);
    await tester.pumpAndSettle();
    await tester.tap(review);
    await tester.tap(review);
    await tester.pumpAndSettle();
    expect(find.text(r'Общая стоимость · $2,35'), findsOneWidget);
    expect(api.submissions, isEmpty);
    await _tap(tester, 'Добавить треки и запросы');
    expect(api.submissions.single['reports'], [
      {
        'trackNumber': 'TRACK-A',
        'reportType': 'standard',
        'expectedPriceUsd': '2.35',
      },
    ]);
    expect(find.text('Запрошено фотоотчётов: 1.'), findsOneWidget);
  });

  testWidgets('free custom still requires a task in Chinese', (tester) async {
    final api = _TrackApi(custom: '0.00');
    await _open(tester, api, zh: true);
    await _tap(tester, 'TRACK-A');
    await _tap(tester, '定制检查');
    final choose = find.widgetWithText(FilledButton, '选择');
    expect(tester.widget<FilledButton>(choose).onPressed, isNull);
    await tester.enterText(find.byType(TextField).last, '  检查标签  ');
    await tester.pump();
    await _tap(tester, '选择');
    expect(find.text('定制检查 · 免费'), findsOneWidget);
    expect(api.submissions, isEmpty);
    await _tap(tester, '添加运单和拍照报告');
    expect(api.submissions.single['reports'], [
      {
        'trackNumber': 'TRACK-A',
        'reportType': 'custom',
        'expectedPriceUsd': '0.00',
        'wish': '检查标签',
      },
    ]);
    expect(find.text('已请求 1 份报告。'), findsOneWidget);
  });

  testWidgets(
    'Back after 409 refreshes mixed prices, preserving the custom task',
    (tester) async {
      final api = _TrackApi(
        standard: '1.15',
        custom: '3.25',
        change: 'photo_report_price_changed',
      );
      await _open(tester, api, numbers: 'TRACK-A\nTRACK-B');
      expect(find.text('Бесплатный для всех'), findsNothing);
      await _tap(tester, 'TRACK-A');
      await _tap(tester, 'Стандартный фотоотчёт');
      await _tap(tester, 'Выбрать');
      await _tap(tester, 'TRACK-B');
      await _tap(tester, 'Проверка по заданию');
      await tester.enterText(find.byType(TextField).last, 'Проверьте бирку');
      await tester.pump();
      await _tap(tester, 'Выбрать');
      await _tap(tester, 'Проверить стоимость');
      expect(find.text(r'Общая стоимость · $4,40'), findsOneWidget);
      await _tap(tester, 'Добавить треки и запросы');
      expect(find.text('Обновить варианты'), findsOneWidget);
      api.standard = '2.25';
      await _tap(tester, 'Назад');
      expect(api.loads, 2);
      expect(find.text('Обновить варианты'), findsNothing);
      expect(find.text(r'Стандартный · $2,25'), findsOneWidget);
      await _tap(tester, 'Проверить стоимость');
      expect(find.text(r'Общая стоимость · $5,50'), findsOneWidget);
      expect(api.submissions, hasLength(1));
      await _tap(tester, 'Добавить треки и запросы');
      expect(
        api.submissions.last['requestId'],
        isNot(api.submissions.first['requestId']),
      );
      expect(api.submissions.last['reports'], [
        {
          'trackNumber': 'TRACK-A',
          'reportType': 'standard',
          'expectedPriceUsd': '2.25',
        },
        {
          'trackNumber': 'TRACK-B',
          'reportType': 'custom',
          'expectedPriceUsd': '3.25',
          'wish': 'Проверьте бирку',
        },
      ]);
    },
  );

  testWidgets('a disabled task cannot silently vanish from a mixed batch', (
    tester,
  ) async {
    final api = _TrackApi(
      standard: '0.00',
      custom: '2.50',
      change: 'photo_report_type_disabled',
    );
    await _open(tester, api, numbers: 'TRACK-A\nTRACK-B');
    await _tap(tester, 'TRACK-A');
    await _tap(tester, 'Проверка по заданию');
    await tester.enterText(find.byType(TextField).last, 'Проверьте размер');
    await tester.pump();
    await _tap(tester, 'Выбрать');
    await _tap(tester, 'Проверить стоимость');
    await _tap(tester, 'Добавить треки и запросы');
    api.custom = null;
    await _tap(tester, 'Обновить варианты');
    expect(find.text('Вариант недоступен. Выберите заново'), findsOneWidget);
    final button = find.widgetWithText(FilledButton, 'Выберите фотоотчёт');
    expect(tester.widget<FilledButton>(button).onPressed, isNull);
    expect(api.submissions, hasLength(1));
    await _tap(tester, 'Бесплатный для всех');
    await _tap(tester, 'Добавить с фотоотчётом');
    expect(find.text('Запрошено фотоотчётов: 2.'), findsOneWidget);
    expect(
      api.submissions.last['reports'],
      unorderedEquals([
        for (final number in ['TRACK-A', 'TRACK-B'])
          {
            'trackNumber': number,
            'reportType': 'standard',
            'expectedPriceUsd': '0.00',
          },
      ]),
    );
  });

  test('missing and malformed prices cannot be treated as free reports', () {
    for (final value in [null, '', 'not money', '0.000', '-2', '1000000.01']) {
      final option = PhotoReportOption.fromJson({
        'enabled': true,
        'priceUsd': value,
      });
      expect(option.enabled, isFalse, reason: 'price $value');
    }
  });
}
