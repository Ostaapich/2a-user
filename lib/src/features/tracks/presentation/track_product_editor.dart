part of 'tracks_screen.dart';

String _localizedProductPrice(BuildContext context, String price) =>
    tr(context, ru: price.replaceAll('.', ','), zh: price);

String _productUnitPrice(BuildContext context, String price) => tr(
  context,
  ru: '${_localizedProductPrice(context, price)} ¥ за штуку',
  be: '${_localizedProductPrice(context, price)} ¥ за адзінку',
  en: '${_localizedProductPrice(context, price)} ¥ per item',
  zh: '单价 ¥$price',
);

String _productSaveError(BuildContext context, Object error) {
  final response = error is DioException ? error.response : null;
  final data = response?.data;
  final code = data is Map ? data['code'] : null;
  return switch (code) {
    'PRODUCT_INFO_NOT_FOUND' => tr(
      context,
      ru: 'Список товаров изменился. Обновите трек и выберите товар ещё раз.',
      zh: '商品列表已更新。请刷新运单并重新选择商品。',
    ),
    'TRACK_PRODUCT_PRICE_REQUIRED' || 'PRODUCT_PRICE_INVALID' => tr(
      context,
      ru: 'Укажите цену за штуку в юанях с точностью до двух знаков после запятой.',
      zh: '请填写人民币单价，最多保留两位小数。',
    ),
    'TRACK_PRODUCT_PHOTO_REQUIRED' => tr(
      context,
      ru: 'Для этого тарифа нужно фото товара.',
      zh: '此运价需要商品照片。',
    ),
    'PRODUCT_QUANTITY_INVALID' => tr(
      context,
      ru: 'Укажите количество целым числом больше нуля.',
      zh: '请填写大于零的整数数量。',
    ),
    'TRACK_PRODUCT_INFO_REQUIRED' || 'ASSEMBLY_PRODUCT_INFO_REQUIRED' => tr(
      context,
      ru: 'Для этого тарифа нужны название и количество товара.',
      zh: '此运价需填写商品名称和数量。',
    ),
    _ when response?.statusCode == 403 => tr(
      context,
      ru: 'Нет доступа к изменению этого товара.',
      zh: '无权修改此商品。',
    ),
    _ => ErrorUtils.getErrorInfo(error).getMessage(context),
  };
}

class _CargoProductRow extends StatelessWidget {
  const _CargoProductRow({
    required this.product,
    required this.index,
    required this.count,
    required this.onPreview,
    required this.onEdit,
  });

