part of 'tracks_screen.dart';

class _CargoTaskStatus extends StatelessWidget {
  const _CargoTaskStatus({
    required this.text,
    required this.status,
    this.verticalPadding = 5,
  });

  final String text, status;
  final double verticalPadding;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final (tone, lightFill) = switch (status) {
      'pending' || 'new' => ('return_requested', const Color(0xFFFFF0D1)),
      'assigned' ||
      'in_progress' ||
      'at_warehouse' => ('pending', const Color(0xFFE1EFFB)),
      'completed' => ('delivered', const Color(0xFFDEF1E5)),
      _ => ('', design.muted),
    };
    final ink = design.statusInk(tone);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: design.dark ? ink.withValues(alpha: 0.13) : lightFill,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 9, vertical: verticalPadding),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 6,
          children: [
            SizedBox.square(
              dimension: 6,
              child: DecoratedBox(
                decoration: BoxDecoration(color: ink, shape: BoxShape.circle),
              ),
            ),
            Flexible(
              child: Text(
                text,
                style: design.text(
                  13,
                  FontWeight.w800,
                  color: ink,
                  lineHeight: 17,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// 46–48 dp square crops. Allow up to 2:1 photos to fill the shorter edge
// at device resolution, including when the server returns the original.
int _cargoPreviewPixels(BuildContext context) =>
    (96 * MediaQuery.devicePixelRatioOf(context)).ceil().clamp(120, 360);

Widget _cargoPreview(BuildContext context, String url) {
  final size = _cargoPreviewPixels(context);
  return AppCachedMediaImage(
    url: url,
    fit: BoxFit.cover,
    memCacheWidth: size,
    memCacheHeight: size,
  );
}

class _CargoPanel extends StatelessWidget {
  const _CargoPanel({required this.children, this.inset = false});

  final List<Widget> children;
  final bool inset;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final panel = Material(
      color: inset ? design.inset : design.surface,
      clipBehavior: Clip.antiAlias,
      borderOnForeground: design.bubble,
      shape: RoundedRectangleBorder(
        borderRadius: design.corners(15, 24),
        side: BorderSide(color: design.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
    return design.withCardShadow(panel);
  }
}

class _CargoDivider extends StatelessWidget {
  const _CargoDivider();

  @override
  Widget build(BuildContext context) => Divider(
    height: 1,
    thickness: 1,
    indent: 12,
    endIndent: 12,
    color: CargoDesign(context).border,
  );
}

class _CargoModalRow extends StatelessWidget {
  const _CargoModalRow({
    super.key,
    required this.title,
    this.description,
    this.leading,
    this.trailing,
    this.selected = false,
    this.searchMatch = false,
    this.onTap,
    this.height = 44,
    this.danger = false,
  });

  final String title;
  final String? description;
  final Widget? leading, trailing;
  final bool selected;
  final bool searchMatch;
  final VoidCallback? onTap;
  final double height;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final row = Ink(
      color: searchMatch
          ? Color.alphaBlend(
              design.accent.withValues(alpha: design.dark ? 0.24 : 0.14),
              design.surface,
            )
          : selected
          ? design.muted
          : null,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: height),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            child: Row(
              spacing: 8,
              children: [
                if (leading case final icon?) icon,
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 2,
                    children: [
                      Text(
                        title,
                        style: design.text(
                          15,
                          FontWeight.w800,
                          color: danger
                              ? design.statusInk('returned')
                              : design.ink,
                          lineHeight: 20,
                        ),
                      ),
                      if (description case final text?)
                        Text(
                          text,
                          style: design.text(
                            13,
                            FontWeight.w600,
                            color: design.secondary,
                            lineHeight: 17,
                          ),
                        ),
                    ],
                  ),
                ),
                if (trailing case final action?) action,
              ],
            ),
          ),
        ),
      ),
    );
    return searchMatch
        ? Semantics(
            hint: tr(context, ru: 'Совпадение с поиском', zh: '匹配搜索'),
            child: row,
          )
        : row;
  }
}

