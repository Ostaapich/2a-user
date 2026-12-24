import '../utils/payment_qr_image.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/material.dart';

import '../../../app/theme/web_cjk_font.dart';
import '../../../core/ui/app_colors.dart';
import '../../../core/ui/blurred_modal_bottom_sheet.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/utils/locale_text.dart';
import 'cargo_payment_sheet.dart';

Future<void> showPaymentQrTimingWarning(
  BuildContext context, {
  String? paymentAttemptKey,
  WidgetBuilder? builder,
}) async {
  final preferences = paymentAttemptKey == null
      ? null
      : await SharedPreferences.getInstance();
  final key = 'payment.qr.rules.v1.$paymentAttemptKey';
  if (preferences?.getBool(key) == true || !context.mounted) return;
  final acknowledged = await showBlurredModalBottomSheet<bool>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    isDismissible: false,
    enableDrag: false,
    useSafeArea: true,
    backgroundColor: builder == null
        ? Colors.transparent
        : CargoDesign(context).surface,
    barrierColor: cargoPaymentScrim,
    mobileBorderRadius: cargoPaymentRadius,
    builder: builder ?? (_) => const _PaymentQrTimingWarningDialog(),
  );
  if (preferences != null && acknowledged == true) {
    await preferences.setBool(key, true);
  }
}

class _PaymentQrTimingWarningDialog extends StatelessWidget {
  const _PaymentQrTimingWarningDialog();

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return PopScope(
      canPop: false,
      child: CargoPaymentSheet(
        title: tr(context, ru: 'Условия оплаты', zh: '付款说明'),
        subtitle: tr(context, ru: 'Оплата по QR и зачисление', zh: '二维码付款与入账'),
        footer: FilledButton(
          style: design.filled(),
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(tr(context, ru: 'Я понял', zh: '我明白了')),
        ),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: design.box(color: design.inset, radius: 14),
          child: Text(
            paymentQrTimingRules(context),
            style: design.text(14, FontWeight.w600, lineHeight: 20),
          ),
        ),
      ),
    );
  }
}

String paymentQrTimingRules(BuildContext context) => tr(
  context,
  ru: 'Если вы оплатите по этому QR после уведомления о том, что менеджеры по оплатам отдыхают, платёж будет зачислен на следующий день — по курсу юаня, актуальному на следующий день. Из-за изменения курса может потребоваться доплата.\n\nЧтобы избежать недоразумений, сразу после получения QR-кода произведите оплату и приложите чек. После успешной загрузки чека платёж будет автоматически отправлен на проверку.',
  zh: '如果您在收到“支付经理已休息”的通知后才使用此二维码付款，款项将在次日按照次日有效的人民币汇率入账。因此，汇率变动可能导致需要补款。\n\n为避免误解，请在获取二维码后立即完成付款并上传付款凭证。凭证上传成功后，付款将自动提交审核。',
);

class PaymentQrTimingNotice extends StatelessWidget {
  const PaymentQrTimingNotice({super.key});
  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 12),
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      color: context.brandPrimary.withValues(alpha: .06),
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: context.brandPrimary.withValues(alpha: .14)),
    ),
    child: Material(
      color: Colors.transparent,
      child: ExpansionTile(
        tilePadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        shape: const Border(),
        collapsedShape: const Border(),
        iconColor: context.brandPrimary,
        collapsedIconColor: context.brandPrimary,
        leading: Icon(Icons.info_outline_rounded, color: context.brandInk),
        title: Text(
          tr(context, ru: 'Условия оплаты и зачисления', zh: '付款及入账说明'),
          style: TextStyle(
            fontFamily: 'Gilroy',
            fontFamilyFallback: webCjkFallback,
            fontSize: 14,
            fontWeight: FontWeight.w800,
            color: context.appInk,
          ),
        ),
        children: [
          Text(
            paymentQrTimingRules(context),
            style: TextStyle(
              fontFamily: 'Gilroy',
              fontFamilyFallback: webCjkFallback,
              fontSize: 13.5,
              height: 1.4,
              fontWeight: FontWeight.w600,
              color: context.appSecondaryInk,
            ),
          ),
        ],
      ),
    ),
  );
}

/// Prominent recipient restriction, kept directly above monetary QR codes.
class PaymentRecipientWarning extends StatelessWidget {
  const PaymentRecipientWarning({super.key});
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
    decoration: BoxDecoration(
      color: const Color(0xFFFFF1F2),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: const Color(0xFFFECACA)),
    ),
    child: Text(
      tr(context, ru: paymentPayerWarning, zh: '请勿使用个体工商户或公司账户付款'),
      textAlign: TextAlign.center,
      style: const TextStyle(
        fontFamily: 'Gilroy',
        fontFamilyFallback: webCjkFallback,
        color: Color(0xFFB91C1C),
        fontSize: 16,
        fontWeight: FontWeight.w900,
        height: 1.25,
      ),
    ),
  );
}
