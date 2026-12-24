import 'package:dio/dio.dart';
import '../../helpers/keyboard_draft_acceptance.dart';
import '../../helpers/keyboard_acceptance.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_keyboard_dismiss.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:twoalogisticcabineuser/src/core/persistence/shared_preferences_provider.dart';
import 'package:twoalogisticcabineuser/src/features/auth/data/auth_provider.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogisticcabineuser/src/features/add_tracks/data/add_tracks_repository.dart';
import 'package:twoalogisticcabineuser/src/features/add_tracks/data/track_tracking_check_repository.dart';
import 'package:twoalogisticcabineuser/src/features/add_tracks/domain/add_tracks_result.dart';
import 'package:twoalogisticcabineuser/src/features/clients/application/client_codes_controller.dart';
import 'package:twoalogisticcabineuser/src/features/tracks/presentation/add_tracks_dialog.dart';
import 'package:twoalogisticcabineuser/src/features/tracks/domain/photo_report_options.dart';

void main() {
  setUpAll(() async {
    await (FontLoader('Gilroy')
          ..addFont(rootBundle.load('assets/fonts/gilroy/Gilroy-Regular.ttf'))
          ..addFont(rootBundle.load('assets/fonts/gilroy/Gilroy-Bold.ttf'))
          ..addFont(rootBundle.load('assets/fonts/gilroy/Gilroy-Black.ttf')))
        .load();
  });
  for (final locale in const [Locale('ru'), Locale('zh')]) {
    testWidgets('clipboard refusal preserves draft in ${locale.languageCode}', (
      tester,
    ) async {
      final add = _FakeAddRepository();
      await _pumpLauncher(
        tester,
        checkRepository: _UnavailableTracking(),
        addRepository: add,
        locale: locale,
      );
      await tester.tap(find.text('Добавить треки'));
      await tester.pumpAndSettle();
      final field = find.byType(TextField).first;
      await tester.enterText(field, 'FIRST');
      final messenger = tester.binding.defaultBinaryMessenger;
      var allowed = false;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method != 'Clipboard.getData') return null;
        if (!allowed) throw PlatformException(code: 'paste_fail');
        return {'text': 'SECOND'};
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      final zh = locale.languageCode == 'zh';
      final paste = find.text(zh ? '粘贴' : 'Вставить');
      await tester.tap(paste);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.textContaining(zh ? '剪贴板' : 'буфер обмена'), findsWidgets);
      expect(tester.widget<TextField>(field).controller!.text, 'FIRST');
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
      allowed = true;
      await tester.tap(paste);
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(field).controller!.text, 'FIRST\nSECOND');
      expect(add.calls, isEmpty);
    });

    testWidgets(
      'tracking outage preserves the draft in ${locale.languageCode}',
      (tester) async {
        final add = _FakeAddRepository();
        await _pumpLauncher(
          tester,
          checkRepository: _UnavailableTracking(),
          addRepository: add,
          locale: locale,
        );
        await tester.tap(find.text('Добавить треки'));
        await tester.pumpAndSettle();
        const draft = 'QA-TRACK-00042';
        await tester.enterText(find.byType(TextField).first, draft);
        await tester.pump();
        await tester.tap(
          find.text(locale.languageCode == 'zh' ? '检查运单' : 'Проверить треки'),
        );
        await tester.pumpAndSettle();
        expect(find.textContaining('QA temporary outage'), findsNothing);
        expect(
          find.textContaining(
            locale.languageCode == 'zh'
                ? '服务器出现错误'
                : 'На сервере произошла ошибка',
          ),
          findsWidgets,
        );
        expect(
          tester
              .widget<TextField>(find.byType(TextField).first)
              .controller!
              .text,
          draft,
        );
        expect(add.calls, isEmpty);
        await tester.pump(const Duration(seconds: 5));
        await tester.pumpAndSettle();
      },
    );
  }

  testWidgets(
    'проверка не записывает треки до явного выбора способа добавления',
    (tester) async {
      final checkRepository = _FakeCheckRepository([
        const TrackTrackingCheckResult(
          configured: true,
          checkAvailable: true,
          items: [
            TrackTrackingCheckItem(
              code: 'TRACKABLE',
              status: TrackTrackingStatus.trackable,
            ),
            TrackTrackingCheckItem(
              code: 'NOTYET',
              status: TrackTrackingStatus.unconfirmed,
              reason: TrackTrackingReason.noTrackingData,
            ),
          ],
        ),
        const TrackTrackingCheckResult(
          configured: true,
          checkAvailable: true,
          items: [
            TrackTrackingCheckItem(
              code: 'FIXED',
              status: TrackTrackingStatus.trackable,
            ),
          ],
        ),
      ]);
      final addRepository = _FakeAddRepository();
      await _pumpLauncher(
        tester,
        checkRepository: checkRepository,
        addRepository: addRepository,
      );

      await tester.tap(find.text('Добавить треки'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'TRACKABLE\nNOTYET');
      await tester.pump();
      await tester.tap(find.text('Проверить треки'));
      await tester.pumpAndSettle();

      expect(addRepository.calls, isEmpty);
      expect(find.text('Проверьте трек-номер'), findsOneWidget);
      expect(find.text('История доставки пока не найдена'), findsOneWidget);

      final reviewField = find.descendant(
        of: find.byKey(const ValueKey('unconfirmed-track-0')),
        matching: find.byType(TextField),
      );
      await tester.enterText(reviewField, 'FIXED');
      await tester.tap(find.text('Проверить снова'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(checkRepository.calls, [
        ['TRACKABLE', 'NOTYET'],
        ['FIXED'],
      ]);
      expect(addRepository.calls, isEmpty);
      expect(find.text('Треки готовы'), findsOneWidget);
      await _tapText(tester, 'Просто добавить');
      expect(addRepository.calls, [
        ['TRACKABLE', 'FIXED'],
      ]);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
    },
  );

  testWidgets('не найденный у перевозчика номер можно подтвердить', (
    tester,
  ) async {
    final checkRepository = _FakeCheckRepository([
      const TrackTrackingCheckResult(
        configured: true,
        checkAvailable: true,
        items: [
          TrackTrackingCheckItem(
            code: 'NEWTRACK',
            status: TrackTrackingStatus.unconfirmed,
            reason: TrackTrackingReason.carrierNotRecognized,
          ),
        ],
      ),
    ]);
    final addRepository = _FakeAddRepository();
    await _pumpLauncher(
      tester,
      checkRepository: checkRepository,
      addRepository: addRepository,
    );

    await tester.tap(find.text('Добавить треки'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'NEWTRACK');
    await tester.pump();
    await tester.tap(find.text('Проверить треки'));
    await tester.pumpAndSettle();

    expect(find.text('Служба доставки не определена'), findsOneWidget);
    expect(find.text('Ничего не добавлено'), findsNothing);
    final confirmButton = find.text('Продолжить без проверки');
    await tester.ensureVisible(confirmButton);
    await tester.pumpAndSettle();
    await tester.tap(confirmButton);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(addRepository.calls, isEmpty);
    final status = find.text('Без проверки');
    final track = find.text('NEWTRACK');
    expect(status, findsOneWidget);
    expect(tester.getTopLeft(status).dx - tester.getTopRight(track).dx, 8);
    await _tapText(tester, 'Просто добавить');
    expect(addRepository.calls, [
      ['NEWTRACK'],
    ]);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
  });
  testWidgets(
    'adding with photos preselects a free report and never submits an empty batch',
    (tester) async {
      final add = _FakeAddWithPhotos();
      final check = _FakeCheckRepository([
        const TrackTrackingCheckResult(
          configured: true,
          checkAvailable: true,
          items: [
            TrackTrackingCheckItem(
              code: 'TRACK-A',
              status: TrackTrackingStatus.trackable,
            ),
          ],
        ),
      ]);
      await _pumpLauncher(tester, checkRepository: check, addRepository: add);
      await _tapText(tester, 'Добавить треки');
      await tester.enterText(find.byType(TextField), 'TRACK-A');
      await tester.pump();
      await _tapText(tester, 'Проверить треки');
      await _tapText(tester, 'Добавить с фотоотчётом');
      expect(find.text('Стандартный · Бесплатно'), findsOneWidget);
      await _tapText(tester, 'TRACK-A');
      await _tapText(tester, 'Без фото');
      await _tapText(tester, 'Выбрать');
      final disabled = find.widgetWithText(FilledButton, 'Выберите фотоотчёт');
      expect(tester.widget<FilledButton>(disabled).onPressed, isNull);
      expect(add.requests, isEmpty);
      await _tapText(tester, 'Назад');
      await _tapText(tester, 'Добавить с фотоотчётом');
      await _tapText(tester, 'Добавить с фотоотчётом');
      expect(add.requests.single.reports['TRACK-A']?.reportType, 'standard');
      await _tapText(tester, 'Повторить запрос');
      expect(add.requests.first.id, add.requests.last.id);
      expect(find.text('Запрошено фотоотчётов: 1.'), findsOneWidget);
    },
  );

  testWidgets(
    'price refresh keeps tasks and opt-outs and asks for the new total',
    (tester) async {
      final add = _FakeAddWithPhotos()..changeQuote = true;
      final check = _FakeCheckRepository([
        const TrackTrackingCheckResult(
          configured: true,
          checkAvailable: true,
          items: [
            TrackTrackingCheckItem(
              code: 'TRACK-A',
              status: TrackTrackingStatus.trackable,
            ),
            TrackTrackingCheckItem(
              code: 'TRACK-B',
              status: TrackTrackingStatus.trackable,
            ),
          ],
        ),
      ]);
      await _pumpLauncher(tester, checkRepository: check, addRepository: add);
      await _tapText(tester, 'Добавить треки');
      await tester.enterText(find.byType(TextField), 'TRACK-A\nTRACK-B');
      await tester.pump();
      await _tapText(tester, 'Проверить треки');
      await _tapText(tester, 'Добавить с фотоотчётом');
      await _tapText(tester, 'TRACK-B');
      await _tapText(tester, 'Без фото');
      await _tapText(tester, 'Выбрать');
      await _tapText(tester, 'TRACK-A');
      await _tapText(tester, 'Проверка по заданию');
      await tester.enterText(
        find.byKey(const ValueKey('add-tracks-wish-TRACK-A')),
        'Проверьте цвет',
      );
      await tester.pump();
      await _tapText(tester, 'Выбрать');
      await _tapText(tester, 'Проверить стоимость');
      await _tapText(tester, 'Добавить треки и запросы');
      await _tapText(tester, 'Обновить варианты');
      await _tapText(tester, 'Проверить стоимость');
      expect(add.requests, hasLength(1));
      expect(find.text(r'Общая стоимость · $4,00'), findsOneWidget);
      await _tapText(tester, 'Добавить треки и запросы');
      final sent = add.requests.last;
      expect(sent.id, isNot(add.requests.first.id));
      expect(sent.reports.keys, ['TRACK-A']);
      expect(sent.reports['TRACK-A']?.wish, 'Проверьте цвет');
      expect(sent.reports['TRACK-A']?.expectedPriceUsd, '4.00');
    },
  );

  testWidgets(
    'photo picker captures each paid task and retries the quoted batch',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 844);
      addTearDown(tester.view.reset);
      final add = _FakeAddWithPhotos();
      final check = _FakeCheckRepository([
        const TrackTrackingCheckResult(
          configured: true,
          checkAvailable: true,
          items: [
            TrackTrackingCheckItem(
              code: 'TRACK-A',
              status: TrackTrackingStatus.trackable,
            ),
            TrackTrackingCheckItem(
              code: 'TRACK-B',
              status: TrackTrackingStatus.trackable,
            ),
            TrackTrackingCheckItem(
              code: 'TRACK-C',
              status: TrackTrackingStatus.trackable,
            ),
            TrackTrackingCheckItem(
              code: 'DUPLICATE',
              status: TrackTrackingStatus.existing,
            ),
          ],
        ),
      ]);
      await _pumpLauncher(tester, checkRepository: check, addRepository: add);
      await _tapText(tester, 'Добавить треки');
      await tester.enterText(
        find.byType(TextField),
        'TRACK-A\nTRACK-B\nTRACK-C\nDUPLICATE\nTRACK-A',
      );
      await tester.pump();
      await _tapText(tester, 'Проверить треки');
      expect(check.calls.single, [
        'TRACK-A',
        'TRACK-B',
        'TRACK-C',
        'DUPLICATE',
      ]);
      expect(add.calls, isEmpty);
      await _tapText(tester, 'Добавить с фотоотчётом');
      await _tapText(tester, 'Бесплатный для всех');
      for (final (number, wish) in [
        ('TRACK-A', 'Сфотографируйте бирку'),
        ('TRACK-C', 'Проверьте комплектность'),
      ]) {
        await _tapText(tester, number);
        final field = find.byKey(ValueKey('add-tracks-wish-$number'));
        expect(field, findsNothing);
        await _tapText(tester, 'Проверка по заданию');
        expect(field, findsOneWidget);
        final title = find.text('Что нужно проверить? *');
        expect(
          tester.getBottomLeft(title).dy,
          lessThan(tester.getTopLeft(field).dy),
        );
        final input = tester.widget<TextField>(
          find.descendant(of: field, matching: find.byType(TextField)),
        );
        expect(input.decoration?.labelText, isNull);
        expect(input.minLines, 3);
        expect(input.maxLines, 6);
        final choose = find.widgetWithText(FilledButton, 'Выбрать');
        expect(tester.widget<FilledButton>(choose).onPressed, isNull);
        await tester.ensureVisible(field);
        await tester.enterText(field, '   ');
        await tester.pump();
        expect(tester.widget<FilledButton>(choose).onPressed, isNull);
        await tester.enterText(field, wish);
        await tester.pump();
        expect(tester.widget<FilledButton>(choose).onPressed, isNotNull);
        if (number == 'TRACK-C') {
          tester.view.viewInsets = const FakeViewPadding(bottom: 300);
          await tester.pumpAndSettle();
          await tester.ensureVisible(field);
          await tester.pumpAndSettle();
          expect(field.hitTestable(), findsOneWidget);
          expect(choose.hitTestable(), findsOneWidget);
        }
        await _tapText(tester, 'Выбрать');
        expect(field, findsNothing);
        tester.view.viewInsets = const FakeViewPadding();
        await tester.pumpAndSettle();
      }
      await _tapText(tester, 'Проверить стоимость');
      expect(find.text(r'Общая стоимость · $6,50'), findsOneWidget);
      await _tapText(tester, 'Назад');
      await _tapText(tester, 'TRACK-A');
      final savedTask = find.descendant(
        of: find.byKey(const ValueKey('add-tracks-wish-TRACK-A')),
        matching: find.byType(EditableText),
      );
      expect(
        tester.widget<EditableText>(savedTask).controller.text,
        'Сфотографируйте бирку',
      );
      await _tapText(tester, 'Выбрать');
      await _tapText(tester, 'Проверить стоимость');
      expect(add.requests, isEmpty);
      await _tapText(tester, 'Добавить треки и запросы');
      expect(add.requests, hasLength(1));
      await _tapText(tester, 'Повторить запрос');
      expect(add.requests, hasLength(2));
      expect(add.requests.map((request) => request.id).toSet(), hasLength(1));
      final sent = add.requests.first;
      expect(sent.numbers, ['TRACK-A', 'TRACK-B', 'TRACK-C']);
      expect(sent.reports['TRACK-A']?.wish, 'Сфотографируйте бирку');
      expect(sent.reports['TRACK-C']?.wish, 'Проверьте комплектность');
      expect(sent.reports['TRACK-A']?.expectedPriceUsd, '3.25');
      expect(sent.reports['TRACK-C']?.expectedPriceUsd, '3.25');
      expect(sent.reports['TRACK-B']?.reportType, 'standard');
      expect(sent.reports['TRACK-B']?.expectedPriceUsd, '0.00');
      expect(add.calls, isEmpty);
      expect(find.text('Запрошено фотоотчётов: 3.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'track draft survives interrupted screen and stays scoped to account',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 844);
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      Future<void> launch({int clientId = 7}) => _pumpLauncher(
        tester,
        checkRepository: _FakeCheckRepository([]),
        addRepository: _FakeAddRepository(),
        preferences: prefs,
        clientId: clientId,
      );
      await launch();
      await tester.tap(find.text('Добавить треки'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'DRAFT-123');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await launch(clientId: 8);
      await tester.tap(find.text('Добавить треки'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(find.byType(TextField).first).controller!.text,
        isEmpty,
      );
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await launch();
      await tester.tap(find.text('Добавить треки'));
      await tester.pumpAndSettle();
      expect(find.text('DRAFT-123'), findsOneWidget);
      await tester.tap(find.byTooltip('Закрыть'));
      await tester.pumpAndSettle();
      const keepEditing = 'Продолжить редактирование';
      final keep = find.widgetWithText(OutlinedButton, keepEditing);
      final discard = find.widgetWithText(FilledButton, 'Не сохранять');
      expect(
        tester.getRect(keep).bottom,
        lessThan(tester.getRect(discard).top),
      );
      expect(tester.getSize(keep).width, tester.getSize(discard).width);
      final caption = tester.renderObject<RenderParagraph>(
        find.text(keepEditing),
      );
      final boxes = caption.getBoxesForSelection(
        const TextSelection(baseOffset: 0, extentOffset: keepEditing.length),
      );
      expect(boxes.map((box) => box.top).toSet(), hasLength(1));
      await tester.tap(find.text('Не сохранять'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Добавить треки'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(find.byType(TextField).first).controller!.text,
        isEmpty,
      );
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    },
  );
  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets('actual add tracks IME focus and close ${platform.name}', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 844);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetViewInsets);
      await _pumpLauncher(
        tester,
        platform: platform,
        checkRepository: _FakeCheckRepository([]),
        addRepository: _FakeAddRepository(),
      );
      await tester.tap(find.text('Добавить треки'));
      await tester.pumpAndSettle();
      final field = find.byType(TextField).first;
      await tester.ensureVisible(field);
      await tester.tap(field);
      await tester.pump();
      final editable = find.descendant(
        of: field,
        matching: find.byType(EditableText),
      );
      expect(tester.widget<EditableText>(editable).focusNode.hasFocus, isTrue);
      tester.view.viewInsets = const FakeViewPadding(bottom: 320);
      await tester.pumpAndSettle();
      expectFocusedCaretAboveIme(tester, editable);
      expect(MediaQuery.viewInsetsOf(tester.element(field)).bottom, 0);
      final close = find.byTooltip('Закрыть');
      await tester.ensureVisible(close);
      await tester.pump();
      expect(close.hitTestable(), findsOneWidget);
      expect(tester.getRect(close).top, greaterThanOrEqualTo(50));
      await tester.tap(close);
      await tester.pumpAndSettle();
      expect(find.byType(TextField), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }
  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets(
      'unconfirmed correction retains typed code above IME ${platform.name}',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(390, 844);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetViewInsets);
        final check = _FakeCheckRepository([
          const TrackTrackingCheckResult(
            configured: true,
            checkAvailable: true,
            items: [
              TrackTrackingCheckItem(
                code: 'NOTYET',
                status: TrackTrackingStatus.unconfirmed,
                reason: TrackTrackingReason.noTrackingData,
              ),
            ],
          ),
        ]);
        final add = _FakeAddRepository();
        await _pumpLauncher(
          tester,
          platform: platform,
          checkRepository: check,
          addRepository: add,
        );
        await tester.tap(find.text('Добавить треки'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField).first, 'NOTYET');
        await tester.pump();
        await tester.tap(find.text('Проверить треки'));
        await tester.pumpAndSettle();
        final correction = find.descendant(
          of: find.byKey(const ValueKey('unconfirmed-track-0')),
          matching: find.byType(EditableText),
        );
        expect(correction, findsOneWidget);
        await typeDraftThroughIme(
          tester,
          tester.widget<EditableText>(correction).controller,
          'FIXED-123',
        );
        expect(
          add.calls,
          isEmpty,
          reason: 'typing correction must not submit anything',
        );
        expect(check.calls, [
          ['NOTYET'],
        ]);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
      },
    );
  }
}

class _DraftAuth extends AuthNotifier {
  _DraftAuth(this.clientId);
  final int clientId;
  @override
  AuthState build() => AuthState(
    isLoggedIn: true,
    isLoading: false,
    clientId: clientId,
    userDomain: 'test.invalid',
  );
}

Future<void> _pumpLauncher(
  WidgetTester tester, {
  required TrackTrackingCheckRepository checkRepository,
  required AddTracksRepository addRepository,
  SharedPreferences? preferences,
  int clientId = 7,
  TargetPlatform platform = TargetPlatform.android,
  Locale locale = const Locale('ru'),
}) async {
  if (preferences == null) SharedPreferences.setMockInitialValues({});
  final prefs = preferences ?? await SharedPreferences.getInstance();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        activeClientCodeProvider.overrideWithValue('A-001'),
        authProvider.overrideWith(() => _DraftAuth(clientId)),
        sharedPreferencesProvider.overrideWithValue(prefs),
        trackTrackingCheckRepositoryProvider.overrideWithValue(checkRepository),
        addTracksRepositoryProvider.overrideWithValue(addRepository),
      ],
      child: MaterialApp(
        theme: ThemeData(fontFamily: 'Gilroy', platform: platform),
        builder: (context, child) => AppKeyboardDismissRegion(child: child!),
        locale: locale,
        supportedLocales: const [Locale('ru'), Locale('zh')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: Scaffold(
          body: Consumer(
            builder: (context, ref, _) => TextButton(
              onPressed: () => showAddTracksDialog(context, ref),
              child: const Text('Добавить треки'),
            ),
          ),
        ),
      ),
    ),
  );
}