class _CargoFactRow extends StatelessWidget {
  const _CargoFactRow(this.label, this.value);
  final String label, value;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 36),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          spacing: 8,
          children: [
            Expanded(
              flex: 3,
              child: Text(
                label,
                style: design.text(
                  13,
                  FontWeight.w600,
                  color: design.secondary,
                  lineHeight: 18,
                ),
              ),
            ),
            Expanded(
              flex: 2,
              child: Text(
                value,
                textAlign: TextAlign.end,
                style: design.text(14, FontWeight.w700, lineHeight: 18),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CargoModalSwitch extends StatelessWidget {
  const _CargoModalSwitch({
    required this.value,
    required this.label,
    required this.onChanged,
  });

  final bool value;
  final String label;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    void toggle() => onChanged(!value);
    return Semantics(
      label: label,
      toggled: value,
      onTap: toggle,
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: toggle,
        child: SizedBox.square(
          dimension: 44,
          child: Center(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              width: 36,
              height: 22,
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                color: value ? design.accent : design.muted,
                border: Border.all(
                  color: value ? design.accent : design.border,
                ),
                borderRadius: BorderRadius.circular(11),
              ),
              child: AnimatedAlign(
                duration: const Duration(milliseconds: 160),
                alignment: value ? Alignment.centerRight : Alignment.centerLeft,
                child: const DecoratedBox(
                  decoration: BoxDecoration(
                    color: Color(0xFFFFFDFA),
                    shape: BoxShape.circle,
                  ),
                  child: SizedBox.square(dimension: 16),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

String _assemblyDescriptionHint(BuildContext context, List<TrackItem> tracks) {
  if (tracks.isEmpty) {
    return tr(
      context,
      ru: 'Для этого тарифа укажите, какие товары входят в сборку.',
      zh: '此运价需要填写整单商品描述。',
    );
  }
  if (tracks.length == 1) {
    final code = tracks.single.code;
    return tr(
      context,
      ru: 'В треке $code не указан товар. Опишите, что входит в сборку.',
      en: 'There\'s no item on track $code. Describe what\'s in the shipment.',
      be: 'У трэку $code не паказаны тавар. Апішыце, што ўваходзіць у зборку.',
      zh: '运单 $code 缺少商品名称，请填写整单商品描述。',
    );
  }
  final codes = tracks.take(3).map((t) => t.code).join(', ');
  final more = tracks.length - 3;
  final shortList = more > 0
      ? tr(
          context,
          ru: '$codes и ещё $more',
          en: '$codes and $more',
          be: '$codes і іншыя $more',
          zh: '$codes 等共 ${tracks.length} 个运单',
        )
      : codes;
  return tr(
    context,
    ru: 'Не указаны товары в треках $shortList. Введите общее описание для сборки.',
    en: 'No items are listed on parcels $shortList. Enter a general description for shipment.',
    be: 'Не пазначаны тавары ў трэках $shortList. Увядзіце агульны апісанне для зборкі.',
    zh: '$shortList 缺少商品名称，请填写整单商品描述。',
  );
}

class _CargoLabeledField extends StatelessWidget {
  const _CargoLabeledField({
    required this.label,
    required this.hint,
    required this.controller,
    required this.onChanged,
    this.focusNode,
    this.suffixIcon,
    this.numeric = false,
    this.requiredEmpty = false,
    this.singleLine = false,
    this.enabled = true,
  });

  final FocusNode? focusNode;
  final Widget? suffixIcon;
  final String label, hint;
  final TextEditingController controller;
  final ValueChanged<String>? onChanged;
  final bool numeric, requiredEmpty, singleLine, enabled;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 5,
      children: [
        Text(
          label,
          style: design.text(
            13,
            FontWeight.w700,
            color: design.secondary,
            lineHeight: 17,
          ),
        ),
        Semantics(
          label: label,
          child: TextField(
            controller: controller,
            focusNode: focusNode,
            enabled: enabled,
            keyboardType: numeric
                ? TextInputType.number
                : singleLine
                ? TextInputType.text
                : TextInputType.multiline,
            minLines: numeric || singleLine ? 1 : 2,
            maxLines: numeric || singleLine ? 1 : 4,
            inputFormatters: numeric
                ? [FilteringTextInputFormatter.digitsOnly]
                : null,
            onChanged: onChanged,
            onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
            style: design.text(14, FontWeight.w700, lineHeight: 18),
            decoration: cargoModalInputDecoration(
              design,
              hint,
              numeric: numeric,
              requiredEmpty: requiredEmpty,
            ).copyWith(suffixIcon: suffixIcon),
          ),
        ),
      ],
    );
  }
}
