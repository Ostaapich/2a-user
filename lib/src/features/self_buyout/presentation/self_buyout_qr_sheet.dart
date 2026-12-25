import '../../payments/utils/payment_qr_image.dart';
import '../../../core/services/analytics_service.dart';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../core/ui/app_skeleton.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/ui/app_toast.dart';
import '../../../core/utils/gallery_image_save_helper.dart';
import '../../../core/utils/locale_text.dart';
import '../../payments/data/payment_operator_status.dart';
import '../../payments/presentation/payment_qr_timing_warning.dart';
import '../../payments/presentation/payment_receipt_picker.dart';
import '../data/self_buyout_models.dart';
import '../data/self_buyout_service.dart';
import 'self_buyout_ui.dart';

/// Модалка оплаты заявки самовыкупа в рублях: стартует QR, принимает чек.
class SelfBuyoutQrSheet extends ConsumerStatefulWidget {
  final int requestId;
  final String requestNumber;
  final bool hasExistingPayment;

  const SelfBuyoutQrSheet({
    super.key,
    required this.requestId,
    required this.requestNumber,
    this.hasExistingPayment = false,
  });

  @override
  ConsumerState<SelfBuyoutQrSheet> createState() => _SelfBuyoutQrSheetState();
}

class _SelfBuyoutQrSheetState extends ConsumerState<SelfBuyoutQrSheet> {
  bool _loading = true;
  String? _error;
  bool _accessBlocked = false;
  SelfBuyoutPaymentInfo? _result;

  Uint8List? _fileBytes;
  String? _fileName;
  String? _fileMime;
  bool _uploading = false;
  bool _downloadingQr = false;
  bool _sleepingWithoutPayment = false;
  String? _receiptError;
  bool _receiptNeedsCheck = false;
  bool _timingExpanded = false;

  @override
  void initState() {
    super.initState();
    AnalyticsService.trackFunnel(
      WorkflowAction.paymentQrStart,
      WorkflowStage.viewed,
    );
    Future<void>.microtask(_start);
  }

