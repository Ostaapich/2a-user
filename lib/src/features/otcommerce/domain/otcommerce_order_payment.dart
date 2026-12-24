import 'otcommerce_pricing.dart';

/// The payable amount and credentials always belong to one server-issued
/// attempt. Legacy orders had only a bank payload and no method code.
class OtcommerceOrderPayment {
  static const methods = ['bank_qr', 'alipay', 'wechat'];
  static final _artwork = RegExp(
    r'^/(?:api/)?uploads/agent-brand/(?:[A-Za-z0-9_-]+/)*[A-Za-z0-9_-]+\.(?:png|jpe?g|webp|gif|heic|heif)$',
    caseSensitive: false,
  );

  final int? id;
  final String method, amount, purpose, qrPayload;
  final String? qrImageUrl;
  final bool paid;
  final Map<String, dynamic>? receipt;
  bool get yuan => method == 'alipay' || method == 'wechat';

  const OtcommerceOrderPayment._({
    required this.id,
    required this.method,
    required this.amount,
    required this.purpose,
    required this.qrPayload,
    required this.qrImageUrl,
    required this.paid,
    required this.receipt,
  });

  factory OtcommerceOrderPayment.fromJson(
    Map<String, dynamic> data, {
    required Object? totalRub,
    String? requestedMethod,
    int? expectedPaymentId,
  }) {
    final method = data['method'] ?? 'bank_qr';
    final id = data['id'];
    final amountRub = otcommerceScaledAmount('${data['amountRub']}', 2);
    if (!methods.contains(method) ||
        requestedMethod != null && method != requestedMethod ||
        expectedPaymentId != null && id != expectedPaymentId ||
        (data['method'] != null || id != null) && (id is! int || id <= 0) ||
        amountRub == null ||
        amountRub <= BigInt.zero ||
        amountRub != otcommerceScaledAmount('$totalRub', 2) ||
        (data['status'] != null &&
            !const ['pending', 'success'].contains(data['status']))) {
      throw const FormatException('Unexpected shop payment');
    }
    final bank = method == 'bank_qr';
    final payload = data['qrPayload'] as String? ?? '';
    final image = data['qrImageUrl'] as String?;
    final amount = (data['amount'] ?? (bank ? data['amountRub'] : null))
        .toString();
    if (bank) {
      if ((data['currency'] ?? 'RUB') != 'RUB' ||
          amountRub != otcommerceScaledAmount(amount, 2) ||
          image != null ||
          !payload.startsWith('ST00012|')) {
        throw const FormatException('Invalid shop bank QR');
      }
    } else if (data['currency'] != 'CNY' ||
        !RegExp(r'^[1-9]\d*(?:\.0{1,2})?$').hasMatch(amount) ||
        payload.isNotEmpty ||
        image == null ||
        !_artwork.hasMatch(image)) {
      throw const FormatException('Invalid shop CNY QR');
    }
    return OtcommerceOrderPayment._(
      id: id as int?,
      method: method as String,
      amount: bank ? amount : amount.split('.').first,
      purpose: data['purpose'] as String? ?? '',
      qrPayload: payload,
      qrImageUrl: image,
      paid: data['status'] == 'success',
      receipt: data['receipt'] == null
          ? null
          : Map<String, dynamic>.from(data['receipt'] as Map),
    );
  }
}
