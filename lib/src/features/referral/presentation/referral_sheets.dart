import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/services/demo_mode_provider.dart';
import '../../../core/ui/blurred_modal_bottom_sheet.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/ui/tutorial_card.dart';
import '../../../core/utils/locale_text.dart';
import '../../auth/data/auth_provider.dart';
import '../../../core/utils/error_utils.dart';
import '../data/referral_provider.dart';
import 'referral_panels.dart';

Future<T?> showReferralSheet<T>(BuildContext context, WidgetBuilder builder) =>
    showBlurredModalBottomSheet<T>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: CargoDesign(context).surface,
      barrierColor: const Color(0x54171611),
      backdropBlurSigma: 3,
      mobileBorderRadius: const BorderRadius.vertical(top: Radius.circular(29)),
      builder: builder,
    );

class _Sheet extends StatelessWidget {
  const _Sheet({
    required this.title,
    required this.children,
    required this.action,
  });

  final String title;
  final List<Widget> children;
  final Widget action;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return SafeArea(
      top: false,
      maintainBottomViewPadding: true,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const CargoSheetHandle(bottom: 14),
            Text(
              title,
              style: design.referralText(24, FontWeight.w800, lineHeight: 29),
            ),
            const SizedBox(height: 13),
            ...children,
            const SizedBox(height: 13),
            action,
          ],
        ),
      ),
    );
  }
}

