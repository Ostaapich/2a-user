import 'package:twoalogisticcabineuser/src/core/utils/locale_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/branding/company_branding_provider.dart';
import '../../../core/services/showcase_service.dart';
import '../../../core/ui/app_colors.dart';

/// Диалог принятия правил оказания услуг при первом входе
/// Блокирует доступ к приложению до принятия правил
class TermsAcceptanceDialog extends ConsumerWidget {
  const TermsAcceptanceDialog({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final companyName = ref.watch(companyNameProvider);
    return PopScope(
      canPop: false, // Запрещаем закрытие диалога свайпом или кнопкой "назад"
      child: Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 24),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 500),
          decoration: BoxDecoration(
            color: context.appSurface(Colors.white),
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.2),
                blurRadius: 30,
                offset: const Offset(0, 15),
              ),
            ],
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.85,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Заголовок с иконкой
                Container(
                  padding: const EdgeInsets.fromLTRB(24, 32, 24, 20),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [context.brandPrimary, context.brandSecondary],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(24),
                      topRight: Radius.circular(24),
                    ),
                  ),
                  child: Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: context
                              .appSurface(Colors.white)
                              .withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Icon(
                          Icons.description_rounded,
                          size: 48,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        tr(
                          context,
                          ru: 'Добро пожаловать!',
                          en: 'Welcome!',
                          be: 'Вітаем!',
                          zh: '欢迎！',
                        ),
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),

                // Контент (скроллируемый)
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          tr(
                            context,
                            ru: 'Прежде чем продолжить',
                            en: 'Before you continue',
                            be: 'Перш чым працягнуць',
                            zh: '在我们继续之前',
                          ),
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF1A1A1A),
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          tr(
                            context,
                            ru: 'Для использования приложения необходимо ознакомиться и принять правила оказания услуг компании $companyName.',
                            en: 'To use the app, read and accept the terms of service of $companyName.',
                            be: 'Каб карыстацца праграмай, прачытайце і прыміце правілы аказання паслуг кампаніі $companyName.',
                            zh: '使用本应用前，请阅读并同意 $companyName 的服务条款。',
                          ),
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w500,
                            color: Colors.grey.shade700,
                            height: 1.5,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 24),

                        // Блок с основными пунктами
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.grey.shade50,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: Colors.grey.shade200,
                              width: 1,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildInfoItem(
                                icon: Icons.check_circle_outline_rounded,
                                text: tr(
                                  context,
                                  ru: 'Условия оказания услуг',
                                  en: 'Terms of service',
                                  be: 'Умовы аказання паслуг',
                                  zh: '服务条件',
                                ),
                                color: context.brandPrimary,
                              ),
                              const SizedBox(height: 12),
                              _buildInfoItem(
                                icon: Icons.verified_user_outlined,
                                text: tr(
                                  context,
                                  ru: 'Права и обязанности клиентов',
                                  en: 'Client rights and obligations',
                                  be: 'Правы і абавязкі кліентаў',
                                  zh: '客户权利和义务',
                                ),
                                color: context.brandPrimary,
                              ),
                              const SizedBox(height: 12),
                              _buildInfoItem(
                                icon: Icons.inventory_2_outlined,
                                text: tr(
                                  context,
                                  ru: 'Правила упаковки и маркировки',
                                  en: 'Packing and labelling rules',
                                  be: 'Правілы ўпакоўкі і маркіроўкі',
                                  zh: '包装和标签规则',
                                ),
                                color: context.brandPrimary,
                              ),
                              const SizedBox(height: 12),
                              _buildInfoItem(
                                icon: Icons.policy_outlined,
                                text: tr(
                                  context,
                                  ru: 'Порядок работы и процедуры',
                                  en: 'Working arrangements and procedures',
                                  be: 'Парадак працы і працэдуры',
                                  zh: '工作安排和程序',
                                ),
                                color: context.brandPrimary,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 24),

                        // Кнопка "Ознакомиться с правилами"
                        OutlinedButton.icon(
                          onPressed: () {
                            // Закрываем диалог и переходим к правилам
                            Navigator.of(context).pop();
                            context.go('/rules');
                          },
                          icon: const Icon(Icons.article_outlined, size: 20),
                          label: Text(
                            tr(
                              context,
                              ru: 'Ознакомиться с правилами',
                              en: 'Get acquainted with rules',
                              be: 'Азнаёміцца з правіламі',
                              zh: '熟悉规则',
                            ),
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: context.brandInk,
                            side: BorderSide(color: context.brandInk, width: 2),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 24,
                              vertical: 16,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),

                        // Кнопка "Соглашаюсь"
                        FilledButton.icon(
                          onPressed: () async {
                            // Отмечаем что пользователь принял правила
                            final service = ref.read(showcaseServiceProvider);
                            await service.acceptTerms();

                            if (context.mounted) {
                              Navigator.of(context).pop();
                            }
                          },
                          icon: const Icon(Icons.done_rounded, size: 22),
                          label: Text(
                            tr(
                              context,
                              ru: 'Соглашаюсь',
                              en: 'I agree',
                              be: 'Пагаджаюся',
                              zh: '我同意',
                            ),
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          style: FilledButton.styleFrom(
                            backgroundColor: context.brandPrimary,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 32,
                              vertical: 18,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                            elevation: 4,
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Мелкий текст
                        Text(
                          tr(
                            context,
                            ru: 'Нажимая кнопку "Соглашаюсь", вы подтверждаете, что ознакомились с правилами оказания услуг и обязуетесь их соблюдать.',
                            en: 'By pressing the "I agree" button, you confirm that you are familiar with the rules of service and that you are under an obligation to respect them.',
                            be: 'Націскаючы кнопку "Пагаджаюся", вы пацвярджаеце, што азнаёміліся з правіламі аказання паслуг і абавязваецеся іх выконваць.',
                            zh: '通过按下“我同意”按钮,你确认你熟悉服务规则,你有义务尊重这些规则。',
                          ),
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade600,
                            height: 1.4,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildInfoItem({
    required IconData icon,
    required String text,
    required Color color,
  }) {
    return Row(
      children: [
        Icon(icon, size: 20, color: color),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: Color(0xFF1A1A1A),
            ),
          ),
        ),
      ],
    );
  }
}

/// Функция для показа диалога принятия правил
Future<void> showTermsAcceptanceDialog(BuildContext context) async {
  await showDialog(
    context: context,
    barrierDismissible: false, // Нельзя закрыть кликом вне диалога
    builder: (context) => const TermsAcceptanceDialog(),
  );
}
