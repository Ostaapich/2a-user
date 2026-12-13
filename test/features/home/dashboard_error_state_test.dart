import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:twoalogisticcabineuser/src/core/cache/stale_data_cache.dart';
import 'package:twoalogisticcabineuser/src/core/network/api_client.dart';
import 'package:twoalogisticcabineuser/src/core/persistence/shared_preferences_provider.dart';
import 'package:twoalogisticcabineuser/src/app/theme/app_theme.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_colors.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_interface_style.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_layout.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_skeleton.dart';
import 'package:twoalogisticcabineuser/src/features/tracks/data/tracks_provider.dart';
import 'package:twoalogisticcabineuser/src/features/assemblies/data/assemblies_provider.dart';
import 'package:twoalogisticcabineuser/src/features/assemblies/domain/assembly_item.dart';
import 'package:twoalogisticcabineuser/src/features/invoices/data/invoices_provider.dart';
import 'package:twoalogisticcabineuser/src/features/home/presentation/home_screen.dart';
import 'package:twoalogisticcabineuser/src/features/home/presentation/cargo_home_widgets.dart';
import 'package:twoalogisticcabineuser/src/features/post/presentation/post_design.dart'
    show ShopBanner;
import 'package:twoalogisticcabineuser/src/features/home/data/current_cny_rate_provider.dart';
import 'package:twoalogisticcabineuser/src/features/home/data/home_counts_provider.dart';
import 'package:twoalogisticcabineuser/src/features/auth/data/auth_provider.dart';
import 'package:twoalogisticcabineuser/src/features/post/data/post_api.dart';
import 'package:twoalogisticcabineuser/src/features/clients/application/client_codes_controller.dart';
import 'package:twoalogisticcabineuser/src/features/profile/data/profile_provider.dart';
import 'package:twoalogisticcabineuser/src/features/photos/data/photos_provider.dart';
import 'package:twoalogisticcabineuser/src/features/photos/domain/photo_item.dart';
import 'package:twoalogisticcabineuser/src/features/referral/data/referral_provider.dart';
import 'package:twoalogisticcabineuser/src/features/self_buyout/data/self_buyout_models.dart';
import 'package:twoalogisticcabineuser/src/features/self_buyout/data/self_buyout_service.dart';
import 'package:twoalogisticcabineuser/src/features/training/presentation/training_target.dart';
import 'package:twoalogisticcabineuser/src/features/tracks/domain/track_item.dart';
import 'package:twoalogisticcabineuser/src/features/tracks/presentation/widgets/track_sheet_surface.dart';
import 'package:twoalogisticcabineuser/src/features/news/data/news_provider.dart';
import 'package:twoalogisticcabineuser/src/features/rules/data/client_terms_provider.dart';
import 'package:twoalogisticcabineuser/src/features/rules/domain/client_terms_snapshot.dart';
import 'package:twoalogisticcabineuser/src/features/rules/domain/rule_item.dart';
import 'package:twoalogisticcabineuser/src/features/shell/application/shell_branch_provider.dart';
import '../../helpers/pixso_render.dart';

class _UnavailableApi extends ApiClient {
  _UnavailableApi({this.assemblyDetails});

  final Map<String, dynamic>? assemblyDetails;

  @override
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    if (path == '/assemblies/19' && assemblyDetails != null) {
      return Response<T>(
        requestOptions: RequestOptions(path: path),
        data: assemblyDetails as T,
        statusCode: 200,
      );
    }
    throw DioException(
      requestOptions: RequestOptions(path: path),
      type: DioExceptionType.connectionError,
    );
  }
}

class _LoggedIn extends AuthNotifier {
  @override
  AuthState build() => const AuthState(isLoggedIn: true, isLoading: false);
}

class _DashboardAuth extends AuthNotifier {
  @override
  AuthState build() =>
      const AuthState(isLoggedIn: true, isLoading: false, clientId: 17);
}

final _dashboardCodeProvider = NotifierProvider<_DashboardCode, String>(
  _DashboardCode.new,
);

class _DashboardCode extends Notifier<String> {
  @override
  String build() => 'A-001';

  void select(String code) => state = code;
}

Widget _dashboardWithSidebarBounds({
  AppInterfaceStyle style = AppInterfaceStyle.strict,
  GlobalKey? boundary,
}) => MaterialApp(
  theme: style == AppInterfaceStyle.bubble
      ? AppTheme.lightWithColors(
          BrandColors.fromHex(null, null, themePreset: 4),
          style: style,
        )
      : null,
  builder: boundary == null
      ? null
      : (_, child) => RepaintBoundary(key: boundary, child: child),
  home: Scaffold(
    body: Builder(
      builder: (context) => Padding(
        padding: EdgeInsets.only(
          left: AppLayout.useSideNavigation(context)
              ? AppLayout.sideNavWidth(context)
              : 0,
        ),
        child: const HomeScreen(),
      ),
    ),
  ),
);

