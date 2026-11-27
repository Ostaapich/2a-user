import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:twoalogisticcabineuser/src/core/models/status_timeline_entry.dart';
import 'package:twoalogisticcabineuser/src/core/ui/status_timeline_sheet.dart';
import 'package:twoalogisticcabineuser/src/features/assemblies/domain/box.dart';
import 'package:twoalogisticcabineuser/src/features/payments/presentation/cargo_payment_sheet.dart';
import 'package:twoalogisticcabineuser/src/features/invoices/data/invoices_provider.dart';
import 'package:twoalogisticcabineuser/src/features/invoices/domain/invoice_item.dart';
import 'package:twoalogisticcabineuser/src/features/invoices/presentation/invoices_screen.dart';
import 'package:twoalogisticcabineuser/src/features/payments/data/payment_operator_status.dart';
import 'package:twoalogisticcabineuser/src/features/referral/data/referral_provider.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('ru');
    await (FontLoader('Gilroy')
          ..addFont(rootBundle.load('assets/fonts/gilroy/Gilroy-Regular.ttf'))
          ..addFont(rootBundle.load('assets/fonts/gilroy/Gilroy-Bold.ttf')))
        .load();
  });

  test(
    'invoice packaging uses matching box prices and preserves the total',
    () {
      final invoice = InvoiceItem.fromJson({
        'id': 10,
        'invoiceNumber': 'INV-10',
        'packagingUsage': [
          {
            'packagingTypeId': 1,
            'quantity': 3,
            'clientUnitCost': 8,
            'clientTotalCost': 24,
          },
          {
            'packagingTypeId': 2,
            'quantity': 1,
            'clientUnitCost': 4,
            'clientTotalCost': 4,
          },
        ],
        'linkedBoxes': [
          for (final id in [101, 102, 103])
            {
              'id': id,
              'assemblyId': 42,
              'packagingUsages': [
                {'packagingTypeId': 1, 'quantity': 1, 'clientUnitCost': 8},
                if (id == 101)
                  {'packagingTypeId': 2, 'quantity': 1, 'clientUnitCost': 5},
              ],
            },
        ],
      });
      expect(invoice.packagingUsageClientTotal, 28);
      expect(
        invoice.packagingBreakdown.map(
          (row) => (row.boxId, row.effectiveClientTotalCost),
        ),
        [(null, 4), (101, 8), (102, 8), (103, 8)],
      );
    },
  );

  testWidgets('payment sheet keeps a single bottom inset', (tester) async {
    const action = Key('payment-action');
    for (final (safeArea, gap) in [(0.0, 22.0), (34.0, 34.0)]) {
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(
              size: const Size(440, 956),
              padding: EdgeInsets.only(bottom: safeArea),
            ),
            child: const Align(
              alignment: Alignment.bottomCenter,
              child: CargoPaymentSheet(
                title: 'Счёт',
                footer: SizedBox(key: action, height: 48),
                child: SizedBox(height: 120),
              ),
            ),
          ),
        ),
      );
      final bottom = tester.getBottomLeft(find.byType(CargoPaymentSheet)).dy;
      expect(bottom - tester.getBottomLeft(find.byKey(action)).dy, gap);
    }
  });

  for (final (usd, cny, rub, usdText, cnyText, rubText) in [
    (88.15, 632.30, 8155.63, '\$88,15', '632,30 ¥', '8\u00a0155,63 ₽'),
    (88.0, 632.0, 8156.0, '\$88,00', '632,00 ¥', '8\u00a0156,00 ₽'),
  ]) {
    testWidgets('invoice list and detail retain cents for $usd USD', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final invoice = InvoiceItem.fromJson({
        'id': 'precision-test',
        'invoiceNumber': 'INV-PRECISION',
        'status': 'paid',
        'placesCount': 1,
        'totalCostUSD': usd,
        'totalCostCNY': cny,
        'totalCostRUB': rub,
      });
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            referralProvider.overrideWith(
              (_) async => const ReferralData(
                referralKgBalance: 0,
                referrals: [],
                transactions: [],
              ),
            ),
            invoiceStatusesProvider.overrideWith((_) async => []),
            invoiceByIdProvider.overrideWith((_, _) async => invoice),
            paymentOperatorStatusProvider.overrideWith(
              (_) => Stream.value(
                PaymentOperatorStatus(sleeping: false, reachable: true),
              ),
            ),
          ],
          child: MaterialApp(
            locale: const Locale('ru'),
            supportedLocales: const [Locale('ru')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: Scaffold(
              body: SingleChildScrollView(
                child: ClientInvoiceTile(item: invoice, clientCode: 'TEST'),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(usdText), findsOneWidget);

      await tester.tap(find.text('INV-PRECISION'));
      await tester.pumpAndSettle();
      expect(find.text(usdText), findsWidgets);
      expect(find.text(cnyText), findsOneWidget);
      expect(find.text(rubText), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets(
    'Pixso invoice ticket geometry, status history and independently expanded boxes',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(440, 956));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final date = DateTime(2026, 11, 20, 18, 10);
      final invoice = InvoiceItem(
        id: 'pixso-test',
        invoiceNumber: 'СЧ-405',
        status: 'paid',
        createdAt: date,
        placesCount: 2,
        totalCostUsd: 222.40,
        totalCostRub: 20549.76,
        totalCostCny: 1657.24,
        weight: 48,
        volume: .2,
        density: 240,
        totalTracks: 6,
        packagingUsage: const [
          InvoicePackagingUsage(
            id: '1',
            packagingTypeId: 1,
            boxId: 1,
            name: 'Картонная коробка',
            quantity: 2,
            clientUnitCost: 5.40,
          ),
        ],
        boxes: const [
          Box(
            id: 1,
            number: 1,
            height: .5,
            width: .4,
            length: .5,
            weight: 22,
            photos: [BoxPhoto(id: '1', url: 'https://media.invalid/box-1.jpg')],
          ),
          Box(id: 2, number: 2, height: .5, width: .4, length: .5, weight: 26),
        ],
        statusHistory: [
          StatusTimelineEntry(
            statusCode: 'paid',
            description: 'Оплата подтверждена',
            createdAt: date,
          ),
        ],
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            referralProvider.overrideWith(
              (_) async => const ReferralData(
                referralKgBalance: 0,
                referrals: [],
                transactions: [],
              ),
            ),
            invoiceStatusesProvider.overrideWith((_) async => []),
            invoiceByIdProvider.overrideWith((_, _) async => invoice),
            paymentOperatorStatusProvider.overrideWith(
              (_) => Stream.value(
                PaymentOperatorStatus(sleeping: false, reachable: true),
              ),
            ),
          ],
          child: MaterialApp(
            locale: const Locale('ru'),
            supportedLocales: const [Locale('ru')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: Scaffold(
              body: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: ClientInvoiceTile(item: invoice, clientCode: 'TEST'),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        tester.getSize(find.byType(ClientInvoiceTile)),
        const Size(408, 115),
      );
      expect(tester.getTopRight(find.text('Оплачен')).dx, 410);
      expect(tester.getTopRight(find.text(r'$222,40')).dx, 410);

      await tester.tap(find.text('СЧ-405'));
      await tester.pumpAndSettle();
      expect(find.byType(CargoPaymentSheet), findsOneWidget);
      await tester.tap(find.text('История статусов'));
      await tester.pumpAndSettle();
      expect(find.text('Оплата подтверждена'), findsOneWidget);
      await tester.tap(find.text('К счёту'));
      await tester.pumpAndSettle();
      expect(find.text('Счёт СЧ-405'), findsOneWidget);

      for (final number in [1, 2]) {
        final box = find.text('Коробка №$number');
        await tester.ensureVisible(box);
        await tester.tap(box);
        await tester.pumpAndSettle();
      }
      expect(find.text('Вес'), findsNWidgets(2));
      expect(find.text('Фото с весов'), findsOneWidget);
      expect(find.text('Картонная коробка'), findsOneWidget);
      expect(find.text(r'2 шт. × $5,40'), findsOneWidget);
      expect(find.text(r'$10,80'), findsNWidgets(2));
      expect(find.text('Закрыть').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Закрыть'));
      await tester.pumpAndSettle();
      expect(find.byType(CargoPaymentSheet), findsNothing);
    },
  );

  testWidgets('legacy assembly transition displays the Russian status label', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatusTimelineSheet(
            title: 'История статусов',
            cargoSubtitle: 'СБ-123',
            assembly: true,
            currentStatusCode: 'in_warehouse',
            currentStatusName: 'На складе',
            currentStatusColor: null,
            statuses: const [],
            history: const [
              StatusTimelineEntry(
                statusCode: 'in_warehouse',
                description: 'Статус изменён: NEW → На складе',
              ),
            ],
          ),
        ),
      ),
    );
    expect(find.text('Статус изменён: Новая → На складе'), findsOneWidget);
  });
}
