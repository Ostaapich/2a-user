import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:twoalogisticcabineuser/src/core/utils/locale_text.dart';

// Persist the names. The three basic foods are available without a purchase.
sealed class MealItem {}

enum FoodId implements MealItem {
  mango,
  peach,
  pineapple,
  strawberry,
  pear,
  watermelon,
  avocado,
  kiwi,
  orange,
  grapes,
  cherry,
  dragonFruit,
}

enum Staple implements MealItem { rice, fish, eggs }

String foodTitle(BuildContext context, FoodId id) {
  final (ru, zh) = switch (id) {
    FoodId.mango => ('Манго', '芒果'),
    FoodId.peach => ('Персик', '蜜桃'),
    FoodId.pineapple => ('Ананас', '菠萝'),
    FoodId.strawberry => ('Клубника', '草莓'),
    FoodId.pear => ('Груша', '梨'),
    FoodId.watermelon => ('Арбуз', '西瓜'),
    FoodId.avocado => ('Авокадо', '牛油果'),
    FoodId.kiwi => ('Киви', '猕猴桃'),
    FoodId.orange => ('Апельсин', '橙子'),
    FoodId.grapes => ('Виноград', '葡萄'),
    FoodId.cherry => ('Вишня', '樱桃'),
    FoodId.dragonFruit => ('Питайя', '火龙果'),
  };
  return tr(context, ru: ru, zh: zh);
}

class FoodPicture extends StatelessWidget {
  const FoodPicture({super.key, required this.item});
  final FoodId item;
  @override
  Widget build(BuildContext context) =>
      _picture(_fruit[item]!, foodTitle(context, item));
}

class StaplePicture extends StatelessWidget {
  const StaplePicture({super.key, required this.item});
  final Staple item;
  @override
  Widget build(BuildContext context) => _picture(_pantry[item]!, null);
}

Widget _picture(String svg, String? label) => SvgPicture.string(
  svg,
  fit: BoxFit.contain,
  semanticsLabel: label,
  excludeFromSemantics: label == null,
);

// All illustrations share a 120-unit artboard and a warm key light from above.
String _art(String light, String middle, String shade, String drawing) =>
    '''
<svg xmlns="http://www.w3.org/2000/svg" width="120" height="120" viewBox="0 0 120 120">
<defs>
  <radialGradient id="body" cx="29%" cy="22%" r="84%">
    <stop stop-color="#$light"/><stop offset=".52" stop-color="#$middle"/><stop offset="1" stop-color="#$shade"/>
  </radialGradient>
  <linearGradient id="leaf" x1="0" y1="0" x2=".55" y2="1">
    <stop stop-color="#d0ef79"/><stop offset=".44" stop-color="#68bd56"/><stop offset="1" stop-color="#15745c"/>
  </linearGradient>
  <linearGradient id="cut" x1="0" y1="0" x2=".6" y2="1">
    <stop stop-color="#fff7be"/><stop offset="1" stop-color="#ffb452"/>
  </linearGradient>
  <radialGradient id="shine" cx=".35" cy=".4" r=".55">
    <stop stop-color="#ffffff" stop-opacity=".8"/><stop offset="1" stop-color="#ffffff" stop-opacity="0"/>
  </radialGradient>
</defs>
$drawing
</svg>''';

const _sprig = '''
<path fill="#81523a" d="M54 37Q63 19 58 9L64 7Q70 21 59 39Z"/>
<path fill="url(#leaf)" d="M62 24Q74 1 103 16Q92 22 88 28Q74 36 62 24"/>
<path fill="#236c40" d="M62 24Q81 15 94 17Q76 21 62 27Z"/>
''';

String _glint(num x, num y, [double size = 1]) =>
    '''
<g transform="translate($x $y) rotate(33) scale($size)">
  <ellipse rx="7" ry="13" fill="url(#shine)"/>
  <ellipse cx="-2" cy="-1" rx="2.4" ry="5.7" fill="#fffeee" opacity=".74"/>
</g>''';

String _sphere(int x, int y, int r) =>
    '''
<circle cx="$x" cy="$y" r="$r" fill="url(#body)"/>
${_glint(x - r * .39, y - r * .44, r / 32)}
''';

String _seeds(List<(int, int)> points, String color, double r) => [
  for (final (x, y) in points)
    '<ellipse cx="$x" cy="$y" rx="$r" ry="${r * 1.44}" fill="#$color" transform="rotate(${(x - 60) * .8} $x $y)"/>',
].join();

