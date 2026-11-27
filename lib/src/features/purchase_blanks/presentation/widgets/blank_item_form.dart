import 'package:twoalogisticcabineuser/src/core/media/authenticated_media.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/network/api_config.dart';
import '../../../../core/ui/cargo_design.dart';
import '../../../../core/ui/unsaved_changes_guard.dart';
import '../../../../core/utils/locale_text.dart';
import '../../data/purchase_blank_model.dart';
import '../../data/blank_item_save_session.dart';
import '../../../profile/presentation/cargo_profile_ui.dart';
import '../procurement_ui.dart';

typedef BlankItemPhotoPicker = Future<List<XFile>> Function();

/// Форма добавления / редактирования товара в бланке
class BlankItemForm extends StatefulWidget {
  /// Если передан — режим редактирования
  final PurchaseBlankItem? existingItem;

  /// Callback при сохранении
  final Future<void> Function({
    required String productName,
    required String productUrl,
    String? characteristics,
    required int quantity,
    required double unitPrice,
    List<Uint8List>? newPhotos,
    List<String>? newPhotoNames,
  })
  onSave;

  final VoidCallback? onCancel;
  final BlankItemPhotoPicker? photoPicker;
  final bool inSheet;

  const BlankItemForm({
    super.key,
    this.existingItem,
    required this.onSave,
    this.onCancel,
    this.photoPicker,
    this.inSheet = false,
  });

  @override
  State<BlankItemForm> createState() => _BlankItemFormState();
}

