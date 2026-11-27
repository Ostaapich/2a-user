import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/ui/blurred_modal_bottom_sheet.dart';
import '../../../core/ui/app_toast.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/utils/locale_text.dart';
import '../../photos/presentation/photo_viewer_screen.dart';
import '../../training/presentation/training_target.dart';
import 'warehouse_address_feedback.dart';

part 'warehouse_address_check_content.dart';

class WarehouseAddressCheckData {
  final String clientCode;
  final String address;
  final String phone;

  const WarehouseAddressCheckData({
    required this.clientCode,
    required this.address,
    required this.phone,
  });
}

class WarehouseAddressCheckField {
  final String label;
  final String expectedValue;
  final String? recognizedValue;
  final bool matched;
  final int matchPercent;
  final String? missingFragment;

  const WarehouseAddressCheckField({
    required this.label,
    required this.expectedValue,
    required this.recognizedValue,
    required this.matched,
    required this.matchPercent,
    this.missingFragment,
  });
}

class WarehouseAddressCheckResult {
  final List<WarehouseAddressCheckField> fields;

  const WarehouseAddressCheckResult(this.fields);

  bool get isValid =>
      fields.isNotEmpty && fields.every((field) => field.matched);
}

class WarehouseAddressVerifier {
  static WarehouseAddressCheckResult verify({
    required WarehouseAddressCheckData expected,
    required String recognizedText,
  }) {
    final normalizedText = _normalize(recognizedText);
    final addressWithoutMarker = expected.address
        .replaceFirst(RegExp(r'\s*\(不要隐藏代码\s*[^)]*\)\s*$'), '')
        .trim();

    final fields = <WarehouseAddressCheckField>[
      _clientCodeField(expected.clientCode, recognizedText),
      if (expected.phone.trim().isNotEmpty)
        _phoneField(expected.phone, recognizedText),
      if (addressWithoutMarker.isNotEmpty)
        _addressField(
          addressWithoutMarker,
          expected.address,
          expected.clientCode,
          recognizedText,
          normalizedText,
        ),
    ];

    return WarehouseAddressCheckResult(fields);
  }

  static WarehouseAddressCheckField _clientCodeField(
    String clientCode,
    String recognizedText,
  ) {
    final normalizedExpected = _normalize(clientCode);
    final exactMatched =
        normalizedExpected.isNotEmpty &&
        _normalize(recognizedText).contains(normalizedExpected);
    final expectedReconstructed = _reconstructSplitValue(
      expected: normalizedExpected,
      recognizedText: recognizedText,
    );
    final recognizedValue = exactMatched || expectedReconstructed != null
        ? clientCode
        : _findAnyClientCode(recognizedText);
    final matched = exactMatched || expectedReconstructed != null;
    return WarehouseAddressCheckField(
      label: 'Код клиента',
      expectedValue: clientCode,
      recognizedValue: recognizedValue,
      matched: matched,
      matchPercent: matched ? 100 : 0,
      missingFragment: matched ? null : clientCode,
    );
  }

  static WarehouseAddressCheckField _phoneField(
    String phone,
    String recognizedText,
  ) {
    final expectedDigits = _digits(phone);
    final recognizedValue = _bestPhoneCandidate(phone, recognizedText);
    final recognizedDigits = _digits(recognizedValue ?? '');
    final localExpected = expectedDigits.length > 11
        ? expectedDigits.substring(expectedDigits.length - 11)
        : expectedDigits;
    final matched =
        expectedDigits.isNotEmpty &&
        (recognizedDigits.contains(expectedDigits) ||
            (localExpected.length == 11 &&
                recognizedDigits.contains(localExpected)));
    return WarehouseAddressCheckField(
      label: 'Телефон склада',
      expectedValue: phone,
      recognizedValue: recognizedValue,
      matched: matched,
      matchPercent: matched ? 100 : 0,
      missingFragment: matched ? null : phone,
    );
  }

