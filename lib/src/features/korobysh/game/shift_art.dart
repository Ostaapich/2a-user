part of 'shift_game.dart';

const _title = TextStyle(
  fontSize: 16,
  height: 1.2,
  fontWeight: FontWeight.w800,
  color: warehouseInk,
);

class _Board extends StatelessWidget {
  const _Board({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(18),
    child: CustomPaint(
      painter: const StageLight(),
      child: Padding(padding: const EdgeInsets.all(12), child: child),
    ),
  );
}

class _Address extends StatelessWidget {
  const _Address({
    required this.label,
    required this.address,
    required this.icon,
  });
  final String label, address;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
    child: Row(
      children: [
        Icon(icon, color: warehouseJade, size: 20),
        const SizedBox(width: 6),
        Expanded(
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 6,
            children: [
              Text(
                label,
                style: _title.copyWith(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xff426761),
                ),
              ),
              Text(address, style: _title.copyWith(fontSize: 15)),
            ],
          ),
        ),
      ],
    ),
  );
}

class _Barcode extends CustomPainter {
  const _Barcode(this.track, {this.scanning = true});
  final String track;
  final bool scanning;

  @override
  void paint(Canvas canvas, Size size) {
    final brush = Paint()..color = Colors.white;
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(8)),
      brush,
    );
    brush.color = warehouseInk;
    final count = scanning ? 30 : 18;
    final stride = (size.width - 12) / count;
    for (var i = 0; i < count; i++) {
      final x = 6 + i * stride;
      final width = .26 + ((i + track.codeUnitAt(i % track.length)) % 4) * .17;
      canvas.drawRect(
        Rect.fromLTWH(x, 5, width * stride, size.height - 10),
        brush,
      );
    }
    if (!scanning) return;
    brush.color = const Color(0xfff85936);
    canvas.drawRect(
      Rect.fromLTWH(4, size.height * .5, size.width - 8, 2.5),
      brush,
    );
  }

  @override
  bool shouldRepaint(_Barcode oldDelegate) =>
      oldDelegate.scanning != scanning || oldDelegate.track != track;
}

class _Parcel extends StatelessWidget {
  const _Parcel(this.label);
  final String label;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 110,
    height: 94,
    child: CustomPaint(
      painter: const _BoxArt(),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(29, 40, 29, 22),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: warehousePaper,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Center(
            child: FittedBox(
              child: Text(
                label,
                style: _title.copyWith(
                  fontSize: 22,
                  decoration: TextDecoration.none,
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _BoxArt extends CustomPainter {
  const _BoxArt();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 110, size.height / 94);
    final paint = Paint();
    canvas.drawOval(
      const Rect.fromLTWH(3, 79, 104, 15),
      paint..color = const Color(0x37224846),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(4, 21, 102, 66),
        const Radius.circular(6),
      ),
      paint..color = const Color(0xffbe6c29),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(4, 21, 102, 62),
        const Radius.circular(5),
      ),
      paint..color = const Color(0xffeca45c),
    );
    canvas.drawPath(
      Path()
        ..moveTo(4, 26)
        ..lineTo(18, 4)
        ..lineTo(92, 4)
        ..lineTo(106, 26)
        ..close(),
      paint..color = const Color(0xffffd28f),
    );
    canvas.drawRect(
      const Rect.fromLTWH(46, 4, 18, 22),
      paint..color = const Color(0xff50c8b4),
    );
    canvas.drawRect(
      const Rect.fromLTWH(46, 26, 18, 57),
      paint..color = warehouseJade,
    );
    canvas.drawRect(
      const Rect.fromLTWH(4, 26, 102, 2),
      paint..color = const Color(0x55955333),
    );
  }

  @override
  bool shouldRepaint(_BoxArt oldDelegate) => false;
}

class _Cell extends StatelessWidget {
  const _Cell({
    super.key,
    required this.active,
    required this.label,
    required this.filled,
    required this.tap,
  });
  final bool active;
  final String label;
  final int filled;
  final VoidCallback tap;

  @override
  Widget build(BuildContext context) => Semantics(
    label: tr(
      context,
      ru: 'Ячейка $label',
      en: 'Cell $label',
      be: 'Ячэйка $label',
      zh: '货格 $label',
    ),
    button: true,
    onTap: tap,
    excludeSemantics: true,
    child: Material(
      color: active ? warehouseJade : warehouseInk,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: tap,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(5, 7, 5, 5),
          child: Column(
            children: [
              SizedBox(
                height: 37,
                child: AnimatedSwitcher(
                  duration: warehouseMotion(context, 160),
                  child: filled > 0
                      ? Row(
                          key: ValueKey(filled),
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            for (var j = 0; j < filled; j++)
                              const Flexible(
                                child: SizedBox(
                                  width: 40,
                                  height: 34,
                                  child: CustomPaint(painter: _BoxArt()),
                                ),
                              ),
                          ],
                        )
                      : const Icon(Icons.south_rounded, color: jade),
                ),
              ),
              const SizedBox(height: 4),
              Container(
                decoration: BoxDecoration(
                  color: active ? warehouseGold : warehousePaper,
                  borderRadius: BorderRadius.circular(5),
                ),
                height: 26,
                alignment: Alignment.center,
                child: FittedBox(
                  child: Text(label, style: _title.copyWith(fontSize: 18)),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _CalendarDay extends StatelessWidget {
  const _CalendarDay({super.key, required this.date, required this.tomorrow});
  final String date;
  final bool tomorrow;

  @override
  Widget build(BuildContext context) => Container(
    width: 196,
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      boxShadow: const [
        BoxShadow(color: Color(0x25255845), offset: Offset(0, 4)),
      ],
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ColoredBox(
          color: tomorrow ? warehouseJade : const Color(0xffa84324),
          child: Padding(
            padding: const EdgeInsets.all(7),
            child: Text(
              tomorrow
                  ? tr(context, ru: 'Новый день', zh: '新的一天')
                  : tr(context, ru: 'Сегодня', zh: '今天'),
              textAlign: TextAlign.center,
              style: _title.copyWith(color: Colors.white),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 6, 10, 0),
          child: Text(date, style: _title, textAlign: TextAlign.center),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 3, 10, 8),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              tomorrow ? '00:00' : '23:59',
              style: _title.copyWith(fontSize: 36),
            ),
          ),
        ),
      ],
    ),
  );
}
