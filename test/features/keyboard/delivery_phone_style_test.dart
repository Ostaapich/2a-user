import 'package:twoalogisticcabineuser/src/app/theme/app_theme.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_colors.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_interface_style.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_input_decoration.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_toast.dart';
import 'package:twoalogisticcabineuser/src/core/ui/phone_input_field.dart';
import 'package:phone_form_field/phone_form_field.dart';
import 'package:dio/dio.dart';
import 'package:twoalogisticcabineuser/src/core/network/api_client.dart';
import '../../helpers/keyboard_acceptance.dart';
import '../../helpers/pixso_render.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_keyboard_dismiss.dart';
import 'package:twoalogisticcabineuser/src/features/auth/data/auth_provider.dart';
import 'package:twoalogisticcabineuser/src/features/clients/application/client_codes_controller.dart';
import 'package:twoalogisticcabineuser/src/features/tracks/data/tracks_provider.dart';
import 'package:twoalogisticcabineuser/src/features/tracks/domain/track_item.dart';
import 'package:twoalogisticcabineuser/src/features/tracks/presentation/tracks_screen.dart';

class _NoNetworkApi extends ApiClient {
  @override
  Future<String?> getToken() async => null;
  @override
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async => throw StateError('Unexpected fixture read: $path');
  @override
  Future<Response<T>> post<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async => throw StateError('Unexpected fixture mutation: $path');
}

class _DeliveryApi extends _NoNetworkApi {
  final historyRequests = <Map<String, dynamic>>[];
  final updates = <Map<String, dynamic>>[];
  bool methodLocked = false;
  bool tariffChanged = false;
  bool directory = false;

  @override
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    if (directory && path == '/transport-companies') {
      return Response<T>(
        requestOptions: RequestOptions(path: path),
        statusCode: 200,
        data:
            {
                  'data': [
                    {'id': 1, 'name': 'СДЭК', 'isActive': true},
                    {'id': 2, 'name': 'ПЭК', 'isActive': true},
                    {'id': 3, 'name': 'Архив', 'isActive': false},
                  ],
                }
                as T,
      );
    }
    if (path != '/assemblies') {
      return super.get<T>(
        path,
        queryParameters: queryParameters,
        options: options,
      );
    }
    historyRequests.add({...?queryParameters});
    return Response<T>(
      requestOptions: RequestOptions(path: path),
      statusCode: 200,
      data:
          {
                'assemblies': [
                  {
                    'id': 41,
                    'number': 'ASM-TRANSPORT',
                    'name': 'Предыдущая отправка',
                    'status': 'delivered',
                    'deliveryMethod': 'transport_company',
                    'transportCompanyName': 'ПЭК',
                    'recipientName': 'Анна Получатель',
                    'recipientPhone': '+79997654321',
                    'recipientCity': 'Казань',
                    'deliveryDeclaredValueKopeks': 199000,
                  },
                  {
                    'id': 40,
                    'number': 'ASM-PICKUP',
                    'status': 'delivered',
                    'deliveryMethod': 'self_pickup',
                  },
                ],
                'pagination': {'total': 2},
              }
              as T,
    );
  }

  @override
  Future<Response<T>> patch<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    expect(path, '/assemblies/43');
    updates.add(Map<String, dynamic>.from(data as Map));
    if (methodLocked || tariffChanged) {
      final request = RequestOptions(path: path);
      throw DioException(
        requestOptions: request,
        type: DioExceptionType.badResponse,
        response: Response<dynamic>(
          requestOptions: request,
          statusCode: 409,
          data: {
            'code': tariffChanged
                ? 'FORWARDING_DELIVERY_CHANGED'
                : 'ASSEMBLY_DELIVERY_METHOD_LOCKED',
          },
        ),
      );
    }
    return Response<T>(
      requestOptions: RequestOptions(path: path),
      statusCode: 200,
    );
  }
}

class _DeliveryHistoryAuth extends AuthNotifier {
  @override
  AuthState build() =>
      const AuthState(isLoggedIn: true, isLoading: false, clientId: 99);
}

class _ReadOnlyTrackService extends TracksApiService {
  _ReadOnlyTrackService(super.ref);
  @override
  Future<TrackReturnInfo?> getTrackReturn(int trackId) async => null;
}