  static WarehouseAddressCheckField _addressField(
    String address,
    String displayedAddress,
    String clientCode,
    String recognizedText,
    String normalizedText,
  ) {
    final normalizedAddress = _normalize(address);
    final score = _containedNgramScore(normalizedAddress, normalizedText);
    final bestRecognizedValue = _bestRecognizedFragment(
      expected: normalizedAddress,
      recognizedText: recognizedText,
      maxJoinedLines: 6,
      preferredFragment: _normalize(clientCode),
    );
    final reconstructedCode = _reconstructSplitValue(
      expected: _normalize(clientCode),
      recognizedText: recognizedText,
    );
    final splitCodeSuffix = _splitValueSuffix(
      expected: _normalize(clientCode),
      recognizedText: recognizedText,
    );
    final reconstructedRecognizedCode = _findAnyClientCode(recognizedText);
    final recognizedValue =
        bestRecognizedValue == null || reconstructedCode == null
        ? _appendDetectedCode(bestRecognizedValue, reconstructedRecognizedCode)
        : '${bestRecognizedValue.trim()} ${splitCodeSuffix ?? ''}'.trim();
    final normalizedRecognizedValue = _normalize(recognizedValue ?? '');
    final normalizedClientCode = _normalize(clientCode);
    final clientCodeInAddress =
        normalizedClientCode.isNotEmpty &&
        normalizedRecognizedValue.contains(normalizedClientCode);
    final addressMatched = normalizedAddress.isNotEmpty && score >= 0.82;
    final matched = addressMatched && clientCodeInAddress;
    return WarehouseAddressCheckField(
      label: 'Адрес склада',
      expectedValue: displayedAddress,
      recognizedValue: recognizedValue,
      matched: matched,
      matchPercent: matched
          ? 100
          : clientCodeInAddress
          ? (score * 100).round().clamp(0, 99)
          : ((score * 80).round()).clamp(0, 80),
      missingFragment: matched
          ? null
          : addressMatched && !clientCodeInAddress
          ? 'В поле адреса отсутствует код клиента: $clientCode'
          : _firstMissingFragment(normalizedAddress, normalizedText),
    );
  }

  static double _containedNgramScore(String expected, String actual) {
    if (expected.isEmpty || actual.isEmpty) return 0;
    if (actual.contains(expected)) return 1;
    if (expected.length < 3) return actual.contains(expected) ? 1 : 0;

    const size = 3;
    var matched = 0;
    final total = expected.length - size + 1;
    for (var index = 0; index <= expected.length - size; index++) {
      if (actual.contains(expected.substring(index, index + size))) {
        matched++;
      }
    }
    return matched / total;
  }

  static String? _firstMissingFragment(String expected, String actual) {
    if (expected.isEmpty) return null;
    if (actual.isEmpty) {
      return expected.substring(0, expected.length.clamp(0, 10));
    }
    final window = expected.length >= 4 ? 4 : expected.length;
    for (var index = 0; index <= expected.length - window; index++) {
      final fragment = expected.substring(index, index + window);
      if (!actual.contains(fragment)) {
        final start = (index - 2).clamp(0, expected.length);
        final end = (index + window + 4).clamp(start, expected.length);
        return expected.substring(start, end);
      }
    }
    return null;
  }

  static String? _bestRecognizedFragment({
    required String expected,
    required String recognizedText,
    int maxJoinedLines = 2,
    String? preferredFragment,
  }) {
    final lines = recognizedText
        .split(RegExp(r'[\r\n]+'))
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .toList();
    if (lines.isEmpty) return null;

    String? best;
    var bestScore = 0.0;
    var bestContainsPreferred = false;
    for (var start = 0; start < lines.length; start++) {
      for (
        var count = 1;
        count <= maxJoinedLines && start + count <= lines.length;
        count++
      ) {
        final candidateLines = lines.sublist(start, start + count);
        final candidate = candidateLines.join(' ');
        final normalizedCandidate = _normalize(candidate);
        final score = _containedNgramScore(expected, normalizedCandidate);
        final containsPreferred = _containsPreferredInsideMatchedBlock(
          expected: expected,
          lines: candidateLines,
          preferredFragment: preferredFragment,
        );
        if (score > bestScore ||
            (score == bestScore &&
                containsPreferred &&
                !bestContainsPreferred) ||
            (score == bestScore &&
                containsPreferred == bestContainsPreferred &&
                (best == null || candidate.length < best.length))) {
          bestScore = score;
          best = candidate;
          bestContainsPreferred = containsPreferred;
        }
      }
    }
    return bestScore > 0 ? best : null;
  }

