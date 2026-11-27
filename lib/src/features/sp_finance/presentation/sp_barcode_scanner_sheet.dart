import 'dart:async';

import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../core/ui/app_colors.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/utils/locale_text.dart';
import 'sp_finance_ui.dart';
import 'sp_workflow_ui.dart';

typedef SpBarcodeScannerLauncher =
    Future<String?> Function(BuildContext context);

Future<String?> showSpBarcodeScannerSheet(
  BuildContext context, {
  bool track = false,
}) {
  return showSpFinanceModalSheet<String>(
    context: context,
    builder: (_) => _SpBarcodeScannerSheet(track: track),
  );
}

class _SpBarcodeScannerSheet extends StatefulWidget {
  const _SpBarcodeScannerSheet({required this.track});

  final bool track;

  @override
  State<_SpBarcodeScannerSheet> createState() => _SpBarcodeScannerSheetState();
}

class _SpBarcodeScannerSheetState extends State<_SpBarcodeScannerSheet> {
  static const _verificationWindow = Duration(milliseconds: 550);
  static const _minimumDetections = 2;

  late final MobileScannerController _controller;
  final Map<String, int> _detectionCounts = {};
  Timer? _verificationTimer;
  bool _accepted = false;
  bool _torchEnabled = false;

  @override
  void initState() {
    super.initState();
    _controller = MobileScannerController(
      detectionSpeed: DetectionSpeed.normal,
      facing: CameraFacing.back,
      formats: const [
        BarcodeFormat.code128,
        BarcodeFormat.code39,
        BarcodeFormat.code93,
        BarcodeFormat.codabar,
        BarcodeFormat.ean13,
        BarcodeFormat.ean8,
        BarcodeFormat.itf14,
        BarcodeFormat.upcA,
        BarcodeFormat.upcE,
      ],
    );
  }

  @override
  void dispose() {
    _verificationTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (_accepted) return;

    for (final barcode in capture.barcodes) {
      final code = barcode.rawValue?.trim();
      if (code == null || code.isEmpty) continue;

      final detections = (_detectionCounts[code] ?? 0) + 1;
      _detectionCounts[code] = detections;
      if (detections >= _minimumDetections) {
        _accept(code);
        return;
      }
    }

    if (_detectionCounts.isEmpty || _verificationTimer?.isActive == true) {
      return;
    }

    _verificationTimer = Timer(_verificationWindow, () {
      if (!mounted || _accepted || _detectionCounts.isEmpty) return;
      final bestMatch = _detectionCounts.entries.reduce(
        (current, candidate) =>
            candidate.value > current.value ? candidate : current,
      );
      _accept(bestMatch.key);
    });
  }

  void _accept(String code) {
    if (_accepted || !mounted) return;
    _accepted = true;
    _verificationTimer?.cancel();
    Navigator.of(context).pop(code);
  }

