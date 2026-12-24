import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:twoalogisticcabineuser/src/features/training/presentation/training_target.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:twoalogisticcabineuser/src/core/network/api_client.dart';
import 'package:twoalogisticcabineuser/src/features/shop/data/shop_availability_provider.dart';
import '../../helpers/shop_availability.dart';
import 'package:twoalogisticcabineuser/src/core/persistence/shared_preferences_provider.dart';
import 'package:twoalogisticcabineuser/src/core/ui/agent_palette.dart';
import 'package:twoalogisticcabineuser/src/core/ui/cargo_design.dart';
import 'package:twoalogisticcabineuser/src/features/auth/data/auth_provider.dart';
import 'package:twoalogisticcabineuser/src/features/clients/application/client_codes_controller.dart';
import 'package:twoalogisticcabineuser/src/features/home/data/current_cny_rate_provider.dart';
import 'package:twoalogisticcabineuser/src/features/home/data/home_counts_provider.dart';
import 'package:twoalogisticcabineuser/src/features/home/presentation/home_payment_attention.dart';
import 'package:twoalogisticcabineuser/src/features/home/presentation/cargo_home_widgets.dart';
import 'package:twoalogisticcabineuser/src/features/home/presentation/korobysh_window.dart';
import 'package:twoalogisticcabineuser/src/features/post/presentation/post_design.dart'
    show ShopBanner;
import 'package:twoalogisticcabineuser/src/features/home/presentation/home_screen.dart';
import 'package:twoalogisticcabineuser/src/features/invoices/data/invoices_provider.dart';
import 'package:twoalogisticcabineuser/src/features/invoices/domain/invoice_item.dart';
import 'package:twoalogisticcabineuser/src/features/invoices/presentation/invoices_screen.dart';
import 'package:twoalogisticcabineuser/src/features/payments/data/payment_operator_status.dart';
import 'package:twoalogisticcabineuser/src/features/payments/data/invoice_payment_options.dart';
import 'package:twoalogisticcabineuser/src/features/payments/data/bank_qr_payment.dart';
import 'package:twoalogisticcabineuser/src/features/payments/presentation/invoice_payment_method_sheet.dart';
import 'package:twoalogisticcabineuser/src/features/payments/presentation/bank_qr_payment_screen.dart';
import 'package:twoalogisticcabineuser/src/features/photos/data/photos_provider.dart';
import 'package:twoalogisticcabineuser/src/features/profile/data/profile_provider.dart';
import 'package:twoalogisticcabineuser/src/features/referral/data/referral_provider.dart';
import 'package:twoalogisticcabineuser/src/features/tracks/data/tracks_provider.dart';
import 'package:twoalogisticcabineuser/src/features/assemblies/data/assemblies_provider.dart';
import '../../helpers/pixso_render.dart';

Map<String, dynamic> _row(int id) => {
  'id': '$id',
  'invoiceNumber': 'INV-$id',
  'status': 'unpaid',
  'statusName': 'Требует оплаты',
  'createdAt': '2026-11-20T12:00:00.000Z',
  'placesCount': 1,
  'totalCostUSD': 10.25,
  'totalCostRUB': 925.50,
};

class _Api extends ApiClient {
  final queries = <Map<String, dynamic>>[];
  bool empty = false;
  int rows = 1;
  bool hasMore = false;
  int failFirst = 0;
  int failNextPage = 0;
  Completer<Response<dynamic>>? pending;
  Map<String, dynamic> Function(int) listRow = _row;

  @override
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    if (path.contains('fixture-qr')) {
      return Response<T>(
        requestOptions: RequestOptions(path: path),
        statusCode: 200,
        data:
            base64Decode(
                  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
                )
                as T,
      );
    }
    if (path != '/invoices') {
      throw StateError('Unexpected request $path');
    }
    final query = Map<String, dynamic>.from(queryParameters!);
    queries.add(query);
    if (pending != null) {
      return await pending!.future as Response<T>;
    }
    if (failFirst > 0) {
      failFirst--;
      throw StateError('offline');
    }
    final skip = query['skip'] as int;
    if (skip > 0 && failNextPage > 0) {
      failNextPage--;
      throw StateError('next page offline');
    }
    final body = {
      'data': empty
          ? []
          : List.generate(
              rows,
              (index) => listRow(skip == 0 ? index + 1 : rows + index + 1),
            ),
      'total': empty
          ? 0
          : hasMore
          ? 2
          : rows,
      'hasMore': hasMore && skip == 0,
    };
    return Response<T>(
      data: body as T,
      requestOptions: RequestOptions(path: path),
      statusCode: 200,
    );
  }

  @override
  Future<Response<T>> getWithProgress<T>(
    String path, {
    Options? options,
    required ProgressCallback onReceiveProgress,
  }) => get<T>(path, options: options);
  @override
  Future<String?> getToken() async => null;
}

