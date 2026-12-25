import 'package:twoalogisticcabineuser/src/core/ui/app_colors.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_toast.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:twoalogisticcabineuser/src/core/ui/blurred_modal_bottom_sheet.dart';

import '../../../core/ui/tutorial_card.dart';
import '../../../core/utils/error_utils.dart';
import '../../../core/utils/clipboard_helper.dart';
import '../data/payments_provider.dart';
import '../domain/payment_model.dart';
import 'payment_screen.dart';
import '../../invoices/presentation/invoices_screen.dart';
import '../../../core/utils/locale_text.dart';

/// Экран оплаты USDT TRC20
class UsdtPaymentScreen extends ConsumerStatefulWidget {
  final double amount;
  final int? invoiceId;
  final String? description;

  const UsdtPaymentScreen({
    super.key,
    required this.amount,
    this.invoiceId,
    this.description,
  });

  @override
  ConsumerState<UsdtPaymentScreen> createState() => _UsdtPaymentScreenState();
}

class _UsdtPaymentScreenState extends ConsumerState<UsdtPaymentScreen> {
  bool _isLoading = true;
  String? _errorMessage;
  CreateUsdtPaymentResult? _paymentResult;
  UsdtPaymentCheckResult? _checkResult;
  Timer? _checkTimer;
  int _remainingSeconds = 0;
  Timer? _countdownTimer;

  @override
  void initState() {
    super.initState();
    _createPayment();
  }

  @override
  void dispose() {
    _checkTimer?.cancel();
    _countdownTimer?.cancel();
    super.dispose();
  }