class ReferralRulesSheet extends StatelessWidget {
  const ReferralRulesSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final steps = [
      (
        tr(context, ru: 'Отправьте код', zh: '发送邀请码'),
        tr(
          context,
          ru: 'Скопируйте свой код и поделитесь им с другом.',
          zh: '复制邀请码并分享给朋友。',
        ),
      ),
      (
        tr(context, ru: 'Друг укажет ваш код', zh: '朋友填写邀请码'),
        tr(
          context,
          ru: 'Код можно ввести при регистрации или привязать в реферальной программе.',
          zh: '可以在注册时填写邀请码，也可以在推荐计划页面绑定。',
        ),
      ),
      (
        tr(context, ru: 'Получайте бонусы', zh: '领取奖励'),
        tr(
          context,
          ru: 'Бонусные килограммы начисляются за оплаченные счета приглашённых клиентов.',
          zh: '受邀客户支付账单后，您将获得奖励公斤数。',
        ),
      ),
      (
        tr(context, ru: 'Спишите бонусы', zh: '使用奖励抵扣'),
        tr(
          context,
          ru: 'Откройте неоплаченный счёт за доставку. В карточке баланса указан лимит списания для одного счёта.',
          zh: '打开未支付的运费账单。余额卡片会显示每张账单的抵扣上限。',
        ),
      ),
    ];
    return _Sheet(
      title: tr(context, ru: 'Как это работает', zh: '推荐规则'),
      action: ReferralAction(
        label: tr(context, ru: 'Понятно', zh: '我明白了'),
        onPressed: () => Navigator.pop(context),
      ),
      children: [
        DecoratedBox(
          decoration: design.box(radius: 15),
          child: Column(
            children: [
              for (final (index, step) in steps.indexed) ...[
                if (index > 0) Divider(height: 1, color: design.border),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 11,
                  ),
                  child: Row(
                    spacing: 10,
                    children: [
                      Container(
                        alignment: Alignment.center,
                        width: 31,
                        height: 31,
                        decoration: BoxDecoration(
                          color: design.referralInset,
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: Text(
                          '${index + 1}',
                          style: design.referralText(
                            14,
                            FontWeight.w800,
                            lineHeight: 18,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: 3,
                          children: [
                            Text(
                              step.$1,
                              style: design.referralText(
                                15,
                                FontWeight.w800,
                                lineHeight: 19,
                              ),
                            ),
                            Text(
                              step.$2,
                              style: design.referralText(
                                13,
                                FontWeight.w600,
                                color: design.referralSecondary,
                                lineHeight: 18,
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
    );
  }
}

class _ReferralBindingDraft {
  String code = '';
  bool unconfirmed = false;
}

final _referralBindingDraftProvider = Provider<_ReferralBindingDraft>((ref) {
  ref.watch(authProvider.select((state) => (state.clientId, state.userDomain)));
  return _ReferralBindingDraft();
});

enum _BindError { ownCode, notFound, noNetwork, server, authentication }

class ReferralBindSheet extends ConsumerStatefulWidget {
  const ReferralBindSheet({super.key, required this.ownCode});

  final String? ownCode;

  @override
  ConsumerState<ReferralBindSheet> createState() => _ReferralBindSheetState();
}

class _ReferralBindSheetState extends ConsumerState<ReferralBindSheet> {
  late final _draft = ref.read(_referralBindingDraftProvider);
  late final _code = TextEditingController(text: _draft.code);
  bool _busy = false;
  bool _checking = false;
  _BindError? _error;
  String? _authenticationMessage;
  ReferralData? _alreadyBound;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<ReferralData> _readStatus() async {
    final response = await ref
        .read(apiClientProvider)
        .get<Map<String, dynamic>>('/client/referral');
    final data = response.data?['data'];
    if (data is! Map<String, dynamic>) {
      throw const FormatException('Missing referral data');
    }
    return ReferralData.fromJson(data);
  }

  Future<void> _check() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _checking = true;
    });
    try {
      final current = await _readStatus();
      if (!mounted) return;
      _resolveStatus(current);
    } catch (_) {
      // A failed read does not establish that the write failed.
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _checking = false;
        });
      }
    }
  }

  void _resolveStatus(ReferralData current, {bool alreadyBound = false}) {
    _draft.unconfirmed = false;
    if (!current.hasReferrer) {
      setState(() => _error = _BindError.server);
      return;
    }

    final matchingCode = current.referredByCode?.toUpperCase() == _draft.code;
    _draft.code = '';
    ref.invalidate(referralProvider);
    if (!alreadyBound && matchingCode) {
      Navigator.pop(context, true);
    } else {
      setState(() => _alreadyBound = current);
    }
  }

  Future<void> _submit() async {
    final code = _code.text.trim().toUpperCase();
    if (code.isEmpty || _busy || _draft.unconfirmed) return;
    _draft.code = code;
    if (_code.text != code) {
      _code.value = TextEditingValue(
        text: code,
        selection: TextSelection.collapsed(offset: code.length),
      );
    }
    if (code == widget.ownCode?.trim().toUpperCase()) {
      setState(() => _error = _BindError.ownCode);
      return;
    }
    if (ref.read(demoModeProvider)) {
      setState(() => _error = _BindError.notFound);
      return;
    }

    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    _draft.unconfirmed = true;
    try {
      await ref
          .read(apiClientProvider)
          .postOnce<dynamic>('/client/referral/link', data: {'code': code});
      _draft.unconfirmed = false;
      if (!mounted) return;
      _draft.code = '';
      ref.invalidate(referralProvider);
      Navigator.pop(context, true);
    } on DioException catch (error) {
      if (!mounted) return;
      _draft.unconfirmed = false;
      final body = error.response?.data;
      switch (body is Map ? body['error'] : null) {
        case 'Referral code not found':
          setState(() => _error = _BindError.notFound);
        case 'You cannot use your own referral code':
          setState(() => _error = _BindError.ownCode);
        case 'You already have a referrer':
          _draft.unconfirmed = true;
          try {
            final current = await _readStatus();
            if (!mounted) return;
            _resolveStatus(current, alreadyBound: true);
          } catch (_) {
            // Keep the verification action available.
          }
        default:
          if (error.type == DioExceptionType.connectionError ||
              error.type == DioExceptionType.connectionTimeout) {
            setState(() => _error = _BindError.noNetwork);
          } else if (error.response?.statusCode == 401 ||
              error.response?.statusCode == 403) {
            _authenticationMessage = ErrorUtils.getErrorInfo(
              error,
            ).getMessage(context);
            setState(() => _error = _BindError.authentication);
          } else if (error.response?.statusCode case final int status
              when status < 500 && status != 408) {
            setState(() => _error = _BindError.server);
          } else {
            _draft.unconfirmed = true;
            if (error.response?.statusCode case final int status
                when status >= 500) {
              // An HTTP failure may follow a committed update. Verify before offering another write.
              try {
                final current = await _readStatus();
                if (!mounted) return;
                _resolveStatus(current);
              } catch (_) {
                // Keep the status check available.
              }
            }
          }
      }
    } catch (_) {
      _draft.unconfirmed = true;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final title = tr(context, ru: 'Привязать код', zh: '绑定邀请码');
    if (_alreadyBound case final current?) {
      return _Sheet(
        title: title,
        action: ReferralAction(
          label: tr(context, ru: 'Понятно', zh: '我明白了'),
          onPressed: () => Navigator.pop(context),
        ),
        children: [
          ReferralNotice(
            title: tr(context, ru: 'Код уже привязан', zh: '邀请码已绑定'),
            description: referralDisplayName(context, current),
            linked: true,
          ),
        ],
      );
    }
    final unknown =
        _draft.unconfirmed && (_error != null || !_busy || _checking);
    final fieldError = switch (_error) {
      _BindError.ownCode => tr(
        context,
        ru: 'Это ваш код. Введите код пригласившего вас клиента.',
        zh: '这是您的邀请码，请填写邀请您的客户的邀请码。',
      ),
      _BindError.notFound => tr(
        context,
        ru: 'Код не найден. Проверьте символы и попробуйте снова.',
        zh: '未找到邀请码，请检查字符后重试。',
      ),
      _ => null,
    };
    final label = tr(context, ru: 'Реферальный код', zh: '邀请码');
    final fieldRadius = BorderRadius.circular(11);
    OutlineInputBorder border(Color color) => OutlineInputBorder(
      borderRadius: fieldRadius,
      borderSide: BorderSide(color: color),
    );
    final errorColor = design.statusInk('returned');
    return PopScope(
      canPop: !_busy,
      child: _Sheet(
        title: title,
        action: ReferralAction(
          label: unknown
              ? tr(context, ru: 'Проверить статус', zh: '查询状态')
              : _busy
              ? tr(context, ru: 'Привязываем…', zh: '正在绑定…')
              : title,
          primary: !unknown,
          icon: unknown
              ? 'referralRetry'
              : (_code.text.trim().isEmpty ? null : 'referralConfirm'),
          busy: _busy,
          onPressed: _busy || _code.text.trim().isEmpty
              ? null
              : (unknown ? _check : _submit),
        ),
        children: [
          Text(
            tr(
              context,
              ru: 'Введите код клиента, который вас пригласил.',
              zh: '请输入邀请您的客户的邀请码。',
            ),
            style: design.referralText(
              14,
              FontWeight.w600,
              color: design.referralSecondary,
              lineHeight: 20,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            label,
            style: design.referralText(13, FontWeight.w700, lineHeight: 17),
          ),
          const SizedBox(height: 5),
          Semantics(
            label: label,
            child: TextField(
              controller: _code,
              readOnly: _busy || unknown,
              autocorrect: false,
              enableSuggestions: false,
              textCapitalization: TextCapitalization.characters,
              textInputAction: TextInputAction.done,
              style: design.referralText(15, FontWeight.w700, lineHeight: 20),
              onChanged: (value) => setState(() {
                _draft.code = value;
                _error = null;
              }),
              decoration: InputDecoration(
                isDense: true,
                filled: true,
                fillColor: fieldError == null
                    ? design.surface
                    : (design.dark
                          ? const Color(0xFF302021)
                          : const Color(0xFFFFF6F5)),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 14,
                ),
                border: border(design.border),
                enabledBorder: border(
                  fieldError == null ? design.border : errorColor,
                ),
                focusedBorder: border(
                  fieldError == null ? design.accent : errorColor,
                ),
                hintText: tr(context, ru: 'Например, VK7MN3', zh: '例如 VK7MN3'),
                hintStyle: design.referralText(
                  15,
                  FontWeight.w700,
                  color: design.referralSecondary,
                  lineHeight: 20,
                ),
              ),
            ),
          ),
          if (fieldError != null) ...[
            const SizedBox(height: 6),
            Semantics(
              liveRegion: true,
              child: Text(
                fieldError,
                style: design.referralText(
                  13,
                  FontWeight.w700,
                  color: errorColor,
                  lineHeight: 18,
                ),
              ),
            ),
          ],
          if (unknown ||
              _error == _BindError.noNetwork ||
              _error == _BindError.server ||
              _error == _BindError.authentication) ...[
            const SizedBox(height: 12),
            if (unknown)
              ReferralNotice(
                warning: true,
                statusCheck: true,
                title: tr(
                  context,
                  ru: 'Статус привязки пока неизвестен',
                  zh: '暂时无法确认绑定状态',
                ),
                description: tr(
                  context,
                  ru: 'Проверим, сохранился ли код.',
                  zh: '请查询邀请码是否已绑定。',
                ),
              )
            else if (_error == _BindError.noNetwork)
              ReferralNotice(
                title: tr(context, ru: 'Нет подключения', zh: '无网络连接'),
                description: tr(
                  context,
                  ru: 'Проверьте интернет и попробуйте снова.',
                  zh: '请检查网络连接后重试。',
                ),
              )
            else
              ReferralNotice(
                title: tr(
                  context,
                  ru: 'Не удалось привязать код',
                  zh: '无法绑定邀请码',
                ),
                description: _error == _BindError.authentication
                    ? _authenticationMessage
                    : tr(
                        context,
                        ru: 'Попробуйте ещё раз чуть позже.',
                        zh: '请稍后重试。',
                      ),
              ),
          ],
        ],
      ),
    );
  }
}

class ReferralTutorialCard extends StatelessWidget {
  const ReferralTutorialCard({
    super.key,
    required this.step,
    required this.index,
    required this.total,
    required this.onNext,
  });

  final TutorialStep step;
  final int index;
  final int total;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final last = index + 1 == total;
    return Material(
      color: design.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(17),
        side: BorderSide(color: design.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 11,
          children: [
            Row(
              spacing: 8,
              children: [
                ReferralGlyph(switch (index) {
                  0 => 'referralUsers',
                  1 => 'referralCopy',
                  _ => 'referralGift',
                }),
                Expanded(
                  child: Text(
                    step.title,
                    style: design.referralText(
                      17,
                      FontWeight.w800,
                      lineHeight: 21,
                    ),
                  ),
                ),
                Text(
                  tr(
                    context,
                    ru: '${index + 1} из $total',
                    en: '${index + 1} of $total',
                    be: '${index + 1} з $total',
                    zh: '${index + 1}/$total',
                  ),
                  style: design.referralText(
                    12,
                    FontWeight.w700,
                    color: design.referralSecondary,
                    lineHeight: 16,
                  ),
                ),
              ],
            ),
            Text(
              step.description,
              style: design.referralText(
                14,
                FontWeight.w600,
                color: design.referralSecondary,
                lineHeight: 19,
              ),
            ),
            ReferralAction(
              primary: true,
              icon: last ? 'referralConfirm' : 'referralNext',
              label: last
                  ? tr(context, ru: 'Понятно', zh: '我明白了')
                  : tr(context, ru: 'Далее', zh: '下一步'),
              onPressed: onNext,
            ),
          ],
        ),
      ),
    );
  }
}
