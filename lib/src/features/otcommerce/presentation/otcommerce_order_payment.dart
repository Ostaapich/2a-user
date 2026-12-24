part of 'otcommerce_orders_screen.dart';

extension _OrderPaymentUi on _OrdersState {
  List<Widget> _paymentContent(CargoDesign design) {
    final payment = _payment;
    final receipt = payment?.receipt;
    final allowed = _order?['paymentMethods'];
    final methods = [
      if (allowed is List && receipt == null)
        for (final method in OtcommerceOrderPayment.methods)
          if (allowed.contains(method)) method,
    ];
    final choose = methods.length > 1 || payment == null && methods.isNotEmpty;
    final pending = _pendingReceipt != null;
    final busy = _paying || _loading;
    return [
      if (choose && !pending)
        _card(
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 5,
            children: [
              Text(
                tr(context, ru: 'Способ оплаты', zh: '付款方式'),
                style: design.text(15, FontWeight.w800),
              ),
              for (final method in methods)
                PaymentMethodRow(
                  key: ValueKey('order.payment.method.$method'),
                  method: InvoicePaymentMethodOption(
                    code: method,
                    available: true,
                    currency: isCnyQrMethod(method) ? 'CNY' : 'RUB',
                  ),
                  selected: payment?.method == method,
                  postDelivery: false,
                  onTap: busy || payment?.method == method
                      ? null
                      : () => _pay(method: method),
                ),
            ],
          ),
        ),
      if (busy)
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 18),
          child: Center(child: CircularProgressIndicator.adaptive()),
        )
      else if (_paymentError != null || pending) ...[
        OtcommerceStoreNotice(
          tone: OtcommerceNoticeTone.error,
          title: pending
              ? tr(context, ru: 'Чек ещё не принят', zh: '凭证尚未收到')
              : tr(context, ru: 'Проверьте способ оплаты', zh: '请核对付款方式'),
          message: _paymentError != null
              ? otcommerceOrderError(context, _paymentError!)
              : tr(
                  context,
                  ru: 'Файл сохранён. Отправьте чек повторно.',
                  zh: '已保留文件。请重新发送凭证。',
                ),
          onRetry: pending ? null : () => _load(reset: true),
          actionLabel: tr(context, ru: 'Обновить заказ', zh: '刷新订单'),
        ),
        if (pending) ...[
          FilledButton.icon(
            style: design.filled(),
            onPressed: () => _pay(upload: true, retry: true),
            icon: const Icon(Icons.upload_file_rounded),
            label: Text(tr(context, ru: 'Отправить чек ещё раз', zh: '重新发送凭证')),
          ),
          TextButton(
            onPressed: () => _pay(upload: true),
            child: Text(tr(context, ru: 'Выбрать другой файл', zh: '选择其他文件')),
          ),
        ],
      ] else if (payment == null && !choose && allowed != null)
        OtcommerceStoreNotice(
          tone: OtcommerceNoticeTone.error,
          title: tr(context, ru: 'Оплата пока недоступна', zh: '暂无可用付款方式'),
          message: tr(
            context,
            ru: 'Обновите заказ или обратитесь в поддержку.',
            zh: '请刷新订单或联系客服。',
          ),
          onRetry: () => _load(reset: true),
          actionLabel: tr(context, ru: 'Обновить заказ', zh: '刷新订单'),
        )
      else if (payment == null && !choose)
        FilledButton.icon(
          style: design.filled(),
          onPressed: () => _pay(),
          icon: const Icon(Icons.credit_card_outlined, size: 18),
          label: Text(tr(context, ru: 'Оплатить', zh: '付款')),
        )
      else if (payment != null) ...[
        if (receipt?['status'] == 'rejected')
          OtcommerceStoreNotice(
            tone: OtcommerceNoticeTone.error,
            title: tr(context, ru: 'Чек отклонён', zh: '凭证已被驳回'),
            message: tr(
              context,
              ru: 'Проверьте данные и прикрепите другой чек.',
              zh: '请核对付款后重新上传。',
            ),
          ),
        if (payment.yuan)
          _card(_OrderYuanQr(key: ValueKey(payment.id), payment: payment))
        else ...[
          Center(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: QrImageView(
                  data: payment.qrPayload,
                  size: 184,
                  backgroundColor: Colors.white,
                  semanticsLabel: tr(
                    context,
                    ru: 'QR-код для оплаты',
                    zh: '付款二维码',
                  ),
                ),
              ),
            ),
          ),
          if (payment.purpose.isNotEmpty)
            _card(
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 12,
                children: [
                  Icon(Icons.description_outlined, size: 20, color: design.ink),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 4,
                      children: [
                        Text(
                          tr(context, ru: 'Назначение платежа', zh: '付款用途'),
                          style: design.text(14, FontWeight.w800),
                        ),
                        SelectableText(
                          payment.purpose,
                          style: design.text(13, FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
        FilledButton.icon(
          style: design.filled(),
          onPressed: () => _pay(upload: true),
          icon: const Icon(Icons.attach_file_rounded),
          label: Text(tr(context, ru: 'Прикрепить чек', zh: '上传付款凭证')),
        ),
      ],
    ];
  }
}

class _OrderYuanQr extends ConsumerStatefulWidget {
  const _OrderYuanQr({super.key, required this.payment});
  final OtcommerceOrderPayment payment;

  @override
  ConsumerState<_OrderYuanQr> createState() => _OrderYuanQrState();
}

class _OrderYuanQrState extends ConsumerState<_OrderYuanQr> {
  bool _saving = false;

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    final payment = widget.payment;
    var saved = false;
    try {
      final bytes = await loadMediaBytes(
        ref.read(apiClientProvider),
        ApiConfig.getMediaUrl(payment.qrImageUrl!),
      );
      if (!mounted || widget.payment.id != payment.id) return;
      final extension = payment.qrImageUrl!.split('.').last;
      final result = await saveImageToGallery(
        bytes: bytes,
        fileName: '2a_order_${payment.method}_${payment.id}.$extension',
      );
      saved = result.success;
    } catch (_) {
      saved = false;
    } finally {
      if (mounted) setState(() => _saving = false);
    }
    if (!mounted) return;
    AppToast.show(
      context,
      saved
          ? tr(context, ru: 'QR-код сохранён', zh: '二维码已保存')
          : tr(context, ru: 'Не удалось сохранить QR-код', zh: '无法保存二维码'),
      isError: !saved,
    );
  }

  @override
  Widget build(BuildContext context) {
    final payment = widget.payment;
    final design = CargoDesign(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        Text(
          tr(context, ru: 'К оплате', zh: '应付金额'),
          textAlign: TextAlign.center,
          style: design.text(14, FontWeight.w600, color: design.secondary),
        ),
        Text(
          '${payment.amount} ¥',
          textAlign: TextAlign.center,
          style: design.text(24, FontWeight.w900),
        ),
        Center(
          child: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
            ),
            child: PaymentQrArtwork(payment.qrImageUrl!),
          ),
        ),
        Text(
          payment.method == 'wechat'
              ? tr(
                  context,
                  ru: 'Отсканируйте QR-код в WeChat',
                  zh: '请使用微信扫描二维码',
                )
              : tr(
                  context,
                  ru: 'Отсканируйте QR-код в Alipay',
                  zh: '请使用支付宝扫描二维码',
                ),
          textAlign: TextAlign.center,
          style: design.text(13, FontWeight.w600, color: design.secondary),
        ),
        OutlinedButton.icon(
          style: design.outline(),
          onPressed: _saving ? null : _save,
          icon: const Icon(Icons.save_alt_rounded, size: 18),
          label: Text(tr(context, ru: 'Сохранить QR-код', zh: '保存二维码')),
        ),
      ],
    );
  }
}