Future<void> _pumpTrack(
  WidgetTester tester,
  TargetPlatform platform, {
  TrackAssembly? assembly,
  bool orphan = false,
  GlobalKey? captureKey,
  double width = 390,
  ApiClient? api,
  bool signedIn = false,
  Locale locale = const Locale('ru'),
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, width == 320 ? 640 : 844);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetViewInsets);
  final now = DateTime(2026, 11, 10);
  final track = TrackItem(
    id: 42,
    code: 'GAP-TRACK',
    status: orphan ? 'В ожидании' : 'На складе',
    statusCode: orphan ? 'pending' : 'in_warehouse',
    date: now,
    createdAt: now,
    updatedAt: now,
    groupId: assembly?.id.toString(),
    assembly: assembly,
  );
  final tracks = [
    track,
    if (orphan)
      TrackItem(
        id: 44,
        code: 'GAP-OTHER',
        status: 'В ожидании',
        statusCode: 'pending',
        date: now,
        createdAt: now,
        updatedAt: now,
      ),
  ];
  final embedded = TracksScreen.embedded(
    tracks: tracks,
    asAssembly: assembly != null,
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        apiClientProvider.overrideWithValue(api ?? _NoNetworkApi()),
        if (signedIn) authProvider.overrideWith(_DeliveryHistoryAuth.new),
        activeClientCodeProvider.overrideWithValue('2A-TEST'),
        trackStatusesProvider.overrideWith((ref) async => const []),
        assemblyStatusesProvider.overrideWith((ref) async => const []),
        tracksApiServiceProvider.overrideWith(_ReadOnlyTrackService.new),
      ],
      child: MaterialApp(
        theme: captureKey == null
            ? ThemeData(fontFamily: 'Gilroy', platform: platform)
            : AppTheme.lightWithColors(
                BrandColors.fromHex(null, null, themePreset: 6),
                style: width == 320
                    ? AppInterfaceStyle.bubble
                    : AppInterfaceStyle.strict,
              ).copyWith(platform: platform),
        locale: locale,
        supportedLocales: const [Locale('ru'), Locale('zh')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        builder: (context, child) => RepaintBoundary(
          key: captureKey,
          child: AppKeyboardDismissRegion(child: child!),
        ),
        home: Scaffold(
          body: orphan ? SingleChildScrollView(child: embedded) : embedded,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _openAction(WidgetTester tester, String label) async {
  final action = find.byKey(ValueKey('client-track-action-$label'));
  expect(action, findsOneWidget);
  await tester.ensureVisible(action);
  await tester.pump();
  await tester.tap(action);
  await tester.pumpAndSettle();
}

Future<void> _openInlineDelivery(WidgetTester tester) async {
  await tester.tap(find.text('ASM-PHONE').first);
  await tester.pumpAndSettle();
  final tab = find.text('Доставка').last;
  await tester.ensureVisible(tab);
  await tester.tap(tab);
  await tester.pumpAndSettle();
}

Future<void> _selectDeliveryMethod(
  WidgetTester tester, {
  required bool inline,
  required bool transport,
}) async {
  final method = inline
      ? find.byKey(
          ValueKey(
            'assembly-delivery-option-${transport ? 'transport_company' : 'self_pickup'}',
          ),
        )
      : find.text(
          transport
              ? 'Передадим груз выбранной ТК'
              : 'Забрать груз на терминале склада',
        );
  await tester.ensureVisible(method);
  await tester.tap(method);
  await tester.pumpAndSettle();
}

TrackAssembly _assembly({
  String status = 'ready_for_pickup',
  int? declaredValueKopeks,
  String? transportCompanyName = 'СДЭК',
}) => TrackAssembly.fromJson({
  'id': 43,
  'number': 'ASM-PHONE',
  'status': status,
  'deliveryMethod': 'transport_company',
  'recipientName': 'Клиент',
  'recipientPhone': '+79991234567',
  'recipientCity': 'Москва',
  'transportCompanyName': transportCompanyName,
  'trackCount': 1,
  'deliveryDeclaredValueKopeks': declaredValueKopeks,
});

const _declaredValueKey = ValueKey('assembly-delivery-declared-value');
const _historyKey = ValueKey('assembly-delivery-history');

const _assemblyWithoutDelivery = TrackAssembly(
  id: 43,
  number: 'ASM-PHONE',
  status: 'shipped',
  trackCount: 1,
);

Finder _field(String hint) => find.byWidgetPredicate(
  (widget) => widget is TextField && widget.decoration?.hintText == hint,
);
Finder _frame(Finder field) => find
    .ancestor(of: field, matching: find.byType(AppGradientInputFrame))
    .first;
void _sameFrame(WidgetTester tester, {required bool inline}) {
  if (inline) {
    Finder frame(String label) => find.descendant(
      of: _field(label),
      matching: find.byType(InputDecorator),
    );
    final phone = frame('Телефон получателя');
    for (final label in ['ФИО получателя', 'Адрес']) {
      final adjacent = frame(label);
      expect(tester.getSize(phone), tester.getSize(adjacent));
      final decoration = tester.widget<InputDecorator>(phone).decoration;
      final other = tester.widget<InputDecorator>(adjacent).decoration;
      expect(decoration.enabledBorder, other.enabledBorder);
      expect(decoration.focusedBorder, other.focusedBorder);
      expect(decoration.fillColor, other.fillColor);
    }
    return;
  }
  final phone = _frame(_field('Телефон получателя'));
  final name = _frame(_field('ФИО получателя'));
  final address = _frame(_field('Адрес'));
  expect(tester.getSize(phone).height, tester.getSize(name).height);
  expect(tester.getSize(phone).height, tester.getSize(address).height);
  BoxDecoration decoration(Finder frame) =>
      tester
              .widget<DecoratedBox>(
                find
                    .descendant(of: frame, matching: find.byType(DecoratedBox))
                    .first,
              )
              .decoration
          as BoxDecoration;
  expect(decoration(phone).gradient, decoration(name).gradient);
  expect(decoration(phone).borderRadius, decoration(name).borderRadius);
  expect(
    tester.widget<AppGradientInputFrame>(phone).borderWidth,
    tester.widget<AppGradientInputFrame>(name).borderWidth,
  );
}

const _rbPolicy = {
  'mode': 'transport_company',
  'companyIds': [8],
  'allowCustom': false,
  'destination': 'warehouse',
  'warehouseAddress': 'Минск, ул. Тестовая, 5, склад 2',
  'companies': [
    {'id': 8, 'name': 'РБ'},
  ],
};

TrackAssembly _restrictedAssembly(Map<String, dynamic> policy) =>
    TrackAssembly.fromJson({
      'id': 43,
      'number': 'ASM-PHONE',
      'status': 'shipped',
      'trackCount': 1,
      'tariffId': '31',
      'forwardingPolicy': policy,
    });

void main() {
  setUpAll(() async {
    await initializeDateFormatting('ru');
    await loadPixsoFonts();
  });
  for (final inline in [false, true]) {
    testWidgets(
      'fixed warehouse and company survive recipient history, inline=$inline',
      (tester) async {
        final api = _DeliveryApi()..directory = true;
        final key = GlobalKey();
        await _pumpTrack(
          tester,
          TargetPlatform.iOS,
          assembly: _restrictedAssembly(_rbPolicy),
          api: api,
          signedIn: true,
          width: inline ? 390 : 320,
          captureKey: key,
        );
        if (inline) {
          await _openInlineDelivery(tester);
        } else {
          await _openAction(tester, 'Доставка');
        }
        expect(find.text('Самовывоз'), findsNothing);
        expect(find.text('РБ'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('delivery-choose-company')),
          findsNothing,
        );
        expect(find.byTooltip('Скопировать адрес склада'), findsOneWidget);
        expect(_field('Адрес'), findsNothing);
        final history = find.byKey(_historyKey);
        await savePixsoRender(
          tester,
          key,
          'rb-warehouse-$inline',
          environmentKey: 'ASSEMBLY_RENDER_DIR',
        );
        await tester.ensureVisible(history);
        await tester.pumpAndSettle();
        await tester.tap(history);
        await tester.pumpAndSettle();
        expect(find.text('Самовывоз'), findsNothing);
        expect(find.text('ПЭК'), findsNothing);
        expect(find.textContaining('Казань'), findsNothing);
        await tester.tap(
          find.byKey(const ValueKey('assembly-delivery-history-ASM-TRANSPORT')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Анна Получатель'), findsOneWidget);
        expect(find.text('Минск, ул. Тестовая, 5, склад 2'), findsOneWidget);
        final save = find.text(inline ? 'Сохранить доставку' : 'Сохранить');
        await tester.ensureVisible(save);
        await tester.tap(save);
        await tester.pumpAndSettle();
        expect(api.updates.single, {
          'deliveryMethod': 'transport_company',
          'transportCompanyName': 'РБ',
          'recipientName': 'Анна Получатель',
          'recipientPhone': '+79997654321',
          'recipientCity': 'Минск, ул. Тестовая, 5, склад 2',
          'expectedTariffId': 31,
        });
        AppToast.hide();
      },
    );
    testWidgets(
      'single company at the door keeps the address editable, inline=$inline',
      (tester) async {
        final api = _DeliveryApi();
        final key = GlobalKey();
        await _pumpTrack(
          tester,
          TargetPlatform.iOS,
          assembly: _restrictedAssembly({
            ..._rbPolicy,
            'destination': 'address',
            'warehouseAddress': null,
          }),
          api: api,
          signedIn: true,
          width: 390,
          captureKey: key,
        );
        if (inline) {
          await _openInlineDelivery(tester);
        } else {
          await _openAction(tester, 'Доставка');
        }
        expect(find.text('Самовывоз'), findsNothing);
        expect(find.text('РБ'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('delivery-choose-company')),
          findsNothing,
        );
        expect(find.byTooltip('Скопировать адрес склада'), findsNothing);
        expect(tester.widget<TextField>(_field('Адрес')).enabled, isNot(false));
        await savePixsoRender(
          tester,
          key,
          'rb-address-$inline',
          environmentKey: 'ASSEMBLY_RENDER_DIR',
        );
        final history = find.byKey(_historyKey);
        await tester.ensureVisible(history);
        await tester.tap(history);
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('assembly-delivery-history-ASM-TRANSPORT')),
        );
        await tester.pumpAndSettle();
        await tester.ensureVisible(_field('Адрес'));
        await tester.enterText(_field('Адрес'), 'Минск, ул. Тестовая, 9');
        tester.testTextInput.hide();
        await tester.pumpAndSettle();
        final save = find.text(inline ? 'Сохранить доставку' : 'Сохранить');
        await tester.ensureVisible(save);
        await tester.tap(save);
        await tester.pumpAndSettle();
        expect(api.updates.single['transportCompanyName'], 'РБ');
        expect(api.updates.single['recipientCity'], 'Минск, ул. Тестовая, 9');
        AppToast.hide();
      },
    );
    testWidgets('restricted list and editable home address, inline=$inline', (
      tester,
    ) async {
      final api = _DeliveryApi()..directory = true;
      await _pumpTrack(
        tester,
        TargetPlatform.android,
        assembly: _restrictedAssembly({
          ..._rbPolicy,
          'destination': 'address',
          'warehouseAddress': null,
          'companyIds': [8, 9],
          'companies': [
            {'id': 8, 'name': 'РБ'},
            {'id': 9, 'name': 'Виктория'},
          ],
        }),
        api: api,
        signedIn: true,
        width: 320,
      );
      if (inline) {
        await _openInlineDelivery(tester);
      } else {
        await _openAction(tester, 'Доставка');
      }
      expect(find.text('Самовывоз'), findsNothing);
      final choose = find.byKey(const ValueKey('delivery-choose-company'));
      await tester.ensureVisible(choose);
      await tester.tap(choose);
      await tester.pumpAndSettle();
      expect(find.text('ПЭК'), findsNothing);
      expect(find.text('Указать свою ТК'), findsNothing);
      expect(find.text('РБ'), findsOneWidget);
      await tester.tap(find.text('Виктория'));
      await tester.pumpAndSettle();
      final history = find.byKey(_historyKey);
      await tester.ensureVisible(history);
      await tester.tap(history);
      await tester.pumpAndSettle();
      expect(find.text('ПЭК'), findsNothing);
      expect(find.text('Анна Получатель'), findsOneWidget);
      expect(find.textContaining('Казань'), findsOneWidget);
      await tester.tap(
        find.byKey(const ValueKey('assembly-delivery-history-ASM-TRANSPORT')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Виктория'), findsOneWidget);
      final city = _field('Адрес');
      await tester.ensureVisible(city);
      await tester.enterText(city, 'Минск, ул. Тестовая, 9');
      tester.testTextInput.hide();
      await tester.pumpAndSettle();
      final save = find.text(inline ? 'Сохранить доставку' : 'Сохранить');
      await tester.ensureVisible(save);
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(api.updates.single['transportCompanyName'], 'Виктория');
      expect(api.updates.single['recipientCity'], 'Минск, ул. Тестовая, 9');
      AppToast.hide();
    });
    testWidgets('stale warehouse avoids accidental retry, inline=$inline', (
      tester,
    ) async {
      final api = _DeliveryApi()..tariffChanged = true;
      await _pumpTrack(
        tester,
        TargetPlatform.iOS,
        assembly: _restrictedAssembly(_rbPolicy),
        api: api,
        signedIn: true,
      );
      if (inline) {
        await _openInlineDelivery(tester);
      } else {
        await _openAction(tester, 'Доставка');
      }
      final history = find.byKey(_historyKey);
      await tester.ensureVisible(history);
      await tester.tap(history);
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('assembly-delivery-history-ASM-TRANSPORT')),
      );
      await tester.pumpAndSettle();
      final save = find.text(inline ? 'Сохранить доставку' : 'Сохранить');
      await tester.ensureVisible(save);
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(api.updates.single['expectedTariffId'], 31);
      expect(
        find.textContaining('Условия доставки изменились'),
        findsOneWidget,
      );
      await tester.ensureVisible(save);
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(api.updates, hasLength(1));
    });
    testWidgets('delivery directory and custom entry, inline=$inline', (
      tester,
    ) async {
      final api = _DeliveryApi()..directory = true;
      final key = GlobalKey();
      await _pumpTrack(
        tester,
        TargetPlatform.iOS,
        assembly: _assembly(),
        api: api,
        signedIn: true,
        width: inline ? 390 : 320,
        captureKey: key,
      );
      if (inline) {
        await _openInlineDelivery(tester);
      } else {
        await _openAction(tester, 'Доставка');
      }
      final choose = find.byKey(const ValueKey('delivery-choose-company'));
      await tester.ensureVisible(choose);
      if (inline) {
        await savePixsoRender(
          tester,
          key,
          '10-transport',
          environmentKey: 'ASSEMBLY_RENDER_DIR',
        );
      }
      await tester.tap(choose);
      await tester.pumpAndSettle();
      if (inline) {
        await savePixsoRender(
          tester,
          key,
          '09-directory',
          environmentKey: 'ASSEMBLY_RENDER_DIR',
        );
      }
      expect(find.text('Архив'), findsNothing);
      await tester.tap(find.text('ПЭК').last);
      await tester.pumpAndSettle();
      final carrier = _field('Выбрать или ввести');
      expect(tester.widget<TextField>(carrier).controller!.text, 'ПЭК');
      if (!inline) {
        await tester.tap(choose);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Указать свою ТК'));
        await tester.pumpAndSettle();
        expect(tester.widget<TextField>(carrier).focusNode!.hasFocus, isTrue);
        await tester.enterText(carrier, '  Моя доставка  ');
        tester.testTextInput.hide();
        await tester.pumpAndSettle();
      }
      expect(api.updates, isEmpty);
      final save = find.text(inline ? 'Сохранить доставку' : 'Сохранить');
      await tester.ensureVisible(save);
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(
        api.updates.single['transportCompanyName'],
        inline ? 'ПЭК' : 'Моя доставка',
      );
      expect(api.updates.single['recipientName'], 'Клиент');
      expect(tester.takeException(), isNull);
      AppToast.hide();
    });

    testWidgets('delivery history copies a draft, inline=$inline', (
      tester,
    ) async {
      final api = _DeliveryApi();
      await _pumpTrack(
        tester,
        TargetPlatform.iOS,
        assembly: _assemblyWithoutDelivery,
        api: api,
        signedIn: true,
        width: 320,
      );
      if (inline) {
        await _openInlineDelivery(tester);
      } else {
        await _openAction(tester, 'Доставка');
      }
      final amount = find.byKey(_declaredValueKey);
      final history = find.byKey(_historyKey);
      expect(amount, findsNothing);
      expect(history, findsNothing);
      await _selectDeliveryMethod(tester, inline: inline, transport: false);
      expect(history, findsNothing);
      expect(api.historyRequests, isEmpty);

      await _selectDeliveryMethod(tester, inline: inline, transport: true);
      final carrier = _field(inline ? 'Транспортная компания' : 'Название ТК');
      expect(find.text('Выбрать из истории'), findsOneWidget);
      await tester.ensureVisible(history);
      final gap =
          tester.getTopLeft(carrier).dy - tester.getBottomLeft(history).dy;
      expect(gap, inInclusiveRange(0, 48));
      await tester.tap(history);
      await tester.pumpAndSettle();
      final query = api.historyRequests.single;
      expect(query, containsPair('sortBy', 'createdAt'));
      expect(query, containsPair('sortDirection', 'desc'));
      expect(query, containsPair('take', 20));
      expect(query, containsPair('skip', 0));
      expect(api.updates, isEmpty);

      final row = find.byKey(
        const ValueKey('assembly-delivery-history-ASM-TRANSPORT'),
      );
      expect(
        find.descendant(of: row, matching: find.text('ПЭК')),
        findsOneWidget,
      );
      for (final detail in ['ASM-TRANSPORT', 'Анна Получатель', 'Казань']) {
        expect(
          find.descendant(of: row, matching: find.textContaining(detail)),
          findsOneWidget,
        );
      }
      await tester.ensureVisible(row);
      await tester.tap(row);
      await tester.pumpAndSettle();
      expect(row, findsNothing);

      String fieldText(String label) =>
          tester.widget<TextField>(_field(label)).controller!.text;
      expect(tester.widget<TextField>(carrier).controller!.text, 'ПЭК');
      expect(fieldText('ФИО получателя'), 'Анна Получатель');
      expect(fieldText('Адрес'), 'Казань');
      expect(
        tester
            .widget<PhoneInputField>(find.byType(PhoneInputField))
            .controller!
            .value
            .international,
        '+79997654321',
      );
      expect(tester.widget<TextField>(amount).controller!.text, isEmpty);
      expect(api.updates, isEmpty);

      final save = find.text(inline ? 'Сохранить доставку' : 'Сохранить');
      await tester.ensureVisible(save);
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(api.updates.single, {
        'deliveryMethod': 'transport_company',
        'transportCompanyName': 'ПЭК',
        'recipientName': 'Анна Получатель',
        'recipientPhone': '+79997654321',
        'recipientCity': 'Казань',
      });
      expect(tester.takeException(), isNull);
      AppToast.hide();
    });

    testWidgets(
      'transport delivery requires a carrier and address, inline=$inline',
      (tester) async {
        final api = _DeliveryApi();
        await _pumpTrack(
          tester,
          TargetPlatform.iOS,
          assembly: _assembly(transportCompanyName: null),
          api: api,
          width: 320,
        );
        if (inline) {
          await _openInlineDelivery(tester);
        } else {
          await _openAction(tester, 'Доставка');
        }
        expect(
          find.text(
            'Название ТК, ФИО, телефон и адрес получателя обязательны.',
          ),
          findsOneWidget,
        );
        final carrier = _field(
          inline ? 'Транспортная компания' : 'Название ТК',
        );
        final save = find.text(inline ? 'Сохранить доставку' : 'Сохранить');
        await tester.ensureVisible(carrier);
        await tester.enterText(carrier, '   ');
        await tester.ensureVisible(save);
        await tester.tap(save);
        await tester.pumpAndSettle();
        expect(api.updates, isEmpty);
        expect(find.text('Укажите транспортную компанию'), findsOneWidget);
        AppToast.hide();
        await tester.pumpAndSettle();

        await tester.ensureVisible(carrier);
        await tester.enterText(carrier, '  СДЭК  ');
        final address = _field('Адрес');
        await tester.ensureVisible(address);
        await tester.enterText(address, ' ');
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pumpAndSettle();
        await tester.ensureVisible(save);
        await tester.pumpAndSettle();
        await tester.tap(save.hitTestable());
        await tester.pumpAndSettle();
        expect(api.updates, isEmpty);
        expect(find.text('Укажите адрес получателя'), findsOneWidget);
        AppToast.hide();
        await tester.pumpAndSettle();

        await tester.ensureVisible(address);
        await tester.enterText(address, '  Москва, ул. Тестовая, 1  ');
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pumpAndSettle();
        await tester.ensureVisible(save);
        await tester.pumpAndSettle();
        await tester.tap(save.hitTestable());
        await tester.pumpAndSettle();
        expect(api.updates.single['transportCompanyName'], 'СДЭК');
        expect(api.updates.single['recipientCity'], 'Москва, ул. Тестовая, 1');
        expect(
          api.updates.single,
          isNot(contains('deliveryDeclaredValueKopeks')),
        );
        expect(tester.takeException(), isNull);
        AppToast.hide();
      },
    );
    testWidgets('delivery sends fractional rubles as kopeks, inline=$inline', (
      tester,
    ) async {
      final api = _DeliveryApi();
      await _pumpTrack(
        tester,
        TargetPlatform.iOS,
        assembly: _assembly(),
        api: api,
        width: 320,
      );
      if (inline) {
        await _openInlineDelivery(tester);
      } else {
        await _openAction(tester, 'Доставка');
      }
      final amount = find.byKey(_declaredValueKey);
      expect(find.text('Оценочная стоимость товара в рублях'), findsOneWidget);
      expect(
        find.text('Мы передадим эту сумму выбранной транспортной компании.'),
        findsOneWidget,
      );
      final save = find.text(inline ? 'Сохранить доставку' : 'Сохранить');
      await tester.ensureVisible(amount);
      await tester.enterText(amount, '12 345,678');
      await tester.ensureVisible(save);
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(api.updates, isEmpty);
      expect(find.textContaining('не больше двух знаков'), findsOneWidget);
      await tester.ensureVisible(amount);
      await tester.enterText(amount, '12 345,67');
      await tester.ensureVisible(save);
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(api.updates.single['deliveryDeclaredValueKopeks'], 1234567);
      if (inline) {
        await tester.tap(find.text('Места').hitTestable());
        await tester.pumpAndSettle();
        await tester.tap(find.text('Доставка').hitTestable().last);
        await tester.pumpAndSettle();
        expect(
          tester.widget<TextField>(amount).controller!.text,
          endsWith('345,67'),
        );
      }
      AppToast.hide();
    });

    testWidgets('first pickup can be saved after arrival, inline=$inline', (
      tester,
    ) async {
      final api = _DeliveryApi();
      await _pumpTrack(
        tester,
        TargetPlatform.iOS,
        assembly: TrackAssembly(
          id: 43,
          number: 'ASM-PHONE',
          status: inline ? 'ready_for_pickup' : 'arrived_terminal',
        ),
        api: api,
      );
      if (inline) {
        await _openInlineDelivery(tester);
      } else {
        await _openAction(tester, 'Доставка');
      }
      await _selectDeliveryMethod(tester, inline: inline, transport: true);
      await _selectDeliveryMethod(tester, inline: inline, transport: false);
      final save = find.text(inline ? 'Сохранить доставку' : 'Сохранить');
      await tester.ensureVisible(save);
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(api.updates.single, {'deliveryMethod': 'self_pickup'});
      expect(save, findsNothing);
      if (inline) {
        expect(find.text('Самовывоз'), findsWidgets);
        expect(
          find.byKey(
            const ValueKey('assembly-delivery-option-transport_company'),
          ),
          findsNothing,
        );
      }
      expect(tester.takeException(), isNull);
      AppToast.hide();
    });

    testWidgets(
      'terminal delivery history keeps its saved method, inline=$inline',
      (tester) async {
        final api = _DeliveryApi();
        await _pumpTrack(
          tester,
          TargetPlatform.iOS,
          assembly: _assembly(status: 'arrived_terminal'),
          api: api,
          signedIn: true,
        );
        if (inline) {
          await _openInlineDelivery(tester);
        } else {
          await _openAction(tester, 'Доставка');
        }
        expect(
          find.text(
            'После прибытия на терминал способ получения менять нельзя.',
          ),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('assembly-delivery-option-self_pickup')),
          findsNothing,
        );
        expect(find.text('Забрать груз на терминале склада'), findsNothing);
        final history = find.byKey(_historyKey);
        await tester.ensureVisible(history);
        await tester.tap(history);
        await tester.pumpAndSettle();
        final transport = find.byKey(
          const ValueKey('assembly-delivery-history-ASM-TRANSPORT'),
        );
        expect(transport, findsOneWidget);
        final pickup = find.byKey(
          const ValueKey('assembly-delivery-history-ASM-PICKUP'),
        );
        expect(tester.widget<ListTile>(pickup).enabled, isFalse);
        expect(tester.widget<ListTile>(pickup).onTap, isNull);
        await tester.tap(transport);
        await tester.pumpAndSettle();
        final save = find.text(inline ? 'Сохранить доставку' : 'Сохранить');
        await tester.ensureVisible(save);
        await tester.tap(save);
        await tester.pumpAndSettle();
        expect(api.updates.single['deliveryMethod'], 'transport_company');
        expect(api.updates.single['transportCompanyName'], 'ПЭК');
        AppToast.hide();
      },
    );

    testWidgets(
      'stale delivery editor stops after server locks the method, inline=$inline',
      (tester) async {
        final api = _DeliveryApi()..methodLocked = true;
        await _pumpTrack(
          tester,
          TargetPlatform.iOS,
          assembly: _assembly(status: 'shipped'),
          api: api,
        );
        if (inline) {
          await _openInlineDelivery(tester);
        } else {
          await _openAction(tester, 'Доставка');
        }
        await _selectDeliveryMethod(tester, inline: inline, transport: false);
        final save = find.text(inline ? 'Сохранить доставку' : 'Сохранить');
        await tester.ensureVisible(save);
        await tester.tap(save);
        await tester.pumpAndSettle();
        expect(api.updates.single['deliveryMethod'], 'self_pickup');
        expect(find.textContaining('Откройте сборку заново'), findsOneWidget);
        await tester.ensureVisible(save);
        await tester.tap(save);
        await tester.pumpAndSettle();
        expect(api.updates, hasLength(1));
      },
    );
  }
  testWidgets('delivery history can select self-pickup without saving', (
    tester,
  ) async {
    final api = _DeliveryApi();
    await _pumpTrack(
      tester,
      TargetPlatform.iOS,
      assembly: _assemblyWithoutDelivery,
      api: api,
      signedIn: true,
    );
    await _openInlineDelivery(tester);
    await _selectDeliveryMethod(tester, inline: true, transport: true);
    await tester.tap(find.byKey(_historyKey));
    await tester.pumpAndSettle();
    final row = find.byKey(
      const ValueKey('assembly-delivery-history-ASM-PICKUP'),
    );
    expect(
      find.descendant(of: row, matching: find.text('Самовывоз')),
      findsOneWidget,
    );
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(find.text('Доступ на терминал платный'), findsOneWidget);
    expect(find.byKey(_historyKey), findsNothing);
    expect(find.byKey(_declaredValueKey), findsNothing);
    expect(api.updates, isEmpty);
  });

  testWidgets('blank amount clears the saved transport value explicitly', (
    tester,
  ) async {
    final api = _DeliveryApi();
    await _pumpTrack(
      tester,
      TargetPlatform.iOS,
      assembly: _assembly(declaredValueKopeks: 1234567),
      api: api,
    );
    await _openInlineDelivery(tester);
    final amount = find.byKey(_declaredValueKey);
    expect(
      tester.widget<TextField>(amount).controller!.text,
      contains('345,67'),
    );
    final save = find.text('Сохранить доставку');
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(api.updates.single, isNot(contains('deliveryDeclaredValueKopeks')));

    await tester.ensureVisible(amount);
    await tester.enterText(amount, '');
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(api.updates, hasLength(2));
    expect(api.updates.last, containsPair('deliveryDeclaredValueKopeks', null));
    AppToast.hide();
  });
  testWidgets('self-pickup does not submit delivery declared value', (
    tester,
  ) async {
    final api = _DeliveryApi();
    await _pumpTrack(
      tester,
      TargetPlatform.iOS,
      assembly: _assembly(
        status: 'shipped',
        declaredValueKopeks: 1234567,
        transportCompanyName: null,
      ),
      api: api,
    );
    await _openInlineDelivery(tester);
    await tester.tap(
      find.byKey(const ValueKey('assembly-delivery-option-self_pickup')),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(_declaredValueKey), findsNothing);
    final save = find.text('Сохранить доставку');
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(api.updates.single['deliveryMethod'], 'self_pickup');
    expect(
      api.updates.single.containsKey('deliveryDeclaredValueKopeks'),
      isFalse,
    );
    AppToast.hide();
  });
  testWidgets('delivered assembly shows the saved value without an editor', (
    tester,
  ) async {
    await _pumpTrack(
      tester,
      TargetPlatform.iOS,
      assembly: _assembly(status: 'delivered', declaredValueKopeks: 1234567),
    );
    await _openInlineDelivery(tester);
    expect(find.text('Оценочная стоимость товара в рублях'), findsOneWidget);
    expect(find.textContaining('345,67'), findsOneWidget);
    expect(find.byKey(_declaredValueKey), findsNothing);
    expect(find.text('Сохранить доставку'), findsNothing);
  });
  testWidgets('terminal pickup is read-only in the Chinese delivery tab', (
    tester,
  ) async {
    await _pumpTrack(
      tester,
      TargetPlatform.android,
      assembly: const TrackAssembly(
        id: 43,
        number: 'ASM-PHONE',
        status: 'ready_for_pickup',
        deliveryMethod: 'self_pickup',
      ),
      locale: const Locale('zh'),
      width: 320,
    );
    await tester.tap(find.byKey(const ValueKey('client-track-indicator-2')));
    await tester.pumpAndSettle();
    expect(find.text('货物到达站点后无法更改收货方式。'), findsOneWidget);
    expect(find.text('已到达站点'), findsOneWidget);
    expect(find.text('已在仓库站点自提。'), findsNothing);
    expect(find.text('保存收货方式'), findsNothing);
  });
  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    for (final width in [320.0, 390.0]) {
      for (final inline in [false, true]) {
        testWidgets(
          'actual delivery phone matches adjacent frames ${platform.name} width=$width inline=$inline',
          (tester) async {
            const assembly = TrackAssembly(
              id: 43,
              number: 'ASM-PHONE',
              status: 'ready_for_pickup',
              deliveryMethod: 'transport_company',
              recipientName: 'Клиент',
              recipientPhone: '+79991234567',
              recipientCity: 'Москва',
              transportCompanyName: 'СДЭК',
              trackCount: 1,
            );
            await _pumpTrack(
              tester,
              platform,
              assembly: assembly,
              width: width,
            );
            if (inline) {
              await _openInlineDelivery(tester);
            } else {
              await _openAction(tester, 'Доставка');
            }
            _sameFrame(tester, inline: inline);
            final phone = _field('Телефон получателя');
            await tester.ensureVisible(phone);
            await tester.tap(phone);
            await tester.enterText(phone, '9997654321');
            await tester.pump();
            tester.view.viewInsets = FakeViewPadding(
              bottom: width == 320 ? 280 : 320,
            );
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 400));
            expectFocusedCaretAboveIme(
              tester,
              find.descendant(of: phone, matching: find.byType(EditableText)),
            );
            _sameFrame(tester, inline: inline);
            tester.view.resetViewInsets();
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 400));
            await tester.ensureVisible(find.byType(CountryButton));
            await tester.tap(find.byType(CountryButton));
            await tester.pumpAndSettle();
            final china = find.byKey(const ValueKey('CN')).first;
            await tester.ensureVisible(china);
            await tester.tap(china);
            await tester.pumpAndSettle();
            final controller = tester
                .widget<PhoneInputField>(find.byType(PhoneInputField))
                .controller!;
            expect(controller.value.isoCode, IsoCode.CN);
            expect(controller.value.nsn, '9997654321');
            _sameFrame(tester, inline: inline);
            expect(tester.takeException(), isNull);
            await tester.pumpWidget(const SizedBox.shrink());
            await tester.pumpAndSettle();
          },
        );
      }
    }
  }
}