  static bool _containsPreferredInsideMatchedBlock({
    required String expected,
    required List<String> lines,
    required String? preferredFragment,
  }) {
    if (preferredFragment == null || preferredFragment.isEmpty) return false;

    int? firstAddressLine;
    for (var index = 0; index < lines.length; index++) {
      final normalizedLine = _normalize(lines[index]);
      if (firstAddressLine == null &&
          _containedNgramScore(expected, normalizedLine) >= 0.12) {
        firstAddressLine = index;
      }
    }

    if (firstAddressLine == null) return false;
    final normalizedAddressBlock = _normalize(
      lines.sublist(firstAddressLine).join(' '),
    );
    return normalizedAddressBlock.contains(preferredFragment);
  }

  static String? _reconstructSplitValue({
    required String expected,
    required String recognizedText,
  }) {
    final suffix = _splitValueSuffix(
      expected: expected,
      recognizedText: recognizedText,
    );
    return suffix == null ? null : expected;
  }

  static String? _splitValueSuffix({
    required String expected,
    required String recognizedText,
  }) {
    if (expected.length < 4) return null;
    final lines = recognizedText
        .split(RegExp(r'[\r\n]+'))
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .toList();

    for (var split = 2; split <= expected.length - 2; split++) {
      final prefix = expected.substring(0, split);
      final suffix = expected.substring(split);
      String? prefixLine;
      String? suffixLine;
      for (final line in lines) {
        final normalizedLine = _normalize(line);
        if (prefixLine == null && normalizedLine.endsWith(prefix)) {
          prefixLine = line;
        }
        if (suffixLine == null && normalizedLine == suffix) {
          suffixLine = line;
        }
      }
      if (prefixLine != null && suffixLine != null) {
        return suffixLine;
      }
    }
    return null;
  }

  static String? _findAnyClientCode(String recognizedText) {
    final normalizedWidth = String.fromCharCodes(
      recognizedText.runes.map((rune) {
        if (rune >= 0xFF01 && rune <= 0xFF5E) return rune - 0xFEE0;
        return rune;
      }),
    );
    final lines = normalizedWidth
        .split(RegExp(r'[\r\n]+'))
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .toList();
    for (var index = 0; index < lines.length; index++) {
      final prefix = RegExp(
        r'\b(2A|WD|TT|BB)-\s*$',
        caseSensitive: false,
      ).firstMatch(lines[index]);
      if (prefix == null) continue;
      for (final line in lines) {
        if (RegExp(r'^\d{1,6}$').hasMatch(line)) {
          return '${prefix.group(1)!.toUpperCase()}-$line';
        }
      }
    }
    return RegExp(
      r'\b(?:2A|WD|TT|BB)-\d+(?:-[A-Z0-9]+)*\b',
      caseSensitive: false,
    ).firstMatch(normalizedWidth)?.group(0)?.toUpperCase();
  }

  static String? _appendDetectedCode(String? value, String? detectedCode) {
    if (value == null || detectedCode == null) return value;
    final normalizedValue = _normalize(value);
    final normalizedCode = _normalize(detectedCode);
    if (normalizedValue.contains(normalizedCode)) return value;

    final separatorIndex = detectedCode.indexOf('-');
    if (separatorIndex < 0) return value;
    final prefix = detectedCode.substring(0, separatorIndex + 1);
    if (!value.trimRight().toUpperCase().endsWith(prefix)) return value;
    return '${value.trimRight()}${detectedCode.substring(separatorIndex + 1)}';
  }

  static String? _bestPhoneCandidate(String expected, String recognizedText) {
    final normalizedWidth = String.fromCharCodes(
      recognizedText.runes.map((rune) {
        if (rune >= 0xFF10 && rune <= 0xFF19) return rune - 0xFEE0;
        if (rune == 0xFF0B ||
            rune == 0xFF0D ||
            rune == 0xFF08 ||
            rune == 0xFF09) {
          return rune - 0xFEE0;
        }
        return rune;
      }),
    );
    final candidates = normalizedWidth
        .split(RegExp(r'[\r\n]+'))
        .expand((line) => RegExp(r'\+?\d[\d \t()\-]{5,}\d').allMatches(line))
        .map((match) => match.group(0)?.trim())
        .whereType<String>()
        .where((value) => _digits(value).length >= 7)
        .toList();
    if (candidates.isEmpty) return null;

    final expectedDigits = _digits(expected);
    candidates.sort((left, right) {
      final leftScore = _digitSimilarity(expectedDigits, _digits(left));
      final rightScore = _digitSimilarity(expectedDigits, _digits(right));
      return rightScore.compareTo(leftScore);
    });
    return candidates.first;
  }

