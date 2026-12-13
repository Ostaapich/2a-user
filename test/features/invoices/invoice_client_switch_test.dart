import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:twoalogisticcabineuser/src/features/auth/data/auth_provider.dart';
import 'package:twoalogisticcabineuser/src/features/clients/application/client_codes_controller.dart';
import 'package:twoalogisticcabineuser/src/features/clients/domain/client_codes_state.dart';
import 'package:twoalogisticcabineuser/src/features/invoices/data/invoices_provider.dart';
import 'package:twoalogisticcabineuser/src/features/invoices/domain/invoice_item.dart';
import 'package:twoalogisticcabineuser/src/features/payments/data/payment_operator_status.dart';
import 'package:twoalogisticcabineuser/src/features/post/data/post_api.dart';
import 'package:twoalogisticcabineuser/src/features/referral/data/referral_provider.dart';

import 'invoice_test_app.dart';

class _Codes extends ClientCodesController {
  _Codes(this.initialCode);

  final String initialCode;

  String? get activeCode => state.requireValue.activeCode;

  @override
  Future<ClientCodesState> build() async => ClientCodesState(
    codes: const ['A-001', 'A-002'],
    activeCode: initialCode,
  );

  @override
  Future<void> selectClient(String code) async {
    state = AsyncData(state.requireValue.copyWith(activeCode: code));
  }
}

InvoiceItem _invoice(String id, String clientCode) => InvoiceItem.fromJson({
  'id': id,
  'invoiceNumber': id,
  'clientCode': {'code': clientCode},
  'status': 'paid',
});

Future<void> _showInvoices(
  WidgetTester tester, {
  bool post = false,
  required _Codes codes,
  required String? incomingCode,
  required Future<InvoiceItem?> Function() loadIncomingInvoice,
}) async {
  await tester.binding.setSurfaceSize(const Size(440, 900));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authProvider.overrideWith(InvoiceTestAuth.new),
        postOverviewProvider.overrideWith((_) async => {'enabled': true}),
        clientCodesControllerProvider.overrideWith(() => codes),
        invoiceDirectoryProvider.overrideWith(
          (_, query) async => InvoiceDirectoryPage(
            items: [_invoice('INVOICE-${query.clientCode}', query.clientCode)],
            total: 1,
            hasMore: false,
          ),
        ),
        invoiceByIdProvider.overrideWith((_, _) => loadIncomingInvoice()),
        invoiceStatusesProvider.overrideWith((_) async => []),
        referralProvider.overrideWith(
          (_) async => const ReferralData(
            referralKgBalance: 0,
            referrals: [],
            transactions: [],
          ),
        ),
        paymentOperatorStatusProvider.overrideWith(
          (_) => Stream.value(PaymentOperatorStatus.workingFallback),
        ),
      ],
      child: invoiceTestApp(
        initialId: post ? '72' : 'LINKED-INVOICE',
        initialCode: incomingCode,
        post: post,
      ),
    ),
  );
  await _frames(tester);
}

Future<void> _frames(WidgetTester tester) async {
  for (var frame = 0; frame < 8; frame++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUpAll(() => initializeDateFormatting('ru'));

  for (final direction in ['post', 'cargo']) {
    testWidgets(
      'Post payment link checks invoice direction and selected code ($direction)',
      (tester) async {
        final codes = _Codes('A-002');
        await _showInvoices(
          tester,
          post: true,
          codes: codes,
          incomingCode: 'A-001',
          loadIncomingInvoice: () async => InvoiceItem.fromJson({
            'id': '72',
            'invoiceNumber': 'POST-0072',
            'serviceDirection': direction,
            'clientCode': {'code': 'A-001'},
            'status': 'paid',
          }),
        );
        expect(codes.activeCode, 'A-001');
        expect(
          find.text('Счёт POST-0072'),
          direction == 'post' ? findsOneWidget : findsNothing,
        );
        expect(find.text('INVOICE-A-001'), findsNothing);
        await codes.selectClient('A-002');
        await _frames(tester);
        expect(find.text('Счёт POST-0072'), findsNothing);
        expect(find.textContaining('Счёт отправки недоступен'), findsOneWidget);
      },
    );
  }

  for (final initialCode in ['A-001', 'A-002']) {
    testWidgets('manual switch takes precedence over link from $initialCode', (
      tester,
    ) async {
      final codes = _Codes(initialCode);
      await _showInvoices(
        tester,
        codes: codes,
        incomingCode: 'A-001',
        loadIncomingInvoice: () async => null,
      );
      expect(codes.activeCode, 'A-001');
      expect(find.text('INVOICE-A-001'), findsOneWidget);

      await codes.selectClient('A-002');
      await _frames(tester);

      expect(codes.activeCode, 'A-002');
      expect(find.text('INVOICE-A-001'), findsNothing);
      expect(find.text('INVOICE-A-002'), findsOneWidget);
    });
  }

  testWidgets('late invoice lookup cannot undo a manual switch', (
    tester,
  ) async {
    final codes = _Codes('A-001');
    final lookup = Completer<InvoiceItem?>();
    var lookupStarted = false;
    await _showInvoices(
      tester,
      codes: codes,
      incomingCode: null,
      loadIncomingInvoice: () {
        lookupStarted = true;
        return lookup.future;
      },
    );
    expect(lookupStarted, isTrue);

    await codes.selectClient('A-002');
    await _frames(tester);
    lookup.complete(_invoice('LINKED-INVOICE', 'A-001'));
    await _frames(tester);

    expect(codes.activeCode, 'A-002');
    expect(find.text('INVOICE-A-002'), findsOneWidget);
    expect(find.textContaining('LINKED-INVOICE'), findsNothing);
  });

  testWidgets('link can still select the loaded invoice owner on first open', (
    tester,
  ) async {
    final codes = _Codes('A-001');
    await _showInvoices(
      tester,
      codes: codes,
      incomingCode: null,
      loadIncomingInvoice: () async => _invoice('LINKED-INVOICE', 'A-002'),
    );

    expect(codes.activeCode, 'A-002');
    expect(find.text('Счёт LINKED-INVOICE'), findsOneWidget);
  });
}
