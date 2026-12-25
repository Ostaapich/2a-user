part of 'tracks_screen.dart';

class _AssemblyReviewTicket extends StatelessWidget {
  const _AssemblyReviewTicket({
    required this.countLabel,
    required this.codes,
    required this.facts,
    required this.check,
    required this.checking,
  });

  final String countLabel;
  final Iterable<String> codes;
  final List<(String, String)> facts;
  final AssemblyResolution? check;
  final bool checking;

  String _message(BuildContext context, AssemblyResolution result) {
    if (result.number case final number?) {
      return tr(
        context,
        ru: 'Сборка $number создана',
        en: 'Shipment $number created',
        be: 'Зборка $number створана',
        zh: '集运单 $number 已创建',
      );
    }
    if (result.missing) {
      return tr(
        context,
        ru: 'Сборка пока не найдена. Нажмите «Отправить на сборку» ещё раз.',
        zh: '暂未找到集运单。请再次点击“提交打包”。',
      );
    }
    return switch (result.statusCode) {
      401 => tr(
        context,
        ru: 'Сессия истекла. Войдите снова, чтобы проверить сборку.',
        zh: '登录已过期，请重新登录后核对集运单。',
      ),
      403 => tr(
        context,
        ru: 'Нет доступа к проверке сборки. Обратитесь в поддержку.',
        zh: '无权核对集运单，请联系客服。',
      ),
      404 => tr(
        context,
        ru: 'Проверка недоступна. Данные сохранены. Попробуйте позже.',
        zh: '暂时无法核对集运单。表单内容已保留，请稍后再试。',
      ),
      409 => tr(
        context,
        ru: 'Данные отправки не совпали. Обратитесь в поддержку.',
        zh: '无法确认上次提交的信息，请联系客服。',
      ),
      _ => tr(
        context,
        ru: 'Не удалось проверить сборку. Когда появится связь, нажмите «Отправить на сборку».',
        zh: '暂时无法核对集运单。网络恢复后，请点击“提交打包”。',
      ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return TrainingTarget(
      id: 'assembly.review.summary',
      child: _CargoPanel(
        inset: true,
        children: [
          if (check case final result?) ...[
            Semantics(
              liveRegion: true,
              child: _CargoModalRow(
                title: checking
                    ? tr(
                        context,
                        ru: 'Проверяем прошлую отправку…',
                        zh: '正在核对上次的提交结果…',
                      )
                    : _message(context, result),
                leading: result.number == null
                    ? null
                    : Icon(
                        Icons.check_circle_rounded,
                        color: design.statusInk('delivered'),
                      ),
                danger: !checking && result.number == null && !result.missing,
              ),
            ),
            const _CargoDivider(),
          ],
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 3,
              children: [
                Text(
                  countLabel,
                  style: design.text(17, FontWeight.w800, lineHeight: 22),
                ),
                Text(
                  codes.join(', '),
                  style: design.text(
                    13,
                    FontWeight.w700,
                    color: design.secondary,
                    lineHeight: 17,
                  ),
                ),
              ],
            ),
          ),
          // Edits after a timeout are not necessarily part of the saved request.
          if (check?.number == null) ...[
            CargoPerforation(
              background: design.surface,
              height: 10,
              lineInset: 12,
            ),
            for (var i = 0; i < facts.length; i++) ...[
              if (i > 0) const _CargoDivider(),
              _CargoFactRow(facts[i].$1, facts[i].$2),
            ],
          ],
        ],
      ),
    );
  }
}