class _PaymentApi extends ApiClient {
  int fetches = 0;
  int selections = 0;
  int bankStarts = 0;
  bool prepared = false;
  bool unavailable = false;
  bool resumeContract = true;
  bool? resumeDecision;
  bool omitActivePayment = false;
  String preparedMethod = 'bank_qr';
  String? lockedReason;
  Map<String, dynamic> get selection => <String, dynamic>{
    'method': preparedMethod,
    'paymentId': 77,
    'currency': preparedMethod == 'alipay'
        ? 'CNY'
        : preparedMethod == 'usdt_trc20'
        ? 'USDT'
        : 'RUB',
    if (preparedMethod != 'bank_qr') 'qrImageUrl': '/uploads/fixture-qr.png',
    if (preparedMethod == 'usdt_trc20') 'walletAddress': 'TFixtureWallet',
    if (preparedMethod == 'usdt_trc20') 'network': 'TRC20',
    'amount': '925.50',
    'sumKopecks': 92550,
    'qrPayload': 'ST00012|Name=Fixture|Sum=92550',
    'purpose': 'INV-1',
    'canChange': true,
  };
  @override
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    fetches++;
    return Response(
      requestOptions: RequestOptions(path: path),
      data:
          {
                'data': {
                  'methods': [
                    {
                      'code': 'bank_qr',
                      'currency': 'RUB',
                      'available': !unavailable,
                    },
                    for (final method in ['usdt_trc20', 'alipay'])
                      {
                        'code': method,
                        'currency': method == 'alipay' ? 'CNY' : 'USDT',
                        'available': !unavailable,
                      },
                    {'code': 'manager', 'currency': 'RUB', 'available': true},
                  ],
                  'activeMethod': prepared ? preparedMethod : 'manager',
                  'canChange': lockedReason == null,
                  'lockedReason': lockedReason,
                  'activePayment': prepared && !omitActivePayment
                      ? selection
                      : null,
                  if (resumeContract)
                    'canResumeActivePayment':
                        resumeDecision ??
                        (prepared && lockedReason == null && !unavailable),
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
    if (path == '/client/invoices/1/bank-qr/start') {
      bankStarts++;
      expect(data, const <String, dynamic>{});
      return Response<T>(
        requestOptions: RequestOptions(path: path),
        statusCode: 200,
        data:
            {
                  'paymentId': 77,
                  'invoiceId': 1,
                  'invoiceNumber': 'INV-1',
                  'amountRub': 925.50,
                  'sumKopecks': 92550,
                  'purpose': 'INV-1',
                  'qrPayload': 'ST00012|Name=Fixture|Sum=92550',
                  'status': 'pending',
                  'reused': true,
                }
                as T,
      );
    }
    selections++;
    expect(path, '/client/invoices/1/payment-method');
    expect(data, {'method': 'bank_qr'});
    prepared = true;
    return Response(
      requestOptions: RequestOptions(path: path),
      data: {'data': selection} as T,
    );
  }
}

class _NeverStartPayment extends BankQrPaymentService {
  _NeverStartPayment(super.api);
  int starts = 0;
  @override
  Future<BankQrPaymentResult?> startBankQrPayment(String invoiceId) async {
    starts++;
    throw StateError('Existing prepared invoice must not create new payment');
  }
}

class _LoggedIn extends AuthNotifier {
  @override
  AuthState build() => const AuthState(
    isLoggedIn: true,
    isLoading: false,
    clientId: 1,
    userDomain: 'test.example',
    clientData: {'agentId': 1},
  );
  void switchClient() => state = const AuthState(
    isLoggedIn: true,
    isLoading: false,
    clientId: 2,
    userDomain: 'other.example.test',
  );
}

class _Code extends Notifier<String?> {
  @override
  String? build() => 'TEST';
  void select(String? value) => state = value;
}

final _code = NotifierProvider<_Code, String?>(_Code.new);

Future<void> _frames(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 450));
  await tester.pump(const Duration(milliseconds: 100));
}

Future<({GoRouter router, ProviderContainer container})> _host(
  WidgetTester tester,
  _Api api, {
  double width = 390,
  double height = 844,
  bool realHome = false,
  bool realInvoices = false,
  int warehouseCount = 0,
  Future<int>? delayedWarehouseCount,
  int pendingCount = 0,
  CurrentCnyRate? rates,
  Map<HomeAssemblyStage, int> assemblyCounts = const {},
  _PaymentApi? paymentApi,
  BankQrPaymentService? bankPayments,
  ClientProfile? profile,
  TargetPlatform? platform,
  Brightness brightness = Brightness.light,
  Locale locale = const Locale('ru'),
  GlobalKey? renderKey,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, height);
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({
    'terms_accepted': true,
    'tutorial_home': true,
    'tutorial_invoices': true,
    'payment.qr.rules.v1.invoice:1:77': true,
  });
  final prefs = await SharedPreferences.getInstance();
  final container = ProviderContainer(
    retry: (_, _) => null,
    overrides: [
      shopAvailabilityProvider.overrideWith(
        (ref) => ref.watch(authProvider).clientId == 1
            ? allShopMarkets
            : MarketplaceAvailability.unavailable,
      ),
      sharedPreferencesProvider.overrideWithValue(prefs),
      apiClientProvider.overrideWithValue(api),
      if (paymentApi != null)
        invoicePaymentOptionsServiceProvider.overrideWithValue(
          InvoicePaymentOptionsService(paymentApi),
        ),
      if (bankPayments != null)
        bankQrPaymentServiceProvider.overrideWithValue(bankPayments),
      authProvider.overrideWith(_LoggedIn.new),
      activeClientCodeProvider.overrideWith((ref) => ref.watch(_code)),
      clientProfileProvider.overrideWith((ref) async => profile),
      homeTracksCountProvider.overrideWith(
        (ref, code) async => delayedWarehouseCount == null
            ? warehouseCount
            : await delayedWarehouseCount,
      ),
      homePendingTracksCountProvider.overrideWith(
        (ref, code) async => pendingCount,
      ),
      homeAssemblyStageCountProvider.overrideWith(
        (ref, args) async => assemblyCounts[args.$2] ?? 0,
      ),
      invoicesCountProvider.overrideWith((ref, code) async => 7),
      tracksWeeklyCountProvider.overrideWith((ref, code) async => 0),
      tracksDigestProvider.overrideWith((ref, code) async => []),
      assembliesDigestProvider.overrideWith((ref, code) async => []),
      invoicesDigestProvider.overrideWith((ref, code) async => []),
      photosRecentProvider.overrideWith((ref, arg) async => []),
      currentCnyRateProvider.overrideWith((ref) async => rates),
      referralProvider.overrideWith(
        (ref) async => const ReferralData(
          referralKgBalance: 0,
          referrals: [],
          transactions: [],
        ),
      ),
      invoiceStatusesProvider.overrideWith((ref) async => []),
      invoiceByIdProvider.overrideWith(
        (ref, id) async => InvoiceItem.fromJson(_row(int.parse(id))),
      ),
      paymentOperatorStatusProvider.overrideWith(
        (ref) => Stream.value(
          PaymentOperatorStatus(sleeping: false, reachable: true),
        ),
      ),
    ],
  );
  addTearDown(container.dispose);
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => Scaffold(
          body: realInvoices
              ? const InvoicesScreen(initialInvoiceId: '1')
              : realHome
              ? const HomeScreen()
              : const Padding(
                  padding: EdgeInsets.all(16),
                  child: HomePaymentAttentionCard(clientCode: 'TEST', count: 7),
                ),
        ),
      ),
      GoRoute(
        path: '/profile/warehouse',
        builder: (_, _) => const Scaffold(body: Text('GAME_ROUTE')),
      ),
      GoRoute(
        path: '/tracks',
        builder: (_, state) => Scaffold(body: Text('TRACKS ${state.extra}')),
      ),
      GoRoute(
        path: '/invoices',
        builder: (_, _) => const Scaffold(body: Text('INVOICE_ROUTE')),
      ),
      GoRoute(
        path: '/shop',
        builder: (_, _) => const Scaffold(body: Text('SHOP_ROUTE')),
      ),
    ],
  );
  addTearDown(router.dispose);
  final app = UncontrolledProviderScope(
    container: container,
    child: MaterialApp.router(
      routerConfig: router,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        fontFamily: 'Gilroy',
        platform: platform,
        brightness: brightness,
        extensions: [
          if (renderKey != null)
            AgentPalette.forPreset(AgentPalette.defaultPreset, brightness)!,
        ],
      ),
      locale: locale,
      supportedLocales: const [Locale('ru'), Locale('zh')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
    ),
  );
  await tester.pumpWidget(
    renderKey == null ? app : RepaintBoundary(key: renderKey, child: app),
  );
  await _frames(tester);
  return (router: router, container: container);
}

