import 'package:flutter/material.dart';
import '../../helpers/pixso_render.dart';
import 'package:twoalogisticcabineuser/src/features/profile/presentation/cargo_profile_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogisticcabineuser/src/core/ui/tutorial_card.dart';
import 'package:twoalogisticcabineuser/src/features/auth/data/partner_link_provider.dart';
import 'package:twoalogisticcabineuser/src/features/auth/data/passkey_auth_service.dart';
import 'package:twoalogisticcabineuser/src/features/auth/presentation/login_screen.dart';
import 'package:twoalogisticcabineuser/src/features/tariffs/data/tariffs_provider.dart';
import 'package:twoalogisticcabineuser/src/features/tariffs/presentation/tariffs_screen.dart';
import 'package:twoalogisticcabineuser/src/features/training/presentation/training_target.dart';

class _IdlePartner extends PartnerLinkNotifier {
  @override
  PartnerLinkState build() =>
      const PartnerLinkState(phase: PartnerLinkPhase.idle);
}

class _NoPasskeys implements PasskeyAuthService {
  @override
  Future<bool> isAvailable() async => false;
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw StateError('No authentication expected');
}

final _mixed = UserDeliveryTariff.fromJson({
  'id': 1,
  'name': 'Тариф по плотности',
  'pricingType': 'density',
  'baseCost': 0.01,
  'weightTiers': [
    {'minWeight': 999, 'pricePerKg': 0.001},
  ],
  'densityTiers': [
    {
      'minDensity': 0,
      'maxDensity': 100,
      'clientPricePerKg': 1,
      'clientPricePerM3': 80,
    },
    {'minDensity': 100, 'maxDensity': 200, 'clientPricePerKg': 4},
    {'minDensity': 200, 'clientPricePerKg': 3},
  ],
});

const _weight = UserDeliveryTariff(
  id: 2,
  name: 'Весовой тариф',
  baseCost: 2,
  weightTiers: [UserWeightTier(minWeight: 10, maxWeight: 20, pricePerKg: 3)],
);

