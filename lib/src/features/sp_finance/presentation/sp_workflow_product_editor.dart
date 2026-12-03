part of 'sp_v2_purchase_detail_screen.dart';

class _SpWorkflowProductEditor extends ConsumerStatefulWidget {
  const _SpWorkflowProductEditor({
    required this.purchaseId,
    required this.item,
  });

  final int purchaseId;
  final SpV2Item item;

  @override
  ConsumerState<_SpWorkflowProductEditor> createState() =>
      _SpWorkflowProductEditorState();
}

typedef _ProductDetailsChanges = ({
  String? title,
  String? sourceUrl,
  String? sellerInfo,
  String? description,
});

class _SpWorkflowProductEditorState
    extends ConsumerState<_SpWorkflowProductEditor> {
  late final _title = TextEditingController(text: widget.item.title);
  late final _link = TextEditingController(text: widget.item.sourceUrl);
  late final _seller = TextEditingController(text: widget.item.sellerInfo);
  late final _description = TextEditingController(
    text: widget.item.description,
  );
  final _images = <_PickedSpImage>[];
  List<String>? _uploadedImages;
  bool _saving = false;
  bool _verifyBeforeRetry = false;
  String? _error;

  List<TextEditingController> get _controllers => [
    _title,
    _link,
    _seller,
    _description,
  ];

  @override
  void dispose() {
    for (final controller in _controllers) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _pickImages() async {
    final picked = await _pickSpItemImages(context);
    if (!mounted || picked.isEmpty) return;
    setState(() {
      _images.addAll(picked);
      _uploadedImages = null;
    });
  }

  String? _changedValue(TextEditingController controller, String? original) {
    final value = controller.text.trim();
    return value == (original ?? '').trim() ? null : value;
  }

  Future<SpV2Item?> _loadItem(SpV2Repository repository) async {
    final purchase = await repository.getPurchase(widget.purchaseId);
    return purchase.items
        .where((item) => item.id == widget.item.id)
        .firstOrNull;
  }

  bool _wasSaved(
    SpV2Item? item,
    _ProductDetailsChanges changes,
    List<String> mediaUrls,
  ) {
    if (item == null) return false;
    final savedUrls = item.media.map((media) => media.url).toSet();
    return (changes.title == null || changes.title == item.title) &&
        (changes.sourceUrl == null ||
            changes.sourceUrl == (item.sourceUrl ?? '')) &&
        (changes.sellerInfo == null ||
            changes.sellerInfo == (item.sellerInfo ?? '')) &&
        (changes.description == null ||
            changes.description == (item.description ?? '')) &&
        mediaUrls.every(savedUrls.contains);
  }

  Future<void> _save() async {
    if (_saving) return;
    final title = _title.text.trim();
    if (title.isEmpty || title.length > 240) {
      setState(
        () => _error = tr(
          context,
          ru: 'Укажите название товара до 240 символов.',
          zh: '请输入商品名称，最多 240 个字符。',
        ),
      );
      return;
    }
    final item = widget.item;
    final changes = (
      title: _changedValue(_title, item.title),
      sourceUrl: _changedValue(_link, item.sourceUrl),
      sellerInfo: _changedValue(_seller, item.sellerInfo),
      description: _changedValue(_description, item.description),
    );
    if (_images.isEmpty &&
        changes.title == null &&
        changes.sourceUrl == null &&
        changes.sellerInfo == null &&
        changes.description == null) {
      Navigator.of(context).pop(false);
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _saving = true;
      _error = null;
    });
    final repository = ref.read(spV2RepositoryProvider);
    var attemptedWrite = false;
    try {
      var mediaUrls =
          _uploadedImages ??
          await _uploadSpItemImages(context, repository, _images);
      if (!mounted || mediaUrls == null) return;
      _uploadedImages = mediaUrls;
      if (_verifyBeforeRetry) {
        final current = await _loadItem(repository);
        if (!mounted) return;
        if (_wasSaved(current, changes, mediaUrls)) {
          Navigator.of(context).pop(true);
          return;
        }
        final savedUrls = current?.media.map((media) => media.url).toSet();
        if (savedUrls != null) {
          mediaUrls = mediaUrls
              .where((url) => !savedUrls.contains(url))
              .toList();
        }
        _verifyBeforeRetry = false;
      }
      attemptedWrite = true;
      await repository.updateItem(
        item.id,
        title: changes.title,
        sourceUrl: changes.sourceUrl,
        sellerInfo: changes.sellerInfo,
        description: changes.description,
        mediaUrls: mediaUrls,
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      if (attemptedWrite &&
          error is DioException &&
          (error.response?.statusCode ?? 500) >= 500) {
        _verifyBeforeRetry = true;
        try {
          final current = await _loadItem(repository);
          if (!mounted) return;
          if (_wasSaved(current, changes, _uploadedImages!)) {
            Navigator.of(context).pop(true);
            return;
          }
        } catch (_) {
          // Verify again before retrying the write.
        }
      }
      if (mounted) {
        setState(
          () => _error = ErrorUtils.getErrorInfo(error).getMessage(context),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return UnsavedFormGuard(
      controllers: _controllers,
      extraState: _images.length.toString(),
      isBusy: _saving,
      child: SpFinanceModalSurface(
        icon: Icons.edit_outlined,
        title: tr(context, ru: 'Редактировать товар', zh: '编辑商品'),
        showCloseButton: false,
        keyboardAware: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16),
        body: AbsorbPointer(
          absorbing: _saving || _verifyBeforeRetry,
          child: ListView(
            padding: const EdgeInsets.only(top: 8),
            children: [
              TextField(
                controller: _title,
                textInputAction: TextInputAction.next,
                decoration: SpFinanceUi.inputDecoration(
                  context,
                  labelText: commerceText(context, 'Что купить'),
                ),
              ),
              const SizedBox(height: 10),
              _LinkTextField(
                controller: _link,
                labelText: commerceText(context, 'Ссылка на товар'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _seller,
                minLines: 2,
                maxLines: 3,
                decoration: SpFinanceUi.inputDecoration(
                  context,
                  labelText: tr(context, ru: 'Данные продавца', zh: '卖家信息'),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _description,
                minLines: 2,
                maxLines: 4,
                decoration: SpFinanceUi.inputDecoration(
                  context,
                  labelText: tr(context, ru: 'Описание товара', zh: '商品描述'),
                ),
              ),
              const SizedBox(height: 10),
              _PickedImagesBlock(
                images: _images,
                savedMedia: widget.item.media,
                onPick: _pickImages,
                onRemove: (index) => setState(() {
                  _images.removeAt(index);
                  _uploadedImages = null;
                }),
              ),
            ],
          ),
        ),
        footer: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: [
            if (_error case final error?)
              Semantics(
                liveRegion: true,
                child: Text(
                  error,
                  style: TextStyle(color: cargoProfileDanger(context)),
                ),
              ),
            ProcurementActions(
              cancelLabel: tr(context, ru: 'Отмена', zh: '取消'),
              confirmLabel: _saving
                  ? tr(context, ru: 'Сохраняем…', zh: '正在保存…')
                  : tr(context, ru: 'Сохранить', zh: '保存'),
              onCancel: _saving ? null : () => Navigator.of(context).maybePop(),
              onConfirm: _saving ? null : _save,
            ),
          ],
        ),
      ),
    );
  }
}