class _FakeCheckRepository implements TrackTrackingCheckRepository {
  final List<TrackTrackingCheckResult> responses;
  final List<List<String>> calls = [];

  _FakeCheckRepository(this.responses);

  @override
  Future<TrackTrackingCheckResult> check({
    required String clientCode,
    required List<String> trackCodes,
  }) async {
    calls.add(List.of(trackCodes));
    return responses.removeAt(0);
  }
}

class _UnavailableTracking implements TrackTrackingCheckRepository {
  @override
  Future<TrackTrackingCheckResult> check({
    required String clientCode,
    required List<String> trackCodes,
  }) async {
    final request = RequestOptions(path: '/client/tracks/tracking-check');
    throw DioException(
      requestOptions: request,
      type: DioExceptionType.badResponse,
      response: Response(
        requestOptions: request,
        statusCode: 503,
        data: {'error': 'QA temporary outage'},
      ),
    );
  }
}

class _FakeAddRepository implements AddTracksRepository {
  final List<List<String>> calls = [];

  @override
  Future<AddTracksResult> addTracks({
    required String clientCode,
    required List<String> trackCodes,
  }) async {
    calls.add(List.of(trackCodes));
    return AddTracksResult(added: trackCodes.length, skipped: const []);
  }
}

Future<void> _tapText(WidgetTester tester, String label) async {
  final control = find.text(label);
  final visibleControl = control.hitTestable();
  if (visibleControl.evaluate().isEmpty) {
    await tester.ensureVisible(control.last);
    await tester.pumpAndSettle();
  }
  await tester.tap(visibleControl.last);
  await tester.pumpAndSettle();
}