  Future<void> _start() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
      _accessBlocked = false;
      _sleepingWithoutPayment = false;
    });
    try {
      final current = ref.read(paymentOperatorStatusProvider).asData?.value;
      final operatorStatus =
          current ??
          await ref.read(paymentOperatorStatusProvider.future) ??
          PaymentOperatorStatus.workingFallback;
      if (!mounted) return;
      if (operatorStatus.sleeping && !widget.hasExistingPayment) {
        setState(() {
          _loading = false;
          _sleepingWithoutPayment = true;
        });
        return;
      }
      final service = ref.read(selfBuyoutServiceProvider);
      final res = operatorStatus.sleeping
          ? (await service.getDetail(widget.requestId)).payment
          : await service.startBankQr(widget.requestId);
      if (!mounted) return;
      if (res == null) {
        setState(() {
          _loading = false;
          _sleepingWithoutPayment = operatorStatus.sleeping;
          if (!_sleepingWithoutPayment) {
            _error = tr(
              context,
              ru: 'Не удалось начать оплату. Попробуйте ещё раз.',
              zh: '无法开始支付，请重试。',
            );
          }
        });
        return;
      }
      setState(() {
        _result = res;
        _loading = false;
      });
      if (res.qrPayload.trim().isNotEmpty) {
        await showPaymentQrTimingWarning(
          context,
          paymentAttemptKey: 'self-buyout:${widget.requestId}:${res.paymentId}',
          builder: _timingDialog,
        );
      }
    } catch (error) {
      if (!mounted) return;
      final data = error is DioException ? error.response?.data : null;
      final accessMessage = data is Map
          ? selfBuyoutExchangeAccessMessage(context, data['reason']?.toString())
          : null;
      if (accessMessage != null) {
        ref.invalidate(selfBuyoutAvailabilityProvider);
      }
      setState(() {
        _loading = false;
        _accessBlocked = accessMessage != null;
        _error =
            accessMessage ??
            tr(
              context,
              ru: 'Не удалось начать оплату. Попробуйте ещё раз.',
              zh: '支付不可用，请重试',
            );
      });
    }
  }

  String get _qrFileName {
    final safeNumber = widget.requestNumber
        .replaceAll(RegExp(r'[^A-Za-z0-9а-яА-ЯёЁ_-]+'), '_')
        .replaceAll(RegExp(r'_+'), '_')
        .replaceAll(RegExp(r'^_|_$'), '');
    return '2a_self_buyout_${safeNumber.isEmpty ? widget.requestId : safeNumber}_qr.png';
  }

  Future<void> _downloadQr() async {
    final res = _result;
    if (res == null || _downloadingQr) return;
    setState(() => _downloadingQr = true);
    try {
      final bytes = await createPaymentQrImage(
        warning: tr(context, ru: paymentPayerWarning, zh: '请勿使用个体工商户或公司账户付款'),
        payload: res.qrPayload,
      );
      if (!mounted) return;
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
      AppToast.showCargo(
        context,
        saveResult.success
            ? successMessage
            : tr(context, ru: 'Не удалось сохранить QR', zh: '无法保存二维码'),
        isError: !saveResult.success,
      );
    } catch (_) {
      if (mounted) {
        AppToast.showCargo(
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
    if (_uploading) return;
    setState(() => _uploading = true);
    try {
      final receipt = await pickPaymentReceipt(
        context,
        chooseSource: _receiptSource,
      );
      if (!mounted) return;
      setState(() => _uploading = false);
      if (receipt == null) return;
      setState(() {
        _fileBytes = receipt.bytes;
        _fileName = receipt.fileName;
        _fileMime = receipt.mimeType;
        _receiptError = null;
      });
      await _confirmPaid();
    } catch (_) {
      if (!mounted) return;
      setState(() => _uploading = false);
      AppToast.showCargo(
        context,
        tr(context, ru: 'Не удалось выбрать чек', zh: '无法选择付款凭证'),
        isError: true,
      );
    }
  }

  Future<void> _confirmPaid() async {
    final res = _result;
    final bytes = _fileBytes;
    if (res == null || bytes == null || _uploading) return;
    if (_receiptNeedsCheck) {
      await _checkReceipt(res.paymentId);
      return;
    }
    setState(() {
      _uploading = true;
      _receiptError = null;
    });
    try {
      final ok = await ref
          .read(selfBuyoutServiceProvider)
          .uploadReceipt(
            paymentId: res.paymentId,
            bytes: bytes,
            fileName: _fileName ?? 'receipt',
            mimeType: _fileMime ?? 'application/octet-stream',
          );
      if (!mounted) return;
      if (ok) {
        _receiptSent();
      } else {
        await _checkReceipt(res.paymentId);
      }
    } catch (error) {
      if (!mounted) return;
      if (error is DioException &&
          (error.response == null ||
              error.response?.statusCode == 409 ||
              (error.response?.statusCode ?? 0) >= 500)) {
        await _checkReceipt(res.paymentId);
      } else {
        _showReceiptFailure();
      }
    }
  }

  Future<void> _checkReceipt(int paymentId) async {
    setState(() => _uploading = true);
    try {
      final detail = await ref
          .read(selfBuyoutServiceProvider)
          .getDetail(widget.requestId);
      if (!mounted) return;
      final payment = detail.payment;
      if (payment?.paymentId != paymentId) {
        Navigator.of(context).pop(true);
      } else if (detail.request.status == 'payment_review' ||
          payment?.receiptStatus == 'approved' ||
          payment?.receiptStatus == 'pending_review') {
        _receiptSent();
      } else if (detail.request.status == 'awaiting_payment') {
        _showReceiptFailure();
      } else {
        Navigator.of(context).pop(true);
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _uploading = false;
        _receiptNeedsCheck = true;
        _receiptError = tr(
          context,
          ru: 'Не удалось проверить статус чека. Файл остался выбранным.',
          zh: '无法查看凭证状态，已保留所选文件。',
        );
      });
    }
  }

  void _showReceiptFailure() {
    setState(() {
      _uploading = false;
      _receiptNeedsCheck = false;
      _receiptError = tr(
        context,
        ru: 'Не удалось отправить чек. Повторите отправку или замените файл.',
        zh: '发送凭证失败，请重试或替换文件。',
      );
    });
  }

  void _receiptSent() {
    AppToast.showCargo(
      context,
      tr(context, ru: 'Чек отправлен на проверку', zh: '凭证已提交审核'),
    );
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final operators = paymentOperatorStatusOrWorking(
      ref.watch(paymentOperatorStatusProvider),
    );
    final result = _result;
    final qr = result == null || result.qrPayload.trim().isEmpty
        ? null
        : QrValidator.validate(
            data: result.qrPayload,
            version: QrVersions.auto,
          ).qrCode;
    final ready = !_loading && _error == null && result != null;
    final noQrWhileSleeping = _sleepingWithoutPayment || operators.sleeping;
    final close = SelfBuyoutSecondaryButton(
      label: tr(context, ru: 'Закрыть', zh: '关闭'),
      onTap: () => Navigator.of(context).pop(),
    );
    return SelfBuyoutSheet(
      title: tr(context, ru: 'Оплата в рублях', zh: '卢布支付'),
      subtitle: tr(
        context,
        ru: 'Заявка ${widget.requestNumber}',
        en: 'Request ${widget.requestNumber}',
        be: 'Заяўка ${widget.requestNumber}',
        zh: '申请 ${widget.requestNumber}',
      ),
      busy: _uploading,
      body: _loading
          ? AppSkeleton(
              kind: SkeletonKind.payment,
              label: tr(
                context,
                ru: 'Загружаем реквизиты для оплаты',
                zh: '正在加载付款信息',
              ),
            )
          : ready
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 12,
              children: [
                if (operators.sleeping) _operatorsNotice(hasQr: true),
                _timingPanel(),
                _qrPanel(result, qr, showQrError: !operators.sleeping),
                _receiptPanel(),
              ],
            )
          : noQrWhileSleeping
          ? _operatorsNotice(hasQr: false)
          : SelfBuyoutNotice(
              title: tr(context, ru: 'Оплата недоступна', zh: '暂时无法支付'),
              description:
                  _error ?? tr(context, ru: 'Попробуйте ещё раз.', zh: '请重试。'),
              asset: 'Warn',
              tone: SelfBuyoutTone.danger,
            ),
      footer: _loading
          ? SelfBuyoutPrimaryButton(
              label: tr(context, ru: 'Подготовка QR…', zh: '正在准备二维码…'),
              onTap: null,
            )
          : ready
          ? SelfBuyoutPrimaryButton(
              label: _uploading
                  ? tr(context, ru: 'Отправляем чек…', zh: '正在发送凭证…')
                  : _receiptNeedsCheck
                  ? tr(context, ru: 'Проверить статус чека', zh: '查看凭证状态')
                  : _fileBytes != null
                  ? tr(context, ru: 'Повторить отправку', zh: '重新发送')
                  : tr(context, ru: 'Приложить чек', zh: '上传凭证'),
              asset: _fileBytes == null ? 'Upload' : null,
              isLoading: _uploading,
              onTap: _uploading
                  ? null
                  : _fileBytes == null
                  ? _pickReceipt
                  : _confirmPaid,
            )
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 8,
              children: [
                if (!noQrWhileSleeping && !_accessBlocked)
                  SelfBuyoutPrimaryButton(
                    label: tr(context, ru: 'Повторить', zh: '重试'),
                    onTap: _start,
                  ),
                close,
              ],
            ),
    );
  }

  Widget _operatorsNotice({required bool hasQr}) => SelfBuyoutNotice(
    title: tr(context, ru: 'Операторы оплаты отдыхают', zh: '支付人员休息中'),
    description: hasQr
        ? tr(
            context,
            ru: 'Если уже оплатили, приложите чек. Его проверят после возобновления работы.',
            zh: '如果您已付款，请上传凭证。恢复工作后将进行核验。',
          )
        : tr(
            context,
            ru: 'Новый QR можно получить после возобновления работы.',
            zh: '恢复工作后可获取新二维码。',
          ),
    asset: 'Warn',
    tone: SelfBuyoutTone.warning,
  );

  Widget _timingDialog(BuildContext context) => PopScope(
    canPop: false,
    child: SelfBuyoutSheet(
      title: tr(context, ru: 'Условия оплаты', zh: '付款说明'),
      subtitle: tr(context, ru: 'Оплата по QR и зачисление', zh: '二维码付款与入账'),
      body: SelfBuyoutPanel(child: _timingRules(context)),
      footer: SelfBuyoutPrimaryButton(
        label: tr(context, ru: 'Я понял', zh: '我明白了'),
        onTap: () => Navigator.of(context).pop(true),
      ),
    ),
  );

  Widget _timingRules(BuildContext context) {
    final design = CargoDesign(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        for (final (index, (title, description)) in [
          (
            tr(context, ru: 'Зачисление вне рабочего времени', zh: '非工作时间入账'),
            tr(
              context,
              ru: 'Если оплатить после уведомления об окончании работы операторов, платёж зачислят на следующий день по курсу юаня на этот день. При изменении курса может потребоваться доплата.',
              zh: '支付人员下班后付款，款项将在次日按次日汇率入账。汇率变化时可能需要补款。',
            ),
          ),
          (
            tr(context, ru: 'Когда приложить чек', zh: '何时上传凭证'),
            tr(
              context,
              ru: 'Оплатите после получения QR и сразу приложите чек. После загрузки платёж автоматически уйдёт на проверку.',
              zh: '获取二维码后付款并立即上传凭证。上传后付款将自动提交审核。',
            ),
          ),
        ].indexed) ...[
          if (index != 0) Divider(height: 1, color: design.border),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 5,
            children: [
              Text(
                title,
                style: design.text(14, FontWeight.w800, lineHeight: 18),
              ),
              Text(
                description,
                style: design.text(
                  13,
                  FontWeight.w600,
                  lineHeight: 18,
                  color: design.secondary,
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _timingPanel() {
    final design = CargoDesign(context);
    return SelfBuyoutPanel(
      padding: EdgeInsets.zero,
      child: ListTileTheme(
        data: ListTileTheme.of(
          context,
        ).copyWith(horizontalTitleGap: 8, minLeadingWidth: 19),
        child: ExpansionTile(
          shape: const Border(),
          collapsedShape: const Border(),
          minTileHeight: 66,
          tilePadding: const EdgeInsets.symmetric(horizontal: 12),
          childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          leading: const SelfBuyoutIcon('Info', size: 19),
          trailing: AnimatedRotation(
            turns: _timingExpanded ? .5 : 0,
            duration: const Duration(milliseconds: 180),
            child: const SelfBuyoutIcon('Down', size: 17),
          ),
          onExpansionChanged: (expanded) =>
              setState(() => _timingExpanded = expanded),
          title: Text(
            tr(context, ru: 'Условия оплаты и зачисления', zh: '付款及入账说明'),
            style: design.text(15, FontWeight.w800, lineHeight: 19),
          ),
          children: [_timingRules(context)],
        ),
      ),
    );
  }

  Widget _qrPanel(
    SelfBuyoutPaymentInfo result,
    QrCode? qr, {
    required bool showQrError,
  }) {
    final design = CargoDesign(context);
    return SelfBuyoutPanel(
      padding: EdgeInsets.zero,
      hasEdgeCutouts: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              spacing: 8,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tr(context, ru: 'QR для оплаты', zh: '付款二维码'),
                        style: design.text(16, FontWeight.w800, lineHeight: 20),
                      ),
                      Text(
                        tr(context, ru: 'Банковский платёж', zh: '银行付款'),
                        style: design.text(
                          12,
                          FontWeight.w600,
                          color: design.secondary,
                          lineHeight: 16,
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: Text(
                    '${formatSelfBuyoutMoney(context, result.amountRub)} ₽',
                    textAlign: TextAlign.end,
                    style: design.text(24, FontWeight.w900, lineHeight: 30),
                  ),
                ),
              ],
            ),
          ),
          CargoPerforation(
            background: design.surface,
            height: 12,
            lineInset: 16,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 9,
              children: [
                SelfBuyoutNotice(
                  title: tr(
                    context,
                    ru: 'Не оплачивайте с ИП или ООО',
                    zh: '请勿使用个体工商户或公司账户付款',
                  ),
                  asset: 'Warn',
                  tone: SelfBuyoutTone.danger,
                ),
                if (qr == null && showQrError)
                  SelfBuyoutNotice(
                    title: tr(context, ru: 'Ошибка QR', zh: '二维码错误'),
                    description: tr(
                      context,
                      ru: 'Код не отобразился.',
                      zh: '二维码未显示。',
                    ),
                    tone: SelfBuyoutTone.danger,
                  )
                else if (qr != null)
                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 225),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: QrImageView.withQr(
                          qr: qr,
                          backgroundColor: Colors.white,
                          padding: const EdgeInsets.all(12),
                          semanticsLabel: tr(
                            context,
                            ru: 'Банковский QR для оплаты заявки',
                            zh: '申请付款二维码',
                          ),
                        ),
                      ),
                    ),
                  ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 3,
                  children: [
                    Text(
                      tr(context, ru: 'Назначение платежа', zh: '付款用途'),
                      style: design.text(
                        12,
                        FontWeight.w600,
                        color: design.secondary,
                        lineHeight: 16,
                      ),
                    ),
                    SelectableText(
                      result.purpose,
                      style: design.text(13, FontWeight.w800, lineHeight: 18),
                    ),
                  ],
                ),
                if (qr != null)
                  SelfBuyoutSecondaryButton(
                    label: tr(context, ru: 'Сохранить QR-код', zh: '保存二维码'),
                    asset: 'Download',
                    onTap: _downloadingQr ? null : _downloadQr,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _receiptPanel() {
    final design = CargoDesign(context);
    final bytes = _fileBytes;
    final name = _fileName;
    return SelfBuyoutPanel(
      title: tr(context, ru: 'Чек об оплате', zh: '付款凭证'),
      asset: 'Receipt',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          if (bytes == null || name == null)
            Text(
              tr(
                context,
                ru: 'После оплаты приложите чек. Он автоматически отправится на проверку.',
                zh: '付款后请上传凭证，凭证将自动提交审核。',
              ),
              style: design.text(
                13,
                FontWeight.w600,
                color: design.secondary,
                lineHeight: 18,
              ),
            )
          else ...[
            SelfBuyoutNotice(
              title: name,
              description:
                  '${paymentReceiptExtension(name)?.toUpperCase() ?? ''} · ${(bytes.length / 1024).ceil()} ${tr(context, ru: 'КБ', zh: 'KB')}',
              asset: 'File',
            ),
            if (_receiptError case final error?)
              SelfBuyoutNotice(
                title: error,
                tone: SelfBuyoutTone.danger,
                asset: 'Warn',
              ),
            if (!_uploading && !_receiptNeedsCheck)
              SelfBuyoutSecondaryButton(
                label: tr(context, ru: 'Заменить чек', zh: '更换凭证'),
                asset: 'Upload',
                onTap: _pickReceipt,
              ),
          ],
        ],
      ),
    );
  }

  Future<PaymentReceiptSource?> _receiptSource(BuildContext context) =>
      showSelfBuyoutSheet<PaymentReceiptSource>(
        context,
        (sheet) => SelfBuyoutSheet(
          title: tr(sheet, ru: 'Приложить чек', zh: '上传凭证'),
          body: SelfBuyoutPanel(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                SelfBuyoutSourceRow(
                  asset: 'Photo',
                  title: tr(sheet, ru: 'Галерея', zh: '相册'),
                  description: tr(
                    sheet,
                    ru: 'Фото или скриншот оплаты',
                    zh: '付款照片或截图',
                  ),
                  onTap: () =>
                      Navigator.of(sheet).pop(PaymentReceiptSource.gallery),
                ),
                Divider(
                  height: 1,
                  indent: 12,
                  endIndent: 12,
                  color: CargoDesign(sheet).border,
                ),
                SelfBuyoutSourceRow(
                  asset: 'Folder',
                  title: tr(sheet, ru: 'Файлы', zh: '文件'),
                  description: tr(
                    sheet,
                    ru: 'Изображение или PDF · до 15 МБ',
                    zh: '图片或 PDF · 最大 15 MB',
                  ),
                  onTap: () =>
                      Navigator.of(sheet).pop(PaymentReceiptSource.files),
                ),
              ],
            ),
          ),
        ),
      );
}
