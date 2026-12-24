import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../helpers/keyboard_acceptance.dart';
import 'package:twoalogisticcabineuser/src/core/network/api_client.dart';
import 'package:twoalogisticcabineuser/src/core/persistence/shared_preferences_provider.dart';
import 'package:twoalogisticcabineuser/src/features/training/data/assembly_training_session.dart';
import 'package:twoalogisticcabineuser/src/features/training/presentation/training_target.dart';
import 'package:twoalogisticcabineuser/src/features/home/presentation/home_screen.dart';
import 'package:twoalogisticcabineuser/src/features/home/data/home_counts_provider.dart';
import 'package:twoalogisticcabineuser/src/features/home/data/current_cny_rate_provider.dart';
import 'package:twoalogisticcabineuser/src/features/tracks/data/tracks_provider.dart';
import 'package:twoalogisticcabineuser/src/features/tracks/domain/track_item.dart';
import 'package:twoalogisticcabineuser/src/features/tracks/presentation/tracks_screen.dart';
import 'package:twoalogisticcabineuser/src/features/tracks/presentation/widgets/client_track_compact_card.dart';
import 'package:twoalogisticcabineuser/src/features/tracks/presentation/widgets/track_sheet_surface.dart';
import 'package:twoalogisticcabineuser/src/features/assemblies/data/assemblies_provider.dart';
import 'package:twoalogisticcabineuser/src/features/invoices/data/invoices_provider.dart';
import 'package:twoalogisticcabineuser/src/features/photos/data/photos_provider.dart';
import 'package:twoalogisticcabineuser/src/features/profile/data/profile_provider.dart';
import 'package:twoalogisticcabineuser/src/features/referral/data/referral_provider.dart';

class _ReturnlessTracks extends TracksApiService {
  _ReturnlessTracks(super.ref);
  @override
  Future<TrackReturnInfo?> getTrackReturn(int trackId) async => null;
}

Future<TrainingTargetRegistry> _pump(
  WidgetTester t,
  String mode,
  double width, {
  Locale locale = const Locale('ru'),
  double textScale = 1,
}) async {
  SharedPreferences.setMockInitialValues({'terms_accepted': true});
  final prefs = await SharedPreferences.getInstance();
  final registry = TrainingTargetRegistry(),
      session = AssemblyTrainingSession(registry: registry);
  addTearDown(session.dispose);
  final response = await t.runAsync(
    () => session.container
        .read(apiClientProvider)
        .get(
          '/tracks',
          queryParameters: {'clientCode': assemblyTrainingClientCode},
        ),
  );
  final rows = (response!.data['data'] as List)
      .map((row) => TrackItem.fromJson(Map<String, dynamic>.from(row as Map)))
      .toList();
  final child = ProviderContainer(
    parent: session.container,
    overrides: [
      tracksApiServiceProvider.overrideWith(_ReturnlessTracks.new),
      sharedPreferencesProvider.overrideWithValue(prefs),
      clientProfileProvider.overrideWith((_) async => null),
      tracksDigestProvider(
        assemblyTrainingClientCode,
      ).overrideWith((_) async => rows),
      assembliesDigestProvider(
        assemblyTrainingClientCode,
      ).overrideWith((_) async => []),
      invoicesDigestProvider(
        assemblyTrainingClientCode,
      ).overrideWith((_) async => []),
      homeTracksCountProvider(
        assemblyTrainingClientCode,
      ).overrideWith((_) async => 2),
      homePendingTracksCountProvider(
        assemblyTrainingClientCode,
      ).overrideWith((_) async => 1),
      homeAssembliesCountProvider(
        assemblyTrainingClientCode,
      ).overrideWith((_) async => 0),
      invoicesCountProvider(
        assemblyTrainingClientCode,
      ).overrideWith((_) async => 0),
      photosRecentProvider.overrideWith((_, arg) async => []),
      currentCnyRateProvider.overrideWith((_) async => null),
      referralProvider.overrideWith(
        (_) async => const ReferralData(
          referralKgBalance: 0,
          referrals: [],
          transactions: [],
        ),
      ),
    ],
  );
  addTearDown(child.dispose);
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = Size(width, 1100);
  addTearDown(t.view.resetDevicePixelRatio);
  addTearDown(t.view.resetPhysicalSize);
  Widget routedHome() {
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => const Scaffold(body: HomeScreen()),
        ),
        GoRoute(
          path: '/tracks',
          builder: (_, state) => Scaffold(body: Text(state.uri.toString())),
        ),
      ],
    );
    addTearDown(router.dispose);
    return Router.withConfig(config: router);
  }

  final body = switch (mode) {
    'home' => routedHome(),
    'tracks' => const TracksScreen(),
    'orphan' => SingleChildScrollView(
      child: TracksScreen.embedded(tracks: [rows.first, rows.last]),
    ),
    _ => SingleChildScrollView(
      child: TracksScreen.embedded(tracks: [rows.last]),
    ),
  };
  await t.pumpWidget(
    UncontrolledProviderScope(
      container: child,
      child: MaterialApp(
        theme: ThemeData(fontFamily: 'Gilroy'),
        locale: locale,
        supportedLocales: const [Locale('ru'), Locale('zh')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: Scaffold(body: body),
      ),
    ),
  );
  await t.pumpAndSettle();
  return registry;
}

