import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import '../../../core/ui/app_colors.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/utils/locale_text.dart';
import '../data/otcommerce_catalog.dart';
import '../data/otcommerce_store_api.dart';
import '../domain/otcommerce_product.dart';
import 'otcommerce_photo_crop_page.dart';

typedef OtcommercePickImage = Future<XFile?> Function(ImageSource source);
final otcommerceImagePickerProvider = Provider<OtcommercePickImage>((ref) {
  final picker = ImagePicker();
  return (source) => picker.pickImage(
    source: source,
    imageQuality: 85,
    maxWidth: 2048,
    maxHeight: 2048,
  );
});

typedef OtcommerceEditImage =
    Future<XFile?> Function(BuildContext context, XFile image);
final otcommercePhotoEditorProvider = Provider<OtcommerceEditImage>(
  (ref) => (context, image) {
    final container = ProviderScope.containerOf(context, listen: false);
    return Navigator.of(context, rootNavigator: true).push<XFile>(
      MaterialPageRoute(
        builder: (_) => UncontrolledProviderScope(
          container: container,
          child: OtcommercePhotoCropPage(source: image),
        ),
      ),
    );
  },
);

class OtcommerceImageSearchSheet extends ConsumerStatefulWidget {
  const OtcommerceImageSearchSheet({
    super.key,
    required this.provider,
    this.sort = 'default',
    this.minPriceRub,
    this.maxPriceRub,
  });
  final OtcommerceMarketplace? provider;
  final String sort;
  final double? minPriceRub, maxPriceRub;
  @override
  ConsumerState<OtcommerceImageSearchSheet> createState() =>
      _ImageSearchState();
}