  static double _digitSimilarity(String expected, String actual) {
    if (expected.isEmpty || actual.isEmpty) return 0;
    if (expected.contains(actual) || actual.contains(expected)) return 1;
    final expectedLocal = expected.length > 11
        ? expected.substring(expected.length - 11)
        : expected;
    final actualLocal = actual.length > 11
        ? actual.substring(actual.length - 11)
        : actual;
    var same = 0;
    final length = expectedLocal.length < actualLocal.length
        ? expectedLocal.length
        : actualLocal.length;
    for (var index = 0; index < length; index++) {
      if (expectedLocal[index] == actualLocal[index]) same++;
    }
    return same /
        (expectedLocal.length > actualLocal.length
            ? expectedLocal.length
            : actualLocal.length);
  }

  static String _normalize(String value) {
    final normalizedWidth = String.fromCharCodes(
      value.runes.map((rune) {
        if (rune >= 0xFF10 && rune <= 0xFF19) return rune - 0xFEE0;
        if (rune >= 0xFF21 && rune <= 0xFF3A) return rune - 0xFEE0;
        if (rune >= 0xFF41 && rune <= 0xFF5A) return rune - 0xFEE0;
        return rune;
      }),
    );
    return normalizedWidth.toLowerCase().replaceAll(
      RegExp(r'[^\p{L}\p{N}]', unicode: true),
      '',
    );
  }

  static String _digits(String value) => String.fromCharCodes(
    value.runes.map((rune) {
      if (rune >= 0xFF10 && rune <= 0xFF19) return rune - 0xFEE0;
      return rune;
    }),
  ).replaceAll(RegExp(r'[^0-9]'), '');
}

abstract class WarehouseScreenshotTextRecognizer {
  Future<String> recognize(String imagePath);
}

class NativeWarehouseScreenshotTextRecognizer
    implements WarehouseScreenshotTextRecognizer {
  static const _channel = MethodChannel(
    'com.twoalogistic.user/text_recognition',
  );

  const NativeWarehouseScreenshotTextRecognizer();

  @override
  Future<String> recognize(String imagePath) async {
    if (kIsWeb ||
        (defaultTargetPlatform != TargetPlatform.iOS &&
            defaultTargetPlatform != TargetPlatform.android)) {
      throw PlatformException(
        code: 'UNSUPPORTED_PLATFORM',
        message:
            'Проверка скриншота доступна в приложении на iPhone и Android.',
      );
    }
    final text = await _channel.invokeMethod<String>('recognizeText', {
      'path': imagePath,
    });
    return text?.trim() ?? '';
  }
}

final _warehouseScreenshotPickers = Expando<bool>();

Future<XFile?> _pickWarehouseScreenshot() =>
    ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 100);

Future<void> showWarehouseAddressChecker(
  BuildContext context, {
  required WarehouseAddressCheckData expected,
  WarehouseScreenshotTextRecognizer recognizer =
      const NativeWarehouseScreenshotTextRecognizer(),
  Future<XFile?> Function()? screenshotPicker,
}) async {
  final navigator = Navigator.of(context, rootNavigator: true);
  if (_warehouseScreenshotPickers[navigator] == true) return;
  _warehouseScreenshotPickers[navigator] = true;
  try {
    final supported =
        recognizer is! NativeWarehouseScreenshotTextRecognizer ||
        (!kIsWeb &&
            (defaultTargetPlatform == TargetPlatform.iOS ||
                defaultTargetPlatform == TargetPlatform.android));
    XFile? image;
    if (supported) {
      try {
        image = await (screenshotPicker?.call() ?? _pickWarehouseScreenshot());
      } catch (error) {
        if (!context.mounted || !navigator.mounted) return;
        _showScreenshotPickerFailure(context, error);
        return;
      }
      if (!context.mounted || !navigator.mounted || image == null) return;
    }
    if (!context.mounted || !navigator.mounted) return;
    await showBlurredModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: CargoDesign(context).surface,
      barrierColor: const Color(0x54171611),
      backdropBlurSigma: 6,
      mobileBorderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      builder: (_) => WarehouseAddressCheckerSheet(
        expected: expected,
        recognizer: recognizer,
        screenshotPicker: screenshotPicker,
        initialImage: image,
      ),
    );
  } finally {
    _warehouseScreenshotPickers[navigator] = false;
  }
}

