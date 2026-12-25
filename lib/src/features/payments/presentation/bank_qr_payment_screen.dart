import '../utils/payment_qr_image.dart';
import '../../../core/services/analytics_service.dart';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:intl/intl.dart' show NumberFormat;

import '../../../core/ui/app_colors.dart';
import '../../../core/ui/blurred_modal_bottom_sheet.dart';
import '../../invoices/data/invoices_provider.dart';
import '../../invoices/domain/invoice_item.dart';
import '../../post/presentation/post_design.dart';
import '../../post/presentation/post_widgets.dart';
import '../../../core/media/authenticated_media.dart';
import '../../../core/network/api_config.dart';
import '../../../core/network/api_client.dart';
import '../../../core/ui/app_toast.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/ui/app_skeleton.dart';
import 'cargo_payment_sheet.dart';
import '../../../core/utils/gallery_image_save_helper.dart';
import '../../../core/utils/locale_text.dart';
import '../data/bank_qr_payment.dart';
import '../data/invoice_payment_options.dart';
import 'invoice_payment_method_sheet.dart';
import '../data/payment_operator_status.dart';
import 'payment_operator_sleeping_notice.dart';
import 'payment_qr_timing_warning.dart';
import 'payment_qr_artwork.dart';
import 'payment_receipt_picker.dart';

part 'bank_qr_post.dart';
part 'bank_qr_widgets.dart';

enum _InvoiceCheck { ready, checking, failed, changed, settled }

/// Cargo sends a selected receipt immediately. POST waits for confirmation.
class BankQrPaymentSheet extends ConsumerStatefulWidget {
  final String invoiceId;
  final String invoiceNumber;
  final InvoicePaymentSelection? selection;
  final VoidCallback? onChangeMethod;
  final bool postDelivery;

  const BankQrPaymentSheet({
    super.key,
    required this.invoiceId,
    required this.invoiceNumber,
    this.selection,
    this.onChangeMethod,
    this.postDelivery = false,
  });

  @override
  ConsumerState<BankQrPaymentSheet> createState() => _BankQrPaymentSheetState();
}

class _BankQrPaymentSheetState extends ConsumerState<BankQrPaymentSheet> {
  bool get _receiptOnly => widget.selection?.receiptOnly == true;
  bool _loading = true;
  String? _error;
  BankQrPaymentResult? _result;

  Uint8List? _fileBytes;
  String? _fileName;
  String? _fileMime;

  bool _uploading = false;
  bool _choosingFile = false;
  bool _pendingCargoReceipt = false;
  bool _postReceiptOnly = false;
  _PostReceiptStep _receiptStep = _PostReceiptStep.ready;
  bool _downloadingQr = false;
  bool _timingWarningShown = false;
  _InvoiceCheck _check = _InvoiceCheck.ready;
  int? _originalRemaining;
  bool _started = false;
  bool get _settled => _check == _InvoiceCheck.settled;
  bool get _verified => _check == _InvoiceCheck.ready;

  _InvoiceCheck _checkInvoice(AsyncValue<InvoiceItem?> value) {
    if (value.isLoading) return _InvoiceCheck.checking;
    final invoice = value.asData?.value;
    if (invoice == null || invoice.id != widget.invoiceId) {
      return _InvoiceCheck.failed;
    }
    final summary = invoice.paymentSummary;
    final status = invoice.status.toLowerCase();
    if (status == 'paid' || summary?.isFullyCovered == true) {
      return _InvoiceCheck.settled;
    }
    if (summary?.isUnknown == true) return _InvoiceCheck.failed;
    if (!_receiptOnly) {
      // A partial credit can leave the invoice payable but invalidate this QR.
      final remaining = summary?.remainingRub.kopecks;
      final selection = widget.selection;
      final outdatedQr =
          summary?.isPartial == true &&
          selection?.method == 'bank_qr' &&
          selection?.sumKopecks != null &&
          selection?.sumKopecks != remaining;
      _originalRemaining ??= remaining;
      if (outdatedQr ||
          _originalRemaining != remaining ||
          status == 'payment_review') {
        return _InvoiceCheck.changed;
      }
    }
    return _InvoiceCheck.ready;
  }

