import 'package:flutter/material.dart';

import '../../../core/ui/cargo_design.dart';
import '../../../core/ui/app_toast.dart';
import '../../../core/utils/company_link_launcher.dart';
import '../../../core/utils/locale_text.dart';
import '../../profile/data/profile_provider.dart';

/// Компактные контакты компании для главной страницы.
///
/// Данные берутся из того же [AgentInfo], что и раздел компании в профиле,
/// поэтому карточка не создаёт отдельный запрос и исчезает для агентов без
/// опубликованных контактов.
class HomeAgentContactsCard extends StatelessWidget {
  const HomeAgentContactsCard({required this.agent, super.key});

  final AgentInfo agent;

  @override
  Widget build(BuildContext context) {
    final contacts = _contacts(context);
    if (contacts.isEmpty) return const SizedBox.shrink();

    final companyName =
        _textOrNull(agent.name) ?? tr(context, ru: 'Ваша компания', zh: '您的公司');

    final design = CargoDesign(context);
    return Container(
      key: const ValueKey('home-agent-contacts-card'),
      padding: const EdgeInsets.fromLTRB(13, 13, 13, 8),
      decoration: design.box(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 2, bottom: 8),
            child: Text(
              tr(
                context,
                ru: 'Контакты $companyName',
                en: 'Contacts $companyName',
                be: 'Кантакты $companyName',
                zh: '$companyName 联系方式',
              ),
              style: design.text(19, FontWeight.w800, lineHeight: 24),
            ),
          ),
          Divider(height: 1, color: design.border),
          for (final (index, contact) in contacts.indexed) ...[
            if (index > 0) Divider(height: 1, color: design.border, indent: 39),
            InkWell(
              key: ValueKey('home-contact-${contact.label}'),
              onTap: () => _openLink(context, contact),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 44),
                child: Row(
                  children: [
                    Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: design.inset,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Center(
                        child: switch (contact.icon) {
                          Icons.phone_rounded => CargoIcon(
                            'phone',
                            width: 14,
                            color: design.ink,
                          ),
                          Icons.send_rounded => CargoIcon(
                            'telegram',
                            width: 14,
                            color: design.ink,
                          ),
                          Icons.chat_bubble_outline_rounded => CargoIcon(
                            'whatsapp',
                            width: 14,
                            color: design.ink,
                          ),
                          Icons.alternate_email_rounded => CargoIcon(
                            'email',
                            width: 14,
                            color: design.ink,
                          ),
                          _ => Icon(contact.icon, size: 16, color: design.ink),
                        },
                      ),
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Text(
                        contact.label,
                        style: design.text(13.5, FontWeight.w800),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        contact.value,
                        textAlign: TextAlign.end,
                        style: design.text(
                          12.5,
                          FontWeight.w600,
                          color: design.secondary,
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(left: 16, right: 3),
                      child: CargoIcon('chevron', width: 6, color: design.ink),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  List<_HomeContact> _contacts(BuildContext context) {
    final companyPhone = _textOrNull(agent.phone);
    final companyEmail = _textOrNull(agent.email);
    final telegramManager = _textOrNull(agent.companyTelegramUrl);
    final telegramChannel = _textOrNull(agent.companyTelegramChannelUrl);
    final whatsapp = _textOrNull(agent.companyWhatsappUrl);
    final vk = _textOrNull(agent.companyVkUrl);
    final website = _textOrNull(agent.companyWebsiteUrl);

    return [
      if (companyPhone != null)
        _HomeContact(
          icon: Icons.phone_rounded,
          label: tr(context, ru: 'Телефон', zh: '电话'),
          value: companyPhone,
          uri: Uri(scheme: 'tel', path: companyPhone),
        ),
      if (telegramManager != null)
        _HomeContact(
          icon: Icons.send_rounded,
          label: 'Telegram',
          value: _linkDisplayValue(telegramManager),
          uri: _messengerUri(telegramManager, isTelegram: true),
          destination: CompanyLinkDestination.telegramContact,
        ),
      if (whatsapp != null)
        _HomeContact(
          icon: Icons.chat_bubble_outline_rounded,
          label: 'WhatsApp',
          value: _linkDisplayValue(whatsapp),
          uri: _messengerUri(whatsapp),
          destination: CompanyLinkDestination.whatsapp,
        ),
      if (companyEmail != null)
        _HomeContact(
          icon: Icons.alternate_email_rounded,
          label: tr(context, ru: 'Почта', zh: '邮箱'),
          value: companyEmail,
          uri: Uri(scheme: 'mailto', path: companyEmail),
        ),
      if (telegramChannel != null)
        _HomeContact(
          icon: Icons.campaign_rounded,
          label: tr(context, ru: 'Telegram-канал', zh: 'Telegram 频道'),
          value: _linkDisplayValue(telegramChannel),
          uri: _messengerUri(telegramChannel, isTelegram: true),
          destination: CompanyLinkDestination.telegramChannel,
        ),
      if (vk != null)
        _HomeContact(
          icon: Icons.groups_2_rounded,
          label: 'VK',
          value: _linkDisplayValue(vk),
          uri: _webUri(vk),
          destination: CompanyLinkDestination.vk,
        ),
      if (website != null)
        _HomeContact(
          icon: Icons.language_rounded,
          label: tr(context, ru: 'Сайт', zh: '网站'),
          value: _linkDisplayValue(website),
          uri: _webUri(website),
          destination: CompanyLinkDestination.website,
        ),
    ];
  }

  Future<void> _openLink(BuildContext context, _HomeContact contact) async {
    try {
      final opened = await launchCompanyLink(
        contact.uri,
        source: CompanyLinkSource.home,
        destination: contact.destination,
      );
      if (!context.mounted || opened) return;
      AppToast.show(
        context,
        tr(context, ru: 'Не удалось открыть контакт', zh: '无法打开联系方式'),
        isError: true,
      );
    } catch (_) {
      if (!context.mounted) return;
      AppToast.show(
        context,
        tr(context, ru: 'Не удалось открыть контакт', zh: '无法打开联系方式'),
        isError: true,
      );
    }
  }

  static String? _textOrNull(String? value) {
    final trimmed = value?.trim();
    return trimmed == null || trimmed.isEmpty ? null : trimmed;
  }

  static Uri _webUri(String value) {
    final trimmed = value.trim();
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      return Uri.parse(trimmed);
    }
    return Uri.parse('https://$trimmed');
  }

  static Uri _messengerUri(String value, {bool isTelegram = false}) {
    final trimmed = value.trim();
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      return Uri.parse(trimmed);
    }
    if (isTelegram && !trimmed.contains('/') && !trimmed.contains('.')) {
      return Uri.parse('https://t.me/${trimmed.replaceFirst('@', '')}');
    }
    final digits = trimmed.replaceAll(RegExp(r'\D'), '');
    if (digits.length >= 7) return Uri.parse('https://wa.me/$digits');
    return _webUri(trimmed);
  }

  static String _linkDisplayValue(String value) {
    return value
        .trim()
        .replaceFirst(RegExp(r'^https?://'), '')
        .replaceFirst(RegExp(r'^www\.'), '')
        .replaceFirst(RegExp(r'/$'), '');
  }
}

class _HomeContact {
  const _HomeContact({
    required this.icon,
    required this.label,
    required this.value,
    required this.uri,
    this.destination,
  });

  final IconData icon;
  final String label;
  final String value;
  final Uri uri;
  final CompanyLinkDestination? destination;
}
