import 'package:flutter/material.dart';

import 'package:go_router/go_router.dart';

import '../../../core/ui/cargo_design.dart';
import '../../help/presentation/help_ui.dart';
import '../../profile/presentation/cargo_profile_ui.dart';
import '../../../core/ui/app_layout.dart';
import '../../../core/utils/locale_text.dart';
import '../data/training_progress.dart';
import 'training_lessons.dart';
import 'training_ui.dart';

class TrainingScreen extends StatefulWidget {
  final TrainingProgressStore store;
  final double topPadding;
  final String? initialLessonId;
  final bool initialPractice;
  final bool hasTourProgress;
  final VoidCallback? onStartTour;
  final VoidCallback? onStartPractice;
  final void Function(String lessonId, int step)? onShowInApp;

  const TrainingScreen({
    super.key,
    required this.store,
    this.topPadding = 0,
    this.initialLessonId,
    this.initialPractice = false,
    this.hasTourProgress = false,
    this.onStartTour,
    this.onStartPractice,
    this.onShowInApp,
  });

  @override
  State<TrainingScreen> createState() => _TrainingScreenState();
}

class _TrainingScreenState extends State<TrainingScreen> {
  late TrainingProgress _progress;
  final _scroll = ScrollController();
  String? _lessonId;
  bool _saving = false;
  bool _saveFailed = false;