  @override
  void initState() {
    super.initState();
    // Share the open invoice's live read. Never reopen an old QR after a
    // confirmed settlement, even if a subsequent refresh fails.
    final details = invoiceByIdProvider(widget.invoiceId);
    if (ref.read(details.exists)) {
      ref.listenManual(details, (_, next) {
        if (_settled || _check == _InvoiceCheck.changed) return;
        final check = _checkInvoice(next);
        if (_check != check) setState(() => _check = check);
        if (_verified && !_started) _startOnce();
        if (_verified && _pendingCargoReceipt) {
          Future<void>.microtask(() async {
            if (mounted && _pendingCargoReceipt) await _confirmPaid();
          });
        }
      }, fireImmediately: true);
    } else {
      _startOnce();
    }
  }

  void _startOnce() {
    _started = true;
    AnalyticsService.trackFunnel(
      WorkflowAction.paymentQrStart,
      WorkflowStage.viewed,
    );
    Future<void>.microtask(_start);
  }

  Future<void> _start() async {
    if (!mounted) return;
    final current = ref.read(paymentOperatorStatusProvider).asData?.value;
    final operatorStatus =
        current ??
        await ref.read(paymentOperatorStatusProvider.future) ??
        PaymentOperatorStatus.workingFallback;
    if (!mounted) return;
    if (!_verified) {
      // The app may have returned from the bank while checking the operator.
      // Resume only on a fresh invoice, before starting any payment request.
      _started = false;
      return;
    }
    if (operatorStatus.sleeping && widget.selection?.paymentId == null) {
      setState(() {
        _loading = false;
        _error = null;
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final selection = widget.selection;
      final existing = selection?.paymentId != null;
      final res = existing
          ? BankQrPaymentResult(
              paymentId: selection!.paymentId!,
              invoiceId: int.parse(widget.invoiceId),
              invoiceNumber: widget.invoiceNumber,
              amountRub: selection.method == 'bank_qr' ? selection.amount : 0,
              sumKopecks: selection.sumKopecks ?? 0,
              purpose: selection.purpose ?? '',
              qrPayload: selection.qrPayload ?? '',
              status: 'pending',
            )
          : await ref
                .read(bankQrPaymentServiceProvider)
                .startBankQrPayment(widget.invoiceId);
      if (!mounted || _settled) return;
      if (res == null) {
        setState(() {
          _loading = false;
          _error = tr(context, ru: 'Не удалось начать оплату', zh: '无法开始支付');
        });
        return;
      }
      setState(() {
        _result = res;
        _loading = false;
      });
      if (!_receiptOnly &&
          !_timingWarningShown &&
          !isForeignInvoiceQr(widget.selection?.method)) {
        _timingWarningShown = true;
        await showPaymentQrTimingWarning(
          context,
          builder: widget.postDelivery ? _postPaymentRules : null,
          paymentAttemptKey: 'invoice:${widget.invoiceId}:${res.paymentId}',
        );
      }
    } on DioException catch (e) {
      if (!mounted) return;
      final reason = e.response?.data is Map
          ? (e.response?.data['reason']?.toString())
          : null;
      setState(() {
        _loading = false;
        _error = reason != null
            ? tr(context, ru: 'QR-оплата недоступна', zh: 'QR 支付不可用')
            : tr(context, ru: 'Ошибка сети. Повторите.', zh: '网络错误，请重试');
      });
    }
  }

  String get _qrFileName {
    final safeNumber = widget.invoiceNumber
        .replaceAll(RegExp(r'[^A-Za-z0-9а-яА-ЯёЁ_-]+'), '_')
        .replaceAll(RegExp(r'_+'), '_')
        .replaceAll(RegExp(r'^_|_$'), '');
    return '2a_invoice_${safeNumber.isEmpty ? widget.invoiceId : safeNumber}_qr.png';
  }

  Future<void> _downloadQr() async {
    final res = _result;
    if (!_verified ||
        res == null ||
        _downloadingQr ||
        _receiptOnly ||
        _postReceiptOnly ||
        _postBlocked) {
      return;
    }
    setState(() => _downloadingQr = true);
    try {
      final foreignQr = widget.selection?.qrImageUrl;
      if (foreignQr != null) {
        final bytes = await loadMediaBytes(
          ref.read(apiClientProvider),
          ApiConfig.getMediaUrl(foreignQr),
        );
        if (!mounted || !_verified) return;
        final exportBytes = widget.selection?.method == 'bank_qr'
            ? await createPaymentQrImage(
                warning: tr(
                  context,
                  ru: paymentPayerWarning,
                  zh: '请勿使用个体工商户或公司账户付款',
                ),
                imageBytes: bytes,
              )
            : bytes;
        if (!mounted || !_verified) return;
        final result = await saveImageToGallery(
          bytes: exportBytes,
          fileName: _qrFileName,
        );
        if (!mounted) return;
        AppToast.show(
          context,
          result.success
              ? tr(context, ru: 'QR-код сохранён', zh: '二维码已保存')
              : tr(context, ru: 'Не удалось сохранить QR', zh: '无法保存二维码'),
          isError: !result.success,
        );
        return;
      }
      final bytes = await createPaymentQrImage(
        warning: tr(context, ru: paymentPayerWarning, zh: '请勿使用个体工商户或公司账户付款'),
        payload: res.qrPayload,
      );
      if (!mounted || !_verified) return;
      final saveResult = await saveImageToGallery(
        bytes: bytes,
        fileName: _qrFileName,
      );
      if (!mounted) return;
      final successMessage = switch (saveResult.destination) {
        SavedImageDestination.gallery => tr(
          context,
          ru: 'QR-код сохранён в галерею',
          zh: '二维码已保存到相册',
        ),
        SavedImageDestination.download => tr(
          context,
          ru: 'QR-код скачан',
          zh: '二维码已下载',
        ),
      };
      AppToast.show(
        context,
        saveResult.success
            ? successMessage
            : tr(context, ru: 'Не удалось сохранить QR', zh: '无法保存二维码'),
        isError: !saveResult.success,
      );
    } catch (_) {
      if (mounted) {
        AppToast.show(
          context,
          tr(context, ru: 'Не удалось сохранить QR', zh: '无法保存二维码'),
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _downloadingQr = false);
    }
  }

  Future<void> _pickReceipt() async {
    if (!_verified || _uploading) return;
    setState(() {
      _uploading = true;
      _choosingFile = true;
    });
    try {
      final receipt = await pickPaymentReceipt(
        context,
        chooseSource: widget.postDelivery ? _postReceiptSource : null,
      );
      if (!mounted || _settled) return;
      setState(() {
        _uploading = false;
        _choosingFile = false;
      });
      if (receipt == null) return;
      setState(() {
        _receiptStep = _PostReceiptStep.ready;
        _fileBytes = receipt.bytes;
        _fileName = receipt.fileName;
        _fileMime = receipt.mimeType;
      });
      if (!widget.postDelivery) {
        // Returning from the native picker can refresh the invoice before
        // the file arrives. Wait for that read before the first upload.
        _pendingCargoReceipt = true;
        await _confirmPaid();
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _uploading = false;
        _choosingFile = false;
      });
      AppToast.show(
        context,
        tr(context, ru: 'Не удалось выбрать чек', zh: '无法选择付款凭证'),
        isError: true,
      );
    }
  }

  void _removeReceipt() => setState(() {
    _pendingCargoReceipt = false;
    _receiptStep = _PostReceiptStep.ready;
    _fileBytes = null;
    _fileName = null;
    _fileMime = null;
  });

  Future<void> _verifyReceipt() async {
    if (_settled || _uploading || !widget.postDelivery || _fileBytes == null) {
      return;
    }
    setState(() => _uploading = true);
    try {
      final options = await ref
          .read(invoicePaymentOptionsServiceProvider)
          .fetch(widget.invoiceId);
      if (!mounted || _settled) return;
      if (!options.canChange &&
          const {
            'payment_in_review',
            'payment_review',
          }.contains(options.lockedReason)) {
        AppToast.show(
          context,
          tr(context, ru: 'Счёт уже на проверке', zh: '账单已在审核中'),
        );
        Navigator.of(context).pop(true);
        return;
      }
      final active = options.resumablePayment();
      final same =
          active != null &&
          active.paymentId == _result?.paymentId &&
          active.method == (widget.selection?.method ?? 'bank_qr');
      setState(() {
        _postReceiptOnly = active?.receiptOnly == true;
        _receiptStep = same ? _PostReceiptStep.retry : _PostReceiptStep.changed;
      });
    } catch (_) {
      if (mounted) setState(() => _receiptStep = _PostReceiptStep.unknown);
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _confirmPaid() async {
    final res = _result;
    final bytes = _fileBytes;
    if (!_verified || res == null || bytes == null || _uploading) return;
    if (widget.postDelivery &&
        (_postBlocked || _receiptStep == _PostReceiptStep.invalid)) {
      return;
    }
    // A later status refresh must never replay a submitted receipt.
    _pendingCargoReceipt = false;
    setState(() => _uploading = true);
    try {
      final upload = await ref
          .read(bankQrPaymentServiceProvider)
          .uploadBankQrReceipt(
            paymentId: res.paymentId,
            bytes: bytes,
            fileName: _fileName ?? 'receipt',
            mimeType: _fileMime ?? 'application/octet-stream',
          );
      if (!mounted || _settled) return;
      setState(() => _uploading = false);
      if (upload == null ||
          upload.invoiceStatus != 'payment_review' ||
          upload.paymentId != res.paymentId) {
        if (widget.postDelivery) {
          await _verifyReceipt();
          return;
        }
        AppToast.show(
          context,
          tr(context, ru: 'Не удалось отправить чек', zh: '无法发送凭证'),
          isError: true,
        );
        return;
      }
      AppToast.show(
        context,
        tr(context, ru: 'Чек отправлен на проверку', zh: '凭证已提交审核'),
      );
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted || _settled) return;
      setState(() => _uploading = false);
      if (widget.postDelivery) {
        final status = error is DioException
            ? error.response?.statusCode
            : null;
        if (const {400, 413, 415, 422}.contains(status)) {
          setState(() => _receiptStep = _PostReceiptStep.invalid);
        } else {
          await _verifyReceipt();
        }
        return;
      }
      AppToast.show(
        context,
        error is DioException && error.response?.statusCode == 409
            ? tr(
                context,
                ru: 'Платёж изменился. Обновите данные и проверьте статус чека.',
                zh: '付款状态已变更，请刷新并查看凭证状态。',
              )
            : tr(
                context,
                ru: 'Ошибка отправки чека. Повторите отправку.',
                zh: '发送凭证出错，请重试。',
              ),
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_verified) return _buildInvoiceCheck();
    final design = CargoDesign(context);
    final method = widget.selection?.method ?? 'bank_qr';
    final operatorsSleeping = paymentOperatorStatusOrWorking(
      ref.watch(paymentOperatorStatusProvider),
    ).sleeping;
    if (widget.postDelivery) return _buildPostPayment(operatorsSleeping);
    return CargoPaymentSheet(
      title: method == 'bank_qr'
          ? tr(context, ru: 'Оплата в рублях', zh: '卢布支付')
          : invoicePaymentMethodLabel(context, method),
      summary: Container(
        decoration: design.box(color: design.inset, radius: 15),
        constraints: const BoxConstraints(minHeight: 47),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
        child: Row(
          spacing: 7,
          children: [
            CargoIcon('invoiceReceipt', width: 17, color: design.secondary),
            Expanded(
              child: Text(
                tr(
                  context,
                  ru: 'Счёт ${widget.invoiceNumber}',
                  en: 'Invoice ${widget.invoiceNumber}',
                  be: 'Рахунак ${widget.invoiceNumber}',
                  zh: '账单 ${widget.invoiceNumber}',
                ),
                style: design.text(15, FontWeight.w800, lineHeight: 20),
              ),
            ),
          ],
        ),
      ),
      footer: operatorsSleeping && _result == null
          ? _BankQrSecondaryButton(
              label: tr(context, ru: 'Закрыть', zh: '关闭'),
              icon: Icons.close_rounded,
              onTap: () => Navigator.of(context).pop(false),
            )
          : _buildFooter(),
      child: operatorsSleeping && _result == null
          ? const PaymentOperatorSleepingNotice()
          : _loading
          ? const _BankQrLoadingCard()
          : _error != null
          ? _buildError()
          : _buildContent(),
    );
  }

  Widget _buildInvoiceCheck() {
    final retry = _check == _InvoiceCheck.failed;
    final title = switch (_check) {
      _InvoiceCheck.settled => tr(
        context,
        ru: 'Оплата больше не требуется',
        zh: '无需再次付款',
      ),
      _InvoiceCheck.changed => tr(
        context,
        ru: 'Данные оплаты изменились',
        zh: '付款信息已变更',
      ),
      _InvoiceCheck.failed => tr(
        context,
        ru: 'Не удалось проверить оплату',
        zh: '无法确认付款状态',
      ),
      _ => tr(context, ru: 'Проверяем оплату…', zh: '正在确认付款状态…'),
    };
    final invoice = tr(
      context,
      ru: 'Счёт ${widget.invoiceNumber}',
      en: 'Invoice ${widget.invoiceNumber}',
      be: 'Рахунак ${widget.invoiceNumber}',
      zh: '账单 ${widget.invoiceNumber}',
    );
    final action = retry
        ? tr(context, ru: 'Повторить', zh: '重试')
        : tr(context, ru: 'К счёту', zh: '返回账单');
    void back() => Navigator.of(context).maybePop(false);
    void onPressed() {
      if (retry) {
        ref.invalidate(invoiceByIdProvider(widget.invoiceId));
      } else {
        back();
      }
    }

    if (widget.postDelivery) {
      final busy = _uploading && !_settled;
      return PopScope(
        canPop: !busy,
        child: PostPage(
          tab: PostTab.shipments,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              PostSectionTitle(
                title,
                subtitle: invoice,
                onBack: busy ? null : back,
              ),
              const SizedBox(height: 17),
              PostFormButton(action, onPressed: busy ? null : onPressed),
            ],
          ),
        ),
      );
    }
    return CargoPaymentSheet(
      title: title,
      subtitle: invoice,
      footer: _BankQrPrimaryButton(
        label: action,
        icon: retry ? Icons.refresh : Icons.arrow_back,
        onTap: onPressed,
      ),
      child: const SizedBox.shrink(),
    );
  }

  Widget _buildError() {
    final design = CargoDesign(context);
    return _BankQrSectionCard(
      icon: Icons.error_outline_rounded,
      title: tr(context, ru: 'Оплата недоступна', zh: '支付不可用'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            _error!,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: design.secondary,
              fontFamily: 'Gilroy',
              fontSize: 14,
              height: 1.25,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 14),
          _BankQrPrimaryButton(
            label: tr(context, ru: 'Повторить', zh: '重试'),
            icon: Icons.refresh_rounded,
            onTap: _start,
          ),
        ],
      ),
    );
  }

