part of 'puzzle_games.dart';

/// The tape and the symbol identify a parcel even without colour.
Widget _parcelTile(
  BuildContext context,
  int kind,
  bool active,
  double side, {
  bool ghost = false,
  bool blocked = false,
}) {
  final color = blocked ? const Color(0xffff8a76) : _colors[kind];
  final normal = Color.alphaBlend(color.withValues(alpha: .20), background);
  final raised = active && !ghost;
  final symbol = raised ? background : color;
  return AnimatedContainer(
    duration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 120),
    margin: const EdgeInsets.fromLTRB(2, 2, 2, 4),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(10),
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: raised
            ? [Color.lerp(color, Colors.white, .44)!, color]
            : [
                Color.alphaBlend(
                  color.withValues(alpha: ghost ? .09 : .13),
                  normal,
                ),
                normal,
              ],
      ),
      boxShadow: [
        BoxShadow(
          color: Color.lerp(color, background, raised ? .45 : .68)!,
          offset: const Offset(0, 2),
        ),
        if (raised)
          BoxShadow(color: color.withValues(alpha: .32), blurRadius: 10),
      ],
      border: Border.all(
        color: raised
            ? Colors.white
            : color.withValues(alpha: ghost ? .85 : .55),
        width: active ? 2 : 1,
      ),
    ),
    child: Stack(
      alignment: Alignment.center,
      children: [
        Positioned(
          top: 0,
          width: side * .22,
          height: side * .09,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: symbol.withValues(alpha: .47),
              borderRadius: const BorderRadius.vertical(
                bottom: Radius.circular(2),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 3),
          child: Icon(
            blocked ? Icons.close : _icons[kind],
            size: math.min(29, side * .48),
            color: symbol,
          ),
        ),
      ],
    ),
  );
}