Future<void> _open(WidgetTester tester) async {
  final card = find.byKey(const ValueKey('home-payment-attention'));
  await tester.ensureVisible(card);
  await tester.tap(card);
  await _frames(tester);
}

void main() {
  setUpAll(() async {
    await loadPixsoFonts();
    await initializeDateFormatting('ru');
    await initializeDateFormatting('zh');
  });
  testWidgets('Home window opens the game once and returns directly home', (
    tester,
  ) async {
    final host = await _host(tester, _Api(), realHome: true);
    final window = find.byType(KorobyshWindow);
    final corner = tester.getTopRight(window) + const Offset(-50, 35);
    await tester.tapAt(corner);
    await tester.tapAt(corner);
    await tester.pumpAndSettle();
    expect(find.text('GAME_ROUTE'), findsOneWidget);
    host.router.pop();
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);
    // The full-window InkWell handles taps above the painted label.
    final play = find.descendant(of: window, matching: find.text('Играть'));
    await tester.tapAt(tester.getCenter(play));
    await tester.pumpAndSettle();
    expect(find.text('GAME_ROUTE'), findsOneWidget);
  });

  testWidgets('Switching to an inactive partner hides the home shop banner', (
    tester,
  ) async {
    final host = await _host(tester, _Api(), realHome: true, height: 1100);
    expect(find.byType(ShopBanner), findsOneWidget);
    (host.container.read(authProvider.notifier) as _LoggedIn).switchClient();
    await _frames(tester);
    expect(find.byType(ShopBanner), findsNothing);
  });

  testWidgets('Shop banner opens the Cargo store during animation', (
    tester,
  ) async {
    final host = await _host(tester, _Api(), realHome: true, height: 1100);
    final banner = find.byType(ShopBanner);
    await tester.ensureVisible(banner);
    await tester.pump();
    await tester.tap(banner);
    await tester.tap(banner);
    await _frames(tester);
    final scene = find.byKey(const ValueKey('shop.mode.transition'));
    expect(scene, findsOneWidget);
    expect(find.text('SHOP_ROUTE'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(scene, findsNothing);
    host.router.pop();
    await tester.pumpAndSettle();
    expect(banner, findsOneWidget);
    expect(scene, findsNothing);
  });
  for (final (width, brightness, warehouseCount) in [
    (320.0, Brightness.dark, 5),
    (440.0, Brightness.light, 5),
    (440.0, Brightness.light, 0),
  ]) {
    testWidgets(
      'Home follows Pixso order and actions at $width $brightness $warehouseCount',
      (tester) async {
        final renderKey = GlobalKey();
        final host = await _host(
          tester,
          _Api(),
          realHome: true,
          profile: ClientProfile(
            id: 1,
            fullName: 'Анна',
            email: 'fixture@example.test',
            balance: 0,
            isActive: true,
            codes: const [ClientCodeInfo(id: 1, code: 'TEST')],
            createdAt: DateTime(2026),
            agent: const AgentInfo(
              id: 1,
              name: '2A Test',
              warehouseAddress: '浙江省义乌市 XX路 XX号',
              warehousePhone: '+86 000 0000 0000',
            ),
          ),
          width: width,
          height: width == 320 ? 780 : 1100,
          brightness: brightness,
          platform: width == 440 && warehouseCount > 0
              ? TargetPlatform.macOS
              : null,
          warehouseCount: warehouseCount,
          pendingCount: warehouseCount == 0 ? 0 : 3,
          assemblyCounts: warehouseCount == 0
              ? const {}
              : const {
                  HomeAssemblyStage.warehouse: 1,
                  HomeAssemblyStage.shipped: 2,
                  HomeAssemblyStage.arrived: 1,
                },
          rates: CurrentCnyRate(
            date: DateTime(2026, 11, 30),
            rubPerCny: 12.4,
            rubPerUsd: 92.4,
          ),
          renderKey: renderKey,
        );
        await tester.runAsync(
          () => precacheImage(KorobyshWindow.atlas, renderKey.currentContext!),
        );
        await tester.pump();
        final rates = tester.getRect(find.byType(CargoHomeRates));
        final window = tester.getRect(find.byType(KorobyshWindow));
        final trackStages = find.byType(CargoHomeStages).first;
        final tracks = tester.getRect(trackStages);
        final status = tester.getRect(
          find.byWidgetPredicate(
            (widget) => widget is TrainingTarget && widget.id == 'home.tracks',
          ),
        );
        final trackPerforations = find.descendant(
          of: trackStages,
          matching: find.byType(CargoPerforation),
        );
        expect(trackPerforations, findsNWidgets(2));
        final trackCards = [
          for (var i = 0; i < 2; i++) tester.getRect(trackPerforations.at(i)),
        ];
        expect(status.height, 70);
        expect(tracks.height, 167);
        final pendingLabel = find.descendant(
          of: trackStages,
          matching: find.text('В ожидании'),
        );
        expect(tester.getTopLeft(pendingLabel).dx - tracks.left, 37);
        for (final perforation in trackCards) {
          expect(perforation.center.dy - status.top, 72);
        }
        final catalog = find.byType(ShopBanner);
        final catalogBounds = tester.getRect(catalog);
        expect(
          window.height,
          closeTo(KorobyshWindow.heightFor(width - 32), .01),
        );
        expect(rates.height, closeTo(108, 1));
        expect(rates.top - window.bottom, 12);
        expect(tracks.top - rates.bottom, 15);
        expect(catalogBounds.height, closeTo(72, 1));
        expect(find.text('1688, Таобао, Пойзон'), findsOneWidget);
        if (warehouseCount > 0) {
          final assemblyStages = find.byType(CargoHomeStages).last;
          final assemblies = tester.getRect(assemblyStages);
          final perforation = tester.getRect(
            find.descendant(
              of: assemblyStages,
              matching: find.byType(CargoPerforation),
            ),
          );
          expect(assemblies.height, 122);
          expect(perforation.center.dy - assemblies.bottom, -50);
          expect(assemblies.top - tracks.bottom, 18);
          expect(catalogBounds.top - assemblies.bottom, 16);
        } else {
          expect(catalogBounds.top - tracks.bottom, 16);
        }
        expect(find.byType(HomePaymentAttentionCard), findsNothing);
        expect(find.text('Анна'), findsNothing);
        expect(find.text('Добрый день'), findsNothing);
        expect(find.text('Коробыш'), findsOneWidget);
        expect(find.text('Курс валют'), findsOneWidget);
        expect(find.text('1 ¥ = 12,40 ₽'), findsOneWidget);
        expect(find.text(r'1 $ = 92,40 ₽'), findsOneWidget);
        expect(find.text('Юань'), findsOneWidget);
        expect(find.text('Доллар'), findsOneWidget);
        expect(find.text('Бонусные кг'), findsNothing);
        final create = find.widgetWithText(FilledButton, 'Создать сборку');
        final add = find.widgetWithText(OutlinedButton, 'Добавить трек');
        for (final (i, button) in [add, create].indexed) {
          final bounds = tester.getRect(button);
          final perforation = trackCards[i];
          expect(bounds.height, 44);
          expect(bounds.top - status.bottom, 9);
          expect(tracks.bottom - bounds.bottom, 9);
          expect(bounds.left - perforation.left, 8);
          expect(perforation.right - bounds.right, 8);
        }
        expect(
          tester.widget<FilledButton>(create).onPressed == null,
          warehouseCount == 0,
        );
        await savePixsoRender(
          tester,
          renderKey,
          'home-${width.toInt()}-${brightness.name}-$warehouseCount',
          environmentKey: 'PIXSO_HOME_RENDER_DIR',
        );
        final scrollable = find.byType(Scrollable).first;
        final warehouseLabel = find.byType(CargoWarehouseLabel);
        if (warehouseLabel.evaluate().isEmpty) {
          await tester.scrollUntilVisible(
            warehouseLabel,
            120,
            scrollable: scrollable,
          );
        }
        final services = tester.getRect(find.byType(CargoHomeServices));
        final warehouse = tester.getRect(warehouseLabel);
        expect(services.top - tester.getRect(catalog).bottom, 13);
        expect(warehouse.top - services.bottom, 16);
        expect(services.height, 51);
        if (width == 440) {
          final copyAddress = tester.getRect(
            find.widgetWithText(OutlinedButton, 'Скопировать адрес с кодом'),
          );
          final copyPhone = tester.getRect(
            find.widgetWithText(TextButton, 'Скопировать'),
          );
          expect(warehouse.height, 258);
          expect(copyAddress.top - warehouse.top, 148);
          expect(copyAddress.height, 44);
          expect(copyPhone.top - warehouse.top, 205);
          expect(copyPhone.height, 44);
        }
        final position = tester.state<ScrollableState>(scrollable).position;
        if (position.pixels != 0) {
          position.jumpTo(0);
          await _frames(tester);
        }
        await tester.tap(catalog);
        await _frames(tester);
        expect(find.text('SHOP_ROUTE'), findsOneWidget);
        host.router.pop();
        await _frames(tester);
        expect(
          find.byKey(const ValueKey('shop.mode.transition')),
          findsNothing,
        );
        if (warehouseCount > 0) {
          await tester.tap(create);
          await _frames(tester);
          final route = host.router.routeInformationProvider.value.uri;
          expect(route.path, '/tracks');
          expect(route.queryParameters, {
            'view': 'singles',
            'status': 'in_warehouse',
          });
          expect(find.textContaining('assemblyPicker:'), findsOneWidget);
          host.router.go('/');
          await _frames(tester);
          await tester.tap(find.text('В ожидании'));
          await _frames(tester);
          expect(
            host.router.routeInformationProvider.value.uri.queryParameters,
            {'view': 'singles', 'status': 'pending'},
          );
        } else {
          await tester.tap(add);
          await _frames(tester);
          expect(find.byType(TextField), findsOneWidget);
          expect(find.text('Проверить треки'), findsOneWidget);
        }
        expect(tester.takeException(), isNull);
      },
    );
  }
  testWidgets('Strict receipt enables actions when the track count arrives', (
    tester,
  ) async {
    final warehouse = Completer<int>();
    final host = await _host(
      tester,
      _Api(),
      realHome: true,
      delayedWarehouseCount: warehouse.future,
    );
    final create = find.widgetWithText(FilledButton, 'Создать сборку');
    expect(tester.widget<FilledButton>(create).onPressed, isNull);
    await tester.tap(create, warnIfMissed: false);
    expect(host.router.routeInformationProvider.value.uri.path, '/');

    warehouse.complete(5);
    await _frames(tester);
    expect(tester.widget<FilledButton>(create).onPressed, isNotNull);
    await tester.tap(create);
    await _frames(tester);
    expect(host.router.routeInformationProvider.value.uri.queryParameters, {
      'view': 'singles',
      'status': 'in_warehouse',
    });
    expect(find.textContaining('assemblyPicker:'), findsOneWidget);
  });
  for (final entry in ['payment card', 'invoices']) {
    testWidgets(
      '$entry invoice prepared QR closes and resumes without selecting again',
      (tester) async {
        final paymentApi = _PaymentApi();
        final bank = _NeverStartPayment(paymentApi);
        final host = await _host(
          tester,
          _Api(),
          realInvoices: entry == 'invoices',
          paymentApi: paymentApi,
          bankPayments: bank,
        );
        if (entry == 'payment card') {
          await _open(tester);
          await tester.tap(find.text('INV-1'));
          await _frames(tester);
        } else {
          await _frames(tester);
        }
        final pay = find.byWidgetPredicate(
          (widget) => widget is TrainingTarget && widget.id == 'invoice.pay',
        );
        expect(pay, findsOneWidget);
        await tester.tap(pay);
        await _frames(tester);
        expect(find.byType(InvoicePaymentMethodSheet), findsOneWidget);
        await tester.tap(
          find.byKey(const ValueKey('invoice.payment.method.bank_qr')),
        );
        await _frames(tester);
        await tester.tap(
          find.descendant(
            of: find.byType(InvoicePaymentMethodSheet),
            matching: find.byKey(const ValueKey('invoice.payment.submit')),
          ),
        );
        await _frames(tester);
        expect(find.byType(BankQrPaymentSheet), findsOneWidget);
        expect(paymentApi.selections, 1);
        expect(bank.starts, 0);
        Navigator.of(
          tester.element(find.byType(BankQrPaymentSheet)),
        ).pop(false);
        await _frames(tester);
        // Model a same-client code refresh between closing and reopening.
        host.container.read(_code.notifier).select(null);
        await _frames(tester);
        host.container.read(_code.notifier).select('TEST');
        await _frames(tester);
        await tester.tap(pay);
        await _frames(tester);
        expect(find.byType(InvoicePaymentMethodSheet), findsNothing);
        expect(find.byType(BankQrPaymentSheet), findsOneWidget);
        expect(find.text('Приложить чек'), findsOneWidget);
        expect(paymentApi.selections, 1);
        expect(bank.starts, 0);
        final change = find.text('Изменить способ оплаты');
        await tester.ensureVisible(change);
        await tester.tap(change);
        await _frames(tester);
        expect(find.byType(BankQrPaymentSheet), findsNothing);
        expect(find.byType(InvoicePaymentMethodSheet), findsOneWidget);
        final tile = tester.widget<Semantics>(
          find.byKey(const ValueKey('invoice.payment.method.bank_qr')),
        );
        expect(tile.properties.selected, isTrue);
        expect(paymentApi.selections, 1);
        expect(tester.takeException(), isNull);
      },
    );
  }
  testWidgets(
    'explicit resume denial keeps saved method preselected without opening QR',
    (tester) async {
      final api = _PaymentApi()
        ..prepared = true
        ..resumeDecision = false;
      final bank = _NeverStartPayment(api);
      await _host(tester, _Api(), paymentApi: api, bankPayments: bank);
      await _open(tester);
      await tester.tap(find.text('INV-1'));
      await _frames(tester);
      await tester.tap(
        find.byWidgetPredicate(
          (widget) => widget is TrainingTarget && widget.id == 'invoice.pay',
        ),
      );
      await _frames(tester);
      expect(find.byType(BankQrPaymentSheet), findsNothing);
      expect(find.byType(InvoicePaymentMethodSheet), findsOneWidget);
      expect(
        tester
            .widget<Semantics>(
              find.byKey(const ValueKey('invoice.payment.method.bank_qr')),
            )
            .properties
            .selected,
        isTrue,
      );
      expect(api.selections, 0);
      expect(bank.starts, 0);
    },
  );
  for (final method in ['bank_qr', 'usdt_trc20', 'alipay']) {
    testWidgets('legacy $method direct window without choosing again', (
      tester,
    ) async {
      final api = _PaymentApi()
        ..prepared = true
        ..resumeContract = false
        ..preparedMethod = method
        ..omitActivePayment = (method == 'bank_qr');
      final bank = BankQrPaymentService(api);
      await _host(tester, _Api(), paymentApi: api, bankPayments: bank);
      await _open(tester);
      await tester.tap(find.text('INV-1'));
      await _frames(tester);
      await tester.tap(
        find.byWidgetPredicate(
          (widget) => widget is TrainingTarget && widget.id == 'invoice.pay',
        ),
      );
      await _frames(tester);
      expect(find.byType(InvoicePaymentMethodSheet), findsNothing);
      expect(find.byType(BankQrPaymentSheet), findsOneWidget);
      expect(
        tester
            .widget<BankQrPaymentSheet>(find.byType(BankQrPaymentSheet))
            .selection
            ?.method,
        method,
      );
      expect(api.selections, 0);
      expect(api.bankStarts, method == 'bank_qr' ? 1 : 0);
      expect(find.text('Приложить чек'), findsOneWidget);
      final change = find.text('Изменить способ оплаты');
      await tester.ensureVisible(change);
      await tester.tap(change);
      await _frames(tester);
      expect(find.byType(InvoicePaymentMethodSheet), findsOneWidget);
      expect(api.selections, 0);
      expect(tester.takeException(), isNull);
    });
  }
  for (final blocked in ['explicit false', 'locked', 'unavailable']) {
    testWidgets('legacy compatibility respects $blocked', (tester) async {
      final api = _PaymentApi()
        ..prepared = true
        ..resumeContract = (blocked == 'explicit false')
        ..resumeDecision = false
        ..omitActivePayment = true;
      if (blocked == 'locked') api.lockedReason = 'payment_in_review';
      if (blocked == 'unavailable') api.unavailable = true;
      await _host(
        tester,
        _Api(),
        paymentApi: api,
        bankPayments: BankQrPaymentService(api),
      );
      await _open(tester);
      await tester.tap(find.text('INV-1'));
      await _frames(tester);
      await tester.tap(
        find.byWidgetPredicate(
          (widget) => widget is TrainingTarget && widget.id == 'invoice.pay',
        ),
      );
      await _frames(tester);
      expect(find.byType(BankQrPaymentSheet), findsNothing);
      expect(find.byType(InvoicePaymentMethodSheet), findsOneWidget);
      expect(api.selections, 0);
      expect(api.bankStarts, 0);
    });
  }
  test(
    'resume decision distinguishes absent legacy capability from explicit false',
    () {
      final legacy = InvoicePaymentOptions.fromJson({
        'canChange': true,
        'methods': [],
      });
      final denied = InvoicePaymentOptions.fromJson({
        'canChange': true,
        'methods': [],
        'canResumeActivePayment': false,
      });
      expect(legacy.hasResumeDecision, isFalse);
      expect(denied.hasResumeDecision, isTrue);
      expect(denied.canResumeActivePayment, isFalse);
    },
  );
  for (final invoiceCount in [1, 20]) {
    for (final held in [false, true]) {
      testWidgets(
        'iPhone actual payment modal $invoiceCount invoices near-bottom ${held ? 'held20px spring return' : 'fast35px flick dismiss'}',
        (tester) async {
          await _host(
            tester,
            _Api()..rows = invoiceCount,
            platform: TargetPlatform.iOS,
          );
          tester.view.padding = const FakeViewPadding(bottom: 34);
          tester.view.viewPadding = const FakeViewPadding(bottom: 34);
          await _open(tester);
          final sheet = find.byKey(
            const ValueKey('home-payment-invoices-sheet'),
          );
          final header = find.byKey(
            const ValueKey('home-payment-invoices-header'),
          );
          final list = find.byKey(const ValueKey('home-payment-invoice-list'));
          final scroll = tester.state<ScrollableState>(
            find.descendant(of: list, matching: find.byType(Scrollable)).first,
          );
          expect(
            scroll.position.pixels,
            closeTo(scroll.position.minScrollExtent, .01),
          );
          if (invoiceCount > 1) {
            expect(scroll.position.maxScrollExtent, greaterThan(0));
          }
          final pullDistance = held ? 20.0 : 35.0;
          final initialTop = tester.getTopLeft(header).dy;
          final viewport = tester.getRect(list);
          final start = Offset(viewport.center.dx, viewport.bottom - 42);
          expect(start.dy + pullDistance, lessThan(viewport.bottom));
          final gesture = await tester.createGesture();
          await gesture.down(start, timeStamp: Duration.zero);
          await gesture.moveBy(
            Offset(0, pullDistance),
            timeStamp: const Duration(milliseconds: 25),
          );
          await tester.pump();
          if (held) {
            final pulledTop = tester.getTopLeft(header).dy;
            expect(pulledTop, greaterThan(initialTop));
            await tester.pump(const Duration(milliseconds: 375));
            await gesture.up(timeStamp: const Duration(milliseconds: 400));
            await tester.pump();
            expect(sheet, findsOneWidget);
            expect(
              tester.getTopLeft(header).dy,
              greaterThan(initialTop),
              reason: 'held pull returns by spring rather than teleporting',
            );
            await tester.pump(const Duration(milliseconds: 40));
            final settling = tester.getTopLeft(header).dy;
            expect(settling, greaterThan(initialTop));
            expect(settling, lessThan(pulledTop));
            await tester.pumpAndSettle();
            expect(tester.getTopLeft(header).dy, closeTo(initialTop, .1));
          } else {
            await gesture.up(timeStamp: const Duration(milliseconds: 30));
            await tester.pumpAndSettle();
            expect(sheet, findsNothing);
          }
          expect(tester.takeException(), isNull);
        },
      );
    }
  }
  for (final width in [320.0, 390.0, 440.0, 768.0]) {
    testWidgets(
      'payment card opens list then existing invoice detail without route change $width',
      (tester) async {
        final api = _Api();
        final renderKey = GlobalKey();
        final host = await _host(
          tester,
          api,
          width: width,
          height: width == 320 ? 780 : 956,
          renderKey: renderKey,
        );
        expect(find.text('7 счетов к оплате'), findsOneWidget);
        await _open(tester);
        expect(
          find.byKey(const ValueKey('home-payment-invoices-sheet')),
          findsOneWidget,
        );
        expect(find.text('1 счёт'), findsOneWidget);
        final header = find.byKey(
          const ValueKey('home-payment-invoices-header'),
        );
        expect(tester.getSize(header).height, 48);
        expect(
          tester.widget<Text>(find.text('Счета к оплате')).style?.color,
          const Color(0xFF292822),
        );
        final row = find.byKey(const ValueKey('home-payable-invoice-1'));
        expect(tester.widget<Material>(row).color, Colors.white);
        expect(tester.getSize(row).height, closeTo(105, 1));
        expect(find.text('20 нояб. 2026'), findsOneWidget);
        expect(find.text('Ожидает оплаты'), findsOneWidget);
        expect(find.text(r'$10,25'), findsOneWidget);
        if (width == 320 || width == 440) {
          await savePixsoRender(
            tester,
            renderKey,
            width == 320 ? '20:83936' : '20:80796',
            environmentKey: 'PIXSO_PAYABLE_RENDER_DIR',
          );
        }

        expect(find.byType(ClientInvoiceTile), findsOneWidget);
        expect(api.queries.single, {
          'clientCode': 'TEST',
          'skip': 0,
          'take': 50,
          'projection': 'client_list',
          'status': 'unpaid',
        });
        await tester.tap(find.text('INV-1'));
        await _frames(tester);
        expect(find.text('Счёт INV-1'), findsOneWidget);
        expect(find.text('К оплате'), findsOneWidget);
        expect(host.router.routeInformationProvider.value.uri.path, '/');
        expect(find.text('INVOICE_ROUTE'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  }
  for (final (width, height) in [
    (440.0, 956.0),
    (834.0, 1112.0),
    (1440.0, 900.0),
  ]) {
    testWidgets('Pixso payable invoice layout in dark mode at $width', (
      tester,
    ) async {
      final api = _Api()
        ..rows = 3
        ..listRow = (id) => {
          ..._row(id),
          if (id == 2) 'totalCostUSD': 86.20,
          if (id == 2)
            'paymentSummary': {
              'requiredRub': '925.50',
              'creditedRub': '500.00',
              'remainingRub': '425.50',
              'overpaidRub': '0.00',
              'state': 'partial',
            },
        };
      final renderKey = GlobalKey();
      await _host(
        tester,
        api,
        width: width,
        height: height,
        brightness: Brightness.dark,
        renderKey: renderKey,
      );
      await _open(tester);

      final sheet = find.byKey(const ValueKey('home-payment-invoices-sheet'));
      final row = find.byKey(const ValueKey('home-payable-invoice-2'));
      final panel = tester.getRect(sheet);
      expect(tester.widget<ColoredBox>(sheet).color, const Color(0xFF262420));
      expect(tester.widget<Material>(row).color, const Color(0xFF332F29));
      expect(find.text('3 счёта'), findsOneWidget);
      expect(find.text('Частично оплачено'), findsOneWidget);
      expect(find.text(r'$86,20'), findsOneWidget);
      expect(panel.right, closeTo(width, 1));
      expect(panel.bottom, closeTo(height, 1));
      if (width >= 834) {
        expect(panel.top, 0);
        expect(panel.width, closeTo(width * .6, 1));
        expect(tester.getTopLeft(row).dx, closeTo(panel.left + 24, 1));
        expect(
          tester.getSize(row).width,
          closeTo(width == 1440 ? 612 : 452, 1),
        );
      } else {
        expect(panel.height, closeTo(449, 2));
        expect(tester.getTopLeft(row).dx, 16);
      }
      await savePixsoRender(tester, renderKey, switch (width) {
        834 => '20:85001',
        1440 => '20:84722',
        _ => '20:81391',
      }, environmentKey: 'PIXSO_PAYABLE_RENDER_DIR');

      await tester.tap(row);
      await _frames(tester);
      expect(find.text('Счёт INV-2'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets('payable invoice wraps long values at 320 px in Chinese', (
    tester,
  ) async {
    const invoiceNumber = '2A-01-LONG-INVOICE-2026-111234';
    final api = _Api()
      ..listRow = (id) => {..._row(id), 'invoiceNumber': invoiceNumber};
    await _host(tester, api, width: 320, locale: const Locale('zh'));
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await _open(tester);
    expect(find.text('待付款账单'), findsOneWidget);
    expect(find.text('共 1 笔账单'), findsOneWidget);
    expect(find.text('等待付款'), findsOneWidget);
    expect(find.text(invoiceNumber), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  for (final width in [320.0, 390.0, 440.0, 768.0]) {
    testWidgets(
      'actual Home warehouse label keeps both copy actions usable $width',
      (tester) async {
        String? copied;
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          (call) async {
            if (call.method == 'Clipboard.setData') {
              copied = (call.arguments as Map)['text'] as String;
            }
            return null;
          },
        );
        addTearDown(
          () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
            SystemChannels.platform,
            null,
          ),
        );
        final profile = ClientProfile(
          id: 1,
          fullName: 'Тестовый клиент',
          email: 'fixture@example.test',
          balance: 0,
          isActive: true,
          codes: const [ClientCodeInfo(id: 1, code: 'TEST')],
          createdAt: DateTime(2026),
          agent: const AgentInfo(
            id: 1,
            name: '2A Test',
            warehouseAddress: ' 浙江义乌测试仓(不要隐藏代码 OLD) ',
            warehousePhone: ' +86 123456789 ',
          ),
        );
        final host = await _host(
          tester,
          _Api(),
          width: width,
          realHome: true,
          profile: profile,
        );
        final address = find.text('Скопировать адрес с кодом');
        final check = find.text('Проверить адрес');
        final phone = find.text('Скопировать');
        await tester.scrollUntilVisible(
          address,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await _frames(tester);
        final registry = host.container.read(trainingTargetRegistryProvider);
        final checkerTarget = registry.contextFor('warehouse.check');
        expect(checkerTarget, isNotNull);
        expect(
          registry.activationFor('warehouse.check', checkerTarget!),
          isNull,
          reason: 'A passive tour must not invoke the native image picker',
        );
        for (final label in [address, check, phone]) {
          final paragraph = tester.renderObject<RenderParagraph>(label);
          final text = paragraph.text.toPlainText();
          final lines = paragraph
              .getBoxesForSelection(
                TextSelection(baseOffset: 0, extentOffset: text.length),
              )
              .map((box) => box.top)
              .toSet();
          if (label != phone && (width == 390 || width == 768)) {
            expect(lines.length, inInclusiveRange(1, 2), reason: text);
          } else {
            expect(lines, hasLength(1), reason: text);
          }
        }
        final addressButton = find.widgetWithText(
          OutlinedButton,
          'Скопировать адрес с кодом',
        );
        final checkButton = find.widgetWithText(
          OutlinedButton,
          'Проверить адрес',
        );
        final phoneButton = find.widgetWithText(
          width == 320 ? OutlinedButton : TextButton,
          'Скопировать',
        );
        final addressBounds = tester.getRect(addressButton);
        final checkBounds = tester.getRect(checkButton);
        if (width == 320) {
          final phoneBounds = tester.getRect(phoneButton);
          expect(checkBounds.top, greaterThan(addressBounds.bottom));
          expect(checkBounds.top, phoneBounds.top);
          expect(checkBounds.right, lessThan(phoneBounds.left));
        } else {
          expect(checkBounds.left, greaterThan(addressBounds.right));
          expect(checkBounds.top, closeTo(addressBounds.top, 1));
          expect(checkBounds.bottom, closeTo(addressBounds.bottom, 1));
        }
        expect(
          tester.getCenter(phoneButton).dy,
          greaterThan(tester.getCenter(addressButton).dy),
        );
        expect(tester.getSize(addressButton).height, greaterThanOrEqualTo(44));
        expect(tester.getSize(phoneButton).height, greaterThanOrEqualTo(44));
        await tester.tap(addressButton);
        await _frames(tester);
        expect(copied, '浙江义乌测试仓(不要隐藏代码 TEST)');
        expect(find.text('Адрес склада скопирован'), findsOneWidget);
        await tester.tap(find.text('Понятно'));
        await _frames(tester);
        await tester.ensureVisible(phoneButton);
        await tester.tap(phoneButton);
        await _frames(tester);
        expect(copied, '+86 123456789');
        expect(find.text('Телефон склада скопирован'), findsOneWidget);
        expect(find.text('Адрес склада скопирован'), findsNothing);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 4));
      },
    );
  }
  testWidgets(
    'server pagination retains earlier invoices and retries a failed next page',
    (tester) async {
      final api = _Api()
        ..hasMore = true
        ..failNextPage = 1;
      await _host(tester, api);
      await _open(tester);
      final more = find.byKey(const ValueKey('home-payment-invoices-more'));
      await tester.ensureVisible(more);
      await tester.tap(more);
      await _frames(tester);
      expect(find.text('INV-1'), findsOneWidget);
      expect(
        find.text('Не удалось загрузить следующую страницу'),
        findsOneWidget,
      );
      await tester.tap(
        find.byKey(const ValueKey('home-payment-invoices-retry')),
      );
      await _frames(tester);
      expect(
        find.text('Не удалось загрузить следующую страницу'),
        findsNothing,
      );
      final second = find.text('INV-2');
      await tester.scrollUntilVisible(
        second,
        160,
        scrollable: find.byType(Scrollable).last,
      );
      expect(second, findsOneWidget);
      expect(api.queries.where((query) => query['skip'] == 50).length, 2);
      expect(api.queries.every((query) => query['status'] == 'unpaid'), isTrue);
      expect(
        find.byKey(const ValueKey('home-payment-invoices-more')),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('initial invoice error has explicit retry', (tester) async {
    final api = _Api()..failFirst = 1;
    final renderKey = GlobalKey();
    await _host(
      tester,
      api,
      width: 440,
      height: 956,
      brightness: Brightness.dark,
      renderKey: renderKey,
    );
    await _open(tester);
    expect(find.text('Не удалось загрузить счета'), findsOneWidget);
    await savePixsoRender(
      tester,
      renderKey,
      '20:82171',
      environmentKey: 'PIXSO_PAYABLE_RENDER_DIR',
    );
    await tester.tap(find.byKey(const ValueKey('home-payment-invoices-retry')));
    await _frames(tester);
    expect(find.text('INV-1'), findsOneWidget);
    expect(api.queries.length, 2);
  });
  testWidgets(
    'fresh server empty state replaces a cached positive home count',
    (tester) async {
      await _host(tester, _Api()..empty = true);
      await _open(tester);
      expect(find.text('Нет счетов, требующих оплаты'), findsOneWidget);
      expect(find.byType(ClientInvoiceTile), findsNothing);
    },
  );
  testWidgets('changing active client code removes the old invoice list', (
    tester,
  ) async {
    final api = _Api();
    final host = await _host(tester, api);
    await _open(tester);
    expect(find.text('INV-1'), findsOneWidget);
    host.container.read(_code.notifier).select('OTHER');
    await _frames(tester);
    expect(find.byType(ClientInvoiceTile), findsNothing);
    expect(find.textContaining('Выбранный клиент изменился'), findsOneWidget);
    expect(api.queries.length, 1);
  });
  testWidgets(
    'same code with another authenticated client clears cached invoice rows',
    (tester) async {
      final api = _Api();
      final host = await _host(tester, api);
      await _open(tester);
      expect(find.text('INV-1'), findsOneWidget);
      (host.container.read(authProvider.notifier) as _LoggedIn).switchClient();
      await _frames(tester);
      expect(find.byType(ClientInvoiceTile), findsNothing);
      expect(find.textContaining('Выбранный клиент изменился'), findsOneWidget);
    },
  );
  testWidgets('loading invoice list can be dismissed', (tester) async {
    final api = _Api()..pending = Completer<Response<dynamic>>();
    await _host(tester, api);
    await _open(tester);
    expect(find.text('Загружаем список'), findsOneWidget);
    expect(find.byType(ClientInvoiceTile), findsNothing);
    await tester.tapAt(const Offset(8, 8));
    await _frames(tester);
    expect(
      find.byKey(const ValueKey('home-payment-invoices-sheet')),
      findsNothing,
    );
    api.pending!.complete(
      Response(
        data: {'data': [], 'total': 0, 'hasMore': false},
        requestOptions: RequestOptions(path: '/invoices'),
        statusCode: 200,
      ),
    );
    await _frames(tester);
    expect(tester.takeException(), isNull);
  });
}
