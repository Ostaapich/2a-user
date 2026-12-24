import 'dart:async';

import 'package:twoalogisticcabineuser/src/features/tracks/presentation/widgets/track_sheet_surface.dart';
import '../../helpers/keyboard_acceptance.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_keyboard_dismiss.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:twoalogisticcabineuser/src/core/network/api_client.dart';
import 'package:twoalogisticcabineuser/src/core/cache/stale_data_cache.dart';
import 'package:twoalogisticcabineuser/src/core/persistence/shared_preferences_provider.dart';
import 'package:twoalogisticcabineuser/src/features/auth/data/auth_provider.dart';
import 'package:twoalogisticcabineuser/src/features/clients/application/client_codes_controller.dart';
import 'package:twoalogisticcabineuser/src/features/tracks/presentation/tracks_screen.dart';
import 'package:twoalogisticcabineuser/src/features/tracks/presentation/widgets/client_track_compact_card.dart';
import 'package:twoalogisticcabineuser/src/features/training/data/assembly_training_session.dart';
import 'package:twoalogisticcabineuser/src/features/training/presentation/training_target.dart';

class _FailFirstAssemblyApi extends ApiClient {
  _FailFirstAssemblyApi(this.delegate, this.failedReference);
  final ApiClient delegate;
  final String failedReference;
  final references = <String, int>{};
  final slowReference = Completer<void>();
  final attempts = <Map<String, dynamic>>[];
  final checks = <Map<String, dynamic>>[];
  final firstAttemptRelease = Completer<void>();
  @override
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    if (path == '/tariffs' || path == '/packagings') {
      final count = references.update(path, (n) => n + 1, ifAbsent: () => 1);
      if (path == failedReference && count == 1) {
        throw DioException(
          requestOptions: RequestOptions(path: path),
          type: DioExceptionType.connectionError,
        );
      }
      if (path != failedReference) await slowReference.future;
    }
    return delegate.get<T>(
      path,
      queryParameters: queryParameters,
      options: options,
    );
  }

  @override
  Future<Response<T>> postOnce<T>(
    String path, {
    dynamic data,
    Options? options,
  }) async {
    if (path == '/assemblies/resolve') {
      checks.add(Map<String, dynamic>.from(data as Map));
      return Response<T>(
        requestOptions: RequestOptions(path: path),
        statusCode: 200,
        data: {'found': false} as T,
      );
    }
    if (path == '/assemblies') {
      attempts.add(Map<String, dynamic>.from(data as Map));
      if (attempts.length == 1) {
        await firstAttemptRelease.future;
        throw DioException(
          requestOptions: RequestOptions(path: path),
          type: DioExceptionType.connectionError,
        );
      }
    }
    return delegate.postOnce<T>(path, data: data, options: options);
  }
}

class _Auth extends AuthNotifier {
  @override
  AuthState build() => const AuthState(
    isLoggedIn: true,
    isLoading: false,
    clientId: assemblyTrainingClientId,
    userDomain: 'training.invalid',
  );
}

