import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:twoalogisticcabineuser/src/core/cache/stale_data_cache.dart';
import 'package:twoalogisticcabineuser/src/core/network/api_client.dart';
import 'package:twoalogisticcabineuser/src/core/persistence/shared_preferences_provider.dart';
import 'package:twoalogisticcabineuser/src/core/ui/scroll_to_top_button.dart';
import 'package:twoalogisticcabineuser/src/features/auth/data/auth_provider.dart';
import 'package:twoalogisticcabineuser/src/features/clients/application/client_codes_controller.dart';
import 'package:twoalogisticcabineuser/src/features/tracks/data/tracks_provider.dart';
import 'package:twoalogisticcabineuser/src/features/tracks/presentation/tracks_screen.dart';
import 'package:twoalogisticcabineuser/src/features/tracks/presentation/widgets/client_track_compact_card.dart';

class _Auth extends AuthNotifier {
  @override
  AuthState build() => const AuthState(
    isLoggedIn: true,
    isLoading: false,
    clientId: 7,
    userDomain: 'client.test',
  );
}

class _Pages extends ApiClient {
  bool newerPage = false;
  bool updated = false;
  final offsets = <int>[];
  final nextPage = Completer<void>();

  @override
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    Map<String, dynamic> payload = {'data': []};
    if (path == '/tracks') {
      final skip = queryParameters!['skip'] as int;
      offsets.add(skip);
      if (skip > 0) await nextPage.future;
      final firstId = newerPage && skip > 0 ? 150 : 100 - skip;
      payload = {
        'data': [
          for (var id = firstId; id > firstId - 50; id--)
            {
              'id': id,
              'trackNumber': updated ? 'EDIT-$id' : 'TEST-$id',
              'status': 'in_warehouse',
              'statusName': 'На складе',
              'createdAt': '2026-08-25T01:00:00Z',
            },
        ],
        'total': 100,
        'nextSkip': skip + 50,
        'hasMore': skip == 0,
      };
    }
    return Response<T>(
      requestOptions: RequestOptions(path: path),
      statusCode: 200,
      data: payload as T,
    );
  }
}

Future<ScrollController> _open(WidgetTester tester, _Pages api) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(390, 844);
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        activeClientCodeProvider.overrideWithValue('TEST'),
        staleDataCacheEnabledProvider.overrideWithValue(false),
        apiClientProvider.overrideWithValue(api),
        authProvider.overrideWith(_Auth.new),
        trackStatusesProvider.overrideWith((_) async => []),
        assemblyStatusesProvider.overrideWith((_) async => []),
      ],
      child: const MaterialApp(home: Scaffold(body: TracksScreen())),
    ),
  );
  await tester.pumpAndSettle();
  return tester
      .widget<ScrollToTopButton>(find.byType(ScrollToTopButton))
      .controller;
}

void main() {
  setUpAll(() => initializeDateFormatting('ru'));

  testWidgets(
    'appending a page preserves visible cards and selection stays interactive',
    (tester) async {
      final api = _Pages();
      final controller = await _open(tester, api);
      controller.jumpTo(controller.position.maxScrollExtent * .92);
      await tester.pump();
      await tester.pump();
      expect(api.offsets, [0, 50]);
      final cards = find.byType(ClientTrackCompactCard).hitTestable();
      final original = tester.widget<ClientTrackCompactCard>(cards.at(1));
      final row = find.byWidgetPredicate(
        (w) =>
            w is ClientTrackCompactCard &&
            w.trackNumber == original.trackNumber,
      );
      api.nextPage.complete();
      await tester.pumpAndSettle();
      expect(tester.widget<ClientTrackCompactCard>(row), same(original));
      await tester.tap(
        find.descendant(
          of: row,
          matching: find.byKey(const ValueKey('client-track-selection')),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.widget<ClientTrackCompactCard>(row).selected, isTrue);
      expect(api.offsets, [0, 50]);
    },
  );

  testWidgets('newer arrivals and refreshed data replace old cards', (
    tester,
  ) async {
    final api = _Pages()..newerPage = true;
    final controller = await _open(tester, api);
    final notifier = ProviderScope.containerOf(
      tester.element(find.byType(TracksScreen)),
      listen: false,
    ).read(paginatedTracksProvider('TEST'));
    expect(find.text('TEST-100'), findsOneWidget);
    api.nextPage.complete();
    await notifier.loadMore();
    await tester.pumpAndSettle();
    expect(find.text('TEST-150'), findsOneWidget);
    expect(find.text('TEST-100'), findsNothing);
    api.updated = true;
    await notifier.loadInitial(silent: true);
    await tester.pumpAndSettle();
    expect(find.text('EDIT-149'), findsOneWidget);
    expect(find.text('TEST-149'), findsNothing);
    expect(controller.offset, 0);
  });

  testWidgets('returning from the last page skips intermediate cards', (
    tester,
  ) async {
    final api = _Pages()..nextPage.complete();
    final controller = await _open(tester, api);
    controller.jumpTo(controller.position.maxScrollExtent);
    await tester.pumpAndSettle();
    controller.jumpTo(controller.position.maxScrollExtent);
    await tester.pumpAndSettle();
    expect(find.text('TEST-1'), findsOneWidget);
    final constructed = <String>{};
    final previous = debugOnRebuildDirtyWidget;
    debugOnRebuildDirtyWidget = (element, builtOnce) {
      if (element.widget case ClientTrackCompactCard card) {
        constructed.add(card.trackNumber);
      }
      previous?.call(element, builtOnce);
    };
    try {
      final scrollUp = find.bySemanticsLabel('Наверх');
      expect(tester.getSemantics(scrollUp), isSemantics(hasTapAction: true));
      await tester.tap(scrollUp);
      await tester.pumpAndSettle(const Duration(milliseconds: 16));
    } finally {
      debugOnRebuildDirtyWidget = previous;
    }
    expect(controller.offset, 0);
    expect(find.text('TEST-100'), findsOneWidget);
    expect(constructed, contains('TEST-100'));
    expect(constructed, isNot(contains('TEST-50')));
    expect(api.offsets, [0, 50]);
  });
}
