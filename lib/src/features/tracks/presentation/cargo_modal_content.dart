part of 'tracks_screen.dart';

typedef _SavedCargoProduct = ({String name, int quantity, List<String> images});

class _CargoTaskStatus extends StatelessWidget {
  const _CargoTaskStatus({
    required this.text,
    required this.status,
    this.verticalPadding = 5,
  });

  final String text, status;
  final double verticalPadding;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final (tone, lightFill) = switch (status) {
      'pending' || 'new' => ('return_requested', const Color(0xFFFFF0D1)),
      'assigned' ||
      'in_progress' ||
      'at_warehouse' => ('pending', const Color(0xFFE1EFFB)),
      'completed' => ('delivered', const Color(0xFFDEF1E5)),
      _ => ('', design.muted),
    };
    final ink = design.statusInk(tone);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: design.dark ? ink.withValues(alpha: 0.13) : lightFill,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 9, vertical: verticalPadding),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 6,
          children: [
            SizedBox.square(
              dimension: 6,
              child: DecoratedBox(
                decoration: BoxDecoration(color: ink, shape: BoxShape.circle),
              ),
            ),
            Flexible(
              child: Text(
                text,
                style: design.text(
                  13,
                  FontWeight.w800,
                  color: ink,
                  lineHeight: 17,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// 46–48 dp square crops. Allow up to 2:1 photos to fill the shorter edge
// at device resolution, including when the server returns the original.
int _cargoPreviewPixels(BuildContext context) =>
    (96 * MediaQuery.devicePixelRatioOf(context)).ceil().clamp(120, 360);

Widget _cargoPreview(BuildContext context, String url) {
  final size = _cargoPreviewPixels(context);
  return AppCachedMediaImage(
    url: url,
    fit: BoxFit.cover,
    memCacheWidth: size,
    memCacheHeight: size,
  );
}

class _CargoTrackProductEditor extends StatefulWidget {
  const _CargoTrackProductEditor({
    required this.trackCode,
    required this.name,
    required this.quantity,
    required this.imageUrl,
    required this.onSave,
  });

  final String trackCode, name;
  final int? quantity;
  final String? imageUrl;
  final Future<List<String>?> Function(String name, int quantity, XFile? image)
  onSave;

  @override
  State<_CargoTrackProductEditor> createState() =>
      _CargoTrackProductEditorState();
}

class _CargoTrackProductEditorState extends State<_CargoTrackProductEditor> {
  late final _name = TextEditingController(text: widget.name);
  late final _quantity = TextEditingController(
    text: (widget.quantity ?? 1).toString(),
  );
  XFile? _selectedImage;
  Future<Uint8List>? _previewBytes;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _quantity.dispose();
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
    final quantity = int.tryParse(_quantity.text.trim()) ?? 1;
    FocusScope.of(context).unfocus();
    setState(() => _saving = true);
    final images = await widget.onSave(name, quantity, _selectedImage);
    if (!mounted) return;
    setState(() => _saving = false);
    if (images != null) {
      Navigator.of(context).pop<_SavedCargoProduct>((
        name: name,
        quantity: quantity,
        images: images,
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final nameLabel = tr(context, ru: 'Название товара', zh: '商品名称');
    final quantityLabel = tr(context, ru: 'Количество', zh: '数量');
    final file = _selectedImage;
    final imageUrl = widget.imageUrl;
    final hasImage = file != null || imageUrl != null;
    final photoLabel = hasImage
        ? tr(context, ru: 'Заменить фото', zh: '更换照片')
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
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 6,
              children: [
                Text(
                  nameLabel,
                  style: design.text(
                    13,
                    FontWeight.w700,
                    lineHeight: 17,
                    color: design.secondary,
                  ),
                ),
                Semantics(
                  label: nameLabel,
                  child: TextField(
                    controller: _name,
                    enabled: !_saving,
                    textInputAction: TextInputAction.next,
                    style: design.text(15, FontWeight.w700, lineHeight: 19),
                    decoration: cargoModalInputDecoration(design, nameLabel)
                        .copyWith(
                          constraints: const BoxConstraints(minHeight: 41),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 11,
                          ),
                        ),
                  ),
                ),
              ],
            ),
            Row(
              spacing: 12,
              children: [
                Expanded(
                  child: Text(
                    quantityLabel,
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
          ],
        ),
      ),
    );
  }
}

class _CargoPanel extends StatelessWidget {
  const _CargoPanel({required this.children, this.inset = false});

  final List<Widget> children;
  final bool inset;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final panel = Material(
      color: inset ? design.inset : design.surface,
      clipBehavior: Clip.antiAlias,
      borderOnForeground: design.bubble,
      shape: RoundedRectangleBorder(
        borderRadius: design.corners(15, 24),
        side: BorderSide(color: design.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
    return design.withCardShadow(panel);
  }
}

class _CargoDivider extends StatelessWidget {
  const _CargoDivider();

  @override
  Widget build(BuildContext context) => Divider(
    height: 1,
    thickness: 1,
    indent: 12,
    endIndent: 12,
    color: CargoDesign(context).border,
  );
}

class _CargoModalRow extends StatelessWidget {
  const _CargoModalRow({
    super.key,
    required this.title,
    this.description,
    this.leading,
    this.trailing,
    this.selected = false,
    this.searchMatch = false,
    this.onTap,
    this.height = 44,
    this.danger = false,
  });

  final String title;
  final String? description;
  final Widget? leading, trailing;
  final bool selected;
  final bool searchMatch;
  final VoidCallback? onTap;
  final double height;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final row = Ink(
      color: searchMatch
          ? Color.alphaBlend(
              design.accent.withValues(alpha: design.dark ? 0.24 : 0.14),
              design.surface,
            )
          : selected
          ? design.muted
          : null,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: height),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            child: Row(
              spacing: 8,
              children: [
                if (leading case final icon?) icon,
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 2,
                    children: [
                      Text(
                        title,
                        style: design.text(
                          15,
                          FontWeight.w800,
                          color: danger
                              ? design.statusInk('returned')
                              : design.ink,
                          lineHeight: 20,
                        ),
                      ),
                      if (description case final text?)
                        Text(
                          text,
                          style: design.text(
                            13,
                            FontWeight.w600,
                            color: design.secondary,
                            lineHeight: 17,
                          ),
                        ),
                    ],
                  ),
                ),
                if (trailing case final action?) action,
              ],
            ),
          ),
        ),
      ),
    );
    return searchMatch
        ? Semantics(
            hint: tr(context, ru: 'Совпадение с поиском', zh: '匹配搜索'),
            child: row,
          )
        : row;
  }
}

