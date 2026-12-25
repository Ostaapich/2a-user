import 'package:flutter/material.dart';
import '../utils/locale_text.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/update_gate_provider.dart';
import '../services/update_service.dart';
import 'cargo_design.dart';
import 'cargo_launch.dart';

class AppUpdateGate extends ConsumerWidget {
  final Widget child;

  const AppUpdateGate({super.key, required this.child});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(appUpdateGateProvider);
    final update = state.update;

    final required =
        state.phase == AppUpdateGatePhase.required && update != null;
    final optional =
        state.phase == AppUpdateGatePhase.optional && update != null;

    if (required || optional) CargoLaunch.dismissAfterFrame(context);
    return Stack(
      fit: StackFit.expand,
      children: [
        if (required)
          ColoredBox(color: CargoDesign(context).background)
        else
          ExcludeFocus(
            excluding: optional,
            child: ExcludeSemantics(excluding: optional, child: child),
          ),
        if (required || optional) ...[
          const ModalBarrier(dismissible: false, color: Color(0x8A000000)),
          PopScope(
            canPop: false,
            child: _UpdatePrompt(
              update: update,
              onSkip: required
                  ? null
                  : ref.read(appUpdateGateProvider.notifier).dismissOptional,
            ),
          ),
        ],
      ],
    );
  }
}

class _UpdatePrompt extends StatelessWidget {
  const _UpdatePrompt({required this.update, this.onSkip});

  final UpdateInfo update;
  final VoidCallback? onSkip;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final required = onSkip == null;
    return SafeArea(
      minimum: const EdgeInsets.symmetric(horizontal: 24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 392),
          child: Material(
            color: design.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: BorderSide(color: design.border),
            ),
            clipBehavior: Clip.antiAlias,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(22),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: design.inset,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Center(
                        child: CargoIcon(
                          'appUpdate',
                          width: 16.2,
                          color: design.ink,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    required
                        ? _t(context, 'Требуется обновление', '需要更新')
                        : _t(context, 'Доступно обновление', '有可用更新'),
                    style: design.text(24, FontWeight.w800, lineHeight: 28),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    required
                        ? _t(
                            context,
                            'Эта версия больше не поддерживается. Обновите приложение, чтобы продолжить работу.',
                            '当前版本已停止支持。请更新应用后继续使用。',
                          )
                        : _t(
                            context,
                            'Установите новую версию приложения.',
                            '请安装新版本。',
                          ),
                    style: design.text(
                      14.5,
                      FontWeight.w500,
                      color: design.secondary,
                      lineHeight: 20,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 13,
                      vertical: 8,
                    ),
                    constraints: const BoxConstraints(minHeight: 40),
                    decoration: BoxDecoration(
                      color: design.inset,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            _t(context, 'Новая версия', '新版本'),
                            style: design.text(
                              13,
                              FontWeight.w500,
                              color: design.secondary,
                              lineHeight: 18,
                            ),
                          ),
                        ),
                        Flexible(
                          child: Text(
                            update.latestVersion,
                            style: design.text(
                              14,
                              FontWeight.w700,
                              lineHeight: 18,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  _UpdateActionButton(update: update, required: required),
                  if (onSkip != null) ...[
                    const SizedBox(height: 8),
                    TextButton(
                      style: TextButton.styleFrom(
                        minimumSize: const Size(0, 42),
                        foregroundColor: design.ink,
                        textStyle: design.text(
                          15,
                          FontWeight.w700,
                          lineHeight: 20,
                        ),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      onPressed: onSkip,
                      child: Text(_t(context, 'Пропустить', '跳过')),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _UpdateActionButton extends StatefulWidget {
  final UpdateInfo update;
  final bool required;

  const _UpdateActionButton({required this.update, required this.required});

  @override
  State<_UpdateActionButton> createState() => _UpdateActionButtonState();
}

class _UpdateActionButtonState extends State<_UpdateActionButton> {
  bool _isWorking = false;
  double _progress = 0;
  String? _error;

  Future<void> _startUpdate() async {
    if (_isWorking) return;
    setState(() {
      _isWorking = true;
      _error = null;
      _progress = 0;
    });

    try {
      if (UpdateService.usesExternalStore(widget.update)) {
        final opened = await UpdateService.openExternalUpdate(widget.update);
        if (!opened) throw Exception('update_url_unavailable');
      } else {
        if (widget.update.downloadUrl.isEmpty) {
          throw Exception('download_url_unavailable');
        }
        final filePath = await UpdateService.downloadUpdate(
          widget.update,
          onProgress: (received, total) {
            if (!mounted) return;
            setState(() {
              _progress = total > 0 ? received / total : 0;
            });
          },
        );
        if (!mounted) return;
        await UpdateService.installUpdate(filePath);
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = _t(context, 'Не удалось запустить обновление', '无法开始更新');
      });
    } finally {
      if (mounted) setState(() => _isWorking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final label = _isWorking
        ? (_progress > 0
              ? '${(_progress * 100).clamp(0, 100).toStringAsFixed(0)}%'
              : _t(context, 'Открываем…', '正在打开…'))
        : UpdateService.usesExternalStore(widget.update)
        ? _t(context, 'Открыть магазин приложений', '打开应用商店')
        : _t(context, 'Скачать и установить', '下载并安装');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton(
          onPressed: _isWorking ? null : _startUpdate,
          style: design
              .filled(height: 50)
              .copyWith(
                textStyle: WidgetStatePropertyAll(
                  design.text(15, FontWeight.w700, lineHeight: 20),
                ),
              ),
          child: Text(label, textAlign: TextAlign.center),
        ),
        if (_error case final String error) ...[
          const SizedBox(height: 8),
          Text(
            error,
            style: design.text(
              13,
              FontWeight.w600,
              color: Theme.of(context).colorScheme.error,
            ),
          ),
          if (widget.required)
            OutlinedButton(
              style: design.outline(),
              onPressed: UpdateService.openSupport,
              child: Text(_t(context, 'Связаться с поддержкой', '联系支持')),
            ),
        ],
      ],
    );
  }
}

String _t(BuildContext context, String ru, String zh) {
  return tr(context, ru: ru, zh: zh);
}