final _fruit = <FoodId, String>{
  FoodId.mango: _art('fff088', 'ffb129', 'da4128', '''
    <path fill="url(#body)" d="M38 30C58 13 92 30 96 58C100 91 76 105 43 105Q20 105 11 93C39 81 11 54 38 30Z"/>
    <path fill="#e95426" opacity=".28" d="M72 30C96 43 96 66 75 80Q79 59 61 43Z"/>
    ${_glint(41, 48)}
    $_sprig
    <g transform="translate(59 62) rotate(-13)">
      <path fill="#c95b15" d="M0 17L31 1L53 18L52 29L22 44L1 29Z"/>
      <path fill="#ffad21" d="M1 28L23 36L51 25L52 29L22 44Z"/>
      <g fill="url(#cut)" stroke="#fff1a3" stroke-width="1">
        <path d="M0 13L13 6L22 13L10 21Z"/>
        <path d="M16 5L29 0L39 6L25 12Z"/>
        <path d="M12 23L23 16L36 22L22 30Z"/>
        <path d="M27 14L41 8L52 14L38 21Z"/>
      </g>
    </g>
  '''),
  FoodId.peach: _art('fff1b8', 'ff9074', 'c73952', '''
    $_sprig
    <path fill="url(#leaf)" d="M59 36Q28 31 19 8Q47 8 59 36Z"/>
    <path fill="url(#body)" d="M56 32C86 16 110 40 105 65C101 89 77 101 61 111C45 103 7 86 15 51C19 31 38 23 56 32Z"/>
    <path fill="#bd3852" opacity=".68" d="M56 32Q34 66 61 109Q43 64 67 28Z"/>
    <path fill="#ffdd97" opacity=".7" d="M64 35Q53 62 58 74Q57 54 70 32Z"/>
    ${_glint(29, 48)}
    ${_glint(78, 41, .68)}
  '''),
  FoodId.pineapple: _art('fff4a1', 'f8b330', 'c66317', '''
    <path fill="#267951" d="M53 51Q46 22 24 18Q44 15 53 26L55 4Q70 13 69 34Q78 13 95 14Q83 23 73 52Z"/>
    <path fill="url(#leaf)" d="M55 57Q39 37 21 34Q39 28 55 37Q40 15 38 7Q55 11 64 32Q72 8 83 6L72 39Q83 26 101 31Q84 40 72 55Z"/>
    <rect x="28" y="39" width="64" height="73" rx="28" fill="url(#body)"/>
    <clipPath id="peel"><rect x="28" y="39" width="64" height="73" rx="28"/></clipPath>
    <g clip-path="url(#peel)" stroke="#b46521" stroke-width="2.2" opacity=".55">
      ${[for (int x = -50; x < 110; x += 18) '<path d="M$x 36l85 85M$x 120l85 -85"/>'].join()}
    </g>
    ${_glint(43, 57)}
  '''),
  FoodId.strawberry: _art('ff9a73', 'ff3b4f', 'ae1545', '''
    <path fill="url(#body)" d="M59 28C95 12 113 40 99 69C95 79 71 109 58 109C46 109 17 74 16 54C14 34 32 16 59 28Z"/>
    ${_seeds([(29, 51), (35, 65), (45, 80), (58, 94), (47, 57), (58, 70), (68, 83), (78, 68), (88, 54), (67, 52), (54, 84), (85, 41), (40, 42), (91, 63)], 'ffe288', 1.9)}
    <path fill="url(#leaf)" d="M53 26Q50 15 60 7L65 10Q59 18 61 26Q81 13 94 25L74 30L88 39L64 35L54 49L49 34L27 38L39 27L23 20Q42 14 53 26Z"/>
    ${_glint(34, 48, .76)}
  '''),
  FoodId.pear: _art('fff88a', 'aed63a', '4c8f28', '''
    $_sprig
    <path fill="url(#body)" d="M57 25C78 25 71 48 88 60C111 81 91 109 61 109C24 109 12 86 29 64C46 44 36 28 57 25Z"/>
    ${_seeds([(45, 82), (51, 86), (65, 48), (72, 72), (79, 90), (62, 93), (56, 71), (77, 81), (45, 93), (36, 84), (55, 54)], '7f9937', 1.1)}
    ${_glint(38, 72, 1.2)}
    ${_glint(50, 37, .57)}
  '''),
  FoodId.watermelon: _art('ff9378', 'ff4658', 'db1642', '''
    <path fill="#318354" d="M9 65L71 17L111 85Q71 127 24 89Z"/>
    <path fill="url(#leaf)" d="M9 65L62 18L102 84Q55 119 9 65"/>
    <path fill="#fff7b5" d="M14 60L62 18L98 78Q53 110 14 60"/>
    <path fill="url(#body)" d="M18 57L62 18L94 73Q53 102 18 57"/>
    <path fill="#ffe1ac" d="M62 18L71 17L110 78L97 77Z"/>
    <path fill="#fa5760" d="M62 18L71 17L104 71L94 73Z"/>
    ${_seeds([(37, 55), (50, 65), (63, 69), (80, 67), (53, 45), (67, 53)], '491a32', 2.5)}
    <path d="M51 82Q60 84 66 82" stroke="#ffb4a3" stroke-width="2" fill="none"/>
  '''),
  FoodId.avocado: _art('cce26a', '478543', '165348', '''
    <path fill="url(#body)" d="M37 29C41 11 64 10 72 29Q91 64 75 85C56 109 9 94 14 67Q17 55 37 29Z"/>
    ${_glint(35, 42, .72)}
    <g transform="rotate(17 75 72)">
      <path fill="#2a6f43" d="M57 39C63 15 85 12 92 39L108 75C117 116 48 124 44 85Q43 65 57 39Z"/>
      <path fill="#afdb55" d="M59 41C67 17 83 19 89 42L104 75C111 110 53 119 48 84Q48 64 59 41Z"/>
      <path fill="#ffed98" d="M62 47C70 24 80 24 86 46L99 77C108 102 58 114 53 82Z"/>
      <circle cx="76" cy="79" r="19" fill="#9f562a"/>
      <circle cx="73" cy="75" r="15" fill="#cf7432"/>
      ${_glint(69, 70, .57)}
    </g>
  '''),
  FoodId.kiwi: _art('f3d395', 'ac7039', '664629', '''
    <ellipse cx="47" cy="51" rx="34" ry="42" transform="rotate(42 47 51)" fill="url(#body)"/>
    ${_seeds([(27, 29), (23, 54), (53, 24), (66, 17), (42, 33), (37, 23), (40, 49), (56, 38), (68, 27)], '935d37', 1.2)}
    <circle cx="74" cy="72" r="39" fill="#925731"/>
    <circle cx="74" cy="70" r="36" fill="#e6ca75"/>
    <circle cx="74" cy="70" r="33" fill="#8cce43"/>
    ${[for (int i = 0; i < 20; i++) '<g transform="rotate(${18 * i} 74 70)"><path fill="#c4e865" d="M70 62L74 39L77 63Z"/><ellipse cx="74" cy="52" rx="1.6" ry="3" fill="#382f25"/></g>'].join()}
    <ellipse cx="74" cy="70" rx="10" ry="13" fill="#fff2c0"/>
  '''),
  FoodId.orange: _art('ffef89', 'ffa425', 'e95d16', '''
    ${_sphere(52, 63, 42)}
    $_sprig
    ${_seeds([(29, 65), (34, 69), (47, 55), (47, 74), (58, 67), (72, 42), (71, 50), (65, 35)], 'e78a20', 1)}
    <g transform="translate(83 79) rotate(-8)">
      <circle r="30" fill="#ed7514"/>
      <circle r="27" fill="#fff1bb"/>
      ${[for (int i = 0; i < 8; i++) '<path transform="rotate(${45 * i})" fill="#ffab27" d="M0 -4L-8 -22Q0 -26 8 -22Z"/>'].join()}
      <circle r="4" fill="#ffe687"/>
    </g>
  '''),
  FoodId.grapes: _art('e2b9ff', '9957d7', '4d247b', '''
    <path d="M52 43Q76 30 82 8" fill="none" stroke="#86502f" stroke-width="5"/>
    <path fill="url(#leaf)" d="M72 24Q55 4 24 11L32 20L17 24Q40 44 72 24Z"/>
    <path d="M37 20L72 24" fill="none" stroke="#1a7a49" stroke-width="2"/>
    ${_sphere(53, 94, 15)}${_sphere(40, 75, 16)}${_sphere(68, 76, 17)}
    ${_sphere(83, 50, 17)}${_sphere(28, 51, 16)}${_sphere(56, 59, 18)}
    ${_sphere(43, 39, 15)}${_sphere(69, 39, 16)}
  '''),
  FoodId.cherry: _art('ff7883', 'db1a44', '83123c', '''
    <path fill="none" stroke="#9cb73e" stroke-width="4" d="M35 67Q61 41 68 11Q67 42 80 78"/>
    <path fill="url(#leaf)" d="M67 16Q39 -1 14 35Q52 41 67 16Z"/>
    <path fill="#267944" d="M67 16Q37 25 25 31L64 21Z"/>
    ${_sphere(36, 78, 26)}
    ${_sphere(81, 82, 26)}
    <path fill="#a9ba44" d="M32 62L41 51L44 52L36 63ZM78 67L73 55L77 55L82 66Z"/>
  '''),
  FoodId.dragonFruit: _art('ff9cc4', 'ff4484', 'bb1767', '''
    <path fill="url(#body)" d="M20 75Q10 58 27 40L15 28L35 31L48 8L53 26Q73 6 78 5L72 32L97 25Q78 47 84 61L94 92L69 86C46 110 17 98 9 91L22 88L4 67Z"/>
    <path fill="url(#leaf)" d="M20 75L4 67L16 81ZM27 40L15 28L35 31L32 46ZM39 33L48 8L53 26ZM56 27L78 5L72 32L64 40ZM78 45L97 25L75 30Z"/>
    ${_glint(34, 51)}
    <g transform="rotate(24 78 76)">
      <ellipse cx="78" cy="76" rx="32" ry="37" fill="#e92779"/>
      <ellipse cx="78" cy="75" rx="27" ry="32" fill="#ffeae0"/>
      ${_seeds([(70, 51), (81, 52), (92, 59), (64, 62), (75, 63), (86, 65), (55, 70), (64, 75), (78, 74), (97, 71), (89, 79), (79, 84), (61, 85), (97, 88), (70, 90), (79, 97), (87, 91)], '392233', 1.45)}
    </g>
  '''),
};

