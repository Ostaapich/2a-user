import 'package:flutter/material.dart';

import '../../../core/ui/cargo_design.dart';
import '../../../core/utils/locale_text.dart';
import '../data/chat_provider.dart';

class SupportChatStatus extends StatelessWidget {
  const SupportChatStatus({
    super.key,
    required this.isLoading,
    this.failure,
    this.onRetry,
  });

  final bool isLoading;
  final SupportChatLoadFailure? failure;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    String label(String ru, String zh) => tr(context, ru: ru, zh: zh);
    final (title, description, icon) = switch (failure) {
      SupportChatLoadFailure.connection => (
        label('Не удалось загрузить чат', '无法加载聊天'),
        label('Проверьте подключение и попробуйте ещё раз.', '请检查网络连接后重试。'),
        'supportChatError',
      ),
      SupportChatLoadFailure.timeout => (
        label('Сервер не ответил вовремя', '服务器响应超时'),
        label('Попробуйте загрузить переписку ещё раз.', '请重新加载聊天记录。'),
        'supportChatClock',
      ),
      SupportChatLoadFailure.session => (
        label('Сессия истекла', '会话已过期'),
        label('Войдите снова, чтобы открыть переписку.', '请重新登录后查看聊天记录。'),
        'supportChatError',
      ),
      SupportChatLoadFailure.denied => (
        label('Чат недоступен', '聊天不可用'),
        label(
          'У вашей учётной записи нет доступа к переписке.',
          '此账号无权查看聊天记录。',
        ),
        'supportChatError',
      ),
      SupportChatLoadFailure.server => (
        label('Не удалось загрузить переписку', '无法加载聊天记录'),
        label('Попробуйте ещё раз чуть позже.', '请稍后重试。'),
        'supportChatError',
      ),
      null when isLoading => (
        label('Загружаем переписку', '正在加载聊天记录'),
        null,
        'supportChatLoading',
      ),
      null => (
        label('Сообщений пока нет', '暂无消息'),
        label('Напишите нам, если нужна помощь.', '如需帮助，请给我们留言。'),
        'supportChatAvatar',
      ),
    };

    final danger = failure != null;
    final iconFill = danger
        ? design.dark
              ? const Color(0xFF482C2B)
              : const Color(0xFFFBE6E3)
        : design.inset;
    return Align(
      alignment: Alignment.topCenter,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
          decoration: design.box(radius: 15),
          child: Row(
            crossAxisAlignment: description == null
                ? CrossAxisAlignment.center
                : CrossAxisAlignment.start,
            spacing: 9,
            children: [
              Container(
                width: 34,
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: iconFill,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: CargoIcon(
                  icon,
                  width: 20,
                  height: 20,
                  color: danger ? design.statusInk('returned') : design.ink,
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 3,
                  children: [
                    Text(
                      title,
                      style: design.text(
                        danger ? 16 : 15,
                        FontWeight.w800,
                        lineHeight: danger ? 21 : 20,
                      ),
                    ),
                    if (description != null)
                      Text(
                        description,
                        style: design.text(
                          13,
                          FontWeight.w600,
                          color: design.secondary,
                          lineHeight: 18,
                        ),
                      ),
                    if (onRetry != null)
                      OutlinedButton.icon(
                        onPressed: onRetry,
                        style: design.outline(radius: 12, height: 42),
                        icon: CargoIcon(
                          'supportChatLoading',
                          width: 16,
                          color: design.ink,
                        ),
                        label: Text(label('Повторить', '重试')),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
