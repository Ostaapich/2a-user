import 'package:flutter/material.dart';
import 'package:twoalogisticcabineuser/src/core/utils/locale_text.dart';

import 'freight_badges.dart';
import 'freight_medal.dart';
import 'freight_progress.dart';

const _ink = Color(0xff143b35);
const _secondary = Color(0xff48635d);
const _mint = Color(0xffabeed9);
const _gold = Color(0xffffd188);
const _title = TextStyle(
  color: _ink,
  fontSize: 15,
  height: 1.2,
  fontWeight: FontWeight.w800,
);
const _small = TextStyle(
  color: _secondary,
  fontSize: 13,
  height: 1.3,
  fontWeight: FontWeight.w600,
);

/// The scroll view is owned by the host sheet. No account or game data is
/// retained here when a different snapshot appears.
class FreightAlbum extends StatelessWidget {
  const FreightAlbum({super.key, required this.progress});
  final FreightProgress progress;

  @override
  Widget build(BuildContext context) {
    final count = progress.earned;
    final max = FreightProgress.total;
    return ColoredBox(
      color: const Color(0xfff2f7f4),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                gradient: const LinearGradient(
                  colors: [Color(0xff10342f), Color(0xff196457)],
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.emoji_events_rounded,
                          size: 32,
                          color: _gold,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Wrap(
                            spacing: 8,
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                tr(context, ru: 'Получено', zh: '已获得'),
                                style: _title.copyWith(color: Colors.white),
                              ),
                              Text(
                                '$count / $max',
                                style: _title.copyWith(
                                  fontSize: 22,
                                  color: _gold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _Meter(
                      count / max,
                      color: _mint,
                      track: const Color(0x33ffffff),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      count == max
                          ? tr(
                              context,
                              ru: 'Все пять серий собраны!',
                              zh: '五组徽章全部集齐！',
                            )
                          : tr(
                              context,
                              ru: 'Откройте серию, чтобы увидеть все значки.',
                              zh: '点开每组查看全部徽章。',
                            ),
                      style: _small.copyWith(color: const Color(0xffdcf7ee)),
                    ),
                  ],
                ),
              ),
            ),
            for (final series in FreightSeries.values) ...[
              const SizedBox(height: 9),
              _SeriesCard(series: series, progress: progress),
            ],
          ],
        ),
      ),
    );
  }
}

class _Meter extends StatelessWidget {
  const _Meter(this.value, {required this.color, required this.track});
  final double value;
  final Color color, track;
  @override
  Widget build(BuildContext context) => LinearProgressIndicator(
    value: value,
    minHeight: 6,
    color: color,
    backgroundColor: track,
    borderRadius: BorderRadius.circular(6),
  );
}

class _SeriesCard extends StatefulWidget {
  const _SeriesCard({required this.series, required this.progress});
  final FreightSeries series;
  final FreightProgress progress;
  @override
  State<_SeriesCard> createState() => _SeriesCardState();
}