  Future<void> _createPayment() async {
    if (widget.invoiceId != null) {
      setState(() => _isLoading = false);
      return;
    }
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final paymentService = ref.read(paymentServiceProvider);
      final result = await paymentService.createUsdtPayment(
        amount: widget.amount,
        invoiceId: widget.invoiceId,
        description: widget.description,
      );

      if (!mounted) return;
      if (result != null) {
        setState(() {
          _paymentResult = result;
          _isLoading = false;
          _remainingSeconds = result.expiresAt
              .difference(DateTime.now())
              .inSeconds;
        });
        _startCountdown();
        _startChecking();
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

  void _startCountdown() {
    _countdownTimer?.cancel();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_remainingSeconds > 0) {
        setState(() => _remainingSeconds--);
      } else {
        timer.cancel();
        _handleExpired();
      }
    });
  }

  void _startChecking() {
    _checkTimer?.cancel();
    // Check every 10 seconds
    _checkTimer = Timer.periodic(const Duration(seconds: 10), (timer) {
      _checkPaymentStatus();
    });
  }

  Future<void> _checkPaymentStatus() async {
    if (_paymentResult == null) return;

    try {
      final paymentService = ref.read(paymentServiceProvider);
      final result = await paymentService.checkUsdtPayment(
        _paymentResult!.paymentId,
      );

      if (!mounted) return;
      if (result != null) {
        setState(() => _checkResult = result);

        if (result.isSuccess) {
          _checkTimer?.cancel();
          _countdownTimer?.cancel();
          _showSuccessDialog();
        } else if (result.isExpired || result.isFailed) {
          _checkTimer?.cancel();
          _countdownTimer?.cancel();
        }
      }
    } catch (e) {
      debugPrint('Error checking payment: $e');
    }
  }

  void _handleExpired() {
    _checkTimer?.cancel();
    setState(() {
      _checkResult = UsdtPaymentCheckResult(
        paymentId: _paymentResult?.paymentId ?? 0,
        status: 'expired',
        message: tr(
          context,
          ru: 'Время платежа истекло',
          en: 'Payment expired',
          be: 'Час аплаты скончыўся',
          zh: '付款已超时',
        ),
      );
    });
  }

  void _showSuccessDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.check_circle, size: 64, color: Colors.green),
        title: Text(
          tr(
            context,
            ru: 'Оплата успешна!',
            en: 'Payment successful!',
            be: 'Аплата прайшла паспяхова!',
            zh: '付款成功！',
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              tr(
                context,
                ru: 'Получено: ${_checkResult?.usdtAmount?.toStringAsFixed(4) ?? _paymentResult?.formattedUsdtAmount ?? ''} USDT',
                en: 'Received: ${_checkResult?.usdtAmount?.toStringAsFixed(4) ?? _paymentResult?.formattedUsdtAmount ?? ''} USDT',
                be: 'Атрымана: ${_checkResult?.usdtAmount?.toStringAsFixed(4) ?? _paymentResult?.formattedUsdtAmount ?? ''} USDT',
                zh: '已收到：${_checkResult?.usdtAmount?.toStringAsFixed(4) ?? _paymentResult?.formattedUsdtAmount ?? ''} USDT',
              ),
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            if (_checkResult?.txHash != null) ...[
              const SizedBox(height: 8),
              Text(
                'TX: ${_checkResult!.txHash!.substring(0, 16)}...',
                style: TextStyle(fontSize: 12, color: Colors.grey[600]),
              ),
            ],
          ],
        ),
        actions: [
          ElevatedButton(
            onPressed: () {
              Navigator.of(context).pop(); // Close dialog
              Navigator.of(context).pop(true); // Close screen with success
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green,
              foregroundColor: Colors.white,
            ),
            child: Text(
              tr(
                context,
                ru: 'Отлично!',
                en: 'Great!',
                be: 'Выдатна!',
                zh: '好的！',
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _copyToClipboard(String text, String label) async {
    final copied = await AppClipboard.copyText(text);
    if (!mounted) return;
    AppToast.showFromSnackBar(
      context,
      SnackBar(
        content: Text(
          copied
              ? tr(
                  context,
                  ru: '$label скопирован',
                  en: '$label copied',
                  be: '$label скапіраваны',
                  zh: '$label 复制',
                )
              : tr(
                  context,
                  ru: 'Не удалось скопировать',
                  en: 'Unable to copy',
                  be: 'Немагчыма скапіяваць',
                  zh: '无法复制',
                ),
        ),
        duration: const Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
        backgroundColor: copied ? null : Colors.red.shade700,
      ),
    );
  }

  String _formatTime(int seconds) {
    final minutes = seconds ~/ 60;
    final secs = seconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    if (widget.invoiceId != null) {
      return Scaffold(
        appBar: AppBar(
          title: Text(tr(context, ru: 'Оплата счёта', zh: '账单付款')),
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  tr(
                    context,
                    ru: 'Выберите способ оплаты в карточке счёта',
                    zh: '请在账单详情中选择付款方式',
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () => Navigator.of(context).pushReplacement(
                    MaterialPageRoute<void>(
                      builder: (_) => InvoicesScreen(
                        initialInvoiceId: widget.invoiceId.toString(),
                      ),
                    ),
                  ),
                  child: Text(tr(context, ru: 'Открыть счёт', zh: '打开账单')),
                ),
              ],
            ),
          ),
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: Text(
          tr(
            context,
            ru: 'Оплата USDT',
            en: 'USDT payment',
            be: 'Аплата ў USDT',
            zh: 'USDT 付款',
          ),
        ),
        centerTitle: true,
      ),
      body: TutorialScreenWrapper(
        screenKey: 'usdt_payment',
        steps: [
          TutorialStep(
            icon: Icons.currency_bitcoin_rounded,
            title: tr(
              context,
              ru: 'Оплата USDT',
              en: 'USDT payment',
              be: 'Аплата ў USDT',
              zh: 'USDT 付款',
            ),
            description: tr(
              context,
              ru: 'Экран показывает реквизиты для оплаты через криптовалюту USDT по сети TRC20.',
              en: 'Use these details to pay in USDT on the TRC20 network.',
              be: 'Экран паказвае рэквізіты для аплаты праз крыптавалюту USDT па сетцы TRC20.',
              zh: '此处显示通过 TRC20 网络支付 USDT 所需的信息。',
            ),
          ),
          TutorialStep(
            icon: Icons.qr_code_rounded,
            title: tr(
              context,
              ru: 'QR-код кошелька',
              en: 'Wallet QR code',
              be: 'QR-код кашалька',
              zh: '钱包二维码',
            ),
            description: tr(
              context,
              ru: 'Отсканируйте QR-код в приложении криптокошелька или скопируйте адрес кнопкой рядом.',
              en: 'Scan the QR code with your crypto wallet or use the button next to the address to copy it.',
              be: 'Адсканіруйце QR-код у праграме крыптакашалька або скапіруйце адрас кнопкай побач.',
              zh: '请用加密钱包扫描二维码，或点击旁边的按钮复制地址。',
            ),
          ),
          TutorialStep(
            icon: Icons.copy_rounded,
            title: tr(
              context,
              ru: 'Скопировать сумму и адрес',
              en: 'Copy amount and address',
              be: 'Скапіраваць суму і адрас',
              zh: '复制金额和地址',
            ),
            description: tr(
              context,
              ru: 'Нажмите иконку копирования рядом с суммой или адресом кошелька, чтобы скопировать их в буфер обмена.',
              en: 'Tap the copy icon next to the amount or wallet address to copy it to the clipboard.',
              be: 'Націсніце абразок капіявання побач з сумай або адрасам кашалька, каб скапіяваць іх у буфер абмену.',
              zh: '按在钱包的数值或地址旁边的复制图标将它复制到交换缓冲中。',
            ),
          ),
          TutorialStep(
            icon: Icons.timer_rounded,
            title: tr(
              context,
              ru: 'Таймер и статус',
              en: 'Timer and status',
              be: 'Таймер і статус',
              zh: '时间和状况',
            ),
            description: tr(
              context,
              ru: 'Платёж действителен ограниченное время. Нажмите «Проверить статус», чтобы убедиться в зачислении средств.',
              en: 'Payment details expire. Tap “Check status” to confirm that funds have arrived.',
              be: 'Плацёж сапраўдны абмежаваны час. Націсніце «Праверыць статус», каб пераканацца ў залічэнні сродкаў.',
              zh: '付款信息有时限。点击“查询状态”确认款项是否到账。',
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

    if (_checkResult?.isExpired == true || _checkResult?.isFailed == true) {
      return _buildExpiredState();
    }

    if (_paymentResult != null) {
      return _buildPaymentDetails();
    }

    return const SizedBox.shrink();
  }

  Widget _buildExpiredState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.timer_off, size: 64, color: Colors.orange),
            const SizedBox(height: 16),
            Text(
              tr(
                context,
                ru: 'Время платежа истекло',
                en: 'Payment expired',
                be: 'Час аплаты скончыўся',
                zh: '付款已超时',
              ),
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              _checkResult?.message ??
                  tr(
                    context,
                    ru: 'Создайте новый платёж',
                    en: 'Create a new payment',
                    be: 'Стварыце новы плацёж',
                    zh: '请创建新付款',
                  ),
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey[600]),
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: _createPayment,
              child: Text(
                tr(
                  context,
                  ru: 'Создать новый платёж',
                  en: 'Create a new payment',
                  be: 'Стварыць новы плацёж',
                  zh: '创建新付款',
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

  Widget _buildPaymentDetails() {
    final payment = _paymentResult!;
    final isConfirming = _checkResult?.isConfirming == true;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Timer
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: _remainingSeconds < 300
                  ? Colors.red.withValues(alpha: 0.1)
                  : Colors.green.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.timer,
                  size: 20,
                  color: _remainingSeconds < 300 ? Colors.red : Colors.green,
                ),
                const SizedBox(width: 8),
                Text(
                  tr(
                    context,
                    ru: 'Осталось: ${_formatTime(_remainingSeconds)}',
                    en: 'Time left: ${_formatTime(_remainingSeconds)}',
                    be: 'Засталося: ${_formatTime(_remainingSeconds)}',
                    zh: '剩余时间：${_formatTime(_remainingSeconds)}',
                  ),
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: _remainingSeconds < 300 ? Colors.red : Colors.green,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          // QR Code
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: context.appSurface(Colors.white),
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.1),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: QrImageView(
              data: payment.walletAddress,
              version: QrVersions.auto,
              size: 200,
              backgroundColor: Colors.white,
              errorStateBuilder: (context, error) {
                return Center(
                  child: Text(
                    tr(
                      context,
                      ru: 'Ошибка генерации QR',
                      en: 'Unable to generate QR code',
                      be: 'Не ўдалося стварыць QR-код',
                      zh: '无法生成二维码',
                    ),
                  ),
                );
              },
            ),
          ),

          const SizedBox(height: 20),

          // Status indicator
          if (isConfirming)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.blue.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  SizedBox(width: 12),
                  Text(
                    tr(
                      context,
                      ru: 'Транзакция найдена, подтверждение...',
                      en: 'Transaction found. Waiting for confirmation...',
                      be: 'Транзакцыя знойдзена. Чакаем пацвярджэння...',
                      zh: '已找到交易，正在等待确认…',
                    ),
                    style: TextStyle(color: Colors.blue),
                  ),
                ],
              ),
            ),

          const SizedBox(height: 20),

          // Amount to send
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.orange.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.orange.withValues(alpha: 0.3)),
            ),
            child: Column(
              children: [
                Text(
                  tr(
                    context,
                    ru: 'Отправьте ровно:',
                    en: 'Send exactly:',
                    be: 'Адпраўце дакладна:',
                    zh: '请按以下金额转账：',
                  ),
                  style: TextStyle(fontSize: 14, color: Colors.grey),
                ),
                const SizedBox(height: 4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      payment.formattedUsdtAmount,
                      style: const TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                        color: Colors.orange,
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      icon: const Icon(Icons.copy, size: 20),
                      onPressed: () => _copyToClipboard(
                        payment.usdtAmount.toStringAsFixed(4),
                        tr(
                          context,
                          ru: 'Сумма',
                          en: 'Amount',
                          be: 'Сума',
                          zh: '金额',
                        ),
                      ),
                      tooltip: tr(
                        context,
                        ru: 'Копировать сумму',
                        en: 'Copy amount',
                        be: 'Скапіяваць суму',
                        zh: '复制金额',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '≈ ${payment.rubAmount.toStringAsFixed(2)} ₽',
                  style: TextStyle(fontSize: 14, color: Colors.grey[600]),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // Wallet address
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.grey.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.wallet, size: 20, color: Colors.grey),
                    const SizedBox(width: 8),
                    Text(
                      tr(
                        context,
                        ru: 'Адрес кошелька (TRC20)',
                        en: 'Wallet address (TRC20)',
                        be: 'Адрас кашалька (TRC20)',
                        zh: '钱包地址（TRC20）',
                      ),
                      style: TextStyle(fontSize: 14, color: Colors.grey),
                    ),
                    const Spacer(),
                    IconButton(
                      icon: const Icon(Icons.copy, size: 20),
                      onPressed: () => _copyToClipboard(
                        payment.walletAddress,
                        tr(
                          context,
                          ru: 'Адрес',
                          en: 'Address',
                          be: 'Адрас',
                          zh: '地址',
                        ),
                      ),
                      tooltip: tr(
                        context,
                        ru: 'Копировать адрес',
                        en: 'Copy address',
                        be: 'Скапіяваць адрас',
                        zh: '复制地址',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                SelectableText(
                  payment.walletAddress,
                  style: const TextStyle(
                    fontSize: 14,
                    fontFamily: 'monospace',
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // Exchange rate info
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.blue.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                const Icon(Icons.info_outline, size: 18, color: Colors.blue),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    tr(
                      context,
                      ru: 'Курс: 1 USDT = ${payment.effectiveRate.toStringAsFixed(2)} ₽ (ЦБ + ${payment.markupPercent.toStringAsFixed(0)}%)',
                      en: 'Rate: 1 USDT = ${payment.effectiveRate.toStringAsFixed(2)} ₽ (central bank rate + ${payment.markupPercent.toStringAsFixed(0)}%)',
                      be: 'Курс: 1 USDT = ${payment.effectiveRate.toStringAsFixed(2)} ₽ (ЦБ + ${payment.markupPercent.toStringAsFixed(0)}%)',
                      zh: '汇率：1 USDT = ${payment.effectiveRate.toStringAsFixed(2)} ₽（央行汇率 + ${payment.markupPercent.toStringAsFixed(0)}%）',
                    ),
                    style: const TextStyle(fontSize: 13, color: Colors.blue),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          // Warning
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.amber.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.amber.withValues(alpha: 0.3)),
            ),
            child: Column(
              children: [
                const Icon(Icons.warning_amber, color: Colors.amber, size: 32),
                const SizedBox(height: 8),
                Text(
                  tr(
                    context,
                    ru: 'Важно!',
                    en: 'Important!',
                    be: 'Важна!',
                    zh: '重要提示！',
                  ),
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
                const SizedBox(height: 8),
                Text(
                  tr(
                    context,
                    ru:
                        '• Отправляйте только USDT по сети TRC20\n'
                        '• Сумма должна быть точной: ${payment.formattedUsdtAmount}\n'
                        '• Платёж будет зачислен автоматически',
                    en: '• Send only USDT on the TRC20 network\n• Send the exact amount: ${payment.formattedUsdtAmount}\n• The payment will be credited automatically',
                    be: '• Адпраўляйце толькі USDT у сетцы TRC20\n• Дакладная сума: ${payment.formattedUsdtAmount}\n• Плацёж залічыцца аўтаматычна',
                    zh: '• 仅通过 TRC20 网络发送 USDT\n• 请准确转入以下金额：${payment.formattedUsdtAmount}\n• 付款将自动入账',
                  ),
                  style: TextStyle(fontSize: 14, color: Colors.grey[700]),
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          // Check status button
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _checkPaymentStatus,
              icon: const Icon(Icons.refresh),
              label: Text(
                tr(
                  context,
                  ru: 'Проверить статус',
                  en: 'Check status',
                  be: 'Праверыць статус',
                  zh: '查询状态',
                ),
              ),
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
            ),
          ),

          const SizedBox(height: 12),

          // Cancel button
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

          const SizedBox(height: 20),
        ],
      ),
    );
  }
}

/// Диалог выбора способа оплаты
Future<PaymentProvider?> showPaymentMethodDialog(
  BuildContext context, {
  required double amount,
}) {
  return showBlurredModalBottomSheet<PaymentProvider>(
    context: context,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (context) => Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            tr(
              context,
              ru: 'Выберите способ оплаты',
              en: 'Choose a payment method',
              be: 'Выберыце спосаб аплаты',
              zh: '选择付款方式',
            ),
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Text(
            tr(
              context,
              ru: 'Сумма: ${amount.toStringAsFixed(2)} ₽',
              en: 'Amount: ${amount.toStringAsFixed(2)} ₽',
              be: 'Сума: ${amount.toStringAsFixed(2)} ₽',
              zh: '金额：${amount.toStringAsFixed(2)} ₽',
            ),
            style: TextStyle(fontSize: 16, color: Colors.grey[600]),
          ),
          const SizedBox(height: 20),

          // Card/SBP option
          ListTile(
            leading: Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: Colors.blue.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.credit_card, color: Colors.blue),
            ),
            title: Text(
              tr(
                context,
                ru: 'Карта / СБП',
                en: 'Card / SBP',
                be: 'Картка / СБП',
                zh: '银行卡 / SBP',
              ),
            ),
            subtitle: Text(
              tr(
                context,
                ru: 'Банковская карта или Система быстрых платежей',
                en: 'Bank card or Faster Payments System',
                be: 'Банкаўская картка або сістэма хуткіх плацяжоў',
                zh: '银行卡或快速支付系统',
              ),
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).pop(PaymentProvider.pally),
          ),

          const Divider(),

          // USDT option
          ListTile(
            leading: Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: Colors.green.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.currency_bitcoin, color: Colors.green),
            ),
            title: const Text('USDT TRC20'),
            subtitle: Text(
              tr(
                context,
                ru: 'Криптовалюта (курс ЦБ + 12%)',
                en: 'Cryptocurrency (central bank rate + 12%)',
                be: 'Крыптавалюта (курс ЦБ + 12%)',
                zh: '加密货币（央行汇率 + 12%）',
              ),
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).pop(PaymentProvider.usdtTrc20),
          ),

          const SizedBox(height: 20),
        ],
      ),
    ),
  );
}

