import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:twoalogisticcabineuser/src/core/network/api_client.dart';
import 'package:twoalogisticcabineuser/src/features/auth/data/auth_provider.dart';
import 'package:twoalogisticcabineuser/src/features/clients/application/client_codes_controller.dart';
import 'package:twoalogisticcabineuser/src/features/garage/application/garage_providers.dart';
import 'package:twoalogisticcabineuser/src/features/more/presentation/more_sheet.dart';
import 'package:twoalogisticcabineuser/src/features/partner_program/data/client_partner_program_provider.dart';
import 'package:twoalogisticcabineuser/src/features/profile/data/profile_provider.dart';
import 'package:twoalogisticcabineuser/src/features/self_buyout/data/self_buyout_service.dart';
import 'package:twoalogisticcabineuser/src/features/shop/data/shop_availability_provider.dart';

class _Auth extends AuthNotifier {
  @override
  AuthState build() => const AuthState(
    isLoggedIn: true,
    clientId: 41,
    isLoading: false,
    userDomain: 'synthetic.test',
    clientData: {'agentId': 1},
  );

  void switchAgent() => state = state.copyWith(clientData: {'agentId': 2});
}

class _Api implements ApiClient {
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw StateError('Unexpected API request');
}

const _taobao = MarketplaceAvailability(
  available: false,
  reason: null,
  platforms: [],
  otcommerceAvailable: true,
  otcommerceProviders: {'taobao'},
);

Future<ProviderContainer> _menu(
  WidgetTester tester,
  Completer<MarketplaceAvailability> access,
) async {
  tester.view.physicalSize = const Size(440, 956);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (context, _) => Scaffold(
          body: TextButton(
            onPressed: () => showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              builder: (_) => const MoreSheet(screenTranslationEnabled: false),
            ),
            child: const Text('Open'),
          ),
        ),
      ),
      GoRoute(
        path: '/shop',
        builder: (_, _) => const Scaffold(body: Text('Store opened')),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authProvider.overrideWith(_Auth.new),
        apiClientProvider.overrideWithValue(_Api()),
        activeClientCodeProvider.overrideWithValue(null),
        clientProfileProvider.overrideWithValue(const AsyncData(null)),
        selfBuyoutAvailabilityProvider.overrideWithValue(const AsyncLoading()),
        garageAvailabilityProvider.overrideWithValue(const AsyncLoading()),
        clientPartnerProgramProvider.overrideWithValue(const AsyncData(null)),
        shopAvailabilityProvider.overrideWith((ref) => access.future),
      ],
      child: MaterialApp.router(routerConfig: router),
    ),
  );
  await tester.tap(find.text('Open'));
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.text('Магазин'));
  return ProviderScope.containerOf(tester.element(find.byType(MoreSheet)));
}

void main() {
  testWidgets(
    'a delayed positive answer opens the store once without an error',
    (tester) async {
      final access = Completer<MarketplaceAvailability>();
      await _menu(tester, access);
      await tester.tap(find.text('Магазин'));
      await tester.tap(find.text('Магазин'));
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Магазин временно недоступен'), findsNothing);
      expect(find.text('Store opened'), findsNothing);
      access.complete(_taobao);
      await tester.pumpAndSettle();
      expect(find.text('Store opened'), findsOneWidget);
      Navigator.of(tester.element(find.text('Store opened'))).pop();
      await tester.pumpAndSettle();
      expect(find.text('Open'), findsOneWidget);
    },
  );

  testWidgets('a late answer cannot open the shop after an agent change', (
    tester,
  ) async {
    final access = Completer<MarketplaceAvailability>();
    final container = await _menu(tester, access);
    await tester.tap(find.text('Магазин'));
    (container.read(authProvider.notifier) as _Auth).switchAgent();
    access.complete(_taobao);
    await tester.pumpAndSettle();
    expect(find.text('Store opened'), findsNothing);
    expect(find.text('Taobao'), findsOneWidget);
    expect(find.textContaining('Poizon'), findsNothing);
  });

  testWidgets('a dismissed menu ignores pending access', (tester) async {
    final access = Completer<MarketplaceAvailability>();
    await _menu(tester, access);
    await tester.tap(find.text('Магазин'));
    Navigator.of(tester.element(find.byType(MoreSheet))).pop();
    await tester.pumpAndSettle();
    access.complete(_taobao);
    await tester.pumpAndSettle();
    expect(find.text('Store opened'), findsNothing);
    expect(find.text('Open'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