class _SeriesCardState extends State<_SeriesCard> {
  bool open = false;
  FreightBadge? selected;
  @override
  Widget build(BuildContext context) {
    String t(String ru, String zh) => tr(context, ru: ru, zh: zh);
    final s = widget.series;
    final (label, icon, color, rule) = _seriesDetails(context, s);
    final value = widget.progress.value(s);
    final next = s.next(value);
    final count = widget.progress.unlocked(s);
    final total = s.badges.length;
    String amount(num n) => _amount(context, s, n);

    final achieved =
        '${amount(value)} / ${amount(next?.target ?? s.badges.last.target)}';
    final remaining = next == null ? '' : amount(next.target - value);
    final goal = next == null
        ? t('Серия собрана!', '已集齐！')
        : next.title(context);
    final metrics = next == null ? amount(value) : achieved;
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            expanded: open,
            button: true,
            child: InkWell(
              key: ValueKey('series-${s.name}'),
              onTap: () => setState(() => open = !open),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        DecoratedBox(
                          decoration: BoxDecoration(
                            color: color.withValues(alpha: .1),
                            borderRadius: BorderRadius.circular(11),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(8),
                            child: Icon(icon, color: color, size: 21),
                          ),
                        ),
                        const SizedBox(width: 9),
                        Expanded(child: Text(label, style: _title)),
                        const SizedBox(width: 5),
                        Text(
                          '$count/$total',
                          style: _small.copyWith(
                            color: color,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Icon(
                          open
                              ? Icons.expand_less_rounded
                              : Icons.expand_more_rounded,
                          color: _secondary,
                          size: 20,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      goal,
                      style: _title.copyWith(color: color, fontSize: 16),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      alignment: WrapAlignment.spaceBetween,
                      children: [
                        Text(metrics, style: _small),
                        if (next != null)
                          Text(
                            tr(
                              context,
                              ru: 'Ещё $remaining',
                              en: '$remaining more',
                              be: 'Яшчэ $remaining',
                              zh: '还差 $remaining',
                            ),
                            style: _small.copyWith(color: color),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    _Meter(
                      next == null ? 1 : value / next.target,
                      color: color,
                      track: color.withValues(alpha: .12),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (open)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(rule, style: _small),
                  const SizedBox(height: 8),
                  for (final (i, badge) in s.badges.indexed)
                    _BadgeRow(
                      key: ValueKey('badge-${s.name}-${badge.target}'),
                      icon: icon,
                      rank: i + 1,
                      expanded: selected == badge,
                      onTap: () => setState(
                        () => selected = selected == badge ? null : badge,
                      ),
                      detail:
                          '$label · ${amount(value)} / ${amount(badge.target)}',
                      left: badge.reached(value)
                          ? null
                          : amount(badge.target - value),
                      title: badge.title(context),
                      threshold: amount(badge.target),
                      done: badge.reached(value),
                      color: color,
                      next: badge == next,
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _BadgeRow extends StatelessWidget {
  const _BadgeRow({
    super.key,
    required this.title,
    required this.threshold,
    required this.done,
    required this.color,
    required this.next,
    required this.detail,
    required this.left,
    required this.icon,
    required this.rank,
    required this.expanded,
    required this.onTap,
  });
  final String title, threshold, detail;
  final String? left;
  final bool done, next, expanded;
  final VoidCallback onTap;
  final int rank;
  final IconData icon;
  final Color color;
  @override
  Widget build(BuildContext context) {
    String t(String ru, String zh) => tr(context, ru: ru, zh: zh);
    final state = done
        ? t('Получено', '已获得')
        : next
        ? t('Следующая цель', '下一个目标')
        : t('Пока закрыто', '未解锁');
    final text = tr(
      context,
      ru: 'Ступень $rank',
      zh: '第 $rank 阶',
      en: 'Tier $rank',
      be: 'Ступень $rank',
    );
    final hint = left == null
        ? state
        : tr(
            context,
            ru: 'Ещё $left',
            en: '$left more',
            be: 'Яшчэ $left',
            zh: '还差 $left',
          );
    return Semantics(
      button: true,
      expanded: expanded,
      onTap: onTap,
      label:
          '$text. $title. $threshold. $state. ${expanded ? '$detail. $hint' : ''}',
      excludeSemantics: true,
      child: Material(
        color: expanded
            ? _ink
            : next
            ? color.withValues(alpha: .08)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: AnimatedSize(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 6),
              child: expanded
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Center(
                          child: FreightMedal(
                            icon: icon,
                            color: color,
                            earned: done,
                            rank: rank,
                            size: 102,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          title,
                          style: _title.copyWith(
                            color: Colors.white,
                            fontSize: 17,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 3),
                        Text(
                          detail,
                          style: _small.copyWith(
                            color: const Color(0xffd9ebe6),
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '$text · $hint',
                          style: _small.copyWith(
                            color: _gold,
                            fontWeight: FontWeight.w800,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 6),
                      ],
                    )
                  : Row(
                      children: [
                        FreightMedal(
                          icon: icon,
                          color: color,
                          earned: done,
                          rank: rank,
                          size: 36,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            spacing: 6,
                            children: [
                              Text(
                                title,
                                style: _small.copyWith(
                                  color: done || next ? _ink : _secondary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                threshold,
                                style: _small.copyWith(
                                  color: done || next ? color : _secondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          done
                              ? Icons.check_rounded
                              : next
                              ? Icons.flag_outlined
                              : Icons.lock_outline_rounded,
                          size: 15,
                          color: done || next ? color : _secondary,
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

(String, IconData, Color, String) _seriesDetails(
  BuildContext context,
  FreightSeries s,
) {
  String t(String ru, String zh) => tr(context, ru: ru, zh: zh);
  return switch (s) {
    FreightSeries.weight => (
      t('Вес отправок', '已发货重量'),
      Icons.scale_outlined,
      const Color(0xff137160),
      t(
        'Складываем вес всех коробок. Учитываем отправки, в которых взвешена каждая коробка.',
        '累计已发货且重量完整的包裹实重。',
      ),
    ),
    FreightSeries.tracks => (
      t('Треки в ожидании', '预报运单'),
      Icons.bookmark_add_outlined,
      const Color(0xff335e9a),
      t(
        'Треки, которые вы добавили до приёмки. После приёмки они остаются в зачёте.',
        '您在入库前添加的运单，入库后仍计入。',
      ),
    ),
    FreightSeries.photos => (
      t('Фотоотчёты', '拍照申请'),
      Icons.photo_camera_outlined,
      const Color(0xff805098),
      t(
        'Одна заявка на фотоотчёт даёт один шаг, сколько бы снимков в ней ни было. Отмены и видео не учитываем.',
        '每份拍照申请只算一次，不含已取消的申请和视频。',
      ),
    ),
    FreightSeries.shipments => (
      t('Отправлено сборок', '已发货批次'),
      Icons.local_shipping_outlined,
      const Color(0xffa35619),
      t(
        'Даже если коробок несколько, одна отправленная сборка даёт один шаг.',
        '无论有多少箱，一次集运发货只算一次。',
      ),
    ),
    FreightSeries.received => (
      t('Принято на складе', '仓库已签收'),
      Icons.inventory_2_outlined,
      const Color(0xff266d82),
      t(
        'Засчитываем первую приёмку каждого трека на склад. Повторный скан ничего не меняет.',
        '每个运单首次入库时计入，重复扫描不累加。',
      ),
    ),
  };
}

String _amount(BuildContext context, FreightSeries series, num n) {
  String t(String ru, String zh) => tr(context, ru: ru, zh: zh);
  if (series != FreightSeries.weight) return n.toString();
  final grams = (n * 1000).round();
  if (grams > 0 && grams < 1000) return '$grams ${t('г', '克')}';
  final kg = (grams / 1000)
      .toStringAsFixed(3)
      .replaceFirst(RegExp(r'\.?0+$'), '');
  return "${const {'zh', 'en'}.contains(AppCopy.languageOf(context)) ? kg : kg.replaceFirst('.', ',')} ${t('кг', '公斤')}";
}

/// Targets are public game rules. No locks, earned marks or personal counters
/// can be inferred while the statistics endpoint is unavailable.
class FreightGoals extends StatelessWidget {
  const FreightGoals({
    super.key,
    this.onRetry,
    this.loading = false,
    this.title,
    this.detail,
  });
  final VoidCallback? onRetry;
  final bool loading;
  final String? title, detail;

  @override
  Widget build(BuildContext context) => Material(
    color: const Color(0xfff2f7f4),
    borderRadius: BorderRadius.circular(16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 14, 12, 0),
          child: Text(
            loading
                ? tr(
                    context,
                    ru: 'Сверяем достижения с грузами…',
                    zh: '正在更新货运成就…',
                  )
                : title ??
                      tr(
                        context,
                        ru: 'Достижения пока недоступны',
                        zh: '成就暂不可用',
                      ),
            style: _title,
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
          child: Text(
            loading
                ? tr(
                    context,
                    ru: 'Пока загружается прогресс, можно раскрыть любую серию значков.',
                    zh: '进度加载中，可以先查看各系列徽章。',
                  )
                : detail ??
                      tr(
                        context,
                        ru: 'Статистика по грузам пока недоступна. Можно посмотреть условия получения значков.',
                        zh: '货运统计暂时不可用，您可以查看各组徽章的获取条件。',
                      ),
            style: _small,
          ),
        ),
        if (loading)
          const SizedBox(height: 10)
        else
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              style: TextButton.styleFrom(foregroundColor: _ink),
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: Text(tr(context, ru: 'Повторить', zh: '重试')),
            ),
          ),
        for (final series in FreightSeries.values) _goals(context, series),
      ],
    ),
  );

  Widget _goals(BuildContext context, FreightSeries series) {
    final (label, icon, color, rule) = _seriesDetails(context, series);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 4, 6),
      child: ExpansionTile(
        key: ValueKey('goals-${series.name}'),
        tilePadding: const EdgeInsets.symmetric(horizontal: 10),
        childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
        expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
        leading: Icon(icon, color: color, size: 22),
        title: Text(label, style: _title),
        iconColor: _ink,
        collapsedIconColor: _secondary,
        backgroundColor: Colors.white,
        collapsedBackgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        collapsedShape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        children: [
          Text(rule, style: _small),
          for (final badge in series.badges)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Wrap(
                spacing: 8,
                alignment: WrapAlignment.spaceBetween,
                children: [
                  Text(
                    badge.title(context),
                    style: _small.copyWith(color: _ink),
                  ),
                  Text(
                    _amount(context, series, badge.target),
                    style: _small.copyWith(color: color),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