/// Утилита для навигации к экрану оплаты с выбором метода
Future<void> navigateToPaymentWithChoice(
  BuildContext context, {
  required double amount,
  int? invoiceId,
  String? description,
}) async {
  if (invoiceId != null) {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => InvoicesScreen(initialInvoiceId: invoiceId.toString()),
      ),
    );
    return;
  }
  final method = await showPaymentMethodDialog(context, amount: amount);

  if (method == null || !context.mounted) return;

  if (method == PaymentProvider.usdtTrc20) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => UsdtPaymentScreen(
          amount: amount,
          invoiceId: invoiceId,
          description: description,
        ),
      ),
    );
  } else {
    // Import and use the regular payment screen
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => _PallyPaymentScreen(
          amount: amount,
          invoiceId: invoiceId,
          description: description,
        ),
      ),
    );
  }
}

/// Wrapper for Pally payment (using the existing PaymentScreen)
class _PallyPaymentScreen extends StatelessWidget {
  final double amount;
  final int? invoiceId;
  final String? description;

  const _PallyPaymentScreen({
    required this.amount,
    this.invoiceId,
    this.description,
  });

  @override
  Widget build(BuildContext context) {
    // Redirect to existing payment screen
    return PaymentScreen(
      amount: amount,
      invoiceId: invoiceId,
      description: description,
    );
  }
}