Future<void> _pump(
  WidgetTester tester,
  UserDeliveryTariff tariff, {
  bool public = false,
  String locale = 'ru',
  double width = 390,
  GlobalKey? boundary,
}) async {
  await tester.binding.setSurfaceSize(Size(width, 1000));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        userTariffsProvider.overrideWith(
          (_) async => UserTariffsData(deliveryTariffs: [tariff]),
        ),
        publicDefaultTariffsProvider.overrideWith((_) async => [tariff]),
        partnerLinkProvider.overrideWith(_IdlePartner.new),
        passkeyAuthServiceProvider.overrideWithValue(_NoPasskeys()),
      ],
      child: MaterialApp(
        locale: Locale(locale),
        theme: ThemeData(fontFamily: 'Gilroy'),
        builder: boundary == null
            ? null
            : (_, child) => RepaintBoundary(key: boundary, child: child!),
        supportedLocales: const [Locale('ru'), Locale('zh')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: Scaffold(
          backgroundColor: boundary == null ? null : const Color(0xFFF1EFE9),
          body: public ? const LoginScreen() : const TariffsScreen(),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
  await tester.pump();
}

Future<void> _dispose(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  // Login's existing delayed animation/passkey checks must finish after dispose.
  await tester.pump(const Duration(seconds: 10));
}

Future<void> _openPublicTariffs(
  WidgetTester tester, {
  String locale = 'ru',
}) async {
  final button = find.text(locale == 'zh' ? '全部运价' : 'Все тарифы');
  await tester.ensureVisible(button);
  await tester.tap(button);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('complete-product tariff never claims that data is optional', (
    tester,
  ) async {
    await _pump(
      tester,
      UserDeliveryTariff.fromJson({
        'id': 1,
        'name': 'Фото обязательно',
        'baseCost': 2,
        'requiresProductInfo': false,
        'requiresCompleteProductInfo': true,
      }),
    );
    expect(find.text('Для тарифа нужны данные о товарах.'), findsOneWidget);
    expect(find.text('Без данных о товаре'), findsNothing);
    expect(tester.takeException(), isNull);
    await _dispose(tester);
  });

  setUpAll(() async {
    await (FontLoader('Gilroy')
          ..addFont(rootBundle.load('assets/fonts/gilroy/Gilroy-Regular.ttf'))
          ..addFont(rootBundle.load('assets/fonts/gilroy/Gilroy-Bold.ttf')))
        .load();
  });

  testWidgets(
    'mixed density rows show each unit without legacy weight prices',
    (tester) async {
      final boundary = GlobalKey();
      await _pump(tester, _mixed, width: 440, boundary: boundary);
      await savePixsoRender(tester, boundary, '10:33577');
      expect(find.text('Ставка за кг или м³'), findsOneWidget);
      expect(find.text('До 100 кг/м³'), findsOneWidget);
      expect(find.text('От 200 кг/м³'), findsOneWidget);
      expect(find.text('\$80,00 / м³'), findsOneWidget);
      expect(find.text('\$3,00 / кг'), findsOneWidget);
      expect(find.text('от \$3,00'), findsOneWidget);
      expect(find.text('от \$80,00'), findsNothing);
      expect(find.text('Весовые диапазоны'), findsNothing);
      expect(find.text('\$0.01'), findsNothing);
      expect(find.text('от 999 кг'), findsNothing);
      final tutorial = tester.widget<TutorialScreenWrapper>(
        find.byType(TutorialScreenWrapper),
      );
      expect(tutorial.steps[0].description, contains('1 м³'));
      expect(tutorial.steps[1].description, contains('вес ÷ объём'));
      expect(tutorial.steps[1].description, isNot(contains('Чем тяжелее')));
      final name = find.byWidgetPredicate(
        (w) => w is TrainingTarget && w.id == 'tariffs.name',
      );
      expect(name, findsOneWidget);
      expect(tester.getRect(name), tester.getRect(find.text(_mixed.name)));
      expect(tester.takeException(), isNull);
      await _dispose(tester);
    },
  );

  testWidgets(
    'zero prices, a closed zero bound and absent price are distinct',
    (tester) async {
      final tariff = UserDeliveryTariff.fromJson({
        'pricingType': 'density',
        'name': 'Нулевые ставки',
        'baseCost': 55,
        'densityTiers': [
          {'minDensity': 0, 'maxDensity': 0, 'clientPricePerKg': 0},
          {
            'minDensity': 100,
            'maxDensity': 200,
            'clientPricePerKg': 5,
            'clientPricePerM3': 0,
          },
          {'minDensity': 200},
        ],
      });
      await _pump(tester, tariff);
      expect(find.text('0–0 кг/м³'), findsOneWidget);
      expect(find.text('\$0,00 / кг'), findsOneWidget);
      expect(find.text('\$0,00 / м³'), findsOneWidget);
      expect(find.text('от \$0,00'), findsOneWidget);
      expect(find.text('Цена не указана'), findsOneWidget);
      expect(find.text('\$55'), findsNothing);
      expect(tester.takeException(), isNull);
      await _dispose(tester);
    },
  );

  testWidgets(
    'density without configured rates does not present baseCost as per kg',
    (tester) async {
      await _pump(
        tester,
        const UserDeliveryTariff(
          id: 1,
          name: 'Без ставок',
          baseCost: 55,
          pricingType: 'density',
        ),
      );
      expect(find.text('Цена не указана'), findsOneWidget);
      expect(find.text('Диапазоны не настроены'), findsOneWidget);
      expect(find.text('за кг'), findsNothing);
      expect(find.text('\$55'), findsNothing);
      expect(tester.takeException(), isNull);
      await _dispose(tester);
    },
  );

  testWidgets(
    'weight card keeps baseCost minimum, rows, and original weight tutorial',
    (tester) async {
      await _pump(tester, _weight);
      expect(find.text('от \$2,00'), findsOneWidget);
      expect(find.text('10–20 кг'), findsOneWidget);
      expect(find.text('\$3,00 / кг'), findsOneWidget);
      expect(find.text('По весу'), findsOneWidget);
      expect(find.text('Диапазоны плотности'), findsNothing);
      final tutorial = tester.widget<TutorialScreenWrapper>(
        find.byType(TutorialScreenWrapper),
      );
      expect(tutorial.steps[1].description, contains('Чем тяжелее партия'));
      expect(tester.takeException(), isNull);
      await _dispose(tester);
    },
  );

  for (final locale in ['ru', 'zh']) {
    testWidgets('mixed density fits a 320px viewport in $locale', (
      tester,
    ) async {
      await _pump(tester, _mixed, locale: locale, width: 320);
      final ru = locale == 'ru';
      expect(
        find.text(ru ? 'Ставка за кг или м³' : '按 kg 或 m³ 计费'),
        findsOneWidget,
      );
      expect(find.text(ru ? 'До 100 кг/м³' : '不超过 100 kg/m³'), findsOneWidget);
      expect(find.text(ru ? '\$80,00 / м³' : '\$80.00 / m³'), findsOneWidget);
      final price = find.text(ru ? 'от \$3,00' : '\$3.00 起');
      expect(price, findsOneWidget);
      await tester.tap(find.text(_mixed.name));
      await tester.pumpAndSettle();
      expect(price, findsOneWidget);
      expect(find.text(ru ? '\$80,00 / м³' : '\$80.00 / m³'), findsNothing);
      expect(tester.takeException(), isNull);
      await _dispose(tester);
    });
  }

  testWidgets('volume-only density has no per-kg summary', (tester) async {
    await _pump(
      tester,
      const UserDeliveryTariff(
        id: 3,
        name: 'Объёмный тариф',
        baseCost: 55,
        pricingType: 'density',
        densityTiers: [UserDensityTier(minDensity: 0, clientPricePerM3: 80)],
      ),
    );
    expect(find.text('\$80,00 / м³'), findsOneWidget);
    expect(find.textContaining('от \$'), findsNothing);
    expect(find.text('за кг'), findsNothing);
    expect(tester.takeException(), isNull);
    await _dispose(tester);
  });

  for (final locale in ['ru', 'zh']) {
    for (final density in [false, true]) {
      testWidgets(
        'branded tariff ranges reuse app surface and typography320 $locale density=$density',
        (tester) async {
          await _pump(
            tester,
            density ? _mixed : _weight,
            locale: locale,
            width: 320,
          );
          final toggle = find.text(density ? _mixed.name : _weight.name);
          final title = tester.widget<Text>(toggle);
          expect(title.style?.fontFamily, 'Gilroy');
          expect(title.style?.fontWeight, FontWeight.w800);
          final surface = tester.widget<CargoProfileCard>(
            find
                .ancestor(of: toggle, matching: find.byType(CargoProfileCard))
                .first,
          );
          expect(surface.radius, 16);
          final rangeLabel = density
              ? (locale == 'ru' ? 'До 100 кг/м³' : '不超过 100 kg/m³')
              : (locale == 'ru' ? '10–20 кг' : '10–20 kg');
          final label = find.text(rangeLabel);
          expect(label, findsOneWidget);
          await tester.ensureVisible(label);
          await tester.pump();
          expect(tester.getSize(label).width, greaterThan(0));
          await tester.ensureVisible(toggle);
          await tester.tap(toggle);
          await tester.pump(const Duration(milliseconds: 400));
          expect(label, findsNothing);
          await tester.tap(toggle);
          await tester.pump(const Duration(milliseconds: 400));
          expect(label, findsOneWidget);
          expect(tester.takeException(), isNull);
          await _dispose(tester);
        },
      );
    }
  }

  for (final locale in ['ru', 'zh']) {
    testWidgets('consolidated base-only price clearly says from $locale', (
      tester,
    ) async {
      await _pump(
        tester,
        const UserDeliveryTariff(id: 7, name: 'Сборный груз', baseCost: 2.5),
        locale: locale,
        width: 320,
      );
      expect(
        find.text(locale == 'ru' ? 'от \$2,50' : '\$2.50 起'),
        findsOneWidget,
      );
      expect(find.text('\$2.5'), findsNothing);
      expect(tester.takeException(), isNull);
      await _dispose(tester);
    });
  }

  testWidgets('public Chinese tariff sheet hides volume rates', (tester) async {
    await _pump(
      tester,
      const UserDeliveryTariff(
        id: 1,
        name: '免费运价',
        baseCost: 55,
        pricingType: 'density',
        densityTiers: [
          UserDensityTier(
            minDensity: 0,
            clientPricePerKg: 5,
            clientPricePerM3: 0,
          ),
        ],
      ),
      public: true,
      locale: 'zh',
      width: 320,
    );
    await _openPublicTariffs(tester, locale: 'zh');
    expect(find.text('0.00\$/m³ 起'), findsNothing);
    expect(find.text('免费运价'), findsOneWidget);
    expect(find.text('5.00\$/kg 起'), findsNothing);
    expect(tester.takeException(), isNull);
    await _dispose(tester);
  });

  testWidgets('public sheet shows only the per-kg portion on a narrow screen', (
    tester,
  ) async {
    await _pump(tester, _mixed, public: true, width: 320);
    await _openPublicTariffs(tester);
    final prices = find.text('от\u202f3,00\u202f\$/кг').last;
    expect(find.textContaining('/м³'), findsNothing);
    expect(prices, findsOneWidget);
    await tester.ensureVisible(prices);
    await tester.pump();
    expect(tester.getSize(prices).width, lessThan(150));
    expect(tester.takeException(), isNull);
    await _dispose(tester);
  });

  testWidgets(
    'public preview never labels pure m3 or missing density prices as per kg',
    (tester) async {
      final volumetric = UserDeliveryTariff(
        id: 1,
        name: 'Объём',
        baseCost: 55,
        pricingType: 'density',
        densityTiers: const [
          UserDensityTier(minDensity: 0, clientPricePerM3: 80),
        ],
      );
      await _pump(tester, volumetric, public: true);
      expect(find.text('от\u202f80,00\u202f\$/м³'), findsNothing);
      await _openPublicTariffs(tester);
      expect(find.text('от\u202f80,00\u202f\$/м³'), findsNothing);
      expect(find.text('Объём'), findsOneWidget);
      expect(find.text('от\u202f55,00\u202f\$/кг'), findsNothing);
      expect(tester.takeException(), isNull);
      await _dispose(tester);
      await _pump(
        tester,
        const UserDeliveryTariff(
          id: 3,
          name: 'Не настроен',
          baseCost: 55,
          pricingType: 'density',
        ),
        public: true,
      );
      await _openPublicTariffs(tester);
      expect(find.text('Не настроен'), findsOneWidget);
      expect(find.text('от\u202f55,00\u202f\$/кг'), findsNothing);
      expect(tester.takeException(), isNull);
      await _dispose(tester);
    },
  );

  testWidgets('public weight preview retains its tiers-first minimum', (
    tester,
  ) async {
    await _pump(tester, _weight, public: true);
    expect(find.text('от\u202f3,00\u202f\$/кг'), findsOneWidget);
    expect(find.text('от\u202f2,00\u202f\$/кг'), findsNothing);
    expect(tester.takeException(), isNull);
    await _dispose(tester);
  });
}
