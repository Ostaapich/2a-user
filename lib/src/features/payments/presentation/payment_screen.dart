import 'package:twoalogisticcabineuser/src/core/utils/locale_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/ui/agent_palette.dart';
import '../../../core/ui/app_colors.dart';
import '../../../core/ui/tutorial_card.dart';
import '../../../core/utils/error_utils.dart';
import '../data/payments_provider.dart';
import '../domain/payment_model.dart';

/// Экран оплаты
class PaymentScreen extends ConsumerStatefulWidget {
  final double amount;
  final int? invoiceId;
  final String? description;

  const PaymentScreen({
    super.key,
    required this.amount,
    this.invoiceId,
    this.description,
  });

  @override
  ConsumerState<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends ConsumerState<PaymentScreen> {
  bool _isLoading = false;
  String? _errorMessage;
  CreatePaymentResult? _paymentResult;

  @override
  void initState() {
    super.initState();
    _createPayment();
  }

  Future<void> _createPayment() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final paymentService = ref.read(paymentServiceProvider);
      final result = await paymentService.createPayment(
        amount: widget.amount,
        invoiceId: widget.invoiceId,
        description: widget.description,
      );

      if (!mounted) return;
      if (result != null) {
        setState(() {
          _paymentResult = result;
          _isLoading = false;
        });
        // Автоматически открываем страницу оплаты
        await _openPaymentPage();
      } else {
        setState(() {
          _errorMessage = tr(
            context,
            ru: 'Не удалось создать платёж',
            en: 'Could not create the payment',
            be: 'Не ўдалося стварыць плацёж',
            zh: '无法创建付款',
          );
          _isLoading = false;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = ErrorUtils.getErrorInfo(e).getMessage(context);
        _isLoading = false;
      });
    }
  }

