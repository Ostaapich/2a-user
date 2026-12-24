import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/utils/locale_text.dart';
import 'game/warehouse_art.dart';
import 'game/warehouse_hud.dart';
import 'warehouse_arrival.dart';

// Keep just the animation alive as the deferred module and user scope
// replace the startup subtree. Neither a save nor an account travels with it.
class _ArrivalKey extends GlobalObjectKey {
  const _ArrivalKey(super.value);
}

/// Covers deferred loading, account selection and inventory loading. Only
/// shared art belongs here. The actual scene requires a verified account.
class WarehouseOpening extends StatelessWidget {
  const WarehouseOpening({
    super.key,
    this.level,
    this.progress,
    this.notice,
    this.onPractice,
  });

  final int? level;
  final double? progress;
  final Widget? notice;
  final VoidCallback? onPractice;

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: notice == null
        ? SystemUiOverlayStyle.light
        : SystemUiOverlayStyle.dark,
    child: Theme(
      data: ThemeData(
        fontFamily: 'Gilroy',
        fontFamilyFallback: const ['PingFang SC', 'Noto Sans SC', 'STHeiti'],
        visualDensity: VisualDensity.standard,
        colorScheme: const ColorScheme.light(
          primary: warehouseJade,
          surface: warehousePaper,
          onSurface: warehouseInk,
        ),
      ),
      child: Scaffold(
        backgroundColor: notice == null
            ? const Color(0xff070d19)
            : warehousePaper,
        bottomNavigationBar: onPractice == null || notice != null
            ? null
            : SafeArea(
                top: false,
                minimum: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                child: Center(
                  heightFactor: 1,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(48, 48),
                      foregroundColor: warehouseInk,
                      backgroundColor: warehouseGold,
                    ),
                    onPressed: onPractice,
                    icon: const Icon(Icons.shelves),
                    label: Text(
                      tr(context, ru: 'Потренироваться', zh: '开始练习'),
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                      ),
                    ),
                  ),
                ),
              ),
        body: Stack(
          fit: StackFit.expand,
          children: [
            if (notice == null)
              SafeArea(
                top: false,
                left: false,
                right: false,
                child: WarehouseArrival(
                  key: switch (ModalRoute.of(context)) {
                    final route? => _ArrivalKey(route),
                    null => null,
                  },
                ),
              ),
            SafeArea(
              top: false,
              child: ColoredBox(
                color: notice == null ? Colors.transparent : warehouseSky,
                child: Column(
                  children: [
                    SafeArea(
                      bottom: false,
                      child: WarehouseHud(
                        title: tr(context, ru: 'Мой склад', zh: '我的仓库'),
                        onNightSky: notice == null,
                        level: level,
                        progress: progress,
                        onExit: () => Navigator.of(context).maybePop(),
                      ),
                    ),
                    if (notice != null)
                      Expanded(child: LayoutBuilder(builder: _stage)),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _stage(BuildContext context, BoxConstraints box) {
    final height = math.min(box.maxWidth * 1320 / 1800, box.maxHeight * .36);
    return SingleChildScrollView(
      child: Column(
        children: [
          Container(
            alignment: Alignment.center,
            height: height,
            decoration: const BoxDecoration(
              gradient: RadialGradient(
                radius: .73,
                colors: [Color(0xfffff6e5), warehouseSky],
              ),
            ),
            child: Image.asset(
              'assets/korobysh/warehouse.png',
              excludeFromSemantics: true,
              fit: BoxFit.contain,
              errorBuilder: (_, _, _) => const WarehouseArt.hud(0, width: 84),
            ),
          ),
          Container(
            width: double.infinity,
            constraints: BoxConstraints(minHeight: box.maxHeight - height),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
            decoration: const BoxDecoration(
              color: warehousePaper,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: notice,
            ),
          ),
        ],
      ),
    );
  }
}

class WarehouseNotice extends StatelessWidget {
  const WarehouseNotice({
    super.key,
    required this.title,
    this.message,
    this.onRetry,
  });

  final String title;
  final String? message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        color: warehouseInk,
        boxShadow: const [
          BoxShadow(color: Color(0xff0b2f29), offset: Offset(0, 3)),
          BoxShadow(
            color: Color(0x25103832),
            blurRadius: 12,
            offset: Offset(0, 5),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            Row(
              spacing: 12,
              children: [
                const DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0xffffedb2), warehouseGold],
                    ),
                  ),
                  child: WarehouseArt.hud(1, width: 52),
                ),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 18,
                      height: 1.15,
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            if (message case final body?)
              Text(
                body,
                style: const TextStyle(
                  fontSize: 15,
                  height: 1.25,
                  color: warehousePaper,
                  fontWeight: FontWeight.w500,
                ),
              ),
            if (onRetry != null)
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: warehouseGold,
                  foregroundColor: warehouseInk,
                  minimumSize: const Size(48, 48),
                ),
                onPressed: onRetry,
                child: Text(tr(context, ru: 'Повторить', zh: '重试')),
              ),
          ],
        ),
      ),
    ),
  );
}