  String get _paymentAmount {
    final res = _result!;
    final selection = widget.selection;
    final wholeYuan =
        selection != null &&
        isCnyQrMethod(selection.method) &&
        selection.amount.isFinite &&
        selection.amount == selection.amount.roundToDouble();
    final foreignDecimals = selection?.method == 'usdt_trc20'
        ? 6
        : wholeYuan
        ? 0
        : 2;
    return isForeignInvoiceQr(selection?.method)
        ? '${selection!.amount.toStringAsFixed(foreignDecimals)} ${selection.currency}'
        : _formatRubKopecks(res.sumKopecks);
  }

  Future<void> _copyWallet(String address) async {
    try {
      await Clipboard.setData(ClipboardData(text: address));
      if (!mounted) return;
      AppToast.show(context, tr(context, ru: 'Адрес скопирован', zh: '地址已复制'));
    } catch (_) {
      if (!mounted) return;
      AppToast.show(
        context,
        tr(
          context,
          ru: 'Выделите адрес и скопируйте вручную.',
          zh: '请选择地址并手动复制。',
        ),
        isError: true,
      );
    }
  }

  Widget _buildContent() {
    final design = CargoDesign(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!_receiptOnly) const PaymentQrTimingNotice(),
        if (_receiptOnly)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              tr(
                context,
                ru: 'Новые переводы этим способом сейчас недоступны. Если вы уже оплатили ранее созданную оплату, приложите чек для проверки.',
                zh: '此方式暂不接受新的转账。如果您已支付先前创建的付款，请附上凭证以供审核。',
              ),
            ),
          ),
        if (paymentOperatorStatusOrWorking(
          ref.watch(paymentOperatorStatusProvider),
        ).sleeping)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              tr(
                context,
                ru: 'Операторы отдыхают. Если вы уже оплатили, отправьте чек сейчас. Его проверят после возобновления работы.',
                zh: '付款人员正在休息。如果您已经付款，请立即提交凭证。恢复工作后将进行审核。',
              ),
            ),
          ),
        _BankQrSectionCard(
          icon: Icons.payments_rounded,
          title: _receiptOnly
              ? tr(context, ru: 'Сумма ранее созданной оплаты', zh: '先前付款金额')
              : tr(context, ru: 'Сумма к оплате', zh: '应付金额'),
          child: Text(
            _paymentAmount,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: design.ink,
              fontFamily: 'Gilroy',
              fontSize: 24,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (!_receiptOnly)
          _BankQrSectionCard(
            icon: Icons.qr_code_2_rounded,
            title: tr(context, ru: 'QR для оплаты', zh: '付款二维码'),
            child: Column(
              children: [
                if (widget.selection == null ||
                    widget.selection!.method == 'bank_qr')
                  const PaymentRecipientWarning(),
                Center(
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(
                        color: Colors.black.withValues(alpha: 0.04),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.06),
                          blurRadius: 24,
                          spreadRadius: -16,
                          offset: const Offset(0, 14),
                        ),
                      ],
                    ),
                    child: _qrImage(),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  switch (widget.selection?.method) {
                    'alipay' => tr(
                      context,
                      ru: 'Отсканируйте QR в Alipay',
                      zh: '请使用支付宝扫描二维码',
                    ),
                    'wechat' => tr(
                      context,
                      ru: 'Отсканируйте QR в WeChat',
                      zh: '请使用微信扫描二维码',
                    ),
                    'usdt_trc20' => tr(
                      context,
                      ru: 'Отправляйте только USDT по сети TRC20',
                      zh: '仅通过 TRC20 网络发送 USDT',
                    ),
                    _ => tr(
                      context,
                      ru: 'Отсканируйте QR в приложении банка',
                      zh: '在银行应用中扫描二维码',
                    ),
                  },
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: design.secondary,
                    fontFamily: 'Gilroy',
                    fontSize: 12.5,
                    height: 1.2,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 12),
                _BankQrSecondaryButton(
                  label: _downloadingQr
                      ? tr(context, ru: 'Готовим файл…', zh: '正在准备文件…')
                      : tr(context, ru: 'Сохранить QR-код', zh: '保存二维码'),
                  icon: Icons.save_alt_rounded,
                  onTap: _downloadingQr ? null : _downloadQr,
                ),
              ],
            ),
          ),
        if (!_receiptOnly && widget.selection?.walletAddress != null) ...[
          const SizedBox(height: 12),
          _BankQrSectionCard(
            icon: Icons.account_balance_wallet_outlined,
            title:
                '${tr(context, ru: 'Адрес кошелька', zh: '钱包地址')} · ${widget.selection!.network ?? 'TRC20'}',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SelectableText(widget.selection!.walletAddress!),
                TextButton.icon(
                  onPressed: () =>
                      _copyWallet(widget.selection!.walletAddress!),
                  icon: const Icon(Icons.copy_rounded),
                  label: Text(tr(context, ru: 'Копировать адрес', zh: '复制地址')),
                ),
              ],
            ),
          ),
        ],
        if (widget.onChangeMethod != null) ...[
          const SizedBox(height: 12),
          _BankQrSecondaryButton(
            label: tr(context, ru: 'Изменить способ оплаты', zh: '更改付款方式'),
            icon: Icons.swap_horiz_rounded,
            onTap: _uploading ? null : widget.onChangeMethod,
          ),
        ],
        const SizedBox(height: 12),
        _BankQrSectionCard(
          icon: Icons.upload_file_rounded,
          title: tr(context, ru: 'Чек об оплате', zh: '付款凭证'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                tr(
                  context,
                  ru: _receiptOnly
                      ? 'Приложите чек ранее выполненного перевода. После успешной отправки счёт уйдёт сотруднику на проверку.'
                      : 'Оплатите выбранным способом и приложите чек. После успешной отправки счёт уйдёт сотруднику на проверку.',
                  zh: _receiptOnly
                      ? '请附上先前转账的凭证，发送成功后账单将提交给工作人员审核。'
                      : '付款后附上凭证，发送成功后账单将提交给工作人员审核。',
                ),
                style: TextStyle(
                  color: design.secondary,
                  fontFamily: 'Gilroy',
                  fontSize: 13,
                  height: 1.28,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              if (_fileBytes != null)
                _BankQrSecondaryButton(
                  label: tr(context, ru: 'Заменить чек', zh: '更换凭证'),
                  icon: Icons.attach_file_rounded,
                  onTap: _uploading ? null : _pickReceipt,
                ),
              if (_fileBytes != null) ...[
                const SizedBox(height: 10),
                _receiptPreview(),
              ],
            ],
          ),
        ),
      ],
    );
  }

  String _formatRubKopecks(int kopecks) {
    final safe = kopecks < 0 ? 0 : kopecks;
    return '${safe ~/ 100}.${(safe % 100).toString().padLeft(2, '0')} ₽';
  }

  Widget _buildFooter() {
    if (_loading) {
      return _BankQrPrimaryButton(
        label: tr(context, ru: 'Подготовка QR…', zh: '正在生成二维码…'),
        icon: Icons.hourglass_empty_rounded,
        onTap: null,
      );
    }
    if (_error != null) {
      return _BankQrSecondaryButton(
        label: tr(context, ru: 'Закрыть', zh: '关闭'),
        icon: Icons.close_rounded,
        onTap: () => Navigator.of(context).pop(false),
      );
    }
    return _BankQrPrimaryButton(
      label: _fileBytes == null
          ? tr(context, ru: 'Приложить чек', zh: '附加付款凭证')
          : tr(context, ru: 'Повторить отправку', zh: '重新发送'),
      icon: Icons.check_circle_outline_rounded,
      isLoading: _uploading,
      onTap: _uploading
          ? null
          : (_fileBytes == null ? _pickReceipt : _confirmPaid),
    );
  }

  Widget _receiptPreview() {
    final design = CargoDesign(context);
    final bytes = _fileBytes!;
    final isPdf = _fileMime == 'application/pdf';
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: Colors.black.withValues(alpha: 0.06)),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: isPdf
                  ? Colors.redAccent.withValues(alpha: 0.10)
                  : context.brandPrimary.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(14),
            ),
            clipBehavior: Clip.antiAlias,
            child: isPdf
                ? const Icon(
                    Icons.picture_as_pdf_rounded,
                    size: 28,
                    color: Colors.redAccent,
                  )
                : Image.memory(bytes, fit: BoxFit.cover),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              _fileName ?? '',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: design.ink,
                fontFamily: 'Gilroy',
                fontSize: 13,
                height: 1.15,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          IconButton(
            onPressed: _uploading ? null : _removeReceipt,
            icon: const Icon(Icons.close_rounded),
            color: design.secondary,
          ),
        ],
      ),
    );
  }
}