class _CargoFactRow extends StatelessWidget {
  const _CargoFactRow(this.label, this.value);
  final String label, value;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 36),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          spacing: 8,
          children: [
            Expanded(
              flex: 3,
              child: Text(
                label,
                style: design.text(
                  13,
                  FontWeight.w600,
                  color: design.secondary,
                  lineHeight: 18,
                ),
              ),
            ),
            Expanded(
              flex: 2,
              child: Text(
                value,
                textAlign: TextAlign.end,
                style: design.text(14, FontWeight.w700, lineHeight: 18),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CargoModalSwitch extends StatelessWidget {
  const _CargoModalSwitch({
    required this.value,
    required this.label,
    required this.onChanged,
  });

  final bool value;
  final String label;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    void toggle() => onChanged(!value);
    return Semantics(
      label: label,
      toggled: value,
      onTap: toggle,
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: toggle,
        child: SizedBox.square(
          dimension: 44,
          child: Center(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              width: 36,
              height: 22,
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                color: value ? design.accent : design.muted,
                border: Border.all(
                  color: value ? design.accent : design.border,
                ),
                borderRadius: BorderRadius.circular(11),
              ),
              child: AnimatedAlign(
                duration: const Duration(milliseconds: 160),
                alignment: value ? Alignment.centerRight : Alignment.centerLeft,
                child: const DecoratedBox(
                  decoration: BoxDecoration(
                    color: Color(0xFFFFFDFA),
                    shape: BoxShape.circle,
                  ),
                  child: SizedBox.square(dimension: 16),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

String _assemblyDescriptionHint(BuildContext context, List<TrackItem> tracks) {
  if (tracks.isEmpty) {
    return tr(
      context,
      ru: 'Для этого тарифа укажите, какие товары входят в сборку.',
      zh: '此运价需要填写整单商品描述。',
    );
  }
  if (tracks.length == 1) {
    final code = tracks.single.code;
    return tr(
      context,
      ru: 'В треке $code не указан товар. Опишите, что входит в сборку.',
      zh: '运单 $code 缺少商品名称，请填写整单商品描述。',
    );
  }
  final codes = tracks.take(3).map((t) => t.code).join(', ');
  final more = tracks.length - 3;
  final shortList = more > 0
      ? tr(
          context,
          ru: '$codes и ещё $more',
          zh: '$codes 等共 ${tracks.length} 个运单',
        )
      : codes;
  return tr(
    context,
    ru: 'Не указаны товары в треках $shortList. Введите общее описание для сборки.',
    zh: '$shortList 缺少商品名称，请填写整单商品描述。',
  );
}

class _CargoLabeledField extends StatelessWidget {
  const _CargoLabeledField({
    required this.label,
    required this.hint,
    required this.controller,
    required this.onChanged,
    this.focusNode,
    this.numeric = false,
    this.requiredEmpty = false,
    this.singleLine = false,
    this.enabled = true,
  });

  final FocusNode? focusNode;
  final String label, hint;
  final TextEditingController controller;
  final ValueChanged<String>? onChanged;
  final bool numeric, requiredEmpty, singleLine, enabled;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 5,
      children: [
        Text(
          label,
          style: design.text(
            13,
            FontWeight.w700,
            color: design.secondary,
            lineHeight: 17,
          ),
        ),
        Semantics(
          label: label,
          child: TextField(
            controller: controller,
            focusNode: focusNode,
            enabled: enabled,
            keyboardType: numeric
                ? TextInputType.number
                : singleLine
                ? TextInputType.text
                : TextInputType.multiline,
            minLines: numeric || singleLine ? 1 : 2,
            maxLines: numeric || singleLine ? 1 : 4,
            inputFormatters: numeric
                ? [FilteringTextInputFormatter.digitsOnly]
                : null,
            onChanged: onChanged,
            onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
            style: design.text(14, FontWeight.w700, lineHeight: 18),
            decoration: cargoModalInputDecoration(
              design,
              hint,
              numeric: numeric,
              requiredEmpty: requiredEmpty,
            ),
          ),
        ),
      ],
    );
  }
}