  Future<void> _toggleTorch() async {
    try {
      await _controller.toggleTorch();
      if (!mounted) return;
      setState(() => _torchEnabled = !_torchEnabled);
    } on MobileScannerException {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            tr(
              context,
              ru: 'Фонарик недоступен на этом устройстве',
              zh: '此设备不支持闪光灯',
            ),
          ),
        ),
      );
    }
  }

  Widget _trackScan() {
    final design = CargoDesign(context);
    String t(String ru, String zh) => tr(context, ru: ru, zh: zh);
    return ValueListenableBuilder<MobileScannerState>(
      valueListenable: _controller,
      builder: (context, state, _) {
        final unavailable = state.error != null;
        return SpFinanceModalSurface(
          title: unavailable
              ? t('Нет доступа к камере', '无法访问相机')
              : t('Сканировать трек', '扫描运单'),
          icon: Icons.qr_code_scanner,
          showCloseButton: false,
          contentPadding: const EdgeInsets.symmetric(horizontal: 16),
          body: SingleChildScrollView(
            child: unavailable
                ? DecoratedBox(
                    decoration: BoxDecoration(
                      color: design.dark
                          ? design.inset
                          : const Color(0xFFFFF0D1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 10,
                        children: [
                          Container(
                            width: 31,
                            height: 31,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: design.surface,
                              borderRadius: BorderRadius.circular(9),
                            ),
                            child: Icon(
                              Icons.info_outline,
                              size: 18,
                              color: design.statusInk('in_assembly'),
                            ),
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              spacing: 2,
                              children: [
                                Text(
                                  t('Камера закрыта для приложения', '相机权限未开启'),
                                  style: design.text(
                                    15,
                                    FontWeight.w800,
                                    lineHeight: 19,
                                    color: design.statusInk('in_assembly'),
                                  ),
                                ),
                                Text(
                                  t(
                                    'Разрешите доступ в настройках или введите трек-номер вручную.',
                                    '请在设置中授权或手动输入运单号。',
                                  ),
                                  style: design.text(
                                    13,
                                    FontWeight.w600,
                                    lineHeight: 18,
                                    color: design.secondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 12,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: SizedBox(
                          height: 212,
                          child: LayoutBuilder(
                            builder: (context, constraints) {
                              final window = Rect.fromLTWH(
                                24,
                                30,
                                constraints.maxWidth - 48,
                                154,
                              );
                              return Stack(
                                fit: StackFit.expand,
                                children: [
                                  ColoredBox(
                                    color: const Color(0xFF25231F),
                                    child: MobileScanner(
                                      controller: _controller,
                                      scanWindow: window,
                                      onDetect: _onDetect,
                                      errorBuilder: (_, _) =>
                                          const SizedBox.expand(),
                                    ),
                                  ),
                                  IgnorePointer(
                                    child: CustomPaint(
                                      painter: _TrackScanCorners(
                                        window,
                                        design.accent,
                                      ),
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                        ),
                      ),
                      Text(
                        t(
                          'Наведите камеру на штрихкод посылки.',
                          '将相机对准包裹条形码。',
                        ),
                        style: design.text(
                          14,
                          FontWeight.w600,
                          lineHeight: 19,
                          color: design.secondary,
                        ),
                      ),
                    ],
                  ),
          ),
          footer: SpWorkflowButton(
            t('Ввести номер вручную', '手动输入运单号'),
            icon: 'profileEdit',
            outline: !unavailable,
            onPressed: () => _accept(''),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.track) return _trackScan();
    return SafeArea(
      top: false,
      child: Container(
        height: MediaQuery.sizeOf(context).height * 0.72,
        decoration: const BoxDecoration(
          color: Colors.black,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 12, 12),
              child: Row(
                children: [
                  Icon(Icons.qr_code_scanner_rounded, color: context.brandInk),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      widget.track
                          ? tr(context, ru: 'Сканировать трек', zh: '扫描运单')
                          : tr(
                              context,
                              ru: 'Сканировать штрихкод',
                              zh: '扫描条形码',
                            ),
                      style: const TextStyle(
                        color: Colors.white,
                        fontFamily: 'Gilroy',
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  IconButton(
                    key: const ValueKey('sp-barcode-torch-button'),
                    tooltip: tr(context, ru: 'Фонарик', zh: '闪光灯'),
                    onPressed: _toggleTorch,
                    icon: Icon(
                      _torchEnabled
                          ? Icons.flash_off_rounded
                          : Icons.flash_on_rounded,
                      color: Colors.white,
                    ),
                  ),
                  IconButton(
                    tooltip: tr(context, ru: 'Закрыть', zh: '关闭'),
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded, color: Colors.white),
                  ),
                ],
              ),
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final scanWindow = Rect.fromCenter(
                    center: Offset(
                      constraints.maxWidth / 2,
                      constraints.maxHeight / 2,
                    ),
                    width: constraints.maxWidth.clamp(0, 320).toDouble(),
                    height: 140,
                  );
                  return Stack(
                    fit: StackFit.expand,
                    children: [
                      MobileScanner(
                        controller: _controller,
                        scanWindow: scanWindow,
                        onDetect: _onDetect,
                        errorBuilder: (context, error) => Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Text(
                              tr(
                                context,
                                ru: 'Не удалось открыть камеру. Проверьте разрешение на доступ к камере.',
                                zh: '无法打开相机。请检查相机访问权限。',
                              ),
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Colors.white,
                                fontFamily: 'Gilroy',
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ),
                      Center(
                        child: IgnorePointer(
                          child: Container(
                            width: scanWindow.width,
                            height: scanWindow.height,
                            decoration: BoxDecoration(
                              border: Border.all(
                                color: context.brandPrimary,
                                width: 3,
                              ),
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
              child: Text(
                tr(
                  context,
                  ru: 'Наведите камеру на штрихкод товара. Код подставится в поиск автоматически.',
                  zh: '将相机对准商品条形码，识别结果会自动用于搜索。',
                ),
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.78),
                  fontFamily: 'Gilroy',
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TrackScanCorners extends CustomPainter {
  const _TrackScanCorners(this.window, this.color);
  final Rect window;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2;
    for (final (corner, dx, dy) in [
      (window.topLeft, 24.0, 24.0),
      (window.topRight, -24.0, 24.0),
      (window.bottomLeft, 24.0, -24.0),
      (window.bottomRight, -24.0, -24.0),
    ]) {
      canvas.drawLine(corner, corner.translate(dx, 0), paint);
      canvas.drawLine(corner, corner.translate(0, dy), paint);
    }
  }

  @override
  bool shouldRepaint(_TrackScanCorners oldDelegate) =>
      window != oldDelegate.window || color != oldDelegate.color;
}