class _BlankItemFormState extends State<BlankItemForm> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _urlCtrl;
  late final TextEditingController _charCtrl;
  late final TextEditingController _qtyCtrl;
  late final TextEditingController _priceCtrl;

  final List<_PickedPhoto> _pickedPhotos = [];
  bool _isSaving = false;
  bool _isPickingPhotos = false;
  String? _saveError;
  late final List<String> _initialValues;
  List<TextEditingController> get _controllers => [
    _nameCtrl,
    _urlCtrl,
    _charCtrl,
    _qtyCtrl,
    _priceCtrl,
  ];
  bool get _hasChanges =>
      _pickedPhotos.isNotEmpty ||
      List.generate(
        _controllers.length,
        (i) => _controllers[i].text != _initialValues[i],
      ).any((v) => v);
  Future<void> _cancel() async {
    if (_isSaving || _isPickingPhotos) return;
    if (_hasChanges && !await confirmDiscardChanges(context)) return;
    if (!mounted) return;
    widget.onCancel?.call();
  }

  @override
  void initState() {
    super.initState();
    final item = widget.existingItem;
    _nameCtrl = TextEditingController(text: item?.productName ?? '');
    _urlCtrl = TextEditingController(text: item?.productUrl ?? '');
    _charCtrl = TextEditingController(text: item?.characteristics ?? '');
    _qtyCtrl = TextEditingController(
      text: item != null ? '${item.quantity}' : '1',
    );
    _priceCtrl = TextEditingController(
      text: item != null ? item.unitPrice.toStringAsFixed(2) : '',
    );
    _initialValues = _controllers.map((c) => c.text).toList();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _urlCtrl.dispose();
    _charCtrl.dispose();
    _qtyCtrl.dispose();
    _priceCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickPhotos() async {
    if (_isPickingPhotos) return;
    setState(() => _isPickingPhotos = true);
    try {
      final images =
          await (widget.photoPicker?.call() ??
              ImagePicker().pickMultiImage(
                maxWidth: 1200,
                maxHeight: 1200,
                imageQuality: 80,
              ));
      if (!mounted || images.isEmpty) return;

      for (final xFile in images) {
        final bytes = await xFile.readAsBytes();
        if (!mounted) return;
        setState(() {
          _pickedPhotos.add(_PickedPhoto(bytes: bytes, name: xFile.name));
        });
      }
    } finally {
      if (mounted) {
        setState(() => _isPickingPhotos = false);
      } else {
        _isPickingPhotos = false;
      }
    }
  }

  void _removePhoto(int index) {
    setState(() {
      _pickedPhotos.removeAt(index);
    });
  }

  Future<void> _save() async {
    if (_isSaving || !_formKey.currentState!.validate()) return;

    setState(() {
      _isSaving = true;
      _saveError = null;
    });
    try {
      await widget.onSave(
        productName: _nameCtrl.text.trim(),
        productUrl: _urlCtrl.text.trim(),
        characteristics: _charCtrl.text.trim().isEmpty
            ? null
            : _charCtrl.text.trim(),
        quantity: int.tryParse(_qtyCtrl.text.trim()) ?? 1,
        unitPrice:
            double.tryParse(_priceCtrl.text.trim().replaceAll(',', '.')) ?? 0,
        newPhotos: _pickedPhotos.isNotEmpty
            ? _pickedPhotos.map((p) => p.bytes).toList()
            : null,
        newPhotoNames: _pickedPhotos.isNotEmpty
            ? _pickedPhotos.map((p) => p.name).toList()
            : null,
      );
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saveError =
            error is BlankItemSaveFailure &&
                error.stage == BlankItemSaveStage.photo
            ? tr(
                context,
                ru: 'Товар сохранён, но не все фото загрузились. Повторите сохранение — уже загруженные фото не повторятся.',
                zh: '商品已保存，但部分照片上传失败。请重试，已上传的照片不会重复。',
              )
            : tr(
                context,
                ru: 'Не удалось сохранить товар. Введённые данные оставлены в форме. Проверьте соединение и повторите.',
                zh: '无法保存商品。已保留填写内容，请检查网络后重试。',
              );
      });
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final editing = widget.existingItem != null;
    final title = editing
        ? tr(context, ru: 'Редактировать товар', zh: '编辑商品')
        : tr(context, ru: 'Добавить товар', zh: '添加商品');
    final submitLabel = _isSaving
        ? tr(context, ru: 'Сохраняем…', zh: '正在保存…')
        : editing
        ? tr(context, ru: 'Сохранить изменения', zh: '保存更改')
        : title;
    final enabled = !_isSaving && !_isPickingPhotos;
    final fields = Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ProcurementField(
            controller: _nameCtrl,
            label: tr(context, ru: 'Название товара', zh: '商品名称 *'),
            hint: tr(
              context,
              ru: 'Например: Кроссовки Nike Air Max 90',
              zh: '例如：Nike Air Max 90运动鞋',
            ),
            validator: (v) => (v == null || v.trim().isEmpty)
                ? tr(context, ru: 'Обязательное поле', zh: '必填项')
                : null,
          ),
          const SizedBox(height: 12),

          // ── Ссылка на товар ────────────
          ProcurementField(
            controller: _urlCtrl,
            label: tr(context, ru: 'Ссылка на товар', zh: '商品链接 *'),
            hint: 'https://...',
            keyboardType: TextInputType.url,
            validator: (v) => (v == null || v.trim().isEmpty)
                ? tr(context, ru: 'Обязательное поле', zh: '必填项')
                : null,
          ),
          const SizedBox(height: 12),

          // ── Характеристики ─────────────
          ProcurementField(
            controller: _charCtrl,
            label: tr(context, ru: 'Характеристики', zh: '规格'),
            hint: tr(context, ru: 'Размер, цвет, модель...', zh: '尺寸、颜色、型号……'),
            maxLines: 3,
          ),
          const SizedBox(height: 12),

          // ── Количество + Цена ──────────
          Row(
            children: [
              Expanded(
                child: ProcurementField(
                  controller: _qtyCtrl,
                  label: tr(context, ru: 'Количество', zh: '数量'),
                  hint: '1',
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  validator: (v) {
                    final n = int.tryParse(v ?? '');
                    return (n == null || n < 1)
                        ? tr(context, ru: 'Мин. 1', zh: '至少1件')
                        : null;
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ProcurementField(
                  controller: _priceCtrl,
                  label: tr(context, ru: 'Цена за шт., ¥', zh: '单价（¥）'),
                  hint: '0.00',
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(
                      RegExp(r'^\d+[.,]?\d{0,2}'),
                    ),
                  ],
                  validator: (v) {
                    final n = double.tryParse((v ?? '').replaceAll(',', '.'));
                    return (n == null || n <= 0)
                        ? tr(context, ru: 'Укажите цену', zh: '请输入价格')
                        : null;
                  },
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),
          CargoProfileCard(
            children: [
              InkWell(
                key: const Key('blank_item_add_photos'),
                onTap: enabled ? _pickPhotos : null,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  child: Row(
                    spacing: 10,
                    children: [
                      const CargoProfileIcon('procurementPhoto'),
                      Expanded(
                        child: Text(
                          tr(context, ru: 'Добавить фото', zh: '添加图片'),
                          style: design.text(
                            15,
                            FontWeight.w800,
                            lineHeight: 19,
                          ),
                        ),
                      ),
                      CargoIcon(
                        'profileNext',
                        width: 17,
                        height: 17,
                        color: design.ink,
                      ),
                    ],
                  ),
                ),
              ),
              if (_pickedPhotos.isNotEmpty ||
                  widget.existingItem?.photoUrls.isNotEmpty == true)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final url
                          in widget.existingItem?.photoUrls ?? const <String>[])
                        _PhotoThumb(imageUrl: url),
                      for (final (index, photo) in _pickedPhotos.indexed)
                        _PhotoThumb(
                          bytes: photo.bytes,
                          onRemove: enabled ? () => _removePhoto(index) : null,
                        ),
                    ],
                  ),
                ),
            ],
          ),
          if (_saveError case final message?) ...[
            const SizedBox(height: 12),
            Text(
              message,
              style: design.text(
                13,
                FontWeight.w700,
                color: cargoProfileDanger(context),
              ),
            ),
          ],
        ],
      ),
    );
    final actions = widget.onCancel == null
        ? FilledButton(
            style: procurementFilled(context),
            onPressed: enabled ? _save : null,
            child: Text(submitLabel),
          )
        : ProcurementActions(
            cancelLabel: tr(context, ru: 'Отмена', zh: '取消'),
            confirmLabel: submitLabel,
            onCancel: enabled ? _cancel : null,
            onConfirm: enabled ? _save : null,
          );
    return UnsavedFormGuard(
      controllers: _controllers,
      extraState: '${_pickedPhotos.length}',
      isBusy: !enabled,
      child: widget.inSheet
          ? CargoProfileSheet(title: title, footer: actions, child: fields)
          : CargoProfileCard(
              children: [
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 13,
                    children: [fields, actions],
                  ),
                ),
              ],
            ),
    );
  }
}

class _PickedPhoto {
  final Uint8List bytes;
  final String name;
  const _PickedPhoto({required this.bytes, required this.name});
}

// ── Миниатюра фото ─────────────────────────────────────────

class _PhotoThumb extends StatelessWidget {
  final String? imageUrl;
  final Uint8List? bytes;
  final VoidCallback? onRemove;

  const _PhotoThumb({this.imageUrl, this.bytes, this.onRemove});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 82,
      height: 82,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: imageUrl != null
                  ? AuthenticatedImage.network(
                      ApiConfig.getMediaUrl(imageUrl!),
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => Container(
                        color: Colors.white,
                        child: Icon(
                          Icons.broken_image_rounded,
                          color: CargoDesign(context).secondary,
                        ),
                      ),
                    )
                  : Image.memory(bytes!, fit: BoxFit.cover),
            ),
          ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.88),
                  width: 2,
                ),
              ),
            ),
          ),
          if (onRemove != null)
            Positioned(
              top: -6,
              right: -6,
              child: GestureDetector(
                onTap: onRemove,
                child: Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: const Color(0xFFE53935),
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2),
                  ),
                  child: const Icon(
                    Icons.close_rounded,
                    size: 14,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