class _ImageSearchState extends ConsumerState<OtcommerceImageSearchSheet> {
  XFile? _image;
  bool _busy = false;
  bool _picking = false;
  bool _uploading = false;
  String? _error;
  bool get _active => mounted && (ModalRoute.of(context)?.isCurrent ?? false);
  Future<void> _choose(ImageSource source) async {
    if (_busy) return;
    final identity = ref.read(otcommerceIdentityProvider);
    if (kDebugMode) {
      debugPrint('[StorePhoto] picker-start source=${source.name}');
    }
    setState(() {
      _busy = true;
      _picking = true;
      _error = null;
    });
    try {
      // Commit the pop guard before presenting the native camera/gallery.
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted || !_active) return;
      if (identity != ref.read(otcommerceIdentityProvider)) return;
      final image = await ref.read(otcommerceImagePickerProvider)(source);
      if (kDebugMode) {
        debugPrint(
          '[StorePhoto] picker-return mounted=$mounted active=$_active image=${image != null}',
        );
      }
      if (!mounted || !_active) return;
      if (identity != ref.read(otcommerceIdentityProvider)) return;
      if (image == null) {
        setState(() {
          _busy = false;
          _picking = false;
        });
        return;
      }
      setState(() => _picking = false);
      final edited = await ref.read(otcommercePhotoEditorProvider)(
        context,
        image,
      );
      if (!mounted || !_active) return;
      if (identity != ref.read(otcommerceIdentityProvider)) {
        Navigator.pop(context);
        return;
      }
      if (edited == null) {
        setState(() => _busy = false);
        return;
      }
      _image = edited;
      await _upload();
      if (!mounted || !_active) return;
    } catch (error) {
      if (kDebugMode) {
        debugPrint('[StorePhoto] picker-error type=${error.runtimeType}');
      }
      if (!mounted || !_active) return;
      if (identity != ref.read(otcommerceIdentityProvider)) return;
      setState(() {
        _busy = false;
        _picking = false;
        _error = tr(
          context,
          ru: 'Не удалось открыть фотографию. Проверьте доступ к камере и галерее.',
          zh: '无法打开照片，请检查相机和相册权限。',
        );
      });
    }
  }

  Future<void> _upload() async {
    if (_uploading || _image == null) return;
    _uploading = true;
    if (kDebugMode) {
      debugPrint('[StorePhoto] upload-start');
    }
    final identity = ref.read(otcommerceIdentityProvider);
    setState(() {
      _busy = true;
      _picking = false;
      _error = null;
    });
    try {
      final result = await ref
          .read(otcommerceCatalogProvider)
          .photoSearch(
            provider: widget.provider,
            image: _image!,
            unified: true,
            sort: widget.sort,
            minPriceRub: widget.minPriceRub,
            maxPriceRub: widget.maxPriceRub,
            language: isZh(context) ? 'zh' : 'ru',
            isCurrent: () =>
                _active && identity == ref.read(otcommerceIdentityProvider),
          );
      if (kDebugMode) {
        debugPrint(
          '[StorePhoto] upload-return mounted=$mounted active=$_active items=${result.items.length} photo=${result.photoToken != null} partial=${result.partial}',
        );
      }
      if (!mounted || !_active) return;
      if (identity != ref.read(otcommerceIdentityProvider)) return;
      final canContinue =
          result.hasMore &&
          result.nextCursor != null &&
          result.photoToken != null;
      if (result.items.isEmpty &&
          (result.unavailableReason != null ||
              result.partial && !canContinue)) {
        setState(() {
          _busy = false;
          _error = tr(
            context,
            ru: 'Поиск по фото временно недоступен. Попробуйте ещё раз.',
            zh: '图片搜索暂时不可用，请重试。',
          );
        });
        return;
      }
      Navigator.pop(context, result);
    } catch (error) {
      if (kDebugMode) {
        debugPrint('[StorePhoto] upload-error type=${error.runtimeType}');
      }
      if (!mounted || !_active) return;
      if (identity != ref.read(otcommerceIdentityProvider)) return;
      setState(() {
        _busy = false;
        _error = tr(
          context,
          ru: error is FormatException
              ? 'Выберите фотографию JPG, PNG или WebP размером до 5 МБ.'
              : 'Не удалось выполнить поиск по фото. Попробуйте ещё раз.',
          zh: error is FormatException
              ? '请选择小于5MB的JPG、PNG或WebP照片。'
              : '图片搜索失败，请重试。',
        );
      });
    } finally {
      _uploading = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    ref.listen(otcommerceIdentityProvider, (previous, next) {
      if (previous != next && _active) {
        if (kDebugMode) debugPrint('[StorePhoto] identity-close');
        Navigator.pop(context);
      }
    });
    return PopScope(
      canPop: !_picking,
      onPopInvokedWithResult: (didPop, result) {
        if (kDebugMode) {
          debugPrint(
            '[StorePhoto] pop didPop=$didPop picking=$_picking busy=$_busy result=${result != null}',
          );
        }
      },
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const CargoSheetHandle(),
            Text(
              tr(context, ru: 'Поиск по фото', zh: '以图搜图'),
              style: design.text(24, FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Text(
              tr(
                context,
                ru: 'Сфотографируйте товар или выберите снимок из галереи.',
                zh: '拍摄商品或从相册选择照片。',
              ),
              style: TextStyle(color: context.appSecondaryInk),
            ),
            const SizedBox(height: 18),
            if (_busy)
              Semantics(
                liveRegion: true,
                child: SizedBox(
                  height: 160,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      CircularProgressIndicator(color: context.brandPrimary),
                      const SizedBox(height: 18),
                      Text(
                        _picking
                            ? tr(
                                context,
                                ru: 'Открываем фотографию…',
                                zh: '正在打开照片…',
                              )
                            : tr(
                                context,
                                ru: 'Ищем похожие товары…',
                                zh: '正在搜索相似商品…',
                              ),
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                ),
              )
            else ...[
              Material(
                type: MaterialType.transparency,
                child: ListTile(
                  tileColor: design.surface,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(color: design.border),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 4,
                  ),
                  leading: Icon(
                    Icons.camera_alt_outlined,
                    color: context.brandInk,
                  ),
                  title: Text(tr(context, ru: 'Сделать фото', zh: '拍照')),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => _choose(ImageSource.camera),
                ),
              ),
              const SizedBox(height: 8),
              Material(
                type: MaterialType.transparency,
                child: ListTile(
                  tileColor: design.surface,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(color: design.border),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 4,
                  ),
                  leading: Icon(
                    Icons.photo_library_outlined,
                    color: context.brandInk,
                  ),
                  title: Text(
                    tr(context, ru: 'Выбрать из галереи', zh: '从相册选择'),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => _choose(ImageSource.gallery),
                ),
              ),
            ],
            if (_error != null && !_busy) ...[
              const SizedBox(height: 12),
              Text(_error!, style: TextStyle(color: context.appSecondaryInk)),
              if (_image != null)
                TextButton(
                  onPressed: _upload,
                  child: Text(tr(context, ru: 'Повторить поиск', zh: '重试搜索')),
                ),
            ],
            const SizedBox(height: 12),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(tr(context, ru: 'Отмена', zh: '取消')),
            ),
          ],
        ),
      ),
    );
  }
}
