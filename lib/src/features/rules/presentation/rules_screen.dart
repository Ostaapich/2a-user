import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/ui/app_skeleton.dart';
import '../../../core/ui/app_search_field.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/ui/tutorial_card.dart';
import '../../../core/utils/locale_text.dart';
import '../../help/presentation/help_ui.dart';
import '../../profile/presentation/cargo_profile_ui.dart';
import '../../training/presentation/training_target.dart';
import '../data/rules_provider.dart';
import '../domain/rule_item.dart';

class RulesScreen extends ConsumerStatefulWidget {
  const RulesScreen({super.key});

  @override
  ConsumerState<RulesScreen> createState() => _RulesScreenState();
}

class _RulesScreenState extends ConsumerState<RulesScreen> {
  final _scroll = ScrollController();
  final _search = TextEditingController();
  final _listKey = GlobalKey();
  final _firstRuleKey = GlobalKey();
  String _query = '';

  @override
  void dispose() {
    _scroll.dispose();
    _search.dispose();
    super.dispose();
  }

  String _normalize(String text) =>
      text.trim().toLowerCase().replaceAll('ё', 'е');

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final rules = ref.watch(rulesListProvider);
    final items = rules.value;
    final matches = items == null
        ? <(int, RuleItem)>[]
        : items.indexed
              .where(
                (entry) => _normalize(
                  '${entry.$2.title} ${entry.$2.content}',
                ).contains(_query),
              )
              .toList();
    final noResults = _query.isNotEmpty && matches.isEmpty;
    final body = HelpPageList(
      controller: _scroll,
      listKey: _listKey,
      onRefresh: () async {
        ref.invalidate(rulesListProvider);
        await ref.read(rulesListProvider.future);
      },
      children: [
        HelpPageHeader(tr(context, ru: 'Правила', zh: '规则')),
        if (items == null) ...[
          const SizedBox(height: 17),
          if (rules.hasError)
            HelpStateCard(
              title: tr(
                context,
                ru: 'Не удалось загрузить правила',
                zh: '无法加载规则',
              ),
              message: tr(
                context,
                ru: 'Проверьте интернет и попробуйте ещё раз.',
                zh: '请检查网络后重试。',
              ),
              onRetry: () => ref.invalidate(rulesListProvider),
            )
          else
            HelpStateCard(
              title: tr(context, ru: 'Загружаем правила', zh: '正在加载规则'),
              loadingKind: SkeletonKind.row,
              loading: true,
            ),
        ] else ...[
          SizedBox(height: noResults ? 17 : 13),
          AppSearchField(
            cargo: true,
            radius: 11,
            cargoIcon: 'helpSearch',
            cargoClearIcon: 'helpSearchClose',
            prefixWidth: 38,
            controller: _search,
            hintText: tr(context, ru: 'Поиск по правилам', zh: '搜索规则'),
            onChanged: (value) => setState(() => _query = _normalize(value)),
          ),
          SizedBox(height: noResults ? 17 : 13),
          if (matches.isEmpty)
            HelpStateCard(
              icon: 'helpSearch',
              title: _query.isEmpty
                  ? tr(context, ru: 'Правила не найдены', zh: '未找到规则')
                  : tr(context, ru: 'Ничего не найдено', zh: '没有找到结果'),
              message: _query.isEmpty
                  ? tr(
                      context,
                      ru: 'Здесь появятся актуальные условия работы и доставки.',
                      zh: '这里将显示最新服务和配送规则。',
                    )
                  : tr(
                      context,
                      ru: 'Попробуйте другой запрос.',
                      zh: '请尝试其他关键词。',
                    ),
            )
          else ...[
            if (_query.isNotEmpty) ...[
              Text(
                tr(
                  context,
                  ru: _matchesLabel(matches.length),
                  be: 'Знойдзена правілаў: ${matches.length}',
                  en: 'Rules found: ${matches.length}',
                  zh: '找到 ${matches.length} 条规则',
                ),
                style: design.text(
                  13,
                  FontWeight.w700,
                  color: design.secondary,
                  lineHeight: 18,
                ),
              ),
              const SizedBox(height: 13),
            ],
            for (final (index, (originalIndex, item)) in matches.indexed) ...[
              if (index > 0) const CargoProfileDivider(),
              TrainingTarget(
                key: index == 0 ? _firstRuleKey : null,
                id: index == 0 ? 'rules.open' : 'rules.open.${item.slug}',
                child: HelpLinkRow(
                  title: item.title,
                  titleSize: 15,
                  subtitle: item.excerpt.isEmpty ? null : item.excerpt,
                  leading: SizedBox(
                    width: 30,
                    child: Text(
                      (item.order > 0 ? item.order : originalIndex + 1)
                          .toString()
                          .padLeft(2, '0'),
                      style: design.text(
                        13,
                        FontWeight.w800,
                        lineHeight: 17,
                        color: design.secondary,
                      ),
                    ),
                  ),
                  onTap: () => context.push('/rules/${item.slug}'),
                ),
              ),
            ],
          ],
        ],
      ],
    );
    return TutorialScreenWrapper(
      screenKey: 'rules',
      steps: [
        TutorialStep(
          icon: Icons.rule_rounded,
          title: tr(
            context,
            ru: 'Правила оказания услуг',
            en: 'Rules for service delivery',
            be: 'Правілы аказання паслуг',
            zh: '服务交付规则',
          ),
          description: tr(
            context,
            ru: 'Здесь собраны условия работы и доставки.',
            en: 'Here are our service and delivery terms.',
            be: 'Тут сабраны ўмовы працы і дастаўкі.',
            zh: '这里列出了服务和配送条款。',
          ),
          targetKey: _listKey,
        ),
        TutorialStep(
          icon: Icons.open_in_new_rounded,
          title: tr(
            context,
            ru: 'Читать правило',
            en: 'Read Rule',
            be: 'Чытаць правіла',
            zh: '朗读规则',
          ),
          description: tr(
            context,
            ru: 'Нажмите на пункт, чтобы открыть полный текст.',
            en: 'Press the paragraph to open the full text.',
            be: 'Націсніце на пункт, каб адкрыць поўны тэкст.',
            zh: '按下段落打开全文。',
          ),
          targetKey: _firstRuleKey,
        ),
      ],
      child: body,
    );
  }

  String _matchesLabel(int count) {
    if (count % 100 >= 11 && count % 100 <= 14) return 'Найдено $count пунктов';
    return switch (count % 10) {
      1 => 'Найден $count пункт',
      2 || 3 || 4 => 'Найдено $count пункта',
      _ => 'Найдено $count пунктов',
    };
  }
}