final _pantry = <Staple, String>{
  Staple.rice: _art('a6fff0', '479ea2', '16546f', '''
    <ellipse cx="60" cy="52" rx="48" ry="20" fill="#598497"/>
    <path fill="#ffefcf" d="M13 54Q35 -13 87 26Q98 30 107 57L85 79H30Z"/>
    ${_seeds([(30, 39), (53, 25), (64, 41), (76, 30), (48, 50), (71, 55), (90, 42), (30, 52), (42, 38), (57, 34), (83, 49)], 'd9be95', 2)}
    <rect x="38" y="90" width="44" height="14" rx="5" fill="#377e91"/>
    <path fill="url(#body)" d="M12 51Q60 83 108 51Q100 99 60 99Q17 99 12 51Z"/>
    <path d="M14 57Q60 88 106 57M21 76Q60 100 100 76" stroke="#f7e8b5" stroke-width="4" fill="none"/>
  '''),
  Staple.fish: _art('ffeb94', 'fe8e50', 'bc3a3c', '''
    <path fill="#eb6438" d="M42 42Q56 12 82 29L73 46L72 74L59 96L46 91Z"/>
    <path fill="url(#body)" d="M8 59Q37 13 86 54L112 34L103 60L112 84L85 67Q34 111 8 59Z"/>
    <path fill="#ffe1b0" d="M15 68Q36 97 79 71Q43 79 15 68Z"/>
    <path d="M45 43Q32 59 45 75M52 45Q68 53 53 62M68 49Q81 56 68 64M57 61Q69 68 60 74" stroke="#ba4838" stroke-width="3" fill="none"/>
    <circle cx="27" cy="54" r="6" fill="#1d3943"/>
    <circle cx="25" cy="52" r="2" fill="#fff"/>
  '''),
  Staple.eggs: _art('fffdf4', 'ffefd3', 'cd8c57', '''
    <path fill="url(#body)" d="M20 68C18 49 41 10 59 10C76 10 101 39 100 68C99 123 20 123 20 68Z"/>
    ${_glint(41, 38, 1.18)}
    ${_seeds([(66, 36), (53, 76), (76, 64), (84, 72), (71, 84), (39, 81), (75, 56)], 'd89c65', 1.3)}
  '''),
};
