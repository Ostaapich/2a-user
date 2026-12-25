import 'dart:math' as math;

import '../../../core/services/analytics_service.dart';
import 'package:twoalogisticcabineuser/src/features/training/presentation/training_target.dart';
import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/ui/cargo_design.dart';
import '../../../core/ui/app_toast.dart';
import '../../../core/utils/locale_text.dart';
import '../../clients/application/client_codes_controller.dart';
import '../data/self_buyout_models.dart';
import '../data/self_buyout_service.dart';
import 'self_buyout_ui.dart';

const _imgExt = ['jpg', 'jpeg', 'png', 'webp', 'heic', 'heif'];

String _mimeForExt(String ext) {
  switch (ext.toLowerCase()) {
    case 'jpg':
    case 'jpeg':
      return 'image/jpeg';
    case 'png':
      return 'image/png';
    case 'webp':
      return 'image/webp';
    case 'heic':
      return 'image/heic';
    case 'heif':
      return 'image/heif';
    default:
      return 'application/octet-stream';
  }
}

// Money follows computeSelfBuyoutAmounts on the server.
double _roundingTolerance(double value) =>
    2.220446049250313e-16 * math.max(1, value.abs()) * 4;

double _floorWhole(double value) =>
    (value + _roundingTolerance(value)).floorToDouble();

double _roundRublesUp(double rubles) =>
    (rubles - _roundingTolerance(rubles)).ceilToDouble();

String _formatAmount(double value) => value
    .toStringAsFixed(2)
    .replaceFirst(RegExp(r'\.00$'), '')
    .replaceFirst(RegExp(r'(\.\d)0$'), r'$1');

/// Модалка создания заявки самовыкупа. Возвращает созданную заявку (pop).
class SelfBuyoutCreateSheet extends ConsumerStatefulWidget {
  final SelfBuyoutAvailability? availability;
  final SelfBuyoutRequest? correctionRequest;
  final bool? alipayTopUpExperienced;

  const SelfBuyoutCreateSheet({
    super.key,
    required this.availability,
    this.alipayTopUpExperienced,
  }) : correctionRequest = null;

  const SelfBuyoutCreateSheet.correctRequisites({
    super.key,
    required this.correctionRequest,
  }) : availability = null,
       alipayTopUpExperienced = null,
       assert(correctionRequest != null);

  @override
  ConsumerState<SelfBuyoutCreateSheet> createState() =>
      _SelfBuyoutCreateSheetState();
}

class _SelfBuyoutCreateSheetState extends ConsumerState<SelfBuyoutCreateSheet> {
  @override
  void initState() {
    super.initState();
    if (widget.correctionRequest == null) {
      AnalyticsService.trackFunnel(
        WorkflowAction.selfBuyoutCreate,
        WorkflowStage.viewed,
      );
    }
  }

  final _cnyCtrl = TextEditingController();
  final _rubCtrl = TextEditingController();
  bool _syncing = false;
  String _enteredIn = 'cny';

  Uint8List? _fileBytes;
  String? _fileName;
  String? _fileMime;
  bool _warningAccepted = false;
  bool _submitting = false;

  double get _rate =>
      widget.correctionRequest?.clientCnyRubRate ??
      widget.availability?.clientCnyRubRate ??
      0;

  bool get _isCorrection => widget.correctionRequest != null;

  double? get _effectiveMaxCny {
    final availability = widget.availability;
    if (availability == null || !availability.firstExchangeActive) return null;
    if (availability.maxCny != null) return availability.maxCny;
    return widget.alipayTopUpExperienced == false
        ? availability.firstExchangeInexperiencedMaxCny
        : null;
  }

  @override
  void dispose() {
    _cnyCtrl.dispose();
    _rubCtrl.dispose();
    super.dispose();
  }

