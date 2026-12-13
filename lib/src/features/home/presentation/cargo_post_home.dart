part of 'cargo_home_widgets.dart';

// The compact Cargo dashboard when 2A Post is available (Pixso 34:208302,
// 34:220703). It uses the same rates, counts, and actions as regular Cargo.
Widget _postHomeIdentity(
  BuildContext context,
  String name,
  VoidCallback onProfile,
) {
  final design = CargoDesign(context);
  final corners = design.corners(10, 20);
  return Semantics(
    button: true,
    label: tr(context, ru: 'Открыть профиль', zh: '打开个人资料'),
    child: Material(
      color: design.bubble ? design.inset : design.muted,
      shape: RoundedRectangleBorder(
        borderRadius: corners,
        side: BorderSide(color: design.border),
      ),
      child: InkWell(
        onTap: onProfile,
        borderRadius: corners,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(13, 10, 13, 17),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 7,
            children: [
              Text(
                tr(context, ru: 'Добрый день', zh: '您好'),
                style: design.text(
                  12,
                  FontWeight.w700,
                  color: design.secondary,
                  lineHeight: 14,
                ),
              ),
              Text(
                name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: design.text(22, FontWeight.w800, lineHeight: 26),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

extension on CargoHomeRates {
  Widget _postHomeRates(
    BuildContext context,
    List<(String, String, double?)> quotes,
  ) {
    final design = CargoDesign(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        Text(
          tr(context, ru: 'Курс валют', zh: '汇率'),
          style: design.text(18, FontWeight.w800, lineHeight: 21),
        ),
        DecoratedBox(
          decoration: design.box(radius: 12, bubbleRadius: 22),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (index, (label, symbol, amount))
                    in quotes.indexed) ...[
                  if (index > 0)
                    VerticalDivider(
                      width: 1,
                      thickness: 1,
                      color: design.border,
                      indent: 12,
                      endIndent: 12,
                    ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(13, 9, 13, 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 5,
                        children: [
                          ExcludeSemantics(
                            child: Text(
                              label,
                              style: design.text(
                                12,
                                FontWeight.w700,
                                color: design.secondary,
                                lineHeight: 14,
                              ),
                            ),
                          ),
                          _quote(context, label, symbol, amount, false),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        if (rate.hasError) _retryRates(context),
      ],
    );
  }
}

Widget _postHomeStages(
  BuildContext context,
  String title,
  List<CargoStage> stages,
  CargoHomeTrackActions? actions,
) {
  final design = CargoDesign(context);
  final assembly = actions == null;
  final style = design.text(
    assembly ? 22 : 23,
    FontWeight.w800,
    lineHeight: assembly ? 26 : 27,
  );
  final corners = assembly ? design.corners(12, 22) : design.corners(13, 23);

  Widget summary(CargoStage stage) => Material(
    type: MaterialType.transparency,
    child: InkWell(
      borderRadius: corners,
      onTap: stage.count == null ? null : stage.onTap,
      child: Padding(
        padding: assembly
            ? const EdgeInsets.fromLTRB(10, 10, 7, 15)
            : const EdgeInsets.fromLTRB(11, 12, 10, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: assembly ? 10 : 4,
          children: [
            Row(
              spacing: 6,
              children: [
                if (!assembly)
                  PostIcon(
                    stage.icon == 'truck' ? 'truck' : 'box',
                    size: 17,
                    color: design.ink,
                  ),
                Flexible(
                  child: Text(
                    stage.title,
                    style: design.text(
                      assembly ? 12 : 13,
                      FontWeight.w700,
                      color: design.secondary,
                      lineHeight: assembly ? 14 : 15,
                    ),
                  ),
                ),
              ],
            ),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                stage.count == null
                    ? '—'
                    : NumberFormat.decimalPattern(
                        Localizations.localeOf(context).toLanguageTag(),
                      ).format(stage.count),
                style: style,
              ),
            ),
          ],
        ),
      ),
    ),
  );

  final row = IntrinsicHeight(
    child: Row(
      spacing: assembly ? 0 : _homeTrackCardGap,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (index, stage) in stages.indexed)
          Expanded(
            child: actions == null
                ? summary(stage)
                : DecoratedBox(
                    decoration: design.box(radius: 13, bubbleRadius: 23),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(child: summary(stage)),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          child: Row(
                            spacing: 3,
                            children: [
                              for (var i = 0; i < 24; i++)
                                Expanded(
                                  child: ColoredBox(
                                    color: design.border,
                                    child: const SizedBox(height: 1),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(7, 6, 7, 8),
                          child: _postTrackAction(
                            context,
                            actions,
                            add: index == 0,
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
      ],
    ),
  );
  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: assembly ? 6 : 7,
    children: [
      Text(title, style: style),
      if (assembly)
        DecoratedBox(
          decoration: design.box(radius: 12, bubbleRadius: 22),
          child: row,
        )
      else
        TrainingTarget(id: 'home.tracks', child: row),
    ],
  );
}

Widget _postTrackAction(
  BuildContext context,
  CargoHomeTrackActions actions, {
  required bool add,
}) {
  final design = CargoDesign(context);
  final onTap = add ? actions.onAddTrack : actions.onCreateAssembly;
  final label = add
      ? tr(context, ru: 'Добавить трек', zh: '添加运单')
      : tr(context, ru: 'Создать сборку', zh: '创建合箱');
  final style = add
      ? design.outline(radius: 9, height: 35)
      : design.filled(radius: 9, height: 35);
  final buttonStyle = style.copyWith(
    visualDensity: VisualDensity.standard,
    padding: const WidgetStatePropertyAll(
      EdgeInsets.symmetric(horizontal: 6, vertical: 5),
    ),
    textStyle: WidgetStatePropertyAll(
      design.text(13, FontWeight.w800, lineHeight: 15),
    ),
  );
  final text = Text(label, textAlign: TextAlign.center);
  return add
      ? OutlinedButton(onPressed: onTap, style: buttonStyle, child: text)
      : FilledButton(onPressed: onTap, style: buttonStyle, child: text);
}
