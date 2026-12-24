import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import 'invoice_payment_gift.dart';
import 'payment_ui.dart';

bool isCnyQrMethod(String? method) => method == 'alipay' || method == 'wechat';

bool isForeignInvoiceQr(String? method) =>
    method == 'usdt_trc20' || isCnyQrMethod(method);

bool isInvoiceQrMethod(String? method) =>
    method == 'bank_qr' || isForeignInvoiceQr(method);

class InvoicePaymentMethodOption {
  const InvoicePaymentMethodOption({
    required this.code,
    required this.currency,
    required this.available,
    this.unavailableReason,
  });
  final String code;
  final String currency;
  final bool available;
  final String? unavailableReason;

  factory InvoicePaymentMethodOption.fromJson(Map<String, dynamic> json) =>
      InvoicePaymentMethodOption(
        code: json['code'] as String,
        currency: json['currency'] as String? ?? '',
        available: json['available'] == true,
        unavailableReason: json['unavailableReason'] as String?,
      );
}

class InvoicePaymentSelection {
  const InvoicePaymentSelection({
    required this.method,
    this.paymentId,
    this.currency = '',
    this.amount = 0,
    this.qrImageUrl,
    this.walletAddress,
    this.network,
    this.canChange = false,
    this.qrPayload,
    this.purpose,
    this.sumKopecks,
    this.receiptOnly = false,
    this.hasReceiptOnlyDecision = false,
  });
  final String method;
  final int? paymentId;
  final String currency;
  final double amount;
  final String? qrImageUrl;
  final String? walletAddress;
  final String? network;
  final bool canChange;
  final String? qrPayload;
  final String? purpose;
  final int? sumKopecks;

  /// Existing attempt may accept receipts but must not offer a new transfer.
  final bool receiptOnly;
  final bool hasReceiptOnlyDecision;

  factory InvoicePaymentSelection.fromJson(Map<String, dynamic> json) {
    final method = json['method'] as String;
    final amount = double.tryParse(json['amount']?.toString() ?? '') ?? 0;
    final selection = InvoicePaymentSelection(
      method: method,
      paymentId: int.tryParse(json['paymentId']?.toString() ?? ''),
      currency: json['currency'] as String? ?? '',
      amount: amount,
      qrImageUrl: json['qrImageUrl'] as String?,
      walletAddress: json['walletAddress'] as String?,
      network: json['network'] as String?,
      canChange: json['canChange'] == true,
      qrPayload: json['qrPayload'] as String?,
      purpose: json['purpose'] as String?,
      sumKopecks: (json['sumKopecks'] as num?)?.toInt(),
      receiptOnly: json['receiptOnly'] == true,
      hasReceiptOnlyDecision: json.containsKey('receiptOnly'),
    );
    if (isForeignInvoiceQr(method) &&
        ((selection.paymentId ?? 0) <= 0 ||
            selection.currency != (isCnyQrMethod(method) ? 'CNY' : 'USDT') ||
            !amount.isFinite ||
            amount <= 0 ||
            selection.qrImageUrl?.trim().isNotEmpty != true ||
            (method == 'usdt_trc20' &&
                selection.walletAddress?.isNotEmpty != true))) {
      throw const FormatException('Incomplete invoice payment details');
    }
    return selection;
  }
}

class InvoicePaymentOptions {
  const InvoicePaymentOptions({
    required this.methods,
    required this.canChange,
    this.activeMethod,
    this.lockedReason,
    this.activePayment,
    this.canResumeActivePayment = false,
    this.hasResumeDecision = false,
    this.paymentGift,
    this.totalUsd,
  });
  final List<InvoicePaymentMethodOption> methods;
  final bool canChange;
  final String? activeMethod;
  final String? lockedReason;
  final InvoicePaymentSelection? activePayment;
  final bool canResumeActivePayment;
  final bool hasResumeDecision;
  final InvoicePaymentGift? paymentGift;
  final double? totalUsd;

  InvoicePaymentGift? get actionableGift {
    final gift = paymentGift;
    if (!canChange || gift == null) return null;
    if (gift.needsInsuranceAmount) return gift;
    return gift.canDraw && activePayment == null ? gift : null;
  }