  @override
  void initState() {
    super.initState();
    _progress = widget.store.read();
    _lessonId = widget.initialLessonId;
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<bool> _save(TrainingProgress next) async {
    if (_saving) return false;
    setState(() {
      _saving = true;
      _saveFailed = false;
    });
    var success = false;
    try {
      success = await widget.store.save(next);
    } catch (_) {
      success = false;
    }
    if (!mounted) return false;
    setState(() {
      _saving = false;
      _saveFailed = !success;
      _progress = next;
    });
    return success;
  }

  void _scrollTop() {
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  Future<void> _open(
    TrainingLesson lesson, {
    TrainingProgress? progress,
  }) async {
    final step = (_progress.steps[lesson.id] ?? 0).clamp(
      0,
      lesson.steps.length - 1,
    );
    await _save((progress ?? _progress).visit(lesson.id, step));
    if (!mounted) return;
    setState(() {
      _lessonId = lesson.id;
    });
    _scrollTop();
  }

  void _catalog() {
    setState(() {
      _lessonId = null;
    });
    _scrollTop();
  }

  bool get _canReturnToSource =>
      _lessonId != null &&
      _lessonId == widget.initialLessonId &&
      GoRouter.maybeOf(context)?.canPop() == true;

  @override
  Widget build(BuildContext context) {
    final lessons = trainingLessons(context);
    final index = lessons.indexWhere((lesson) => lesson.id == _lessonId);
    final lesson = index < 0 ? null : lessons[index];
    return Theme(
      data: TrainingUi.theme(context),
      child: DefaultTextStyle(
        style: TrainingUi.body,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: AppLayout.contentMaxWidth(context),
            ),
            child: PopScope(
              canPop: !_saving && (lesson == null || _canReturnToSource),
              onPopInvokedWithResult: (didPop, result) {
                if (!didPop && !_saving) _catalog();
              },
              child: AbsorbPointer(
                absorbing: _saving,
                child: ListView(
                  controller: _scroll,
                  padding: EdgeInsets.fromLTRB(
                    16,
                    widget.topPadding + 6,
                    16,
                    32 + MediaQuery.viewInsetsOf(context).bottom,
                  ),
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (_saving) const LinearProgressIndicator(),
                        if (_saveFailed)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Text(
                              tr(
                                context,
                                ru: 'Прогресс пока сохранён только в этом окне. Можно продолжать чтение и повторить сохранение.',
                                zh: '进度暂时仅保存在当前页面中。您可以继续阅读并重试保存。',
                              ),
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.error,
                              ),
                            ),
                          ),
                        if (_saveFailed)
                          TextButton.icon(
                            key: const Key('training-retry-save'),
                            onPressed: () => _save(_progress),
                            icon: const Icon(Icons.refresh),
                            label: Text(
                              tr(
                                context,
                                ru: 'Повторить сохранение',
                                zh: '重新保存',
                              ),
                            ),
                          ),
                        if (lesson == null)
                          ..._buildCatalog(lessons)
                        else
                          ..._buildLesson(lesson, index, lessons),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _buildCatalog(List<TrainingLesson> lessons) {
    final design = CargoDesign(context);
    bool completed(TrainingLesson lesson) {
      final status = _progress.statuses[lesson.id];
      return status == TrainingLessonStatus.read ||
          status == TrainingLessonStatus.practiced;
    }

    final count = lessons.where(completed).length;
    final resume = lessons.firstWhere(
      (lesson) => lesson.id == _progress.lastLessonId,
      orElse: () => lessons.first,
    );
    final groups = [
      (
        tr(context, ru: 'Посылки и доставка', zh: '包裹与运输'),
        [
          'cabinet',
          'warehouse',
          'tracks',
          'track_actions',
          'assembly',
          'delivery',
        ],
      ),
      (
        tr(context, ru: 'Оплата и покупки', zh: '支付与购物'),
        ['tariffs', 'payments', 'self_buyout', 'purchases', 'organizer'],
      ),
      (tr(context, ru: 'Помощь', zh: '帮助'), ['help']),
    ];
    final byId = {for (final lesson in lessons) lesson.id: lesson};
    final firstRun = _progress.lastLessonId == null && !widget.hasTourProgress;
    void start() {
      if (widget.onStartTour case final startTour?) {
        startTour();
      } else {
        _open(resume);
      }
    }

    final progressText = tr(
      context,
      ru: '$count из ${lessons.length} тем',
      en: '$count out of ${lessons.length} topics',
      be: '$count з ${lessons.length} тэмы',
      zh: '$count / ${lessons.length} 个主题',
    );
    final studiedText = tr(context, ru: 'Изучено', zh: '已学习');
    final progressBar = ClipRRect(
      borderRadius: BorderRadius.circular(3),
      child: LinearProgressIndicator(
        value: count / lessons.length,
        minHeight: firstRun ? 6 : 5,
        backgroundColor: design.muted,
        color: design.accent,
      ),
    );
    final action = FilledButton(
      key: const Key('training-continue'),
      onPressed: start,
      style: design
          .filled(height: 52)
          .copyWith(
            textStyle: WidgetStatePropertyAll(
              design.text(15, FontWeight.w800, lineHeight: 20),
            ),
          ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 8,
        children: [
          CargoIcon('helpPlay', width: 18, color: design.onAccent),
          Flexible(
            child: Text(
              tr(
                context,
                ru: firstRun ? 'Пройти экскурсию' : 'Продолжить экскурсию',
                en: firstRun ? 'Start tour' : 'Continue tour',
                be: firstRun ? 'Пачаць экскурсію' : 'Працягнуць экскурсію',
                zh: firstRun ? '开始导览' : '继续导览',
              ),
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
    return [
      HelpPageHeader(tr(context, ru: 'Обучение', zh: '学习')),
      const SizedBox(height: 15),
      if (firstRun)
        CargoProfileCard(
          radius: 14,
          children: [
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 8,
                children: [
                  Text(
                    tr(context, ru: 'Первый запуск', zh: '首次使用'),
                    style: design.text(19, FontWeight.w800, lineHeight: 24),
                  ),
                  ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 27),
                    child: Row(
                      spacing: 8,
                      children: [
                        Expanded(
                          child: Text(
                            studiedText,
                            style: design.text(
                              14,
                              FontWeight.w700,
                              lineHeight: 19,
                            ),
                          ),
                        ),
                        Text(
                          progressText,
                          style: design.text(
                            13,
                            FontWeight.w700,
                            lineHeight: 18,
                          ),
                        ),
                      ],
                    ),
                  ),
                  progressBar,
                  action,
                ],
              ),
            ),
          ],
        )
      else
        CargoProfileCard(
          hasEdgeCutouts: true,
          children: [
            ColoredBox(
              color: helpInset(design),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 13,
                  vertical: 11,
                ),
                child: Row(
                  spacing: 8,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 3,
                        children: [
                          Text(
                            studiedText,
                            style: design.text(
                              15,
                              FontWeight.w700,
                              lineHeight: 20,
                            ),
                          ),
                          progressBar,
                        ],
                      ),
                    ),
                    Text(
                      progressText,
                      style: design.text(17, FontWeight.w800, lineHeight: 22),
                    ),
                  ],
                ),
              ),
            ),
            CargoPerforation(
              background: design.surface,
              height: 12,
              lineInset: 16,
              strokeWidth: 1,
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
              child: action,
            ),
          ],
        ),
      for (final (title, ids) in groups) ...[
        const SizedBox(height: 15),
        Text(title, style: design.text(20, FontWeight.w800, lineHeight: 25)),
        const SizedBox(height: 3),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (index, id) in ids.indexed) ...[
              if (index > 0) const CargoProfileDivider(),
              _TopicRow(
                lesson: byId[id]!,
                completed: completed(byId[id]!),
                onTap: () => _open(byId[id]!),
              ),
            ],
          ],
        ),
      ],
    ];
  }

  List<Widget> _buildLesson(
    TrainingLesson lesson,
    int index,
    List<TrainingLesson> lessons,
  ) {
    final design = CargoDesign(context);
    final stepIndex = (_progress.steps[lesson.id] ?? 0).clamp(
      0,
      lesson.steps.length - 1,
    );
    final next = index + 1 < lessons.length ? lessons[index + 1] : null;
    final warehouse = lesson.id == 'warehouse';
    final instruction = warehouse ? lesson.steps.take(3) : lesson.steps;
    final canPractice =
        lesson.id == 'assembly' && widget.onStartPractice != null;
    return [
      CargoProfileHeader(
        key: const Key('training-catalog'),
        title: warehouse
            ? tr(context, ru: 'Отправка на склад', zh: '发往仓库')
            : lesson.title,
        onBack: () {
          if (_canReturnToSource) {
            context.pop();
          } else {
            _catalog();
          }
        },
      ),
      const SizedBox(height: 12),
      Text(
        tr(
          context,
          ru: 'Тема ${index + 1} из ${lessons.length}',
          en: 'Topic ${index + 1} out of ${lessons.length}',
          be: 'Тэма ${index + 1} з ${lessons.length}',
          zh: '第 ${index + 1} / ${lessons.length} 个主题',
        ),
        style: design.text(
          13,
          FontWeight.w700,
          lineHeight: 18,
          color: design.secondary,
        ),
      ),
      const SizedBox(height: 12),
      CargoProfileCard(
        children: [
          Padding(
            padding: const EdgeInsets.all(13),
            child: Column(
              spacing: 12,
              children: [
                for (final (index, step) in instruction.indexed) ...[
                  if (index > 0) const CargoProfileDivider(),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 10,
                      children: [
                        Container(
                          width: 25,
                          height: 25,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: index == 0
                                ? design.accent
                                : helpInset(design),
                            shape: BoxShape.circle,
                          ),
                          child: Text(
                            '${index + 1}',
                            style: design.text(
                              13,
                              FontWeight.w800,
                              color: index == 0 ? design.onAccent : design.ink,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Column(
                            spacing: 4,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                step.title,
                                style: design.text(
                                  15,
                                  FontWeight.w700,
                                  lineHeight: 20,
                                ),
                              ),
                              Text(
                                step.body,
                                style: design.text(
                                  14,
                                  FontWeight.w600,
                                  lineHeight: 20,
                                  color: design.secondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
      if (canPractice || widget.onShowInApp != null) ...[
        const SizedBox(height: 12),
        FilledButton.icon(
          key: Key(canPractice ? 'training-practice' : 'training-show-in-app'),
          icon: CargoIcon('helpPlay', width: 18, color: design.onAccent),
          onPressed: canPractice
              ? widget.onStartPractice
              : () => widget.onShowInApp!(lesson.id, stepIndex),
          style: design.filled(height: 52),
          label: Text(
            canPractice
                ? tr(context, ru: 'Попробовать учебную сборку', zh: '练习创建集运包裹')
                : tr(context, ru: 'Показать в приложении', zh: '在应用中演示'),
          ),
        ),
      ],
      const SizedBox(height: 12),
      HelpLinkRow(
        key: const Key('training-next-lesson'),
        title: next == null
            ? tr(context, ru: 'К оглавлению', zh: '返回目录')
            : tr(context, ru: 'Следующая тема', zh: '下一个主题'),
        subtitle: next?.title,
        leading: next == null
            ? null
            : CargoIcon('helpBox', width: 20, color: design.ink),
        onTap: () async {
          final completed =
              _progress.statuses[lesson.id] == TrainingLessonStatus.practiced
              ? _progress
              : _progress.visit(
                  lesson.id,
                  stepIndex,
                  status: TrainingLessonStatus.read,
                );
          if (next == null) {
            await _save(completed);
            if (mounted) _catalog();
          } else {
            await _open(next, progress: completed);
          }
        },
      ),
    ];
  }
}

class _TopicRow extends StatelessWidget {
  const _TopicRow({
    required this.lesson,
    required this.completed,
    required this.onTap,
  });
  final TrainingLesson lesson;
  final bool completed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return InkWell(
      key: ValueKey('training-lesson-${lesson.id}'),
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 60),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            spacing: 10,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    Text(
                      lesson.title,
                      style: design.text(15, FontWeight.w800, lineHeight: 20),
                    ),
                    Text(
                      lesson.summary,
                      style: design.text(
                        13,
                        FontWeight.w600,
                        lineHeight: 18,
                        color: design.secondary,
                      ),
                    ),
                  ],
                ),
              ),
              if (completed)
                Text(
                  tr(context, ru: 'Изучено', zh: '已学习'),
                  style: design.text(
                    12,
                    FontWeight.w700,
                    lineHeight: 16,
                    color: design.statusInk('delivered'),
                  ),
                ),
              CargoIcon(
                'helpNext',
                width: 17,
                height: 17,
                color: design.secondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
