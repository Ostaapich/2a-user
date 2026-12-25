part of 'bank_qr_payment_screen.dart';

enum _PostReceiptStep { ready, retry, unknown, changed, invalid }

extension _PostBankPayment on _BankQrPaymentSheetState {
  String get _postAmount {
    final selection = widget.selection;
    final language = Localizations.localeOf(context).languageCode;
    if (selection != null && isForeignInvoiceQr(selection.method)) {
      final yuan = isCnyQrMethod(selection.method);
      final amount = selection.amount;
      final formatter = NumberFormat.decimalPattern(language)
        ..minimumFractionDigits = yuan && amount == amount.roundToDouble()
            ? 0
            : 2
        ..maximumFractionDigits = yuan ? 2 : 6;
      return yuan
          ? '¥${formatter.format(amount)}'
          : '${formatter.format(amount)} ${selection.currency}';
    }
    final cents = _result!.sumKopecks;
    final formatter = NumberFormat.decimalPatternDigits(
      locale: language,
      decimalDigits: cents % 100 == 0 ? 0 : 2,
    );
    return '${formatter.format(cents / 100)} ₽';
  }

  Widget _buildPostPayment(bool sleeping) {
    final d = PostDesign(context);
    final method = widget.selection?.method ?? 'bank_qr';
    final paused = sleeping && _result == null;
    final title = switch (method) {
      'alipay' => tr(context, ru: 'Оплата через Alipay', zh: '支付宝支付'),
      'wechat' => tr(context, ru: 'Оплата через WeChat', zh: '微信支付'),
      'usdt_trc20' => tr(context, ru: 'Оплата в USDT', zh: 'USDT 支付'),
      _ => tr(context, ru: 'Оплата в рублях', zh: '卢布支付'),
    };
    final bottom = (48.0 - MediaQuery.paddingOf(context).bottom).clamp(
      8.0,
      48.0,
    );
    final subtitle = tr(
      context,
      ru: 'Счёт № ${widget.invoiceNumber}',
      en: 'Invoice № ${widget.invoiceNumber}',
      be: 'Рахунак № ${widget.invoiceNumber}',
      zh: '账单号 ${widget.invoiceNumber}',
    );
    void back() => Navigator.of(context).maybePop(false);
    final showContent =
        !paused && !_loading && _error == null && _result != null;
    return PopScope(
      canPop: !_uploading,
      child: PostPage(
        tab: PostTab.shipments,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: d.wide
                    ? EdgeInsets.zero
                    : const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (d.wide)
                      PostWideTitle(title, subtitle: subtitle, onBack: back)
                    else
                      PostSectionTitle(title, subtitle: subtitle, onBack: back),
                    SizedBox(height: d.wide ? 14 : 17),
                    if (paused)
                      const PaymentOperatorSleepingNotice()
                    else if (_loading)
                      const AppSkeleton(kind: SkeletonKind.payment, post: true)
                    else if (_error != null || _result == null)
                      PostCard(
                        child: Column(
                          spacing: 14,
                          children: [
                            Text(
                              _error ??
                                  tr(
                                    context,
                                    ru: 'Обновите данные оплаты',
                                    zh: '请刷新付款资料',
                                  ),
                              style: d.text(15, FontWeight.w700),
                            ),
                            PostFormButton(
                              tr(context, ru: 'Повторить', zh: '重试'),
                              onPressed: _start,
                            ),
                          ],
                        ),
                      )
                    else
                      ..._postContent(d, method, sleeping),
                  ],
                ),
              ),
            ),
            if (!d.wide || !showContent)
              Padding(
                padding: EdgeInsets.fromLTRB(16, 8, 16, bottom),
                child: _postFooter(paused),
              ),
          ],
        ),
      ),
    );
  }

  bool get _postBlocked =>
      _receiptStep == _PostReceiptStep.unknown ||
      _receiptStep == _PostReceiptStep.changed;

  List<Widget> _postContent(PostDesign d, String method, bool sleeping) {
    final hint = d.wide
        ? d.text(14, FontWeight.w500, height: 17 / 14, color: d.secondary)
        : d.text(13, FontWeight.w700, color: d.secondary, height: 15 / 13);
    final receiptOnly = _receiptOnly || _postReceiptOnly;
    final allowTransfer = !receiptOnly && !_postBlocked;
    final amountLabel = receiptOnly || _postBlocked
        ? tr(context, ru: 'Сумма ранее созданной оплаты', zh: '先前付款金额')
        : tr(context, ru: 'К оплате', zh: '应付金额');
    final description = switch (method) {
      'alipay' => tr(
        context,
        ru: 'Отсканируйте QR-код в Alipay.',
        zh: '请使用支付宝扫描二维码。',
      ),
      'wechat' => tr(
        context,
        ru: 'Отсканируйте QR-код в WeChat.',
        zh: '请使用微信扫描二维码。',
      ),
      'usdt_trc20' => tr(
        context,
        ru: 'Отправляйте только USDT по сети TRC20.',
        zh: '仅通过 TRC20 网络发送 USDT。',
      ),
      _ => tr(
        context,
        ru: d.wide
            ? 'Отсканируйте QR-код в приложении банка.'
            : 'Откройте QR-код в приложении банка.',
        zh: '在银行应用中打开二维码。',
      ),
    };
    final save = _downloadingQr
        ? tr(context, ru: 'Готовим файл…', zh: '正在准备文件…')
        : tr(context, ru: 'Сохранить QR-код', zh: '保存二维码');
    final changeMethod =
        d.wide && _fileBytes == null && widget.onChangeMethod != null
        ? PostWideButton(
            tr(context, ru: 'Изменить способ оплаты', zh: '更改付款方式'),
            outlined: true,
            onPressed: _uploading ? null : widget.onChangeMethod,
          )
        : null;
    final transfer = <Widget>[
      if (receiptOnly || sleeping) ...[
        if (receiptOnly)
          Text(
            tr(
              context,
              ru: 'Новые переводы этим способом сейчас недоступны. Если вы уже оплатили ранее созданную оплату, приложите чек для проверки.',
              zh: '此方式暂不接受新的转账。如果您已支付先前创建的付款，请附上凭证以供审核。',
            ),
            style: d.text(14, FontWeight.w700, color: d.warning),
          ),
        if (sleeping)
          Text(
            tr(
              context,
              ru: 'Операторы отдыхают. Если вы уже оплатили, отправьте чек сейчас. Его проверят после возобновления работы.',
              zh: '付款人员正在休息。如果您已经付款，请立即提交凭证。恢复工作后将进行审核。',
            ),
            style: d.text(14, FontWeight.w700, color: d.warning),
          ),
        const SizedBox(height: 12),
      ],
      if (d.wide) ...[
        if (!allowTransfer) Text(amountLabel, style: hint),
        Text(_postAmount, style: d.text(18, FontWeight.w800, height: 21 / 18)),
      ] else
        Container(
          decoration: d.card(color: d.inset, shadow: false),
          padding: const EdgeInsets.fromLTRB(13, 10, 13, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 4,
            children: [
              Text(amountLabel, style: hint),
              Text(
                _postAmount,
                style: d.text(29, FontWeight.w800, height: 35 / 29),
              ),
            ],
          ),
        ),
      if (allowTransfer) ...[
        SizedBox(height: d.wide ? 15 : 16),
        if (d.wide)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 20,
            children: [
              _PostQr(code: _qrImage()),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (method == 'bank_qr') const PaymentRecipientWarning(),
                    PostWideButton(
                      save,
                      outlined: true,
                      onPressed: _downloadingQr ? null : _downloadQr,
                    ),
                    if (changeMethod != null) ...[
                      const SizedBox(height: 12),
                      changeMethod,
                    ],
                  ],
                ),
              ),
            ],
          )
        else ...[
          if (method == 'bank_qr') const PaymentRecipientWarning(),
          _PostQr(code: _qrImage()),
        ],
        SizedBox(height: d.wide ? 28 : 12),
        Text(
          description,
          textAlign: d.wide ? TextAlign.left : TextAlign.center,
          style: hint,
        ),
        if (!d.wide) ...[
          const SizedBox(height: 8),
          Center(
            child: SizedBox(
              width: 240,
              child: PostFormButton(
                save,
                outlined: true,
                onPressed: _downloadingQr ? null : _downloadQr,
              ),
            ),
          ),
        ],
        if (widget.selection?.walletAddress case final address?) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.only(left: 11, top: 2, bottom: 1),
            decoration: d.card(shadow: false),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 3,
                    children: [
                      Text(
                        '${tr(context, ru: 'Адрес кошелька', zh: '钱包地址')} · ${widget.selection!.network ?? 'TRC20'}',
                        style: d.text(12, FontWeight.w700, color: d.secondary),
                      ),
                      SelectableText(
                        address,
                        style: d
                            .text(13, FontWeight.w600)
                            .copyWith(fontFamily: 'monospace'),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: tr(context, ru: 'Копировать адрес', zh: '复制地址'),
                  onPressed: () => _copyWallet(address),
                  icon: const PostIcon('copy', size: 18),
                ),
              ],
            ),
          ),
        ],
      ],
    ];
    final receipt = <Widget>[
      Text(
        tr(context, ru: 'Чек об оплате', zh: '付款凭证'),
        style: d.text(18, FontWeight.w800, height: 21 / 18),
      ),
      if (_fileBytes == null) ...[
        SizedBox(height: d.wide ? 13 : 9),
        Text(
          receiptOnly
              ? tr(
                  context,
                  ru: 'Приложите чек ранее выполненного перевода.',
                  zh: '请附上先前转账的凭证。',
                )
              : tr(
                  context,
                  ru: d.wide
                      ? 'После оплаты прикрепите чек для проверки.'
                      : 'После оплаты приложите чек для проверки.',
                  zh: '付款后请附上凭证以供审核。',
                ),
          style: hint,
        ),
      ] else ...[
        const SizedBox(height: 13),
        Container(
          decoration: d.card(shadow: false),
          padding: const EdgeInsets.symmetric(horizontal: 9),
          child: Row(
            children: [
              Expanded(
                child: PostInfoRow(
                  icon: 'passport',
                  title: _fileName ?? '',
                  value: (_fileMime == 'application/pdf'
                      ? 'PDF'
                      : tr(context, ru: 'Изображение', zh: '图片')),
                ),
              ),
              if (!_postBlocked)
                IconButton(
                  tooltip: tr(context, ru: 'Убрать чек', zh: '移除凭证'),
                  icon: Icon(Icons.close_rounded, color: d.secondary, size: 18),
                  onPressed: _uploading ? null : _removeReceipt,
                ),
            ],
          ),
        ),
        if (_receiptStep != _PostReceiptStep.ready) ...[
          const SizedBox(height: 9),
          Text(switch (_receiptStep) {
            _PostReceiptStep.unknown => tr(
              context,
              ru: 'Не удалось проверить, отправлен ли чек. Проверьте статус счёта перед повтором.',
              zh: '暂时无法确认凭证是否已提交。请先检查账单状态。',
            ),
            _PostReceiptStep.changed => tr(
              context,
              ru: 'Платёж изменился. Вернитесь к счёту и проверьте его статус.',
              zh: '付款状态已变更。请返回账单查看状态。',
            ),
            _PostReceiptStep.invalid => tr(
              context,
              ru: 'Файл не принят. Выберите изображение или PDF до 15 МБ.',
              zh: '文件未被接受。请选择不超过 15 MB 的图片或 PDF。',
            ),
            _ => tr(
              context,
              ru: 'Чек не отправлен. Отправьте его ещё раз.',
              zh: '凭证未提交，请重试。',
            ),
          }, style: d.text(14, FontWeight.w700, color: d.warning)),
        ],
      ],
    ];
    if (!d.wide) {
      return [
        ...transfer,
        const SizedBox(height: 12),
        ...receipt,
        if (allowTransfer) ...[
          const SizedBox(height: 9),
          const PaymentQrTimingNotice(),
        ],
      ];
    }
    final details = PostCard(
      padding: EdgeInsets.fromLTRB(17, 16, 17, allowTransfer ? 64 : 17),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ...transfer,
          if (!allowTransfer && changeMethod != null) ...[
            const SizedBox(height: 15),
            changeMethod,
          ],
        ],
      ),
    );
    final upload = PostCard(
      padding: const EdgeInsets.fromLTRB(17, 16, 17, 30),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ...receipt,
          SizedBox(height: _fileBytes == null ? 33 : 15),
          _postFooter(false),
        ],
      ),
    );
    return [
      if (d.desktop)
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 20,
          children: [
            Expanded(flex: 613, child: details),
            Expanded(flex: 523, child: upload),
          ],
        )
      else ...[
        details,
        const SizedBox(height: 16),
        upload,
      ],
      if (allowTransfer) ...[
        const SizedBox(height: 16),
        const PaymentQrTimingNotice(),
      ],
    ];
  }

  Widget _postFooter(bool paused) {
    final wide = PostDesign(context).wide;
    Widget button(
      String label, {
      required VoidCallback? onPressed,
      bool outlined = false,
      Key? key,
    }) => wide
        ? PostWideButton(
            label,
            onPressed: onPressed,
            outlined: outlined,
            key: key,
            width: double.infinity,
          )
        : PostFormButton(
            label,
            onPressed: onPressed,
            outlined: outlined,
            key: key,
          );
    if (paused ||
        _error != null ||
        _receiptStep == _PostReceiptStep.changed ||
        (!_loading && _result == null)) {
      return button(
        tr(context, ru: 'Закрыть', zh: '关闭'),
        outlined: true,
        onPressed: () => Navigator.of(context).pop(false),
      );
    }
    if (_loading) {
      return button(
        tr(context, ru: 'Подготовка QR…', zh: '正在生成二维码…'),
        onPressed: null,
      );
    }
    final file = _fileBytes != null;
    final unknown = _receiptStep == _PostReceiptStep.unknown;
    final invalid = _receiptStep == _PostReceiptStep.invalid;
    final label = !file
        ? tr(
            context,
            ru: wide ? 'Прикрепить чек' : 'Приложить чек',
            zh: '附加付款凭证',
          )
        : unknown
        ? tr(context, ru: 'Проверить статус', zh: '查看状态')
        : invalid
        ? tr(context, ru: 'Заменить чек', zh: '更换凭证')
        : _receiptStep == _PostReceiptStep.retry
        ? tr(context, ru: 'Повторить отправку', zh: '重新发送')
        : tr(context, ru: 'Отправить чек', zh: '提交凭证');
    return Column(
      mainAxisSize: MainAxisSize.min,
      spacing: 10,
      children: [
        if (file && !unknown && !invalid)
          button(
            tr(context, ru: 'Заменить чек', zh: '更换凭证'),
            outlined: true,
            onPressed: _uploading ? null : _pickReceipt,
          )
        else if (!wide && !file && widget.onChangeMethod != null)
          button(
            tr(context, ru: 'Изменить способ оплаты', zh: '更改付款方式'),
            outlined: true,
            onPressed: _uploading ? null : widget.onChangeMethod,
          ),
        button(
          _uploading && !_choosingFile
              ? tr(context, ru: 'Проверяем…', zh: '正在检查…')
              : label,
          key: const ValueKey('post.payment.receipt'),
          onPressed: _uploading
              ? null
              : !file || invalid
              ? _pickReceipt
              : unknown
              ? _verifyReceipt
              : _confirmPaid,
        ),
      ],
    );
  }
}