  /// Restores only a proven existing pending attempt. New-payment availability
  /// is distinct from accepting a receipt for a transfer already performed.
  InvoicePaymentSelection? resumablePayment({String? draftMethod}) {
    final existing = activePayment;
    if (!canChange ||
        lockedReason != null ||
        existing == null ||
        (existing.paymentId ?? 0) <= 0 ||
        !existing.canChange ||
        existing.method != activeMethod ||
        !isInvoiceQrMethod(existing.method)) {
      return null;
    }
    if (draftMethod != null &&
        draftMethod != activeMethod &&
        methods.any(
          (method) => method.code == draftMethod && method.available,
        )) {
      return null;
    }
    final matching = methods.where((method) => method.code == existing.method);
    final option = matching.isEmpty ? null : matching.first;
    final legacyReceiptOnly =
        !existing.hasReceiptOnlyDecision &&
        isForeignInvoiceQr(existing.method) &&
        option != null &&
        !option.available;
    if (hasResumeDecision && !canResumeActivePayment && !legacyReceiptOnly) {
      return null;
    }
    if (option?.available == true || existing.receiptOnly) return existing;
    if (!legacyReceiptOnly) return null;
    return InvoicePaymentSelection(
      method: existing.method,
      paymentId: existing.paymentId,
      currency: existing.currency,
      amount: existing.amount,
      qrImageUrl: existing.qrImageUrl,
      walletAddress: existing.walletAddress,
      network: existing.network,
      canChange: existing.canChange,
      qrPayload: existing.qrPayload,
      purpose: existing.purpose,
      sumKopecks: existing.sumKopecks,
      receiptOnly: true,
    );
  }

  factory InvoicePaymentOptions.fromJson(Map<String, dynamic> json) =>
      InvoicePaymentOptions(
        methods: (json['methods'] as List? ?? const [])
            .map(
              (value) => InvoicePaymentMethodOption.fromJson(
                Map<String, dynamic>.from(value as Map),
              ),
            )
            .toList(growable: false),
        canChange: json['canChange'] == true,
        canResumeActivePayment: json['canResumeActivePayment'] == true,
        hasResumeDecision: json.containsKey('canResumeActivePayment'),
        paymentGift: InvoicePaymentGift.fromJson(json['paymentGift']),
        totalUsd: (json['totalUsd'] as num?)?.toDouble(),
        activeMethod: json['activeMethod'] as String?,
        lockedReason: json['lockedReason'] as String?,
        activePayment: json['activePayment'] is Map
            ? InvoicePaymentSelection.fromJson(
                Map<String, dynamic>.from(json['activePayment'] as Map),
              )
            : null,
      );
}

class InvoicePaymentOptionsService {
  InvoicePaymentOptionsService(this.api);
  final ApiClient api;

  Map<String, dynamic> _data(dynamic payload) {
    final map = Map<String, dynamic>.from(payload as Map);
    return map['data'] is Map
        ? Map<String, dynamic>.from(map['data'] as Map)
        : map;
  }

  Future<InvoicePaymentOptions> fetch(String invoiceId) async {
    final response = await api.get(
      '/client/invoices/$invoiceId/payment-options',
      queryParameters: paymentUiQuery,
    );
    return InvoicePaymentOptions.fromJson(_data(response.data));
  }

  Future<({InvoicePaymentGift gift, double totalUsd})> updateGift(
    String invoiceId,
    String action, {
    double? amountCny,
  }) async {
    final response = await api.post(
      '/client/invoices/$invoiceId/payment-gift',
      data: {'action': action, if (amountCny != null) 'amountCny': amountCny},
    );
    final data = _data(response.data);
    final gift = InvoicePaymentGift.fromJson(data['gift']);
    final total = (data['totalUsd'] as num?)?.toDouble();
    if (gift == null || total == null || !total.isFinite) {
      throw const FormatException('Incomplete invoice payment gift');
    }
    return (gift: gift, totalUsd: total);
  }

  Future<InvoicePaymentSelection> select(
    String invoiceId,
    String method,
  ) async {
    final response = await api.post(
      '/client/invoices/$invoiceId/payment-method',
      queryParameters: paymentUiQuery,
      data: {'method': method},
    );
    final selected = InvoicePaymentSelection.fromJson(_data(response.data));
    if (selected.method != method) {
      throw const FormatException('Unexpected invoice payment method');
    }
    return selected;
  }
}

final invoicePaymentOptionsServiceProvider =
    Provider<InvoicePaymentOptionsService>(
      (ref) => InvoicePaymentOptionsService(ref.read(apiClientProvider)),
    );