  Future<void> _openPaymentPage() async {
    if (_paymentResult == null) return;

    final url = Uri.parse(_paymentResult!.paymentUrl);

    if (await canLaunchUrl(url)) {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    } else {
      if (!mounted) return;
      setState(() {
        _errorMessage = tr(
          context,
          ru: 'Не удалось открыть страницу оплаты',
          en: 'Could not open the payment page',
          be: 'Не ўдалося адкрыць старонку аплаты',
          zh: '无法打开付款页面',
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          tr(context, ru: 'Оплата', en: 'Payment', be: 'Аплата', zh: '付款'),
        ),
        centerTitle: true,
      ),
      body: TutorialScreenWrapper(
        screenKey: 'payment',
        steps: [
          TutorialStep(
            icon: Icons.payment_rounded,
            title: tr(
              context,
              ru: 'Оплата счёта',
              en: 'Invoice payment',
              be: 'Аплата рахунку',
              zh: '账单付款',
            ),
            description: tr(
              context,
              ru: 'Экран формирует платёж на указанную сумму и автоматически открывает страницу оплаты в браузере.',
              en: 'The app creates a payment for the amount shown and opens the payment page in your browser.',
              be: 'Экран фармуе плацёж на паказаную суму і аўтаматычна адкрывае старонку аплаты ў браўзэры.',
              zh: '应用将按指定金额创建付款，并自动在浏览器中打开付款页面。',
            ),
          ),
          TutorialStep(
            icon: Icons.open_in_new_rounded,
            title: tr(
              context,
              ru: 'Перейти к оплате',
              en: 'Continue to payment',
              be: 'Перайсці да аплаты',
              zh: '前往付款',
            ),
            description: tr(
              context,
              ru: 'Нажмите кнопку «Перейти к оплате», чтобы открыть форму оплаты картой или через СБП.',
              en: 'Tap “Continue to payment” to pay by card or via SBP.',
              be: 'Націсніце кнопку «Перайсці да аплаты», каб адкрыць форму аплаты картай або праз СБП.',
              zh: '点击“前往付款”，选择银行卡或 SBP 付款。',
            ),
          ),
        ],
        child: _buildBody(),
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 16),
            Text(
              tr(
                context,
                ru: 'Создание платежа...',
                en: 'Preparing payment...',
                be: 'Стварэнне плацяжу...',
                zh: '正在创建付款…',
              ),
            ),
          ],
        ),
      );
    }

    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, size: 64, color: Colors.red),
              const SizedBox(height: 16),
              Text(
                _errorMessage!,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 16),
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: _createPayment,
                child: Text(
                  tr(
                    context,
                    ru: 'Попробовать снова',
                    en: 'Try again',
                    be: 'Паспрабаваць яшчэ раз',
                    zh: '重试',
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(
                  tr(
                    context,
                    ru: 'Отмена',
                    en: 'Cancel',
                    be: 'Скасаваць',
                    zh: '取消',
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (_paymentResult != null) {
      final palette = AgentPalette.of(context);
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.payment,
                size: 64,
                color: palette == null ? Colors.orange : context.brandInk,
              ),
              const SizedBox(height: 24),
              Text(
                tr(
                  context,
                  ru: 'Сумма: ${widget.amount.toStringAsFixed(2)} ₽',
                  en: 'Amount: ${widget.amount.toStringAsFixed(2)} ₽',
                  be: 'Сума: ${widget.amount.toStringAsFixed(2)} ₽',
                  zh: '金额：${widget.amount.toStringAsFixed(2)} ₽',
                ),
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                tr(
                  context,
                  ru: 'Заказ: ${_paymentResult!.orderId}',
                  en: 'Order: ${_paymentResult!.orderId}',
                  be: 'Заказ: ${_paymentResult!.orderId}',
                  zh: '订单：${_paymentResult!.orderId}',
                ),
                style: TextStyle(
                  fontSize: 14,
                  color: context.appForeground(Colors.grey.shade600),
                ),
              ),
              const SizedBox(height: 32),
              Text(
                tr(
                  context,
                  ru: 'Нажмите кнопку ниже, чтобы перейти\nна страницу оплаты',
                  en: 'Use the button below to open\nthe payment page',
                  be: 'Націсніце кнопку ніжэй, каб перайсці\nна старонку аплаты',
                  zh: '点击下方按钮前往付款页面',
                ),
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 16),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _openPaymentPage,
                  icon: const Icon(Icons.open_in_new),
                  label: Text(
                    tr(
                      context,
                      ru: 'Перейти к оплате',
                      en: 'Continue to payment',
                      be: 'Перайсці да аплаты',
                      zh: '前往付款',
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    backgroundColor: palette?.primary ?? Colors.orange,
                    foregroundColor: context.onBrandPrimary,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(
                  tr(
                    context,
                    ru: 'Отмена',
                    en: 'Cancel',
                    be: 'Скасаваць',
                    zh: '取消',
                  ),
                ),
              ),
              const SizedBox(height: 32),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: context.appInset(Colors.grey.shade100),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  children: [
                    Icon(Icons.info_outline, color: Colors.grey),
                    SizedBox(height: 8),
                    Text(
                      tr(
                        context,
                        ru: 'После оплаты вы будете автоматически возвращены в приложение',
                        en: 'You will return to the app automatically after payment',
                        be: 'Пасля аплаты вы аўтаматычна вернецеся ў праграму',
                        zh: '付款后将自动返回应用',
                      ),
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 14, color: Colors.grey),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    return const SizedBox.shrink();
  }
}

/// Диалог подтверждения оплаты
Future<bool?> showPaymentConfirmationDialog(
  BuildContext context, {
  required double amount,
  String? description,
}) {
  return showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(
        tr(
          context,
          ru: 'Подтверждение оплаты',
          en: 'Confirm payment',
          be: 'Пацвярджэнне аплаты',
          zh: '确认付款',
        ),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (description != null) ...[
            Text(description),
            const SizedBox(height: 16),
          ],
          Text(
            tr(
              context,
              ru: 'Сумма: ${amount.toStringAsFixed(2)} ₽',
              en: 'Amount: ${amount.toStringAsFixed(2)} ₽',
              be: 'Сума: ${amount.toStringAsFixed(2)} ₽',
              zh: '金额：${amount.toStringAsFixed(2)} ₽',
            ),
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Text(
            tr(
              context,
              ru: 'Вы будете перенаправлены на страницу оплаты',
              en: 'You will be redirected to the payment page',
              be: 'Вас перанакіруюць на старонку аплаты',
              zh: '即将跳转到付款页面',
            ),
            style: TextStyle(color: Colors.grey),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(
            tr(context, ru: 'Отмена', en: 'Cancel', be: 'Скасаваць', zh: '取消'),
          ),
        ),
        ElevatedButton(
          onPressed: () => Navigator.of(context).pop(true),
          style: ElevatedButton.styleFrom(
            backgroundColor: AgentPalette.of(context)?.primary ?? Colors.orange,
            foregroundColor: context.onBrandPrimary,
          ),
          child: Text(
            tr(context, ru: 'Оплатить', en: 'Pay', be: 'Аплаціць', zh: '付款'),
          ),
        ),
      ],
    ),
  );
}

/// Утилита для навигации к экрану оплаты
Future<void> navigateToPayment(
  BuildContext context, {
  required double amount,
  int? invoiceId,
  String? description,
  bool showConfirmation = true,
}) async {
  if (showConfirmation) {
    final confirmed = await showPaymentConfirmationDialog(
      context,
      amount: amount,
      description: description,
    );

    if (confirmed != true) return;
  }

  if (context.mounted) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => PaymentScreen(
          amount: amount,
          invoiceId: invoiceId,
          description: description,
        ),
      ),
    );
  }
}