void main() {
  setUpAll(loadKeyboardAcceptanceFonts);
  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets(
      'assembly steps share a route, dismiss with a draft and retry ${platform.name}',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        await initializeDateFormatting('ru');
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(390, 844);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetViewInsets);
        final registry = TrainingTargetRegistry();
        final sandbox = AssemblyTrainingSession(registry: registry);
        addTearDown(sandbox.dispose);
        final api = _FailFirstAssemblyApi(
          sandbox.container.read(apiClientProvider),
          platform == TargetPlatform.android ? '/packagings' : '/tariffs',
        );
        final container = ProviderContainer(
          overrides: [
            apiClientProvider.overrideWithValue(api),
            authProvider.overrideWith(_Auth.new),
            activeClientCodeProvider.overrideWithValue(
              assemblyTrainingClientCode,
            ),
            activeClientCodeIdProvider.overrideWithValue(
              assemblyTrainingClientCodeId,
            ),
            staleDataCacheEnabledProvider.overrideWithValue(false),
            sharedPreferencesProvider.overrideWithValue(prefs),
            trainingTargetRegistryProvider.overrideWithValue(registry),
          ],
        );
        addTearDown(container.dispose);
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: ThemeData(fontFamily: 'Gilroy', platform: platform),
              builder: (context, child) =>
                  AppKeyboardDismissRegion(child: child!),
              home: const Scaffold(body: TracksScreen()),
            ),
          ),
        );
        await tester.pumpAndSettle();
        Future<void> tapTarget(String id) async {
          if (id.startsWith('tracks.view.')) {
            tester
                .widget<CustomScrollView>(find.byType(CustomScrollView).first)
                .controller!
                .jumpTo(0);
            await tester.pumpAndSettle();
          }
          var targetContext = registry.contextFor(id);
          if (targetContext == null) {
            final target = find.byWidgetPredicate(
              (widget) => widget is TrainingTarget && widget.id == id,
            );
            final surface = find
                .byWidgetPredicate(
                  (widget) =>
                      widget.runtimeType.toString() == '_TrackSheetSurface',
                )
                .last;
            await tester.scrollUntilVisible(
              target,
              180,
              scrollable: find
                  .descendant(of: surface, matching: find.byType(Scrollable))
                  .first,
            );
            await tester.pumpAndSettle();
            targetContext = registry.contextFor(id);
          }
          expect(targetContext, isNotNull, reason: id);
          final finder = find.byWidget(
            targetContext!.widget,
            skipOffstage: false,
          );
          await tester.ensureVisible(finder);
          await tester.tap(finder);
          await tester.pumpAndSettle();
        }

        for (final code in assemblyTrainingTrackCodes.take(2)) {
          final card = find.byWidgetPredicate(
            (widget) =>
                widget is ClientTrackCompactCard && widget.trackNumber == code,
          );
          final checkbox = find.descendant(
            of: card,
            matching: find.byKey(const ValueKey('client-track-selection')),
          );
          await tester.ensureVisible(checkbox);
          await tester.tap(checkbox);
          await tester.pumpAndSettle();
        }
        await tapTarget('assembly.submit');
        // Both reads start together. The first failure must reach the user
        // even though the other reference is still waiting for its response.
        expect(api.references, {'/tariffs': 1, '/packagings': 1});
        expect(
          find.textContaining('Не удалось загрузить тарифы'),
          findsOneWidget,
        );
        expect(api.attempts, isEmpty);
        await tapTarget('assembly.submit');
        final slow = api.failedReference == '/tariffs'
            ? '/packagings'
            : '/tariffs';
        expect(api.references[slow], 1);
        expect(api.references[api.failedReference], 2);
        expect(registry.contextFor('assembly.goods-description'), isNull);
        api.slowReference.complete();
        await tester.pumpAndSettle();
        expect(
          await exerciseCurrentRouteEditors(tester),
          greaterThanOrEqualTo(1),
        );
        final description = find.descendant(
          of: find.byWidget(
            registry.contextFor('assembly.goods-description')!.widget,
          ),
          matching: find.byType(TextField),
        );
        await tester.ensureVisible(description);
        await tester.enterText(description, 'Сохранённое описание');
        tester.testTextInput.hide();
        await tester.pumpAndSettle();

        final form = find.byWidgetPredicate(
          (widget) =>
              widget is TrackSheetSurface && widget.title == 'Создать сборку',
        );

        Offset aboveForm() {
          final rect = tester.getRect(form);
          expect(rect.top, greaterThan(0));
          return Offset(rect.center.dx, rect.top / 2);
        }

        Future<void> expectDraftClosed() async {
          await tester.pumpAndSettle();
          expect(form, findsNothing);
          expect(api.attempts, isEmpty);
          expect(sandbox.assemblyCreated, false);
          expect(tester.takeException(), isNull);
        }

        void expectDraftDescription() {
          expect(
            tester
                .widgetList<TextField>(
                  find.byType(TextField, skipOffstage: false),
                )
                .any(
                  (field) => field.controller?.text == 'Сохранённое описание',
                ),
            isTrue,
          );
        }

        // Both page tabs use this form; dismissal must save, not submit, a draft.
        await tester.drag(form, const Offset(0, 600));
        await expectDraftClosed();
        await tapTarget('tracks.view.groups');
        await tapTarget('assembly.create');
        expect(find.text('Выбор треков'), findsOneWidget);
        tester.view.physicalSize = const Size(320, 844);
        await tester.pumpAndSettle();
        Finder trackTile(String trackCode) => find.ancestor(
          of: find.descendant(of: form, matching: find.text(trackCode)),
          matching: find.byType(CheckboxListTile),
        );
        final namedTrack = trackTile(assemblyTrainingTrackCodes.first);
        final name = find.descendant(
          of: namedTrack,
          matching: find.text('TRAINING — T-shirts'),
        );
        expect(name, findsOneWidget);
        expect(
          tester
              .widget<CheckboxListTile>(
                trackTile(assemblyTrainingTrackCodes[1]),
              )
              .subtitle,
          isNull,
        );
        await tester.tap(name);
        await tester.pumpAndSettle();
        expect(tester.widget<CheckboxListTile>(namedTrack).value, isFalse);
        await tester.tap(name);
        await tester.pumpAndSettle();
        expect(tester.widget<CheckboxListTile>(namedTrack).value, isTrue);
        expect(tester.takeException(), isNull);
        tester.view.physicalSize = const Size(390, 844);
        await tester.pumpAndSettle();
        final route = ModalRoute.of(tester.element(form));
        await tester.tap(find.text('Далее'));
        await tester.pumpAndSettle();
        // A new opening must read fresh prices even for the same selection.
        expect(api.references[slow], 2);
        expect(api.references[api.failedReference], 3);
        expect(ModalRoute.of(tester.element(form)), same(route));
        await tester.tap(find.text('Назад'));
        await tester.pumpAndSettle();
        expect(find.text('Выбор треков'), findsOneWidget);
        expect(ModalRoute.of(tester.element(form)), same(route));
        expect(
          tester
              .widgetList<CheckboxListTile>(find.byType(CheckboxListTile))
              .where((tile) => tile.value == true),
          hasLength(2),
        );
        await tester.tap(find.text('Далее'));
        await tester.pumpAndSettle();
        expect(ModalRoute.of(tester.element(form)), same(route));
        await tester.tapAt(aboveForm());
        await expectDraftClosed();
        await tapTarget('tracks.view.switch-to-singles');
        await tapTarget('assembly.submit');
        expectDraftDescription();

        await tapTarget('assembly.insurance');
        expect(await exerciseCurrentRouteEditors(tester), 2);
        await tapTarget('assembly.insurance');
        await tapTarget('assembly.wizard.next.0');
        await tapTarget('assembly.places.single_if_possible');
        await tapTarget('assembly.wizard.next.1');
        await tapTarget('assembly.packaging');
        await tapTarget('assembly.wizard.next.2');
        await tester.tapAt(aboveForm());
        await expectDraftClosed();
        await tapTarget('assembly.submit');
        expect(find.text('Проверьте сборку'), findsOneWidget);
        await tapTarget('assembly.review');
        expect(find.text('Создаём сборку…'), findsOneWidget);
        await tester.tapAt(aboveForm());
        await tester.pumpAndSettle();
        expect(find.text('Проверьте сборку'), findsOneWidget);
        expect(api.attempts, hasLength(1));
        api.firstAttemptRelease.complete();
        await tester.pumpAndSettle();
        expect(sandbox.assemblyCreated, false);
        expect(find.text('Проверьте сборку'), findsOneWidget);
        expect(find.text('Сохранённое описание'), findsOneWidget);
        await tapTarget('assembly.review');
        expect(sandbox.assemblyCreated, true);
        expect(api.checks, [api.attempts.first, api.attempts.first]);
        expect(api.attempts.last, api.attempts.first);
        expect(api.attempts.length, 2);
        expect(api.attempts.first, api.attempts.last);
        expect(find.text('Проверьте сборку'), findsNothing);
        expect(tester.takeException(), isNull);
        await tester.pump(const Duration(seconds: 4));
      },
    );
  }
}