Finder _heroCircles() => find.descendant(
  of: find.byType(CargoHomeIdentity),
  matching: find.byWidgetPredicate(
    (widget) =>
        widget is DecoratedBox &&
        widget.decoration is BoxDecoration &&
        (widget.decoration as BoxDecoration).shape == BoxShape.circle,
  ),
);

Widget _motionHero({bool reduceMotion = false, bool tickersEnabled = true}) =>
    MaterialApp(
      theme: AppTheme.lightWithColors(
        BrandColors.fromHex(null, null, themePreset: 4),
        style: AppInterfaceStyle.bubble,
      ),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: reduceMotion),
        child: TickerMode(enabled: tickersEnabled, child: child!),
      ),
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 408,
            child: CargoHomeIdentity(name: 'Анна Смирнова', onProfile: () {}),
          ),
        ),
      ),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await initializeDateFormatting('ru');
    await loadPixsoFonts();
  });

  testWidgets('home skeleton follows the available width and menu state', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    for (final (width, rail, inset, columns) in [
      (390.0, 0.0, 16.0, 1),
      (768.0, 68.0, 22.0, 1),
      (834.0, 68.0, 22.0, 2),
      (1395.0, 220.0, 28.0, 2),
      (1396.0, 220.0, 28.0, 3),
      (1440.0, 68.0, 28.0, 3),
    ]) {
      tester.view.physicalSize = Size(width, 900);
      await tester.pumpWidget(
        MaterialApp(
          home: Padding(
            padding: EdgeInsets.only(left: rail),
            child: const CargoHomeSkeleton(),
          ),
        ),
      );
      final blocks = find.byType(AppSkeleton);
      final banner = tester.getRect(blocks.first);
      expect(banner.left, rail + inset);
      expect(banner.right, width - inset);
      expect(
        tester.getSize(blocks.at(2)).width,
        closeTo((banner.width - 18 * (columns - 1)) / columns, .01),
      );
    }
  });

  testWidgets('returning to a client code refreshes its dashboard data', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({'terms_accepted': true});
    final prefs = await SharedPreferences.getInstance();
    final countRequests = <String>[];
    final digestRequests = <String>[];
    final container = ProviderContainer(
      retry: (_, _) => null,
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        apiClientProvider.overrideWithValue(_UnavailableApi()),
        authProvider.overrideWith(_LoggedIn.new),
        activeClientCodeProvider.overrideWith(
          (ref) => ref.watch(_dashboardCodeProvider),
        ),
        clientProfileProvider.overrideWith((ref) async => null),
        homeTracksCountProvider.overrideWith((ref, code) async {
          countRequests.add(code);
          return 10 + countRequests.length;
        }),
        homePendingTracksCountProvider.overrideWith((ref, code) async => 0),
        homeAssemblyStageCountProvider.overrideWith((ref, key) async => 0),
        tracksDigestProvider.overrideWith((ref, code) async {
          digestRequests.add(code);
          return [];
        }),
        assembliesDigestProvider.overrideWith((ref, code) async => []),
        invoicesDigestProvider.overrideWith((ref, code) async => []),
        photosRecentProvider.overrideWith((ref, key) async => []),
        currentCnyRateProvider.overrideWith((ref) async => null),
        selfBuyoutAvailabilityProvider.overrideWithValue(
          const AsyncData(SelfBuyoutAvailability(available: false)),
        ),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: _dashboardWithSidebarBounds(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('11'), findsOneWidget);

    final code = container.read(_dashboardCodeProvider.notifier);
    code.select('B-002');
    await tester.pumpAndSettle();
    expect(find.text('12'), findsOneWidget);

    code.select('A-001');
    await tester.pumpAndSettle();
    expect(countRequests, ['A-001', 'B-002', 'A-001']);
    expect(digestRequests, countRequests);
    expect(find.text('13'), findsOneWidget);
    expect(find.text('11'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Bubble hero moves its circles once and then becomes idle', (
    tester,
  ) async {
    await tester.pumpWidget(_motionHero());
    final circles = _heroCircles();
    final firstCircle = tester.getRect(circles.first);
    final arrow = tester.getRect(circles.last);
    final name = tester.getRect(find.text('Анна Смирнова'));

    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.getRect(circles.first), isNot(firstCircle));
    expect(tester.getRect(circles.last), arrow);
    expect(tester.getRect(find.text('Анна Смирнова')), name);

    await tester.pumpAndSettle();
    expect(tester.getRect(circles.first), firstCircle);
    expect(tester.binding.hasScheduledFrame, isFalse);

    await tester.pumpWidget(_motionHero());
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.getRect(circles.first), firstCircle);
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  for (final reduceMotion in [true, false]) {
    testWidgets(
      'Bubble hero finishes its drift when ${reduceMotion ? 'Reduce Motion is enabled' : 'tickers are muted'}',
      (tester) async {
        await tester.pumpWidget(_motionHero());
        final circle = _heroCircles().first;
        final initial = tester.getRect(circle);

        await tester.pump(const Duration(milliseconds: 400));
        expect(tester.getRect(circle), isNot(initial));
        await tester.pumpWidget(
          _motionHero(reduceMotion: reduceMotion, tickersEnabled: reduceMotion),
        );
        expect(tester.getRect(circle), initial);
        await tester.pumpAndSettle();
        expect(tester.binding.hasScheduledFrame, isFalse);

        await tester.pumpWidget(_motionHero());
        await tester.pump(const Duration(milliseconds: 400));
        expect(tester.getRect(circle), initial);
        expect(tester.binding.hasScheduledFrame, isFalse);
      },
    );
  }

  for (final (width, brightness) in [
    (320.0, Brightness.dark),
    (440.0, Brightness.light),
  ]) {
    testWidgets('Bubble greeting matches the Pixso layers at $width', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 550);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final brand = BrandColors.fromHex(null, null, themePreset: 4);
      const bubble = AppInterfaceStyle.bubble;
      var profileOpened = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: brightness == Brightness.dark
              ? AppTheme.darkWithColors(brand, style: bubble)
              : AppTheme.lightWithColors(brand, style: bubble),
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(16),
              child: CargoHomeIdentity(
                name: 'Смирнова Анна Сергеевна',
                onProfile: () => profileOpened = true,
              ),
            ),
          ),
        ),
      );

      final hero = find.byType(CargoHomeIdentity);
      final greeting = find.text('Добрый день');
      final name = find.text('Смирнова Анна Сергеевна');
      expect(tester.widget<Text>(greeting).style!.color, Colors.white);
      expect(tester.widget<Text>(name).style!.color, Colors.white);
      expect(
        tester.widget<Text>(greeting).style!.fontSize,
        width == 320 ? 13 : 14,
      );
      expect(tester.widget<Text>(name).style!.fontSize, width == 320 ? 21 : 25);
      final circles = _heroCircles();
      expect(
        tester
            .widgetList<DecoratedBox>(circles)
            .map((widget) => (widget.decoration as BoxDecoration).color),
        [
          Colors.white.withValues(alpha: .075),
          const Color(0xFFFF5F02).withValues(alpha: .15),
          Colors.white.withValues(alpha: .085),
          Colors.white.withValues(alpha: .14),
        ],
      );
      final arrow = tester.getRect(circles.last);
      final banner = tester.getRect(hero);
      expect(banner.height, 90);
      expect(arrow.size, const Size(28, 28));
      expect(arrow.top - banner.top, 36);
      expect(
        banner.right - arrow.right,
        closeTo(width == 320 ? 13.84 : 22.84, .01),
      );
      await tester.tapAt(arrow.center);
      expect(profileOpened, isTrue);
    });
    testWidgets('Bubble aligns track actions with statuses at $width', (
      tester,
    ) async {
      final opened = <String>[];
      tester.view.physicalSize = Size(width, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final brand = BrandColors.fromHex(null, null, themePreset: 4);
      const bubble = AppInterfaceStyle.bubble;
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: brightness == Brightness.dark
                ? AppTheme.darkWithColors(brand, style: bubble)
                : AppTheme.lightWithColors(brand, style: bubble),
            home: Scaffold(
              body: Padding(
                padding: const EdgeInsets.all(16),
                child: CargoHomeStages(
                  title: 'Трек-номера',
                  stages: [
                    (
                      title: 'В ожидании',
                      icon: 'truck',
                      count: 3,
                      onTap: () => opened.add('pending'),
                    ),
                    (
                      title: 'На складе',
                      icon: 'warehouse',
                      count: 5,
                      onTap: () => opened.add('warehouse'),
                    ),
                  ],
                  trackActions: CargoHomeTrackActions(
                    onAddTrack: () => opened.add('add'),
                    onCreateAssembly: () => opened.add('assemble'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      final cards = find.byWidgetPredicate(
        (widget) =>
            widget is DecoratedBox &&
            widget.decoration is BoxDecoration &&
            (widget.decoration as BoxDecoration).borderRadius ==
                BorderRadius.circular(25) &&
            (widget.decoration as BoxDecoration).boxShadow != null,
      );
      expect(cards, findsNWidgets(2));
      final status = tester.getRect(
        find.byWidgetPredicate(
          (widget) => widget is TrainingTarget && widget.id == 'home.tracks',
        ),
      );
      final actions = [
        find.widgetWithText(OutlinedButton, 'Добавить трек'),
        find.widgetWithText(FilledButton, 'Создать сборку'),
      ];
      expect(
        tester
            .widget<FilledButton>(actions.last)
            .style!
            .foregroundColor!
            .resolve({}),
        Colors.white,
      );
      expect(status.height, 70);
      for (final (index, action) in actions.indexed) {
        final card = tester.getRect(cards.at(index));
        final button = tester.getRect(action);
        expect(card.height, 132);
        expect(button.height, 44);
        expect(button.left - card.left, 12);
        expect(card.right - button.right, 12);
        expect(button.top - status.bottom, 8);
        expect(card.bottom - button.bottom, 10);
      }
      await tester.tap(find.text('В ожидании'));
      await tester.tap(find.text('На складе'));
      for (final action in actions) {
        await tester.tap(action);
      }
      expect(opened, ['pending', 'warehouse', 'add', 'assemble']);
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets('Bubble assembly card uses one separator on a narrow screen', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final opened = <String>[];
    final brand = BrandColors.fromHex(null, null, themePreset: 4);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightWithColors(brand, style: AppInterfaceStyle.bubble),
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: CargoHomeStages(
              title: 'Сборки',
              assembly: true,
              stages: [
                for (final (index, title) in [
                  'На складе',
                  'Отправлены',
                  'Прибыли',
                ].indexed)
                  (
                    title: title,
                    icon: 'truck',
                    count: index + 1,
                    onTap: () => opened.add(title),
                  ),
              ],
            ),
          ),
        ),
      ),
    );

    final card = tester.getRect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Container &&
            widget.decoration is BoxDecoration &&
            (widget.decoration as BoxDecoration).borderRadius ==
                BorderRadius.circular(25),
      ),
    );
    expect(card.size, const Size(288, 88));
    final rule = tester.getRect(
      find.byWidgetPredicate(
        (widget) => widget is Positioned && widget.height == 1,
      ),
    );
    expect(rule.top - card.top, 38);
    expect(rule.left - card.left, 16);
    expect(card.right - rule.right, 16);

    tester.platformDispatcher.textScaleFactorTestValue = 1.8;
    await tester.pumpAndSettle();
    for (final title in ['На складе', 'Отправлены', 'Прибыли']) {
      final finder = find.text(title);
      expect(tester.getRect(finder).width, greaterThan(0));
      await tester.tap(finder);
    }
    expect(opened, ['На складе', 'Отправлены', 'Прибыли']);
    expect(tester.takeException(), isNull);
  });
  for (final (width, scale) in [(320.0, 1.0), (360.0, 1.5), (390.0, 1.8)]) {
    testWidgets('home cards and service shortcuts fit at $width × $scale', (
      tester,
    ) async {
      const name = 'Анна Александрова';
      const code = 'QA-756';
      final openedServices = <String>[];
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 900);
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  CargoHomeIdentity(name: name, onProfile: () {}),
                  CargoHomeStages(
                    title: 'Сборки',
                    assembly: true,
                    stages: [
                      for (final label in [
                        'На складе',
                        'Отправлены',
                        'Прибыли',
                      ])
                        (title: label, icon: 'truck', count: 1, onTap: () {}),
                    ],
                  ),
                  const CargoWarehouseLabel(
                    agent: AgentInfo(
                      id: 1,
                      name: 'Тест',
                      warehouseAddress: '中国',
                    ),
                    clientCode: code,
                    highlightCopy: false,
                  ),
                  CargoHomeServices(
                    onSelfBuyout: () => openedServices.add('self-buyout'),
                    onTariffs: () => openedServices.add('tariffs'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final surname = tester.renderObject<RenderParagraph>(find.text(name));
      final span = surname.getBoxesForSelection(
        const TextSelection(baseOffset: 5, extentOffset: name.length),
      );
      expect(span.map((box) => box.top).toSet(), hasLength(1));
      for (final label in [code, 'Отправлены']) {
        final paragraph = tester.renderObject<RenderParagraph>(
          find.text(label),
        );
        final span = paragraph.getBoxesForSelection(
          TextSelection(baseOffset: 0, extentOffset: label.length),
        );
        expect(span.map((box) => box.top).toSet(), hasLength(1));
        final box = tester.getRect(find.text(label));
        expect(box.right, lessThanOrEqualTo(width));
        expect(box.left, greaterThanOrEqualTo(0));
      }
      for (final title in ['Самовыкуп', 'Тарифы']) {
        final label = find.text(title);
        await tester.ensureVisible(label);
        await tester.tap(label);
      }
      expect(openedServices, ['self-buyout', 'tariffs']);
      expect(tester.takeException(), isNull);
    });
  }
  for (final style in AppInterfaceStyle.values) {
    testWidgets(
      '${style.name} dashboard retries only failed data and preserves its layout',
      (tester) async {
        final boundary = GlobalKey();
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(390, 930);
        addTearDown(tester.view.reset);
        SharedPreferences.setMockInitialValues({'terms_accepted': true});
        final prefs = await SharedPreferences.getInstance();
        var trackCalls = 0;
        var assemblyCalls = 0;
        final container = ProviderContainer(
          retry: (_, _) => null,
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            authProvider.overrideWith(_LoggedIn.new),
            postOverviewProvider.overrideWithValue(const AsyncData({})),
            activeClientCodeProvider.overrideWithValue('TEST'),
            clientProfileProvider.overrideWith(
              (ref) async => ClientProfile(
                id: 1,
                fullName: 'Анна',
                email: 'fixture@example.test',
                balance: 0,
                isActive: true,
                codes: const [],
                createdAt: DateTime(2026),
                agent: const AgentInfo(
                  id: 1,
                  name: '2A Test',
                  warehouseAddress: '浙江省义乌市',
                ),
              ),
            ),
            homeTracksCountProvider('TEST').overrideWith((ref) async {
              if (++trackCalls == 1) throw StateError('offline');
              return 7;
            }),
            homePendingTracksCountProvider(
              'TEST',
            ).overrideWith((ref) async => 0),
            for (final stage in HomeAssemblyStage.values)
              homeAssemblyStageCountProvider(('TEST', stage)).overrideWith((
                ref,
              ) async {
                if (stage == HomeAssemblyStage.shipped) assemblyCalls++;
                return stage == HomeAssemblyStage.shipped ? 37 : 0;
              }),
            invoicesCountProvider('TEST').overrideWith((ref) async => 8),
            tracksWeeklyCountProvider('TEST').overrideWith((ref) async => 1),
            assembliesWeeklyCountProvider(
              'TEST',
            ).overrideWith((ref) async => 2),
            invoicesWeeklyCountProvider('TEST').overrideWith((ref) async => 3),
            tracksDigestProvider('TEST').overrideWith((ref) async => []),
            assembliesDigestProvider('TEST').overrideWith((ref) async => []),
            invoicesDigestProvider('TEST').overrideWith((ref) async => []),
            photosRecentProvider.overrideWith((ref, arg) async => []),
            currentCnyRateProvider.overrideWith((ref) async => null),
            selfBuyoutAvailabilityProvider.overrideWithValue(
              const AsyncData(SelfBuyoutAvailability(available: false)),
            ),
            referralProvider.overrideWith(
              (ref) async => throw StateError('unused'),
            ),
          ],
        );
        addTearDown(container.dispose);
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: _dashboardWithSidebarBounds(
              style: style,
              boundary: boundary,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('dashboard-load-error')),
          findsOneWidget,
        );
        await tester.tap(find.widgetWithText(TextButton, 'Повторить'));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('dashboard-load-error')),
          findsNothing,
        );
        expect(container.read(homeTracksCountProvider('TEST')).requireValue, 7);
        final bubble = style == AppInterfaceStyle.bubble;
        final serviceFinder = find.byType(CargoHomeServices);
        expect(
          tester.widget<CargoHomeServices>(serviceFinder).onSelfBuyout,
          isNotNull,
        );
        final warehouseFinder = find.byType(CargoWarehouseLabel);
        final scrollable = find.byType(Scrollable).first;
        Future<void> expectMobileServiceOrder() async {
          if (warehouseFinder.evaluate().isEmpty) {
            await tester.scrollUntilVisible(
              warehouseFinder,
              100,
              scrollable: scrollable,
            );
          }
          final services = tester.getRect(serviceFinder);
          final warehouse = tester.getRect(warehouseFinder);
          expect(services.bottom, lessThan(warehouse.top));
        }

        expect(
          find.text('Помощь с Alipay и WeChat'),
          bubble ? findsOneWidget : findsNothing,
        );
        await expectMobileServiceOrder();
        final catalog = tester.getRect(find.byType(ShopBanner));
        final assemblies = tester.getRect(find.byType(CargoHomeStages).last);
        final mobileServices = tester.getRect(find.byType(CargoHomeServices));
        if (bubble) {
          expect(catalog.bottom, lessThan(assemblies.top));
          expect(assemblies.bottom, lessThan(mobileServices.top));
        } else {
          expect(assemblies.bottom, lessThan(catalog.top));
          expect(catalog.bottom, lessThan(mobileServices.top));
        }
        tester.state<ScrollableState>(scrollable).position.jumpTo(0);
        await tester.pumpAndSettle();
        await savePixsoRender(
          tester,
          boundary,
          'home-${style.name}-390',
          environmentKey: 'PIXSO_INTERFACE_RENDER_DIR',
        );
        for (final (width, left, right, cardWidth) in [
          (834.0, 90.0, 460.0, 352.0),
          (1280.0, 248.0, 759.0, 493.0),
          (1440.0, 248.0, 839.0, 573.0),
        ]) {
          tester.view.physicalSize = Size(width, 930);
          await tester.pumpAndSettle();
          final identity = tester.getRect(find.byType(CargoHomeIdentity));
          final services = tester.getRect(find.byType(CargoHomeServices));
          final rates = tester.getRect(find.byType(CargoHomeRates));
          final tracks = tester.getRect(find.byType(CargoHomeStages).first);
          final assemblies = tester.getRect(find.byType(CargoHomeStages).last);
          final catalog = tester.getRect(find.byType(ShopBanner));
          expect(identity.left, left);
          expect(identity.width, rates.width);
          expect(services.left, right);
          expect(services.width, cardWidth);
          expect(services.top, tracks.top);
          expect(rates.left, left);
          expect(rates.width, 2 * cardWidth + 18);
          expect(rates.top - identity.bottom, 12);
          expect(tracks.top - rates.bottom, 16);
          final warehouse = tester.getRect(find.byType(CargoWarehouseLabel));
          expect(assemblies.top - tracks.bottom, 18);
          expect(warehouse.top - assemblies.bottom, 16);
          expect(warehouse.left, left);
          expect(services.height, closeTo(51, 1));
          expect(catalog.left, right);
          expect(catalog.width, services.width);
          expect(catalog.top - services.bottom, 13);
          await savePixsoRender(
            tester,
            boundary,
            'home-${style.name}-${width.toInt()}',
            environmentKey: 'PIXSO_INTERFACE_RENDER_DIR',
          );
        }
        tester.view.physicalSize = const Size(768, 930);
        await tester.pumpAndSettle();
        await expectMobileServiceOrder();
        final identity = tester.getRect(find.byType(CargoHomeIdentity));
        final services = tester.getRect(serviceFinder);
        expect(services.left, identity.left);
        expect(services.top, greaterThan(identity.bottom));
        expect(assemblyCalls, 1);
        expect(trackCalls, 2);
        expect(tester.takeException(), isNull);
      },
    );
  }
  testWidgets(
    'home preserves the digest on return and opens only the chosen assembly',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1440, 900);
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final now = DateTime(2026, 11, 25);
      var checks = 0;
      var rate = 12.0;
      final reads = <String>[];
      final pending = Completer<List<TrackItem>>();
      final container = ProviderContainer(
        retry: (_, _) => null,
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          apiClientProvider.overrideWithValue(_UnavailableApi()),
          authProvider.overrideWith(_DashboardAuth.new),
          activeClientCodeProvider.overrideWith(
            (ref) => ref.watch(_dashboardCodeProvider),
          ),
          clientAgentIdProvider.overrideWithValue(9),
          clientTermsSnapshotProvider.overrideWith((ref) async {
            checks++;
            return ClientTermsSnapshot(
              clientId: 17,
              agentId: 9,
              available: true,
              accepted: true,
              revision: 'a' * 64,
              acceptedAt: now,
              rules: const [
                RuleItem(
                  slug: 'rules',
                  title: 'Rules',
                  excerpt: '',
                  content: 'Terms',
                  order: 1,
                ),
              ],
            );
          }),
          clientProfileProvider.overrideWith((ref) async => null),
          homeTracksCountProvider.overrideWith((ref, arg) async => 1),
          homePendingTracksCountProvider.overrideWith((ref, arg) async => 0),
          homeAssemblyStageCountProvider.overrideWith((ref, arg) async => 0),
          tracksDigestProvider.overrideWith((ref, arg) async => []),
          invoicesDigestProvider.overrideWith((ref, arg) async => []),
          photosRecentProvider.overrideWith((ref, arg) async => []),
          currentCnyRateProvider.overrideWith(
            (ref) async => CurrentCnyRate(date: now, rubPerCny: rate),
          ),
          selfBuyoutAvailabilityProvider.overrideWithValue(
            const AsyncLoading(),
          ),
          assembliesDigestProvider.overrideWith(
            (ref, code) async => [
              if (code == 'A-001')
                for (var i = 1; i <= 10; i++)
                  AssemblyItem.fromJson({
                    'id': i,
                    'number': 'SB-$i',
                    'status': 'shipped',
                    'createdAt': now.toIso8601String(),
                    'updatedAt': now
                        .subtract(Duration(minutes: i))
                        .toIso8601String(),
                  }),
            ],
          ),
          tracksListProvider.overrideWith((ref, arg) async {
            reads.add('${arg.clientCode}/${arg.assemblyId}');
            if (arg.assemblyId == '2') return pending.future;
            return [
              TrackItem.fromJson({
                'id': 41,
                'trackNumber': 'TRACK-41',
                'status': 'shipped',
                'createdAt': now.toIso8601String(),
                'assembly': {'id': 1, 'number': 'SB-1', 'status': 'shipped'},
              }),
            ];
          }),
        ],
      );
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: _dashboardWithSidebarBounds(),
        ),
      );
      await tester.pumpAndSettle();
      final digest = find.byType(CargoHomeUpdates);
      final original = tester.widget<CargoHomeUpdates>(digest);
      expect(original.updates, hasLength(10));
      expect(checks, 1);
      final tab = container.read(activeShellBranchIndexProvider.notifier);
      tab.setIndex(ShellBranchIndex.tracks);
      await tester.pump();
      tab.setIndex(ShellBranchIndex.home);
      await tester.pump();
      await tester.pumpAndSettle();
      expect(checks, 2);
      expect(tester.widget(digest), same(original));
      rate = 13.5;
      container.invalidate(currentCnyRateProvider);
      await tester.pumpAndSettle();
      await tester.pump();
      expect(
        tester
            .widget<CargoHomeRates>(find.byType(CargoHomeRates))
            .rate
            .value
            ?.rubPerCny,
        13.5,
      );
      expect(tester.widget(digest), same(original));
      expect(reads, isEmpty);

      await tester.ensureVisible(find.text('SB-1'));
      await tester.tap(find.text('SB-1'));
      await tester.pumpAndSettle();
      expect(reads, ['A-001/1']);
      final sheet = find.byWidgetPredicate(
        (widget) => widget is TrackSheetSurface,
      );
      expect(sheet, findsOneWidget);
      expect(find.text('Основное'), findsOneWidget);
      await tester.tap(find.text('Треки'));
      await tester.pumpAndSettle();
      expect(find.text('TRACK-41'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(sheet, findsNothing);

      await tester.ensureVisible(find.text('SB-2'));
      await tester.tap(find.text('SB-2'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(reads, ['A-001/1', 'A-001/2']);
      expect(sheet, findsOneWidget);
      container.read(_dashboardCodeProvider.notifier).select('B-002');
      await tester.pump();
      pending.complete([]);
      await tester.pumpAndSettle();
      expect(sheet, findsNothing);
      expect(find.text('SB-2'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('shows ten latest updates and opens a loading assembly', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final pendingAssemblyTracks = Completer<List<TrackItem>>();
    final now = DateTime(2026, 11, 25, 12);
    final container = ProviderContainer(
      retry: (_, _) => null,
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        apiClientProvider.overrideWithValue(
          _UnavailableApi(
            assemblyDetails: {
              'id': '19',
              'number': 'SB-19',
              'status': 'shipped',
              'statusName': 'Отправлена',
            },
          ),
        ),
        authProvider.overrideWith(_LoggedIn.new),
        activeClientCodeProvider.overrideWithValue('TEST'),
        clientProfileProvider.overrideWith((ref) async => null),
        homeTracksCountProvider.overrideWith((ref, arg) async => 0),
        homePendingTracksCountProvider.overrideWith((ref, arg) async => 0),
        homeAssemblyStageCountProvider.overrideWith((ref, arg) async => 0),
        invoicesCountProvider.overrideWith((ref, arg) async => 0),
        tracksDigestProvider.overrideWith((ref, arg) async => []),
        tracksListProvider.overrideWith(
          (ref, arg) => pendingAssemblyTracks.future,
        ),
        assembliesDigestProvider.overrideWith(
          (ref, arg) async => [
            AssemblyItem.fromJson({
              'id': 19,
              'number': 'SB-19',
              'status': 'shipped',
              'statusName': 'Отправлена',
              'deliveryMethod': 'self_pickup',
              'createdAt': now
                  .subtract(const Duration(days: 16))
                  .toIso8601String(),
              'updatedAt': now.toIso8601String(),
              'events': <Map<String, dynamic>>[
                {
                  'eventType': 'status_changed',
                  'newValue': 'shipped',
                  'createdAt': now
                      .subtract(const Duration(days: 14))
                      .toIso8601String(),
                },
              ],
            }),
          ],
        ),
        invoicesDigestProvider.overrideWith((ref, arg) async => []),
        photosRecentProvider.overrideWith(
          (ref, arg) async => [
            for (var index = 11; index >= 1; index--)
              PhotoItem(
                url: '',
                date: now.subtract(Duration(hours: index)),
                trackingNumber: 'PHOTO-$index',
              ),
          ],
        ),
        currentCnyRateProvider.overrideWith((ref) async => null),
        selfBuyoutAvailabilityProvider.overrideWithValue(const AsyncLoading()),
        referralProvider.overrideWith(
          (ref) async => throw StateError('unused'),
        ),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: _dashboardWithSidebarBounds(),
      ),
    );
    await tester.pumpAndSettle();

    final activity = find.byType(CargoHomeUpdates);
    final activityHeading = find.descendant(
      of: activity,
      matching: find.text('Последние обновления'),
    );
    final rates = find.byType(CargoHomeRates);
    final identity = find.byType(CargoHomeIdentity);
    final tracks = find.byType(CargoHomeStages).first;

    tester.view.physicalSize = const Size(1440, 900);
    await tester.pumpAndSettle();
    final services = find.byType(CargoHomeServices);
    expect(tester.getRect(identity).left, 248);
    expect(tester.getRect(identity).right, 1412);
    expect(tester.getRect(activity).right, 1412);
    expect(tester.getRect(activity).width, 376);
    expect(
      tester.widget<Text>(activityHeading).style?.fontSize,
      closeTo(19 * 376 / 408, .01),
    );
    expect(tester.getRect(services).left - tester.getRect(tracks).right, 18);
    expect(tester.getRect(activity).left - tester.getRect(services).right, 18);
    expect(tester.getRect(activity).top, tester.getRect(tracks).top);

    tester.view.physicalSize = const Size(834, 1112);
    await tester.pumpAndSettle();
    expect(tester.getRect(activity).left, 460);
    expect(
      tester.widget<Text>(activityHeading).style?.fontSize,
      closeTo(19 * 352 / 408, .01),
    );
    expect(
      tester.getRect(activity).top,
      greaterThan(tester.getRect(rates).bottom),
    );

    tester.view.physicalSize = const Size(360, 780);
    await tester.pumpAndSettle();
    final assembly = find.text('SB-19');
    await tester.scrollUntilVisible(assembly, 200);
    expect(find.text('Данные сборки обновлены'), findsOneWidget);
    expect(find.text('Сборка передана перевозчику'), findsNothing);
    expect(find.text('Фотоотчёт готов'), findsNWidgets(9));
    expect(find.text('PHOTO-9'), findsOneWidget);
    expect(find.text('PHOTO-10'), findsNothing);
    expect(find.text('Все уведомления'), findsOneWidget);

    await tester.tap(assembly);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final sheet = find.byType(TrackSheetSurface);
    expect(sheet, findsOneWidget);
    expect(tester.widget<TrackSheetSurface>(sheet).title, 'SB-19');
    expect(
      find.descendant(of: sheet, matching: find.byType(AppSkeleton)),
      findsOneWidget,
    );

    pendingAssemblyTracks.complete([]);
    await tester.pumpAndSettle();
    final details = find.widgetWithText(FilledButton, 'Открыть подробности');
    await tester.tap(details);
    await tester.pumpAndSettle();
    expect(tester.widget<TrackSheetSurface>(sheet).title, 'SB-19');
    expect(find.text('Основное'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test(
    'unavailable uncached dashboard remains error instead of false zero/empty',
    () async {
      SharedPreferences.setMockInitialValues({});
      await StaleDataCache.clearAll();
      final container = ProviderContainer(
        retry: (_, _) => null,
        overrides: [apiClientProvider.overrideWithValue(_UnavailableApi())],
      );
      addTearDown(container.dispose);
      final providers = [
        tracksDigestProvider('TEST'),
        homeTracksCountProvider('TEST'),
        homePendingTracksCountProvider('TEST'),
        tracksWeeklyCountProvider('TEST'),
        assembliesDigestProvider('TEST'),
        homeAssembliesCountProvider('TEST'),
        assembliesWeeklyCountProvider('TEST'),
        invoicesDigestProvider('TEST'),
        invoicesCountProvider('TEST'),
        invoicesWeeklyCountProvider('TEST'),
      ];
      for (final provider in providers) {
        await expectLater(
          container.read(provider.future),
          throwsA(isA<DioException>()),
        );
        expect(container.read(provider).hasError, isTrue);
      }
    },
  );
}