  void _onCnyChanged(String v) {
    if (_syncing) return;
    _enteredIn = 'cny';
    final cny = double.tryParse(v.replaceAll(',', '.')) ?? 0;
    _syncing = true;
    _rubCtrl.text = cny.isFinite && cny > 0 && _rate > 0
        ? _roundRublesUp(_floorWhole(cny) * _rate)
              .toStringAsFixed(2)
              .replaceFirst(
                '.',
                const {'zh', 'en'}.contains(AppCopy.languageOf(context))
                    ? '.'
                    : ',',
              )
        : '';
    _syncing = false;
    setState(() {});
  }

  void _onRubChanged(String v) {
    if (_syncing) return;
    _enteredIn = 'rub';
    final rub = double.tryParse(v.replaceAll(',', '.')) ?? 0;
    _syncing = true;
    _cnyCtrl.text = rub.isFinite && rub > 0 && _rate > 0
        ? _floorWhole(_roundRublesUp(rub) / _rate).toStringAsFixed(0)
        : '';
    _syncing = false;
    setState(() {});
  }

  Future<void> _setPickedImage({
    required Uint8List bytes,
    required String fileName,
  }) async {
    final ext = fileName.split('.').last.toLowerCase();
    if (!_imgExt.contains(ext)) {
      if (!mounted) return;
      AppToast.showCargo(
        context,
        tr(context, ru: 'Неподдерживаемый формат изображения', zh: '不支持的格式'),
        isError: true,
      );
      return;
    }
    if (!mounted) return;
    setState(() {
      _fileBytes = bytes;
      _fileName = fileName;
      _fileMime = _mimeForExt(ext);
    });
  }