Finder _card(String code) => find.ancestor(
  of: find.byKey(ValueKey('client-track-card-$code')),
  matching: find.byType(ClientTrackCompactCard),
);
Future<void> _reveal(WidgetTester t, Finder finder) async {
  if (finder.evaluate().isEmpty) {
    await t.scrollUntilVisible(
      finder,
      300,
      scrollable: find.byType(Scrollable).first,
    );
  } else {
    await t.ensureVisible(finder);
  }
  await t.pumpAndSettle();
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('ru');
    await loadKeyboardAcceptanceFonts();
  });
  for (final (width, language, scale) in [
    (320.0, 'zh', 1.3),
    (440.0, 'ru', 1.0),
    (1024.0, 'ru', 1.3),
  ]) {
    testWidgets('directory controls at $width dp in $language', (t) async {
      await _pump(
        t,
        'tracks',
        width,
        locale: Locale(language),
        textScale: scale,
      );
      String label(String ru, String zh) => language == 'zh' ? zh : ru;
      Future<void> tap(Finder finder) async {
        await t.ensureVisible(finder);
        await t.tap(finder);
        await t.pumpAndSettle();
      }

      final sorting = find.byTooltip(label('Сортировка', '排序'));
      await tap(sorting);
      final sortHeader = find.text(label('Сортировка', '排序'));
      expect(sortHeader, findsOneWidget);
      if (width == 440) {
        final sheet = find.ancestor(
          of: sortHeader,
          matching: find.bySubtype<TrackSheetSurface>(),
        );
        expect(t.getSize(sheet), const Size(440, 270));
      }
      await tap(find.text(label('По обновлению', '按更新时间')));
      expect(sortHeader, findsNothing);

      final filter = find.byTooltip(label('Фильтр', '筛选'));
      await tap(filter);
      final productFilter = find.text(label('Данные о товаре', '商品信息'));
      if (width == 440) {
        final sheet = find.ancestor(
          of: find.text('Фильтры треков'),
          matching: find.bySubtype<TrackSheetSurface>(),
        );
        expect(t.getSize(sheet), const Size(440, 459));

        await t.tap(productFilter);
        await t.pump();
        final back = find.byTooltip('К фильтрам');
        final opening = t.getTopLeft(back).dy;
        await t.pump(const Duration(milliseconds: 80));
        final entering = t.getTopLeft(back).dy;
        await t.pumpAndSettle();
        final open = t.getTopLeft(back).dy;
        expect(entering, inExclusiveRange(open, opening));

        await t.tap(back);
        await t.pump();
        await t.pump(const Duration(milliseconds: 80));
        expect(t.getTopLeft(back).dy, greaterThan(open));
        await t.pumpAndSettle();
        expect(back, findsNothing);
        expect(productFilter.hitTestable(), findsOneWidget);
      }
      await tap(productFilter);
      final incomplete = label('Данные не заполнены', '未填写');
      await tap(find.text(incomplete));
      if (width == 440) {
        await tap(find.text('Фотоотчёт'));
        await t.tapAt(const Offset(8, 8));
        await t.pumpAndSettle();
        expect(find.text(incomplete).hitTestable(), findsOneWidget);
      }
      await tap(find.text(label('Показать треки', '显示运单')));
      final chip = label('Товар не заполнен', '未填写商品');
      expect(find.text(chip), findsOneWidget);

      await tap(find.text(label('Сборки', '集运单')));
      await tap(filter);
      expect(find.text(label('Фильтры сборок', '筛选集运单')), findsOneWidget);
      expect(find.text(label('Сбросить', '重置')), findsNothing);
      await t.tapAt(const Offset(8, 8));
      await t.pumpAndSettle();
      await tap(find.text(label('Треки', '运单')));
      final clear = find.byTooltip(
        label('Сбросить фильтр $chip', '清除筛选 $chip'),
      );
      await tap(clear);
      expect(find.text(chip), findsNothing);

      final search = find.byType(TextField);
      final code = assemblyTrainingTrackCodes.last;
      await t.enterText(search, code);
      await t.pump(const Duration(milliseconds: 550));
      await t.pumpAndSettle();
      expect(find.byType(ClientTrackCompactCard), findsOneWidget);
      expect(_card(code), findsOneWidget);
      await tap(find.byTooltip(label('Очистить поиск', '清除搜索')));
      await t.pump(const Duration(milliseconds: 550));
      await t.pumpAndSettle();
      expect(find.byType(ClientTrackCompactCard), findsWidgets);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox.shrink());
      await t.pump(const Duration(seconds: 12));
    });
  }
  for (final width in [320.0, 390.0]) {
    testWidgets('home opens the warehouse track list at width $width', (
      t,
    ) async {
      await _pump(t, 'home', width);
      expect(find.byType(ClientTrackCompactCard), findsNothing);
      await t.tap(find.text('Создать сборку'));
      await t.pumpAndSettle();
      expect(
        find.text('/tracks?view=singles&status=in_warehouse'),
        findsOneWidget,
      );
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox.shrink());
      await t.pump(const Duration(seconds: 12));
    });
    for (final mode in ['embedded', 'tracks']) {
      testWidgets('no duplicate lower actions $mode width$width', (t) async {
        await _pump(t, mode, width);
        final card = _card(assemblyTrainingTrackCodes.last);
        await _reveal(t, card);
        expect(find.byTooltip('Копировать трек-номер'), findsNothing);
        expect(find.byKey(const ValueKey('client-track-copy')), findsNothing);
        final widget = t.widget<ClientTrackCompactCard>(card);
        expect(
          widget.actions.map((action) => action.label),
          everyElement(
            isNot(isIn(['О товаре', 'Вопрос', 'Вопросы', 'Фотоотчёт'])),
          ),
        );
        expect(
          widget.indicators.map((indicator) => indicator.title),
          containsAll(['Товар', 'Фото', 'Вопросы']),
        );
        expect(
          widget.actions.map((action) => action.label),
          containsAll(['Перенести', 'Заметка']),
        );
        if (mode == 'tracks') {
          final menu = find.descendant(
            of: card,
            matching: find.byTooltip('Действия с треком'),
          );
          await _reveal(t, menu);
          await t.tap(menu);
          await t.pumpAndSettle();
          await t.tap(find.text('Удалить трек'));
          await t.pumpAndSettle();
          expect(find.text('Удалить трек?'), findsOneWidget);
          expect(
            find.text('Трек будет удалён из списка окончательно.'),
            findsOneWidget,
          );
          expect(
            find.widgetWithText(FilledButton, 'Удалить трек'),
            findsOneWidget,
          );
          await t.tap(find.text('Отмена'));
          await t.pumpAndSettle();
          expect(_card(assemblyTrainingTrackCodes.last), findsOneWidget);
        }
        if (mode != 'embedded') {
          final warehouse = _card(assemblyTrainingTrackCodes.first);
          await _reveal(t, warehouse);
          expect(
            t
                .widget<ClientTrackCompactCard>(warehouse)
                .actions
                .map((action) => action.label),
            containsAll(['Перенести', 'Заметка', 'Возврат']),
          );
          expect(
            find.descendant(of: warehouse, matching: find.text('Удалить')),
            findsNothing,
          );
          if (mode == 'tracks') {
            await t.tap(
              find.byKey(
                ValueKey(
                  'client-track-card-${assemblyTrainingTrackCodes.first}',
                ),
              ),
            );
            await t.pumpAndSettle();
            expect(find.byTooltip('Копировать трек-номер'), findsOneWidget);
            final request = find.widgetWithText(
              FilledButton,
              'Запросить возврат',
            );
            expect(request, findsNothing);
            final returnTab = find.byKey(
              const ValueKey('client-track-detail-tab-4'),
            );
            expect(returnTab, findsOneWidget);
            await t.tap(returnTab);
            await t.pumpAndSettle();
            await _reveal(t, request);
            expect(request.hitTestable(), findsOneWidget);
            await t.tap(request);
            await t.pumpAndSettle();
            expect(find.text('Введите код возврата…'), findsOneWidget);
          }
        }
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox.shrink());
        await t.pump(const Duration(seconds: 12));
      });
    }
  }
  for (final tab in [0, 2, 3]) {
    testWidgets('upper indicator$tab preserves its workflow', (t) async {
      await _pump(t, 'embedded', 390);
      final card = _card(assemblyTrainingTrackCodes.last);
      await _reveal(t, card);
      final upper = find.descendant(
        of: card,
        matching: find.byKey(ValueKey('client-track-indicator-$tab')),
      );
      await t.tap(upper);
      await t.pumpAndSettle();
      if (tab == 0) {
        expect(find.text('Данные о товаре'), findsOneWidget);
        expect(find.byType(TextField), findsNWidgets(3));
        expect(find.text('Цена за штуку, ¥'), findsOneWidget);
      } else if (tab == 2) {
        final choose = find.text('Выбрать фотоотчёт');
        await _reveal(t, choose);
        expect(choose.hitTestable(), findsOneWidget);
        final button = find
            .ancestor(of: choose, matching: find.byType(InkWell))
            .first;
        expect(t.widget<InkWell>(button).onTap, isNotNull);
      } else {
        final create = find.text('Задать вопрос');
        await _reveal(t, create);
        await t.tap(create);
        await t.pumpAndSettle();
        expect(
          find.text(
            'Не знаю что это за трек номер, могли бы проверить и код клиента и трек номер',
          ),
          findsOneWidget,
        );
        expect(find.text('Отправить'), findsOneWidget);
      }
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox.shrink());
      await t.pump(const Duration(seconds: 12));
    });
  }
  testWidgets(
    'orphan grouped fallback retains unique actions without upper duplicates',
    (t) async {
      await _pump(t, 'orphan', 390);
      expect(
        find.byKey(const ValueKey('client-track-indicator-0')),
        findsNothing,
      );
      final legacy = find.byWidgetPredicate(
        (widget) => widget.runtimeType.toString() == '_ActionChipButton',
      );
      for (final label in ['О товаре', 'Вопрос', 'Фотоотчёт']) {
        expect(
          find.descendant(of: legacy, matching: find.text(label)),
          findsWidgets,
        );
      }
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox.shrink());
      await t.pump(const Duration(seconds: 12));
    },
  );
  testWidgets('question training anchor moves to upper indicator', (t) async {
    final registry = await _pump(t, 'tracks', 390);
    final target = registry.contextFor('track.question');
    expect(target, isNotNull);
    final anchor = find.byWidget(target!.widget);
    expect(
      find.descendant(
        of: anchor,
        matching: find.byKey(const ValueKey('client-track-indicator-3')),
      ),
      findsOneWidget,
    );
    await _reveal(t, anchor);
    await t.tap(anchor);
    await t.pumpAndSettle();
    expect(find.text('Задать вопрос'), findsOneWidget);
    await t.pumpWidget(const SizedBox.shrink());
    await t.pump(const Duration(seconds: 12));
  });
}