class _PostQr extends StatefulWidget {
  const _PostQr({required this.code});

  final Widget code;

  @override
  State<_PostQr> createState() => _PostQrState();
}

class _PostQrState extends State<_PostQr> {
  bool expanded = false;
  @override
  Widget build(BuildContext context) {
    final d = PostDesign(context);
    return Center(
      child: Semantics(
        button: true,
        label: expanded
            ? tr(context, ru: 'Уменьшить QR-код', zh: '缩小二维码')
            : tr(context, ru: 'Увеличить QR-код', zh: '放大二维码'),
        child: GestureDetector(
          onTap: () => setState(() => expanded = !expanded),
          child: Container(
            width: expanded
                ? 256
                : d.wide
                ? 166
                : 138,
            padding: const EdgeInsets.all(7),
            decoration: d.card(color: Colors.white, shadow: false),
            child: FittedBox(child: widget.code),
          ),
        ),
      ),
    );
  }
}

Future<PaymentReceiptSource?> _postReceiptSource(BuildContext context) {
  final d = PostDesign(context);
  final radius = BorderRadius.circular(d.bubble ? 26 : 20);
  return showBlurredModalBottomSheet<PaymentReceiptSource>(
    context: context,
    useRootNavigator: true,
    useSafeArea: false,
    isScrollControlled: true,
    mobileBorderRadius: radius,
    barrierColor: const Color(0x99051918),
    backdropBlurSigma: 0,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) {
      void close([PaymentReceiptSource? source]) =>
          Navigator.of(sheetContext).pop(source);
      return Material(
        color: d.surface,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: d.border),
        ),
        child: SafeArea(
          top: false,
          minimum: const EdgeInsets.only(bottom: 22),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: d.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                Row(
                  children: [
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        tr(sheetContext, ru: 'Приложить чек', zh: '附加付款凭证'),
                        style: d.text(22, FontWeight.w800),
                      ),
                    ),
                    IconButton(
                      tooltip: tr(sheetContext, ru: 'Закрыть', zh: '关闭'),
                      onPressed: close,
                      icon: Icon(
                        Icons.close_rounded,
                        size: 18,
                        color: d.secondary,
                      ),
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Column(
                    children: [
                      PostInfoRow(
                        icon: 'camera',
                        title: tr(sheetContext, ru: 'Галерея', zh: '相册'),
                        value: tr(
                          sheetContext,
                          ru: 'Фото или скриншот оплаты',
                          zh: '付款照片或截图',
                        ),
                        onTap: () => close(PaymentReceiptSource.gallery),
                      ),
                      Divider(height: 8, thickness: 1, color: d.border),
                      PostInfoRow(
                        icon: 'passport',
                        title: tr(sheetContext, ru: 'Файлы', zh: '文件'),
                        value: tr(
                          sheetContext,
                          ru: 'Изображение или PDF · до 15 МБ',
                          zh: '图片或 PDF · 最大 15 MB',
                        ),
                        onTap: () => close(PaymentReceiptSource.files),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                PostFormButton(
                  tr(sheetContext, ru: 'Отмена', zh: '取消'),
                  outlined: true,
                  onPressed: close,
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

Widget _postPaymentRules(BuildContext context) {
  final d = PostDesign(context);
  return PopScope(
    canPop: false,
    child: ColoredBox(
      color: d.surface,
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            spacing: 16,
            children: [
              Text(
                tr(context, ru: 'Условия оплаты', zh: '付款说明'),
                style: d.text(22, FontWeight.w800),
              ),
              Text(
                paymentQrTimingRules(context),
                style: d.text(14, FontWeight.w600, height: 20 / 14),
              ),
              PostFormButton(
                tr(context, ru: 'Я понял', zh: '我明白了'),
                onPressed: () => Navigator.of(context).pop(true),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