  Future<void> _pickImageFromFiles() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: _imgExt,
        withData: true,
      );
      if (result == null || result.files.isEmpty) return;
      if (!mounted) return;
      final f = result.files.first;
      final bytes = f.bytes ?? await f.xFile.readAsBytes();
      if (!mounted) return;
      final ext = (f.extension ?? f.name.split('.').last).toLowerCase();
      final fileName = f.name.contains('.') ? f.name : '${f.name}.$ext';
      await _setPickedImage(bytes: bytes, fileName: fileName);
    } catch (_) {
      if (mounted) {
        AppToast.showCargo(
          context,
          tr(context, ru: 'Не удалось выбрать файл', zh: '无法选择文件'),
          isError: true,
        );
      }
    }
  }

  Future<void> _pickImageFromPhotos() async {
    try {
      final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
      if (picked == null) return;
      if (!mounted) return;
      final bytes = await picked.readAsBytes();
      if (!mounted) return;
      await _setPickedImage(bytes: bytes, fileName: picked.name);
    } catch (_) {
      if (mounted) {
        AppToast.showCargo(
          context,
          tr(context, ru: 'Не удалось выбрать фото', zh: '无法选择照片'),
          isError: true,
        );
      }
    }
  }

  Future<void> _pickImage() async {
    FocusScope.of(context).unfocus();
    final fromPhotos = await showSelfBuyoutSheet<bool>(
      context,
      (sheetContext) => SelfBuyoutSheet(
        title: tr(
          sheetContext,
          ru: 'Приложить QR или реквизиты',
          zh: '上传二维码或收款信息',
        ),
        body: SelfBuyoutPanel(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              SelfBuyoutSourceRow(
                asset: 'Photo',
                title: tr(sheetContext, ru: 'Выбрать из фото', zh: '从相册选择'),
                onTap: () => Navigator.of(sheetContext).pop(true),
              ),
              Divider(
                height: 1,
                indent: 12,
                endIndent: 12,
                color: CargoDesign(sheetContext).border,
              ),
              SelfBuyoutSourceRow(
                asset: 'Folder',
                title: tr(sheetContext, ru: 'Выбрать из файлов', zh: '从文件选择'),
                onTap: () => Navigator.of(sheetContext).pop(false),
              ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || fromPhotos == null) return;
    if (fromPhotos) {
      await _pickImageFromPhotos();
    } else {
      await _pickImageFromFiles();
    }
  }

  String? _validate() {
    if (_isCorrection) {
      if (_fileBytes == null) {
        return tr(
          context,
          ru: 'Приложите новое изображение QR или реквизитов',
          zh: '请上传新的二维码或收款信息图片',
        );
      }
      return null;
    }

    final cny = double.tryParse(_cnyCtrl.text.replaceAll(',', '.')) ?? 0;
    final rub = double.tryParse(_rubCtrl.text.replaceAll(',', '.')) ?? 0;
    if (!cny.isFinite || !rub.isFinite || cny <= 0 || rub <= 0) {
      return tr(context, ru: 'Введите сумму', zh: '请输入金额');
    }
    final availability = widget.availability!;
    if (availability.isBelowMinimum(cny)) {
      final min = availability.minCny!;
      return tr(
        context,
        ru: 'Минимальная сумма самовыкупа — ${_formatAmount(min)} ¥',
        en: 'Minimum amount of self-purchase — ${_formatAmount(min)} ¥',
        be: 'Мінімальная сума самавыкупу - ${_formatAmount(min)} ¥',
        zh: '自助代购最低金额为 ${_formatAmount(min)} ¥',
      );
    }
    if (_effectiveMaxCny != null && cny > _effectiveMaxCny!) {
      return tr(
        context,
        ru: 'Для первого пополнения максимальная сумма — ${_formatAmount(_effectiveMaxCny!)} ¥',
        en: 'For the first replenishment, the maximum amount - ${_formatAmount(_effectiveMaxCny!)} ¥',
        be: 'Для першага папаўнення максімальная сума - ${_formatAmount(_effectiveMaxCny!)} ¥',
        zh: '首次充值最高金额为 ${_formatAmount(_effectiveMaxCny!)} ¥',
      );
    }
    final activeCodeId = ref.read(activeClientCodeIdProvider);
    if (activeCodeId == null) {
      return tr(
        context,
        ru: 'Выберите код клиента в верхнем меню',
        zh: '请在顶部菜单选择客户代码',
      );
    }
    if (_fileBytes == null) {
      return tr(
        context,
        ru: 'Приложите изображение QR или реквизитов',
        zh: '请上传二维码或收款信息图片',
      );
    }
    if (!_warningAccepted) {
      return tr(context, ru: 'Подтвердите условия', zh: '请确认条款');
    }
    return null;
  }

  Future<void> _submit() async {
    if (_submitting) return;
    final err = _validate();
    if (err != null) {
      AppToast.showCargo(context, err, isError: true);
      return;
    }
    setState(() => _submitting = true);
    try {
      final service = ref.read(selfBuyoutServiceProvider);
      final correctionRequest = widget.correctionRequest;
      final result = correctionRequest != null
          ? await service.correctTransferRequisites(
              requestId: correctionRequest.id,
              fileBytes: _fileBytes!,
              fileName: _fileName!,
              fileMime: _fileMime!,
            )
          : await service.createRequest(
              clientCodeId: ref.read(activeClientCodeIdProvider)!,
              amountEnteredIn: _enteredIn,
              amount: _enteredIn == 'cny'
                  ? double.parse(_cnyCtrl.text.replaceAll(',', '.'))
                  : double.parse(_rubCtrl.text.replaceAll(',', '.')),
              warningAccepted: true,
              alipayTopUpExperienced: widget.alipayTopUpExperienced,
              fileBytes: _fileBytes!,
              fileName: _fileName!,
              fileMime: _fileMime!,
            );
      if (!mounted) return;
      Navigator.of(context).pop(result);
    } on DioException catch (e) {
      if (!mounted) return;
      setState(() => _submitting = false);
      final data = e.response?.data is Map
          ? e.response?.data as Map
          : const <dynamic, dynamic>{};
      final code = data['code']?.toString();
      final serverMinCny = (data['minCny'] as num?)?.toDouble();
      final serverMaxCny = (data['maxCny'] as num?)?.toDouble();
      final exchangeAccessError =
          widget.availability?.exchangeAccessManaged == true
          ? selfBuyoutExchangeAccessMessage(context, data['reason']?.toString())
          : null;
      if (exchangeAccessError != null) {
        ref.invalidate(selfBuyoutAvailabilityProvider);
      }
      final reason =
          code == 'SELF_BUYOUT_AMOUNT_BELOW_MINIMUM' && serverMinCny != null
          ? tr(
              context,
              ru: 'Минимальная сумма самовыкупа — ${_formatAmount(serverMinCny)} ¥',
              en: 'Minimum amount of self-purchase — ${_formatAmount(serverMinCny)} ¥',
              be: 'Мінімальная сума самавыкупу - ${_formatAmount(serverMinCny)} ¥',
              zh: '自助代购最低金额为 ${_formatAmount(serverMinCny)} ¥',
            )
          : code == 'FIRST_SELF_BUYOUT_AMOUNT_ABOVE_MAXIMUM' &&
                serverMaxCny != null
          ? tr(
              context,
              ru: 'Для первого пополнения максимальная сумма — ${_formatAmount(serverMaxCny)} ¥',
              en: 'For the first replenishment, the maximum amount - ${_formatAmount(serverMaxCny)} ¥',
              be: 'Для першага папаўнення максімальная сума - ${_formatAmount(serverMaxCny)} ¥',
              zh: '首次充值最高金额为 ${_formatAmount(serverMaxCny)} ¥',
            )
          : code == 'REQUEST_IN_PROGRESS'
          ? tr(
              context,
              ru: 'Заявка ещё создаётся. Повторите через несколько секунд — повтор не создаст новую заявку.',
              zh: '申请正在创建。请稍后重试，重复操作不会新建申请。',
            )
          : (e.response == null || (e.response?.statusCode ?? 0) >= 500) &&
                !_isCorrection
          ? tr(
              context,
              ru: 'Не удалось подтвердить создание заявки. Повторите с теми же данными — повтор не создаст дубликат.',
              zh: '无法确认申请是否创建成功。请使用相同数据重试，不会重复创建。',
            )
          : null;
      AppToast.showCargo(
        context,
        exchangeAccessError ??
            reason ??
            (_isCorrection
                ? tr(
                    context,
                    ru: 'Не удалось обновить реквизиты',
                    zh: '无法更新收款信息',
                  )
                : tr(context, ru: 'Не удалось создать заявку', zh: '无法创建申请')),
        isError: true,
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _submitting = false);
      AppToast.showCargo(
        context,
        tr(
          context,
          ru: 'Не удалось завершить запрос. Данные сохранены в форме, попробуйте ещё раз.',
          zh: '无法完成请求。表单数据已保留，请重试。',
        ),
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final availability = widget.availability;
    final request = widget.correctionRequest;
    ref.watch(activeClientCodeIdProvider);
    return SelfBuyoutSheet(
      title: _isCorrection
          ? tr(context, ru: 'Исправить реквизиты', zh: '修改收款信息')
          : tr(context, ru: 'Новая заявка', zh: '新建申请'),
      subtitle:
          request?.requestNumber ?? tr(context, ru: 'Самовыкуп', zh: '自助代购'),
      keyboardAware: true,
      trainingDismiss: true,
      busy: _submitting,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          if (request != null) ...[
            SelfBuyoutNotice(
              title: tr(context, ru: 'Оплата уже подтверждена', zh: '付款已确认'),
              description:
                  '${formatSelfBuyoutMoney(context, request.requestedCnyAmount)} ¥ · ${formatSelfBuyoutMoney(context, request.paymentRubAmount)} ₽',
              asset: 'Check',
              tone: SelfBuyoutTone.success,
            ),
            Text(
              tr(
                context,
                ru: 'Загрузите корректные реквизиты. Заявка вернётся партнёру на рассмотрение без повторной оплаты.',
                zh: '上传正确的收款信息。申请将重新提交审核，无需再次付款。',
              ),
              style: design.text(13, FontWeight.w600, lineHeight: 18),
            ),
          ] else ...[
            SelfBuyoutNotice(
              key: const ValueKey('self-buyout-individual-only-notice'),
              title: tr(context, ru: 'Только для физических лиц', zh: '仅限个人'),
              description: tr(
                context,
                ru: 'Если вы ИП, напишите менеджеру в чат поддержки.',
                zh: '如果您是个体工商户，请在客服聊天中联系经理。',
              ),
              asset: 'User',
            ),
            if (_effectiveMaxCny case final max?)
              SelfBuyoutNotice(
                title: tr(
                  context,
                  ru: 'Лимит первого пополнения · ${_formatAmount(max)} ¥',
                  en: 'Limited of first replenishment · ${_formatAmount(max)} ¥',
                  be: 'Ліміт першага папаўнення · ${_formatAmount(max)} ¥',
                  zh: '首次充值限额 · ${_formatAmount(max)} ¥',
                ),
                description: tr(
                  context,
                  ru: 'Для клиентов, которые ещё не пополняли Alipay три раза.',
                  zh: '适用于支付宝充值未满三次的客户。',
                ),
                tone: SelfBuyoutTone.warning,
              ),
            _amountPanel(),
          ],
          _requisitesPanel(),
          if (availability != null) _termsPanel(availability),
        ],
      ),
      footer: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          if (!_isCorrection)
            TrainingTarget(
              id: 'selfbuyout.terms',
              child: MergeSemantics(
                child: InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: _submitting
                      ? null
                      : () => setState(
                          () => _warningAccepted = !_warningAccepted,
                        ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 38),
                    child: Row(
                      spacing: 8,
                      children: [
                        SizedBox(
                          width: 24,
                          height: 38,
                          child: Checkbox(
                            value: _warningAccepted,
                            onChanged: _submitting
                                ? null
                                : (value) => setState(
                                    () => _warningAccepted = value ?? false,
                                  ),
                            visualDensity: VisualDensity.compact,
                            materialTapTargetSize:
                                MaterialTapTargetSize.shrinkWrap,
                            activeColor: design.accent,
                            checkColor: Colors.white,
                            side: BorderSide(width: 1, color: design.border),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(5),
                            ),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            tr(context, ru: 'Я понимаю условия', zh: '我了解条款'),
                            style: design.text(
                              14,
                              FontWeight.w800,
                              lineHeight: 19,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          TrainingTarget(
            id: 'selfbuyout.submit',
            child: SelfBuyoutPrimaryButton(
              label: _isCorrection
                  ? tr(context, ru: 'Отправить на рассмотрение', zh: '提交审核')
                  : tr(context, ru: 'Создать заявку', zh: '创建申请'),
              onTap: _validate() == null && !_submitting ? _submit : null,
              isLoading: _submitting,
            ),
          ),
        ],
      ),
    );
  }

  Widget _amountPanel() {
    final design = CargoDesign(context);
    final availability = widget.availability!;
    final cny = double.tryParse(_cnyCtrl.text.replaceAll(',', '.'));
    final min = availability.minCny;
    final max = _effectiveMaxCny;
    final below = cny != null && availability.isBelowMinimum(cny);
    final above = cny != null && max != null && cny > max;
    final rateDate = availability.rateDate;
    return SelfBuyoutPanel(
      title: tr(context, ru: 'Сумма', zh: '金额'),
      asset: 'Wallet',
      spacing: 8,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          SelfBuyoutRows([
            (
              tr(context, ru: 'Курс', zh: '汇率') +
                  (rateDate == null
                      ? ''
                      : ' · ${selfBuyoutDate(context, DateTime.tryParse(rateDate), fallback: rateDate, includeYear: false)}'),
              '1 ¥ = ${formatSelfBuyoutMoney(context, _rate)} ₽',
            ),
          ]),
          Divider(height: 1, color: design.border),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 10,
            children: [
              Expanded(
                child: TrainingTarget(
                  id: 'selfbuyout.amount',
                  child: _amountField(
                    _cnyCtrl,
                    tr(context, ru: 'Нужно юаней', zh: '需要人民币'),
                    '¥',
                    _onCnyChanged,
                  ),
                ),
              ),
              Expanded(
                child: TrainingTarget(
                  id: 'selfbuyout.rub',
                  child: _amountField(
                    _rubCtrl,
                    tr(context, ru: 'К оплате', zh: '应付金额'),
                    '₽',
                    _onRubChanged,
                  ),
                ),
              ),
            ],
          ),
          if (min != null || max != null)
            Text(
              below
                  ? tr(
                      context,
                      ru: 'Введите не менее ${_formatAmount(min!)} ¥.',
                      en: 'Enter at least ${_formatAmount(min)} ¥.',
                      be: 'Увядзіце не менш ${_formatAmount(min)} ¥.',
                      zh: '请输入不少于 ${_formatAmount(min)} ¥ 的金额。',
                    )
                  : above
                  ? tr(
                      context,
                      ru: 'Введите не более ${_formatAmount(max)} ¥.',
                      en: 'Enter no more than ${_formatAmount(max)} ¥.',
                      be: 'Увядзіце не больш ${_formatAmount(max)} ¥.',
                      zh: '请输入不超过 ${_formatAmount(max)} ¥ 的金额。',
                    )
                  : max != null && min != null
                  ? tr(
                      context,
                      ru: 'От ${_formatAmount(min)} до ${_formatAmount(max)} ¥ для первого пополнения.',
                      en: 'From ${_formatAmount(min)} up to ${_formatAmount(max)} ¥ for the first replenishment.',
                      be: 'Ад ${_formatAmount(min)} да ${_formatAmount(max)} ¥ для першага папаўнення.',
                      zh: '首次充值金额为 ${_formatAmount(min)}–${_formatAmount(max)} ¥。',
                    )
                  : min != null
                  ? tr(
                      context,
                      ru: 'Минимальная сумма · ${_formatAmount(min)} ¥',
                      en: 'Minimum amount · ${_formatAmount(min)} ¥',
                      be: 'Мінімальная сума · ${_formatAmount(min)} ¥',
                      zh: '最低金额 · ${_formatAmount(min)} ¥',
                    )
                  : tr(
                      context,
                      ru: 'Максимальная сумма · ${_formatAmount(max!)} ¥',
                      en: 'Maximum amount · ${_formatAmount(max)} ¥',
                      be: 'Максімальная сума · ${_formatAmount(max)} ¥',
                      zh: '最高金额 · ${_formatAmount(max)} ¥',
                    ),
              style: design.text(
                12,
                FontWeight.w700,
                lineHeight: 16,
                color: below || above
                    ? SelfBuyoutTone.danger.ink(design)
                    : design.secondary,
              ),
            ),
        ],
      ),
    );
  }

  Widget _amountField(
    TextEditingController controller,
    String label,
    String unit,
    ValueChanged<String> change,
  ) {
    final design = CargoDesign(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 5,
      children: [
        Text(label, style: design.text(13, FontWeight.w700, lineHeight: 17)),
        Semantics(
          label: label,
          child: TextField(
            controller: controller,
            enabled: !_submitting,
            onChanged: change,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
            ],
            style: design.text(16, FontWeight.w800),
            decoration: selfBuyoutInput(
              context,
              hint: '0,00 $unit',
              suffix: controller.text.isEmpty ? null : unit,
            ),
          ),
        ),
      ],
    );
  }

  Widget _requisitesPanel() {
    final design = CargoDesign(context);
    final bytes = _fileBytes;
    return SelfBuyoutPanel(
      title: tr(context, ru: 'Куда перевести юани', zh: '人民币收款信息'),
      asset: 'Qr',
      spacing: 8,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          if (bytes == null)
            Text(
              tr(
                context,
                ru: 'Приложите изображение QR-кода или реквизитов\nполучателя.',
                zh: '请上传收款二维码或收款信息图片。',
              ),
              style: design.text(
                13,
                FontWeight.w600,
                color: design.secondary,
                lineHeight: 18,
              ),
            )
          else
            Container(
              padding: const EdgeInsets.all(8),
              decoration: design.box(color: design.inset, radius: 11),
              child: Row(
                spacing: 10,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.memory(
                      bytes,
                      width: 78,
                      height: 78,
                      fit: BoxFit.contain,
                      errorBuilder: (_, _, _) => const SizedBox(
                        width: 78,
                        height: 78,
                        child: Center(child: SelfBuyoutIcon('Photo')),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 4,
                      children: [
                        Text(
                          _fileName ?? '',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: design.text(14, FontWeight.w800),
                        ),
                        Text(
                          tr(context, ru: 'Изображение приложено', zh: '已附图片'),
                          style: design.text(
                            12,
                            FontWeight.w600,
                            color: design.secondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: tr(context, ru: 'Убрать изображение', zh: '移除图片'),
                    onPressed: _submitting
                        ? null
                        : () => setState(() {
                            _fileBytes = null;
                            _fileName = null;
                            _fileMime = null;
                          }),
                    icon: Icon(
                      Icons.close_rounded,
                      color: design.secondary,
                      size: 19,
                    ),
                  ),
                ],
              ),
            ),
          TrainingTarget(
            id: 'selfbuyout.requisites',
            child: SelfBuyoutSecondaryButton(
              label: bytes == null
                  ? tr(
                      context,
                      ru: 'Приложить QR или реквизиты',
                      zh: '上传二维码或收款信息',
                    )
                  : tr(context, ru: 'Заменить изображение', zh: '替换图片'),
              asset: 'Upload',
              onTap: _submitting ? null : _pickImage,
            ),
          ),
        ],
      ),
    );
  }

  Widget _termsPanel(SelfBuyoutAvailability availability) {
    final deadlineDays = availability.deliveryDeadlineDays;
    final design = CargoDesign(context);
    return SelfBuyoutPanel(
      title: tr(context, ru: 'Условия самовыкупа', zh: '自助代购条款'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          for (final text in [
            tr(
              context,
              ru: 'Оплата с карты физлица — гражданина РФ.',
              zh: '请使用俄罗斯公民的个人银行卡付款。',
            ),
            tr(
              context,
              ru: 'При оплате в другой день сумма может измениться по актуальному курсу.',
              zh: '若次日付款，金额可能随汇率变化。',
            ),
            if (availability.exchangeAccessManaged)
              tr(
                context,
                ru: 'После обмена в течение $deadlineDays календарных дней на склад должен поступить хотя бы один новый товар. Если поступлений не будет, доступ закроется. Восстановить его сможет менеджер.',
                en: 'At least one new item must reach the warehouse within $deadlineDays calendar days of the exchange. Otherwise, access will be blocked. A manager can restore it.',
                be: 'Пасля абмену на працягу $deadlineDays каляндарных дзён на склад павінен паступіць хоць бы адзін новы тавар. Калі паступленняў не будзе, доступ закрыецца. Аднавіць яго зможа менеджэр.',
                zh: '兑换后 $deadlineDays 个自然日内，至少应有一件新货物入库。若无新货入库，兑换权限将关闭，需由经理恢复。',
              )
            else
              tr(
                context,
                ru: 'После получения юаней оформите доставку на склад в Китае в течение $deadlineDays дней. Иначе помощь с самовыкупом станет недоступна.',
                en: 'Once the Yuan have been received, arrange for delivery to the warehouse in China within $deadlineDays days, otherwise self-help will not be available.',
                be: 'Пасля атрымання юаняў аформіце дастаўку на склад у Кітаі на працягу $deadlineDays дзён. Інакш дапамога з самавыкупам стане недаступная.',
                zh: '收到人民币后，请在 $deadlineDays 天内安排发货至中国仓库，否则将无法继续使用自助代购。',
              ),
          ])
            Text(
              text,
              style: design.text(
                13,
                FontWeight.w600,
                color: design.secondary,
                lineHeight: 18,
              ),
            ),
        ],
      ),
    );
  }
}
