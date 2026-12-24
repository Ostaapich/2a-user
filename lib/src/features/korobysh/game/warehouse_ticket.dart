import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:twoalogisticcabineuser/src/core/utils/locale_text.dart';

import 'warehouse_art.dart';
import 'zones.dart';

class WarehouseTicket extends StatelessWidget {
  const WarehouseTicket({
    super.key,
    required this.zone,
    required this.title,
    required this.count,
    required this.subtitle,
    required this.assemblies,
    required this.children,
  });

  final Zone? zone;
  final String title, subtitle;
  final String? assemblies;
  final int count;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [
          BoxShadow(
            color: Color(0x120e483f),
            offset: Offset(0, 3),
            blurRadius: 12,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 11, 14, 11),
            child: Row(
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
                  child: WarehouseArt.hud(1, width: 56),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              title,
                              style: const TextStyle(
                                color: warehouseInk,
                                fontWeight: FontWeight.w900,
                                fontSize: 19,
                                height: 1.12,
                              ),
                            ),
                          ),
                          if (zone != null) ...[
                            const SizedBox(width: 6),
                            const Icon(
                              Icons.inventory_2_outlined,
                              size: 16,
                              color: warehouseJade,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '$count',
                              style: const TextStyle(
                                color: warehouseJade,
                                fontSize: 15,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        style: const TextStyle(
                          color: Color(0xff47645f),
                          fontSize: 14,
                          height: 1.25,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (children.isNotEmpty || assemblies != null)
            const CustomPaint(
              painter: _Perforation(),
              size: Size.fromHeight(1),
            ),
          if (assemblies != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 3),
              child: Text(
                assemblies!,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  color: warehouseJade,
                  fontSize: 14,
                ),
              ),
            ),
          for (final (i, item) in children.indexed) ...[
            if (i > 0)
              const Divider(
                height: 1,
                indent: 14,
                endIndent: 14,
                color: Color(0xffe4eee8),
              ),
            item,
          ],
        ],
      ),
    );
  }
}

class _Perforation extends CustomPainter {
  const _Perforation();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = warehousePaper;
    for (final x in [0.0, size.width]) {
      canvas.drawCircle(Offset(x, .5), 6, paint);
    }
    paint.color = const Color(0xffbfd4ca);
    for (double x = 13; x + 5 <= size.width - 13; x += 9) {
      canvas.drawLine(Offset(x, .5), Offset(x + 5, .5), paint);
    }
  }

  @override
  bool shouldRepaint(_Perforation oldDelegate) => false;
}

class WarehouseParcel extends StatelessWidget {
  const WarehouseParcel({super.key, required this.title, required this.code});
  final String title, code;

  Future<void> _copy(BuildContext context) async {
    final copied = tr(context, ru: 'Трек-номер скопирован', zh: '运单号已复制');
    final failed = tr(
      context,
      ru: 'Не удалось скопировать номер. Попробуйте ещё раз.',
      zh: '未能复制运单号，请重试。',
    );
    var message = copied;
    try {
      await Clipboard.setData(ClipboardData(text: code));
    } catch (_) {
      message = failed;
    }
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), duration: const Duration(seconds: 2)),
      );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 15, right: 6),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 6,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.inventory_2_outlined,
                  size: 18,
                  color: Color(0xffae641a),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 15,
                      height: 1.25,
                      color: warehouseInk,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (code.trim().isNotEmpty)
            TextButton(
              style: TextButton.styleFrom(
                foregroundColor: warehouseJade,
                minimumSize: const Size(44, 48),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: () => _copy(context),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      code,
                      style: const TextStyle(
                        fontFamily: 'IBM Plex Mono',
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        letterSpacing: .2,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(
                    Icons.copy_rounded,
                    size: 16,
                    semanticLabel: tr(
                      context,
                      ru: 'Скопировать трек-номер',
                      zh: '复制运单号',
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
