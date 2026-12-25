import '../../photos/presentation/photo_viewer_screen.dart';
import 'package:twoalogisticcabineuser/src/features/training/presentation/training_target.dart';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/ui/app_skeleton.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/ui/app_toast.dart';
import '../../../core/utils/file_download_helper.dart';
import '../../../core/utils/locale_text.dart';
import '../data/self_buyout_models.dart';
import '../data/self_buyout_service.dart';
import 'self_buyout_ui.dart';

enum SelfBuyoutDetailAction { continuePayment, correctRequisites, cancel }

class SelfBuyoutDetailSheet extends ConsumerStatefulWidget {
  final SelfBuyoutRequest request;

  const SelfBuyoutDetailSheet({super.key, required this.request});

  @override
  ConsumerState<SelfBuyoutDetailSheet> createState() =>
      _SelfBuyoutDetailSheetState();
}

class _SelfBuyoutDetailSheetState extends ConsumerState<SelfBuyoutDetailSheet> {
  final Map<int, Future<Uint8List>> _proofBytes = {};

  SelfBuyoutDetail? _detail;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final detail = await ref
          .read(selfBuyoutServiceProvider)
          .getDetail(widget.request.id);
      if (!mounted) return;
      setState(() {
        _detail = detail;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = tr(
          context,
          ru: 'Не удалось загрузить информацию по заявке',
          zh: '无法加载申请信息',
        );
      });
    }
  }

  Future<Uint8List> _bytes(SelfBuyoutTransferProof proof) {
    return _proofBytes.putIfAbsent(
      proof.id,
      () => ref
          .read(selfBuyoutServiceProvider)
          .getTransferProofBytes(proof.fileUrl),
    );
  }

  Future<void> _openProof(SelfBuyoutTransferProof proof) async {
    try {
      final bytes = await _bytes(proof);
      if (!mounted) return;
      await PhotoViewerScreen.openImage(
        context,
        bytes: bytes,
        title: proof.fileName,
        onDownload: () => _downloadProof(proof),
      );
    } catch (_) {
      if (!mounted) return;
      AppToast.showCargo(
        context,
        tr(context, ru: 'Не удалось открыть подтверждение', zh: '无法打开转账凭证'),
        isError: true,
      );
    }
  }

  Future<void> _downloadProof(SelfBuyoutTransferProof proof) async {
    try {
      final bytes = await _bytes(proof);
      final saved = await downloadFile(bytes: bytes, fileName: proof.fileName);
      if (!mounted) return;
      AppToast.showCargo(
        context,
        saved
            ? tr(context, ru: 'Файл сохранён', zh: '文件已保存')
            : tr(context, ru: 'Не удалось сохранить файл', zh: '无法保存文件'),
        isError: !saved,
      );
    } catch (_) {
      if (!mounted) return;
      AppToast.showCargo(
        context,
        tr(context, ru: 'Не удалось скачать файл', zh: '无法下载文件'),
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final detail = _detail;
    final request = detail?.request ?? widget.request;
    final canContinue =
        detail != null &&
        !_loading &&
        _error == null &&
        (request.status == 'new' || request.status == 'awaiting_payment');
    final canCorrect =
        !_loading &&
        _error == null &&
        detail?.cancellation?.canCorrectRequisites == true;
    final close = SelfBuyoutSecondaryButton(
      label: tr(context, ru: 'Закрыть', zh: '关闭'),
      onTap: () => Navigator.of(context).pop(),
    );
    return SelfBuyoutSheet(
      title: tr(
        context,
        ru: 'Заявка ${request.requestNumber}',
        en: 'Request ${request.requestNumber}',
        be: 'Заяўка ${request.requestNumber}',
        zh: '申请 ${request.requestNumber}',
      ),
      subtitle: tr(context, ru: 'Самовыкуп', zh: '自助代购'),
      trainingDismiss: true,
      body: _loading
          ? AppSkeleton(
              kind: SkeletonKind.detail,
              label: tr(context, ru: 'Загружаем заявку', zh: '正在加载申请'),
            )
          : _error != null || detail == null
          ? SelfBuyoutNotice(
              title: tr(
                context,
                ru: 'Не удалось загрузить заявку',
                zh: '无法加载申请',
              ),
              description: tr(context, ru: 'Попробуйте ещё раз.', zh: '请重试。'),
              asset: 'Warn',
              tone: SelfBuyoutTone.danger,
            )
          : _content(detail, canContinue),
      footer: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          if (_error != null)
            SelfBuyoutPrimaryButton(
              label: tr(context, ru: 'Повторить', zh: '重试'),
              onTap: _load,
            ),
          if (canCorrect)
            SelfBuyoutPrimaryButton(
              label: tr(context, ru: 'Исправить реквизиты', zh: '修改收款信息'),
              asset: 'Upload',
              onTap: () => Navigator.of(
                context,
              ).pop(SelfBuyoutDetailAction.correctRequisites),
            )
          else if (canContinue) ...[
            SelfBuyoutPrimaryButton(
              label: tr(context, ru: 'Продолжить оплату', zh: '继续付款'),
              asset: 'Qr',
              onTap: () => Navigator.of(
                context,
              ).pop(SelfBuyoutDetailAction.continuePayment),
            ),
            if (request.status == 'awaiting_payment')
              SelfBuyoutSecondaryButton(
                label: tr(context, ru: 'Отменить заявку', zh: '取消申请'),
                onTap: () =>
                    Navigator.of(context).pop(SelfBuyoutDetailAction.cancel),
              ),
          ] else
            close,
        ],
      ),
    );
  }

  Widget _content(SelfBuyoutDetail detail, bool payable) {
    final design = CargoDesign(context);
    final request = detail.request;
    final payment = detail.payment;
    final cancellation = detail.cancellation;
    final receiptRejected = payable && payment?.receiptStatus == 'rejected';
    final displayStatus = cancellation?.canCorrectRequisites == true
        ? 'requisites_rejected'
        : receiptRejected
        ? 'receipt_rejected'
        : request.status;
    final tone = displayStatus == 'payment_review'
        ? SelfBuyoutTone.info
        : selfBuyoutStatusTone(displayStatus);
    final statusInk = tone.ink(design);
    final cancellationReason = cancellation?.reason.trim();
    final receiptReason = payment?.receiptRejectReason?.trim();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        SelfBuyoutPanel(
          padding: EdgeInsets.zero,
          hasEdgeCutouts: true,
          spacing: 0,
          child: Column(
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 54),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  child: Row(
                    spacing: 10,
                    children: [
                      Expanded(
                        child: TrainingTarget(
                          id: 'selfbuyout.request.status',
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            spacing: 2,
                            children: [
                              Text(
                                selfBuyoutStatusLabel(context, displayStatus),
                                style: design.text(
                                  16,
                                  FontWeight.w800,
                                  color: statusInk,
                                  lineHeight: 20,
                                ),
                              ),
                              Text(
                                payable
                                    ? tr(context, ru: 'К оплате', zh: '应付金额')
                                    : tr(
                                        context,
                                        ru: 'Сумма заявки',
                                        zh: '申请金额',
                                      ),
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
                      ),
                      Expanded(
                        child: Text(
                          '${formatSelfBuyoutMoney(context, request.paymentRubAmount)} ₽',
                          textAlign: TextAlign.end,
                          style: design.text(
                            24,
                            FontWeight.w900,
                            lineHeight: 30,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              CargoPerforation(
                background: design.surface,
                height: 12,
                lineInset: 16,
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(13, 0, 13, 9),
                child: SelfBuyoutRows([
                  (
                    tr(context, ru: 'Юани', zh: '人民币'),
                    '${formatSelfBuyoutMoney(context, request.requestedCnyAmount)} ¥',
                  ),
                  (
                    tr(context, ru: 'Курс', zh: '汇率'),
                    '1 ¥ = ${formatSelfBuyoutMoney(context, request.clientCnyRubRate)} ₽',
                  ),
                  (
                    tr(context, ru: 'Создана', zh: '创建日期'),
                    selfBuyoutDate(context, request.createdAt),
                  ),
                  if (request.yuanDeliveryDeadlineAt case final deadline?)
                    (
                      tr(context, ru: 'Доставка на склад до', zh: '最晚入库日期'),
                      selfBuyoutDate(context, deadline),
                    ),
                ]),
              ),
            ],
          ),
        ),
        if (payment != null)
          SelfBuyoutPanel(
            title: tr(context, ru: 'Оплата', zh: '付款'),
            asset: 'Receipt',
            spacing: 6,
            child: SelfBuyoutRows([
              (
                tr(context, ru: 'Статус оплаты', zh: '付款状态'),
                request.status == 'payment_review' &&
                        payment.receiptStatus != 'rejected'
                    ? tr(context, ru: 'На проверке', zh: '待审核')
                    : _paymentStatusLabel(payment.status),
              ),
              if (payment.receiptStatus case final receipt?)
                (
                  tr(context, ru: 'Чек клиента', zh: '客户凭证'),
                  _receiptStatusLabel(receipt),
                ),
            ]),
          ),
        if (receiptRejected)
          SelfBuyoutNotice(
            title: tr(context, ru: 'Чек отклонён', zh: '凭证已拒绝'),
            description: receiptReason != null && receiptReason.isNotEmpty
                ? receiptReason
                : tr(
                    context,
                    ru: 'Приложите читаемый чек по этому платежу.',
                    zh: '请上传此笔付款的清晰凭证。',
                  ),
            asset: 'Warn',
            tone: SelfBuyoutTone.danger,
          ),
        if (cancellation != null)
          SelfBuyoutPanel(
            title: tr(context, ru: 'Причина отмены', zh: '取消原因'),
            asset: 'Info',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 8,
              children: [
                if (cancellationReason != null && cancellationReason.isNotEmpty)
                  Text(
                    cancellationReason,
                    style: design.text(13, FontWeight.w600, lineHeight: 18),
                  ),
                if (cancellation.canCorrectRequisites)
                  Text(
                    tr(
                      context,
                      ru: 'Загрузите новые реквизиты. Повторно оплачивать заявку не требуется.',
                      zh: '请上传新的收款信息，无需再次付款。',
                    ),
                    style: design.text(13, FontWeight.w700, lineHeight: 18),
                  ),
              ],
            ),
          ),
        SelfBuyoutPanel(
          title: tr(context, ru: 'Подтверждение перевода', zh: '转账凭证'),
          asset: 'File',
          child: detail.transferProofs.isEmpty
              ? Text(
                  tr(
                    context,
                    ru: 'Партнёр пока не загрузил подтверждение перевода.',
                    zh: '合作方尚未上传转账凭证。',
                  ),
                  style: design.text(
                    13,
                    FontWeight.w600,
                    color: design.secondary,
                    lineHeight: 18,
                  ),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 12,
                  children: [
                    for (final proof in detail.transferProofs) _proof(proof),
                  ],
                ),
        ),
      ],
    );
  }

  Widget _proof(SelfBuyoutTransferProof proof) {
    final design = CargoDesign(context);
    return FutureBuilder<Uint8List>(
      future: _bytes(proof),
      builder: (context, snapshot) {
        final bytes = snapshot.data;
        if (snapshot.connectionState != ConnectionState.done) {
          return AppSkeleton(
            kind: SkeletonKind.bar,
            height: 160,
            label: tr(context, ru: 'Загружаем подтверждение', zh: '正在加载转账凭证'),
          );
        }
        if (bytes == null || bytes.isEmpty) {
          return SelfBuyoutNotice(
            title: tr(
              context,
              ru: 'Не удалось загрузить подтверждение',
              zh: '无法加载转账凭证',
            ),
            tone: SelfBuyoutTone.danger,
            action: SelfBuyoutSecondaryButton(
              label: tr(context, ru: 'Повторить', zh: '重试'),
              onTap: () => setState(() => _proofBytes.remove(proof.id)),
            ),
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: [
            if (proof.mimeType.startsWith('image/'))
              ClipRRect(
                borderRadius: BorderRadius.circular(11),
                child: InkWell(
                  onTap: () => _openProof(proof),
                  child: Image.memory(
                    bytes,
                    height: 148,
                    fit: BoxFit.contain,
                    errorBuilder: (_, _, _) => SizedBox(
                      height: 96,
                      child: Center(
                        child: SelfBuyoutIcon('Photo', color: design.secondary),
                      ),
                    ),
                  ),
                ),
              ),
            SelfBuyoutSourceRow(
              asset: 'File',
              title: proof.fileName,
              description: proof.mimeType.startsWith('image/')
                  ? tr(context, ru: 'Открыть изображение', zh: '打开图片')
                  : null,
              onTap: () => proof.mimeType.startsWith('image/')
                  ? _openProof(proof)
                  : _downloadProof(proof),
            ),
            SelfBuyoutSecondaryButton(
              label: tr(context, ru: 'Скачать', zh: '下载'),
              asset: 'Download',
              onTap: () => _downloadProof(proof),
            ),
          ],
        );
      },
    );
  }

  String _paymentStatusLabel(String status) {
    switch (status) {
      case 'success':
        return tr(context, ru: 'Оплачено', zh: '已付款');
      case 'underpaid':
        return tr(context, ru: 'Недоплата', zh: '付款不足');
      case 'overpaid':
        return tr(context, ru: 'Переплата', zh: '多付');
      case 'fail':
        return tr(context, ru: 'Ошибка', zh: '失败');
      case 'refunded':
        return tr(context, ru: 'Возвращено', zh: '已退款');
      case 'chargeback':
        return tr(context, ru: 'Возврат платежа', zh: '退款处理');
      case 'pending':
      case 'created':
      case 'waiting':
        return tr(context, ru: 'Ожидает оплаты', zh: '待付款');
      default:
        return tr(context, ru: 'Ожидает оплаты', zh: '待付款');
    }
  }

  String _receiptStatusLabel(String status) {
    switch (status) {
      case 'approved':
        return tr(context, ru: 'Подтверждён', zh: '已确认');
      case 'rejected':
        return tr(context, ru: 'Отклонён', zh: '已拒绝');
      case 'replaced':
        return tr(context, ru: 'Заменён', zh: '已替换');
      default:
        return tr(context, ru: 'На проверке', zh: '待审核');
    }
  }
}