void _showScreenshotPickerFailure(BuildContext context, Object error) {
  final denied =
      error is PlatformException && error.code.toLowerCase().contains('denied');
  AppToast.showCargo(
    context,
    denied
        ? tr(context, ru: 'Нет доступа к фото', zh: '无法访问照片')
        : tr(
            context,
            ru: 'Не удалось открыть выбор скриншота',
            zh: '无法打开截图选择器',
          ),
    message: denied
        ? tr(
            context,
            ru: 'Разрешите доступ к фото в настройках устройства.',
            zh: '请在设备设置中允许访问照片。',
          )
        : tr(context, ru: 'Попробуйте ещё раз.', zh: '请重试。'),
    isError: true,
  );
}

class WarehouseAddressCheckerSheet extends StatefulWidget {
  final WarehouseAddressCheckData expected;
  final WarehouseScreenshotTextRecognizer recognizer;
  final Future<XFile?> Function()? screenshotPicker;
  final XFile? initialImage;

  const WarehouseAddressCheckerSheet({
    super.key,
    required this.expected,
    required this.recognizer,
    this.screenshotPicker,
    this.initialImage,
  });

  @override
  State<WarehouseAddressCheckerSheet> createState() =>
      _WarehouseAddressCheckerSheetState();
}

class _WarehouseAddressCheckerSheetState
    extends State<WarehouseAddressCheckerSheet> {
  bool get _recognitionAvailable =>
      widget.recognizer is! NativeWarehouseScreenshotTextRecognizer ||
      (!kIsWeb &&
          (defaultTargetPlatform == TargetPlatform.iOS ||
              defaultTargetPlatform == TargetPlatform.android));
  bool _checking = false;
  bool _recognizing = false;
  Uint8List? _previewBytes;
  WarehouseAddressCheckResult? _result;
  _WarehouseCheckFailure? _failure;

  @override
  void initState() {
    super.initState();
    final image = widget.initialImage;
    if (image != null) {
      _recognizing = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_pickAndCheck(selectedImage: image));
      });
    }
  }

  Future<void> _pickAndCheck({XFile? selectedImage}) async {
    if (_checking || !_recognitionAvailable) return;
    setState(() => _checking = true);
    try {
      final image =
          selectedImage ??
          await (widget.screenshotPicker?.call() ?? _pickWarehouseScreenshot());
      if (!mounted || image == null) return;
      setState(() {
        _recognizing = true;
        _result = null;
        _previewBytes = null;
        _failure = null;
      });
      final bytes = await image.readAsBytes();
      if (!mounted) return;
      final text = await widget.recognizer.recognize(image.path);
      if (!mounted) return;
      setState(() {
        _previewBytes = bytes;
        if (text.trim().isEmpty) {
          _failure = _WarehouseCheckFailure.noText;
        } else {
          _result = WarehouseAddressVerifier.verify(
            expected: widget.expected,
            recognizedText: text,
          );
        }
      });
    } catch (error) {
      if (!mounted) return;
      if (_recognizing) {
        setState(() => _failure = _WarehouseCheckFailure.processing);
      } else {
        _showScreenshotPickerFailure(context, error);
      }
    } finally {
      if (mounted) {
        setState(() {
          _checking = false;
          _recognizing = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final preview = _previewBytes;
    final result = _result;
    final body = [
      if (_recognizing)
        _WarehouseStatusCard(
          tone: WarehouseAddressTone.neutral,
          title: tr(context, ru: 'Распознаём текст', zh: '正在识别文字'),
          message: tr(
            context,
            ru: 'Проверяем адрес склада, код клиента и телефон. Скриншот остаётся на устройстве.',
            zh: '正在核对仓库地址、客户代码和电话。截图保留在设备上。',
          ),
        )
      else if (!_recognitionAvailable) ...[
        _WarehouseStatusCard(
          tone: WarehouseAddressTone.info,
          title: tr(context, ru: 'Сверьте данные вручную', zh: '请手动核对信息'),
          message: tr(
            context,
            ru: 'Проверка по скриншоту доступна в приложении на iPhone и Android.',
            zh: 'iPhone 和 Android 应用支持截图核对。',
          ),
        ),
        _WarehouseManualData(expected: widget.expected),
      ] else if (_failure == _WarehouseCheckFailure.noText)
        _WarehouseStatusCard(
          tone: WarehouseAddressTone.warning,
          title: tr(context, ru: 'Не удалось распознать текст', zh: '无法识别文字'),
          message: tr(
            context,
            ru: 'Выберите чёткий скриншот, на котором видны адрес, код клиента и телефон склада.',
            zh: '请选择清晰显示地址、客户代码和仓库电话的截图。',
          ),
        )
      else if (_failure == _WarehouseCheckFailure.processing)
        _WarehouseStatusCard(
          tone: WarehouseAddressTone.error,
          title: tr(context, ru: 'Не удалось проверить скриншот', zh: '无法核对截图'),
          message: tr(
            context,
            ru: 'Выберите скриншот ещё раз.',
            zh: '请重新选择截图。',
          ),
        )
      else if (result != null) ...[
        _WarehouseResultStatus(result: result),
        _WarehouseComparedData(result: result),
      ],
      if (preview != null && !_recognizing)
        _WarehouseScreenshotLink(bytes: preview),
    ];

    return SafeArea(
      top: false,
      bottom: false,
      child: Container(
        constraints: BoxConstraints(
          maxHeight: math.min(800, MediaQuery.sizeOf(context).height * .9),
        ),
        color: design.surface,
        padding: EdgeInsets.fromLTRB(
          16,
          10,
          16,
          math.max(22, MediaQuery.paddingOf(context).bottom),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 9,
              child: Align(
                alignment: Alignment.topCenter,
                child: Padding(
                  padding: const EdgeInsets.only(top: 1),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: design.border,
                      borderRadius: BorderRadius.circular(2.5),
                    ),
                    child: const SizedBox(width: 42, height: 5),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Semantics(
              header: true,
              child: Text(
                tr(context, ru: 'Проверка адреса', zh: '核对仓库地址'),
                style: design
                    .text(25, FontWeight.w800)
                    .copyWith(height: 31 / 25),
              ),
            ),
            if (body.isNotEmpty) ...[
              const SizedBox(height: 13),
              Flexible(
                child: SingleChildScrollView(
                  key: ValueKey((result, _failure, _recognizing)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 12,
                    children: body,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 13),
            _buildAction(context, design),
          ],
        ),
      ),
    );
  }

  Widget _buildAction(BuildContext context, CargoDesign design) {
    final labelStyle = design
        .text(15, FontWeight.w800)
        .copyWith(height: 20 / 15);
    const padding = EdgeInsets.symmetric(horizontal: 14, vertical: 8);
    if (!_recognitionAvailable) {
      return OutlinedButton(
        onPressed: () => Navigator.of(context).maybePop(),
        style: design
            .outline(radius: 12, height: 52)
            .copyWith(
              padding: const WidgetStatePropertyAll(padding),
              textStyle: WidgetStatePropertyAll(labelStyle),
            ),
        child: Text(tr(context, ru: 'Понятно', zh: '明白了')),
      );
    }

    final disabledText = warehouseAddressSecondary(design);
    return TrainingTarget(
      id: 'warehouse.screenshot',
      child: FilledButton.icon(
        onPressed: _checking || _recognizing ? null : _pickAndCheck,
        style: design
            .filled(height: 52)
            .copyWith(
              padding: const WidgetStatePropertyAll(padding),
              elevation: const WidgetStatePropertyAll(0),
              textStyle: WidgetStatePropertyAll(labelStyle),
              backgroundColor: WidgetStateProperty.resolveWith(
                (states) => states.contains(WidgetState.disabled)
                    ? WarehouseAddressTone.neutral.fill(design)
                    : design.accent,
              ),
              foregroundColor: WidgetStateProperty.resolveWith(
                (states) => states.contains(WidgetState.disabled)
                    ? disabledText
                    : design.onAccent,
              ),
            ),
        icon: _recognizing
            ? SizedBox.square(
                dimension: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 1.5,
                  color: disabledText,
                ),
              )
            : CargoIcon(
                'warehousePhoto',
                width: 18,
                color: _checking ? disabledText : design.onAccent,
              ),
        label: Text(
          _recognizing
              ? tr(context, ru: 'Проверяем…', zh: '正在核对…')
              : _previewBytes == null
              ? tr(context, ru: 'Выбрать скриншот', zh: '选择截图')
              : tr(context, ru: 'Проверить другой скриншот', zh: '核对另一张截图'),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}

enum _WarehouseCheckFailure { noText, processing }
