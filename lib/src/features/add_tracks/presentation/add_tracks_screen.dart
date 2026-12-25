import 'package:twoalogisticcabineuser/src/core/utils/locale_text.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_colors.dart';
import 'add_track_error.dart';
import '../../../core/services/analytics_service.dart';
import 'package:flutter/material.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_toast.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/ui/app_input_decoration.dart';
import '../../../core/ui/app_layout.dart';
import '../../../core/ui/tutorial_card.dart';
import '../../../core/ui/empty_state.dart';
import '../../clients/application/client_codes_controller.dart';
import '../../tracks/data/tracks_provider.dart';
import '../data/add_tracks_repository.dart';
import '../domain/add_tracks_result.dart';

class AddTracksScreen extends ConsumerStatefulWidget {
  const AddTracksScreen({super.key});

  @override
  ConsumerState<AddTracksScreen> createState() => _AddTracksScreenState();
}

class _AddTracksScreenState extends ConsumerState<AddTracksScreen> {
  @override
  void initState() {
    super.initState();
    AnalyticsService.trackFunnel(WorkflowAction.trackAdd, WorkflowStage.viewed);
  }

  final _ctrl = TextEditingController();
  AddTracksResult? _result;
  String? _error;
  bool _submitting = false;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    try {
      final clientCode = ref.watch(activeClientCodeProvider);
      if (clientCode == null) {
        return EmptyState(
          icon: Icons.badge_outlined,
          title: tr(
            context,
            ru: 'Выберите код клиента',
            en: 'Select client code',
            be: 'Выберыце код кліента',
            zh: '选择客户端代码',
          ),
          message: tr(
            context,
            ru: 'Сначала выберите код клиента в шапке, затем добавляйте треки.',
            en: 'First select the client code in the hat, then add the parcels.',
            be: 'Спачатку выберыце код кліента ў шапцы, затым дадавайце трэкі.',
            zh: '先在帽子中选择客户代码, 然后添加包裹 。',
          ),
        );
      }

      return _buildContent(context, clientCode);
    } catch (e, stackTrace) {
      debugPrint('❌ Error building AddTracksScreen: $e');
      debugPrint('Stack trace: $stackTrace');

      return EmptyState(
        icon: Icons.error_outline_rounded,
        title: tr(
          context,
          ru: 'Ошибка загрузки',
          en: 'Loading Error',
          be: 'Памылка загрузкі',
          zh: '装入错误',
        ),
        message: tr(
          context,
          ru: 'Произошла ошибка при загрузке экрана. Попробуйте ещё раз.',
          en: 'There\'s been an error in loading the screen. Try again.',
          be: 'Адбылася памылка пры загрузцы экрана. Паспрабуйце яшчэ раз.',
          zh: '装入屏幕出错,再试一次',
        ),
        actionLabel: 'Обновить',
        onAction: () {
          setState(() {
            // Trigger rebuild
          });
        },
      );
    }
  }

  Widget _buildContent(BuildContext context, String clientCode) {
    final bottomPad = AppLayout.bottomScrollPadding(context);
    final topPad = AppLayout.topBarTotalHeight(context);

    return TutorialScreenWrapper(
      screenKey: 'add_tracks',
      steps: [
        TutorialStep(
          icon: Icons.add_box_rounded,
          title: tr(
            context,
            ru: 'Добавить треки',
            en: 'Add tracking numbers',
            be: 'Дадаць трэкі',
            zh: '添加跟踪编号',
          ),
          description: tr(
            context,
            ru: 'Вставьте трек-номера — по одному или сразу несколько через новую строку.',
            en: 'Insert a tracking number, one or more times through a new line.',
            be: 'Устаўце трэк-номеры - па адным або адразу некалькі праз новы радок.',
            zh: '通过新行插入跟踪编号,一次或多次。',
          ),
        ),
        TutorialStep(
          icon: Icons.playlist_add_check_rounded,
          title: tr(
            context,
            ru: 'Несколько треков',
            en: 'Several parcels',
            be: 'Некалькі трэкаў',
            zh: '几个包裹',
          ),
          description: tr(
            context,
            ru: 'Каждый трек-номер на отдельной строке. Нажмите кнопку «Добавить» — треки сохранятся и появятся в разделе «Треки».',
            en: 'Each tracking number on a separate line. Press the "Add" button, the parcels will be retained and appear under "parcels".',
            be: 'Кожны трэк-нумар на асобным радку. Націсніце кнопку «Дадаць» - трэкі захаваюцца і з\'явяцца ў раздзеле «Трэкі».',
            zh: '单行的每个跟踪编号。 按“ 添加” 按钮, 包裹将被保留并显示在“ 批注” 下 。',
          ),
        ),
      ],
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          16,
          topPad * 0.7 + 16,
          16,
          100 + bottomPad + MediaQuery.of(context).viewInsets.bottom,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              tr(
                context,
                ru: 'Добавить треки',
                en: 'Add tracking numbers',
                be: 'Дадаць трэкі',
                zh: '添加跟踪编号',
              ),
              style: Theme.of(
                context,
              ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 18),
            Builder(
              builder: (_) {
                final w = Container(
                  decoration: BoxDecoration(
                    color: context.appSurface(Colors.white),
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x14000000),
                        blurRadius: 24,
                        offset: Offset(0, 10),
                      ),
                    ],
                  ),
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        tr(
                          context,
                          ru: 'Введите трек-номера',
                          en: 'Enter tracking numbers',
                          be: 'Увядзіце трэк-нумары',
                          zh: '输入运单号',
                        ),
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        tr(
                          context,
                          ru: 'По одному в строке или через запятую',
                          en: 'One per line or separated by commas',
                          be: 'Па адным у радку або праз коску',
                          zh: '每行一个或用逗号分隔',
                        ),
                        style: TextStyle(
                          color: Color(0xFF999999),
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 12),
                      AppGradientInputFrame(
                        child: TextField(
                          controller: _ctrl,
                          minLines: 6,
                          maxLines: 10,
                          decoration: InputDecoration(
                            hintText: tr(
                              context,
                              ru: 'Пример:\nTRACK123456\nTRACK789012\nTRACK345678',
                              en: 'Example:\nTRACK123456\nTRACK789012\nTRACK345678',
                              be: 'Прыклад:\nTRACK123456\nTRACK789012\nTRACK345678',
                              zh: '示例:\nTRACK123456\nTRACK789012\nTRACK345678',
                            ),
                            hintStyle: TextStyle(
                              fontSize: 14,
                              color: Color(0xFF999999),
                              fontWeight: FontWeight.w400,
                            ),
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            contentPadding: EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                          ),
                        ),
                      ),
                      if (_error != null) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.red.shade50,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.red.shade200),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.error_outline_rounded,
                                color: Colors.red.shade700,
                                size: 20,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  _error!,
                                  style: TextStyle(
                                    color: Colors.red.shade700,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: _submitting
                            ? null
                            : () => _submit(clientCode),
                        child: _submitting
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : Text(
                                tr(
                                  context,
                                  ru: 'Добавить треки',
                                  en: 'Add tracking numbers',
                                  be: 'Дадаць трэкі',
                                  zh: '添加跟踪编号',
                                ),
                              ),
                      ),
                    ],
                  ),
                );
                return w;
              },
            ),
            if (_result != null) ...[
              const SizedBox(height: 18),
              _ResultCard(
                result: _result!,
                onClose: () => setState(() => _result = null),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _submit(String clientCode) async {
    if (!mounted) return;

    setState(() {
      _error = null;
      _result = null;
      _submitting = true;
    });

    try {
      final raw = _ctrl.text;
      if (raw.trim().isEmpty) {
        throw Exception('Введите хотя бы один трек-номер');
      }

      final codes = raw
          .split(RegExp(r'[\n,;]+'))
          .map((s) => s.trim().toUpperCase()) // Приводим к верхнему регистру
          .where((s) => s.isNotEmpty)
          .toSet() // Убираем дубликаты в самом вводе
          .toList();

      if (codes.isEmpty) {
        throw Exception('Введите хотя бы один трек-номер');
      }

      debugPrint('📦 Adding ${codes.length} tracks for client $clientCode');

      final repo = ref.read(addTracksRepositoryProvider);
      final res = await repo.addTracks(
        clientCode: clientCode,
        trackCodes: codes,
      );

      if (!mounted) return;

      debugPrint(
        '✅ Tracks added: ${res.added}, skipped: ${res.skipped.length}',
      );

      setState(() {
        _result = res;
        _ctrl.clear();
      });

      // Инвалидируем список треков, чтобы обновить его на странице треков
      if (res.added > 0) {
        try {
          // Обновляем пагинированный список
          ref.read(paginatedTracksProvider(clientCode)).refresh();
        } catch (e) {
          debugPrint('⚠️ Error refreshing tracks list: $e');
          // Не критично, продолжаем
        }
      }

      // Show success notification
      if (mounted) {
        _showResultNotification(res);
      }
    } catch (e, stackTrace) {
      debugPrint('❌ Error adding tracks: $e');
      debugPrint('Stack trace: $stackTrace');

      if (!mounted) return;

      final errorMessage = trackErrorMessage(context, e);
      setState(() => _error = errorMessage);

      // Показать SnackBar с ошибкой
      if (mounted) {
        AppToast.showFromSnackBar(
          context,
          SnackBar(
            content: Row(
              children: [
                const Icon(
                  Icons.error_outline_rounded,
                  color: Colors.white,
                  size: 20,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    errorMessage,
                    style: const TextStyle(fontSize: 13),
                  ),
                ),
              ],
            ),
            backgroundColor: Colors.red.shade700,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            duration: const Duration(seconds: 4),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  void _showResultNotification(AddTracksResult result) {
    final hasSkipped = result.skipped.isNotEmpty;
    final message = hasSkipped
        ? 'Добавлено: ${result.added}, не добавлено: ${result.skipped.length}'
        : 'Успешно добавлено ${result.added} треков';

    AppToast.showFromSnackBar(
      context,
      SnackBar(
        content: Row(
          children: [
            Icon(
              hasSkipped
                  ? Icons.warning_amber_rounded
                  : Icons.check_circle_rounded,
              color: Colors.white,
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(child: Text(message)),
          ],
        ),
        backgroundColor: hasSkipped
            ? Colors.orange.shade700
            : Colors.green.shade700,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        duration: const Duration(seconds: 4),
      ),
    );
  }
}

class _ResultCard extends StatelessWidget {
  final AddTracksResult result;
  final VoidCallback onClose;
  const _ResultCard({required this.result, required this.onClose});

  @override
  Widget build(BuildContext context) {
    final hasSkipped = result.skipped.isNotEmpty;

    return Container(
      decoration: BoxDecoration(
        color: context.appSurface(Colors.white),
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [
          BoxShadow(
            color: Color(0x14000000),
            blurRadius: 24,
            offset: Offset(0, 10),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Success header
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: hasSkipped
                    ? [Colors.orange.shade400, Colors.orange.shade600]
                    : [Colors.green.shade400, Colors.green.shade600],
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  hasSkipped
                      ? Icons.warning_amber_rounded
                      : Icons.check_circle_rounded,
                  color: Colors.white,
                  size: 28,
                ),
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      hasSkipped ? 'Частично добавлено' : 'Успешно добавлено!',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      tr(
                        context,
                        ru: '${result.added} треков добавлено в систему',
                        en: '${result.added} parcels added to the system',
                        be: '${result.added} трэкаў дададзена ў сістэму',
                        zh: '${result.added}个包裹添加到系统中',
                      ),
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.9),
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          // Stats
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _StatBox(
                        icon: Icons.check_rounded,
                        iconColor: Colors.green,
                        label: tr(
                          context,
                          ru: 'Добавлено',
                          en: 'Added',
                          be: 'Дададзена',
                          zh: '已添加',
                        ),
                        value: '${result.added}',
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _StatBox(
                        icon: Icons.close_rounded,
                        iconColor: Colors.red,
                        label: tr(
                          context,
                          ru: 'Пропущено',
                          en: 'Missing',
                          be: 'Прапушчана',
                          zh: '失踪',
                        ),
                        value: '${result.skipped.length}',
                      ),
                    ),
                  ],
                ),
                if (result.skipped.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Text(
                    tr(
                      context,
                      ru: 'Не добавленные треки:',
                      en: 'Tracking numbers not added:',
                      be: 'Не дададзеныя трэкі:',
                      zh: '未添加的运单号：',
                    ),
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                  ),
                  const SizedBox(height: 10),
                  ...result.skipped
                      .take(10)
                      .map(
                        (s) => Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.red.shade50,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                Icons.error_outline_rounded,
                                color: Colors.red.shade700,
                                size: 18,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      s.code,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 13,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      skippedTrackReason(context, s),
                                      style: TextStyle(
                                        color: Colors.red.shade700,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  if (result.skipped.length > 10)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        tr(
                          context,
                          ru: '…и ещё ${result.skipped.length - 10} треков',
                          en: '…and ${result.skipped.length - 10} parcels',
                          be: '...і яшчэ ${result.skipped.length - 10} трэкаў',
                          zh: '...和${result.skipped.length - 10}个包裹',
                        ),
                        style: const TextStyle(
                          color: Color(0xFF666666),
                          fontSize: 13,
                        ),
                      ),
                    ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatBox extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String label;
  final String value;

  const _StatBox({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFF5F5F5),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: iconColor, size: 20),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                value,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 20,
                ),
              ),
              Text(
                label,
                style: const TextStyle(color: Color(0xFF666666), fontSize: 12),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