class _FakeAddWithPhotos extends _FakeAddRepository
    implements AddTracksWithPhotosRepository {
  bool changeQuote = false;
  final requests =
      <
        ({
          String id,
          List<String> numbers,
          Map<String, PhotoReportSelection> reports,
        })
      >[];

  @override
  Future<PhotoReportOptions> loadPhotoOptions(String clientCode) async =>
      PhotoReportOptions(
        supportsTrackBatch: true,
        standard: const PhotoReportOption(enabled: true, priceUsd: '0.00'),
        custom: PhotoReportOption(
          enabled: true,
          priceUsd: changeQuote && requests.isNotEmpty ? '4.00' : '3.25',
        ),
      );

  @override
  Future<AddTracksResult> addWithPhotos({
    required String clientCode,
    required List<String> trackCodes,
    required String requestId,
    required Map<String, PhotoReportSelection> reports,
  }) async {
    requests.add((id: requestId, numbers: trackCodes, reports: reports));
    if (requests.length == 1 && changeQuote) {
      final options = RequestOptions(path: '/client/tracks');
      throw DioException(
        requestOptions: options,
        response: Response(
          requestOptions: options,
          statusCode: 409,
          data: {'code': 'photo_report_price_changed'},
        ),
      );
    }
    if (requests.length == 1) {
      throw DioException(
        requestOptions: RequestOptions(path: '/client/tracks'),
        type: DioExceptionType.receiveTimeout,
      );
    }
    return AddTracksResult(
      added: trackCodes.length,
      skipped: const [],
      photoReportsCreated: reports.length,
    );
  }
}