  final ProductInfo? product;
  final int index;
  final int count;
  final ValueChanged<String> onPreview;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final thumbnail = product?.imageUrl?.trim() ?? '';
    final name = product?.name?.trim() ?? '';
    final title = tr(context, ru: 'Товар', zh: '商品');
    final caption = design.text(
      12,
      FontWeight.w700,
      color: design.secondary,
      lineHeight: 16,
    );
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: thumbnail.isEmpty ? 64 : 75),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
        child: Row(
          spacing: 8,
          children: [
            if (thumbnail.isNotEmpty)
              Semantics(
                button: true,
                label: tr(context, ru: 'Открыть фото товара', zh: '查看商品照片'),
                child: InkWell(
                  onTap: () => onPreview(thumbnail),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(9),
                    child: SizedBox.square(
                      dimension: 48,
                      child: _cargoPreview(context, thumbnail),
                    ),
                  ),
                ),
              )
            else
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: design.muted,
                  borderRadius: BorderRadius.circular(9),
                ),
                alignment: Alignment.center,
                child: CargoIcon(
                  'assemblyDetailBox',
                  width: 19,
                  height: 19,
                  color: design.ink,
                ),
              ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    count > 1 ? '$title ${index + 1}/$count' : title,
                    style: caption,
                  ),
                  Text(
                    name.isNotEmpty
                        ? name
                        : product != null
                        ? tr(context, ru: 'Название не указано', zh: '未填写商品名称')
                        : tr(
                            context,
                            ru: 'Данные пока не заполнены',
                            zh: '尚未填写商品信息',
                          ),
                    style: design.text(16, FontWeight.w800, lineHeight: 21),
                  ),
                  if (product?.quantity case final quantity? when quantity > 0)
                    Text(
                      tr(
                        context,
                        ru: '$quantity шт.',
                        be: '$quantity шт.',
                        en: '$quantity pcs',
                        zh: '$quantity 件',
                      ),
                      style: caption,
                    ),
                  if (product?.priceCny case final price?)
                    Text(_productUnitPrice(context, price), style: caption),
                ],
              ),
            ),
            if (onEdit != null)
              OutlinedButton(
                key: ValueKey('edit-track-product-$index'),
                onPressed: onEdit,
                style: design.outline(radius: 10),
                child: Text(
                  product != null
                      ? tr(context, ru: 'Изменить', zh: '编辑')
                      : tr(context, ru: 'Заполнить', zh: '填写'),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _CargoTrackProductEditor extends StatefulWidget {
  const _CargoTrackProductEditor({
    required this.trackCode,
    required this.product,
    required this.requireNameQuantity,
    required this.requirePhoto,
    required this.requirePrice,
    required this.onSave,
  });

  final String trackCode;
  final ProductInfo? product;
  final bool requireNameQuantity, requirePhoto, requirePrice;
  final Future<TrackItem?> Function(
    String name,
    int quantity,
    String? price,
    XFile? image,
  )
  onSave;

  @override
  State<_CargoTrackProductEditor> createState() =>
      _CargoTrackProductEditorState();
}

class _CargoTrackProductEditorState extends State<_CargoTrackProductEditor> {
  late final _name = TextEditingController(text: widget.product?.name);
  late final _quantity = TextEditingController(
    text: (widget.product?.quantity ?? 0) > 0
        ? widget.product!.quantity.toString()
        : '1',
  );
  final _price = TextEditingController();
  bool _showErrors = false;
  bool _initializedPrice = false;
  bool get _hasImage =>
      _selectedImage != null || hasSavedProductPhoto(widget.product?.imageUrl);
  bool get _invalidQuantity {
    final value = int.tryParse(_quantity.text);
    return value == null || value <= 0 || value > 2147483647;
  }

  String? _priceError(BuildContext context) {
    if (_price.text.isEmpty) {
      return widget.requirePrice
          ? tr(context, ru: 'Укажите цену за штуку', zh: '请填写商品单价')
          : null;
    }
    if (normalizedProductPriceCny(_price.text) != null) return null;
    if (RegExp(r'[.,]\d{3}').hasMatch(_price.text)) {
      return tr(
        context,
        ru: 'После запятой можно не больше двух цифр',
        zh: '最多保留两位小数',
      );
    }
    return tr(
      context,
      ru: 'Введите сумму от 0,01 до 9 999 999 999,99 ¥',
      zh: '请填写 0.01 至 9,999,999,999.99 元的金额',
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initializedPrice) {
      _initializedPrice = true;
      _price.text = _localizedProductPrice(
        context,
        widget.product?.priceCny ?? '',
      );
    }
  }

  XFile? _selectedImage;
  Future<Uint8List>? _previewBytes;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _quantity.dispose();
    _price.dispose();
    super.dispose();
  }

  Future<void> _chooseImage() async {
    try {
      final image = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
      );
      if (!mounted || image == null) return;
      setState(() {
        _selectedImage = image;
        if (kIsWeb) _previewBytes = image.readAsBytes();
      });
    } catch (_) {
      if (!mounted) return;
      _showStyledSnackBar(
        context,
        tr(context, ru: 'Не удалось открыть галерею', zh: '无法打开相册'),
        isError: true,
      );
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    final name = _name.text.trim();
    final error = _priceError(context);
    if ((widget.requireNameQuantity && name.isEmpty) ||
        _invalidQuantity ||
        error != null ||
        (widget.requirePhoto && !_hasImage)) {
      setState(() => _showErrors = true);
      FocusScope.of(context).unfocus();
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _saving = true);
    try {
      final saved = await widget.onSave(
        name,
        int.parse(_quantity.text),
        normalizedProductPriceCny(_price.text),
        _selectedImage,
      );
      if (!mounted || saved == null) return;
      Navigator.of(context).pop<TrackItem>(saved);
    } catch (error) {
      if (mounted) {
        _showStyledSnackBar(
          context,
          _productSaveError(context, error),
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _field({
    required String label,
    required TextEditingController controller,
    required bool mandatory,
    required String hint,
    String? error,
    bool price = false,
  }) {
    final design = CargoDesign(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 6,
      children: [
        Text(
          mandatory ? '$label *' : label,
          style: design.text(
            13,
            FontWeight.w700,
            lineHeight: 17,
            color: design.secondary,
          ),
        ),
        Semantics(
          label: label,
          child: TextField(
            key: price ? const ValueKey('track-product-price-cny') : null,
            controller: controller,
            enabled: !_saving,
            textInputAction: TextInputAction.next,
            keyboardType: price
                ? const TextInputType.numberWithOptions(decimal: true)
                : TextInputType.text,
            inputFormatters: price
                ? [
                    TextInputFormatter.withFunction(
                      (old, next) =>
                          RegExp(r'^\d*([.,]\d*)?$').hasMatch(next.text)
                          ? next
                          : old,
                    ),
                  ]
                : null,
            onChanged: (_) {
              if (_showErrors) setState(() {});
            },
            style: design.text(15, FontWeight.w700, lineHeight: 19),
            decoration: cargoModalInputDecoration(design, hint).copyWith(
              constraints: const BoxConstraints(minHeight: 41),
              errorText: _showErrors ? error : null,
              errorMaxLines: 2,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 11,
              ),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final nameLabel = tr(context, ru: 'Название товара', zh: '商品名称');
    final quantityLabel = tr(context, ru: 'Количество', zh: '数量');
    final file = _selectedImage;
    final imageUrl = hasSavedProductPhoto(widget.product?.imageUrl)
        ? widget.product!.imageUrl!.trim()
        : null;
    final photoLabel = _hasImage
        ? tr(context, ru: 'Заменить фото', zh: '更换照片')
        : widget.requirePhoto
        ? tr(context, ru: 'Добавить фото товара *', zh: '添加商品照片 *')
        : tr(context, ru: 'Добавить фото товара', zh: '添加商品照片');
    final photoButton = OutlinedButton.icon(
      onPressed: _saving ? null : _chooseImage,
      style: design.outline(radius: 12, height: 48),
      icon: CargoIcon('trackPhoto', width: 18, height: 18, color: design.ink),
      label: Text(
        photoLabel,
        style: design.text(14, FontWeight.w800, lineHeight: 18),
      ),
    );
    Widget localPreview(ImageProvider provider) {
      final size = _cargoPreviewPixels(context);
      return Image(
        image: ResizeImage(
          provider,
          width: size,
          height: size,
          policy: ResizeImagePolicy.fit,
        ),
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) =>
            Icon(Icons.broken_image_outlined, color: design.secondary),
      );
    }

    final preview = file != null
        ? kIsWeb
              ? FutureBuilder<Uint8List>(
                  future: _previewBytes,
                  builder: (context, snapshot) => snapshot.hasData
                      ? localPreview(MemoryImage(snapshot.data!))
                      : ColoredBox(color: design.muted),
                )
              : localPreview(FileImage(File(file.path)))
        : imageUrl != null
        ? _cargoPreview(context, imageUrl)
        : null;
    return PopScope(
      canPop: !_saving,
      child: _TrackSheetSurface(
        icon: Icons.inventory_2_outlined,
        title: tr(context, ru: 'Данные о товаре', zh: '商品信息'),
        subtitle: widget.trackCode,
        sectionGap: 12,
        footerBottom: 22,
        keyboardAware: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16),
        footer: Row(
          spacing: 8,
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: _saving ? null : () => Navigator.of(context).pop(),
                style: design.outline(radius: 12, height: 48),
                child: Text(
                  tr(context, ru: 'Отмена', zh: '取消'),
                  style: design.text(14, FontWeight.w800, lineHeight: 18),
                ),
              ),
            ),
            Expanded(
              child: _TrackSheetPrimaryButton(
                label: _saving
                    ? tr(context, ru: 'Сохраняем…', zh: '正在保存…')
                    : tr(context, ru: 'Сохранить', zh: '保存'),
                icon: Icons.check_rounded,
                showIcon: false,
                onTap: _saving ? null : _save,
              ),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            _field(
              label: nameLabel,
              controller: _name,
              mandatory: widget.requireNameQuantity,
              hint: nameLabel,
              error: widget.requireNameQuantity && _name.text.trim().isEmpty
                  ? tr(context, ru: 'Укажите название товара', zh: '请填写商品名称')
                  : null,
            ),
            _field(
              label: tr(context, ru: 'Цена за штуку, ¥', zh: '单价（元）'),
              hint: tr(context, ru: '0,00', zh: '0.00'),
              controller: _price,
              mandatory: widget.requirePrice,
              error: _priceError(context),
              price: true,
            ),
            Row(
              spacing: 12,
              children: [
                Expanded(
                  child: Text(
                    widget.requireNameQuantity
                        ? '$quantityLabel *'
                        : quantityLabel,
                    style: design.text(14, FontWeight.w700, lineHeight: 18),
                  ),
                ),
                SizedBox(
                  width: 83,
                  child: Semantics(
                    label: quantityLabel,
                    child: TextField(
                      controller: _quantity,
                      enabled: !_saving,
                      keyboardType: TextInputType.number,
                      textInputAction: TextInputAction.done,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      onChanged: (_) {
                        if (_showErrors) setState(() {});
                      },
                      style: design.text(15, FontWeight.w800, lineHeight: 19),
                      decoration: cargoModalInputDecoration(design, '1')
                          .copyWith(
                            constraints: const BoxConstraints(minHeight: 44),
                            suffixText: tr(context, ru: 'шт.', zh: '件'),
                            suffixStyle: design.text(
                              13,
                              FontWeight.w600,
                              color: design.secondary,
                              lineHeight: 17,
                            ),
                          ),
                    ),
                  ),
                ),
              ],
            ),
            if (_showErrors && _invalidQuantity)
              Text(
                tr(
                  context,
                  ru: 'Укажите целое количество от 1 до 2 147 483 647',
                  zh: '数量须为 1 到 2147483647 之间的整数',
                ),
                style: design.text(
                  13,
                  FontWeight.w700,
                  color: Theme.of(context).colorScheme.error,
                ),
              ),
            if (preview != null)
              DecoratedBox(
                decoration: design.box(color: design.inset, radius: 11),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 6,
                  ),
                  child: Row(
                    spacing: 10,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(7),
                        child: SizedBox.square(dimension: 48, child: preview),
                      ),
                      Expanded(child: photoButton),
                    ],
                  ),
                ),
              )
            else
              photoButton,
            if (_showErrors && widget.requirePhoto && !_hasImage)
              Text(
                tr(context, ru: 'Нужно фото товара', zh: '请添加商品照片'),
                style: design.text(
                  13,
                  FontWeight.w700,
                  color: Theme.of(context).colorScheme.error,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
