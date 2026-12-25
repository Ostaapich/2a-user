import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phone_form_field/phone_form_field.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/network/api_client.dart';
import '../../../core/ui/app_input_decoration.dart';
import '../../../core/ui/cargo_design.dart';
import 'cargo_profile_ui.dart';
import '../../../core/ui/phone_input_field.dart';
import '../../../core/utils/locale_text.dart';
import '../../auth/data/auth_input_safety.dart';

class VerifiedPhoneChangeSheet extends ConsumerStatefulWidget {
  const VerifiedPhoneChangeSheet({super.key});
  @override
  ConsumerState<VerifiedPhoneChangeSheet> createState() =>
      _VerifiedPhoneChangeSheetState();
}

class _VerifiedPhoneChangeSheetState
    extends ConsumerState<VerifiedPhoneChangeSheet>
    with WidgetsBindingObserver {
  final _phone = PhoneController(
    initialValue: const PhoneNumber(isoCode: IsoCode.RU, nsn: ''),
  );
  String? _pendingToken, _callPhone, _verifiedNumber, _error;
  DateTime? _expiresAt;
  bool _busy = false;
  bool _confirmingClose = false;
  bool _expired = false;
  Timer? _poll;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _poll?.cancel();
    _phone.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _pendingToken != null) {
      unawaited(_check());
    }
  }

  Future<void> _request() async {
    final number = PhoneInputField.internationalValue(_phone.value);
    if (number == null) {
      setState(
        () => _error = tr(
          context,
          ru: 'Введите корректный номер телефона',
          zh: '请输入有效的电话号码',
        ),
      );
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _expired = false;
    });
    try {
      final response = await ref
          .read(apiClientProvider)
          .post(
            '/register/phone-verification/request',
            data: {'phone': number},
          );
      if (!mounted) return;
      final data = Map<String, dynamic>.from(response.data as Map);
      if (data['verificationToken'] is! String ||
          data['callPhone'] is! String) {
        throw StateError('Incomplete verification response');
      }
      setState(() {
        _pendingToken = data['verificationToken'] as String;
        _callPhone = data['callPhone'] as String;
        _verifiedNumber = number;
        _expiresAt =
            DateTime.tryParse(data['expiresAt']?.toString() ?? '') ??
            DateTime.now().add(const Duration(minutes: 5));
      });
      _poll?.cancel();
      _poll = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (!mounted) return;
        if (_secondsLeft == 0 || timer.tick % 3 == 0) {
          unawaited(_check());
        } else {
          setState(() {});
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(
        () => _error = tr(
          context,
          ru: 'Не удалось начать проверку. Попробуйте ещё раз.',
          zh: '无法开始验证，请重试。',
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  int get _secondsLeft => verificationSecondsLeft(_expiresAt ?? DateTime.now());

  void _expire() {
    _poll?.cancel();
    setState(() {
      _pendingToken = null;
      _expired = true;
      _error = null;
    });
  }

  Future<void> _check() async {
    if (_busy || _confirmingClose || _pendingToken == null) return;
    if (_secondsLeft == 0) {
      _expire();
      return;
    }
    setState(() => _busy = true);
    try {
      final response = await ref
          .read(apiClientProvider)
          .post(
            '/register/phone-verification/verify',
            data: {'verificationToken': _pendingToken},
          );
      if (!mounted) return;
      final data = Map<String, dynamic>.from(response.data as Map);
      if (data['confirmed'] == true &&
          data['phoneVerificationToken'] is String) {
        _poll?.cancel();
        await ref
            .read(apiClientProvider)
            .patch(
              '/client/profile',
              data: {
                'phone': _verifiedNumber,
                'phoneVerificationToken': data['phoneVerificationToken'],
              },
            );
        if (!mounted) return;
        Navigator.of(context).pop(_verifiedNumber);
      } else if (data['expired'] == true) {
        _expire();
      }
    } catch (_) {
      if (!mounted) return;
      setState(
        () => _error = tr(
          context,
          ru: 'Номер не изменён. Не удалось подтвердить или сохранить его. Повторите проверку; прежний номер сохранён.',
          zh: '号码未更改。无法验证或保存，请重试。原号码仍保留。',
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _call() async {
    final phone = _callPhone;
    if (phone == null) return;
    try {
      if (await launchUrl(Uri(scheme: 'tel', path: phone))) return;
    } catch (_) {
      // The same manual fallback also covers unsupported platforms.
    }
    if (mounted) {
      setState(
        () => _error = tr(
          context,
          ru: 'Позвоните на номер вручную: $phone',
          en: 'Call the number manually: $phone',
          be: 'Патэлефануйце на нумар уручную: $phone',
          zh: '请手动拨打：$phone',
        ),
      );
    }
  }

  Future<void> _close() async {
    if (_busy || _confirmingClose) return;
    if (_phone.value.nsn.isNotEmpty) {
      _confirmingClose = true;
      FocusScope.of(context).unfocus();
      final confirmed = await confirmCargoProfileAction(
        context,
        title: tr(context, ru: 'Отменить изменения?', zh: '放弃更改？'),
        message: tr(
          context,
          ru: 'Проверка нового номера прервётся.',
          zh: '验证新号码的流程将中止。',
        ),
        action: tr(context, ru: 'Отменить изменения', zh: '放弃更改'),
        cancelLabel: tr(context, ru: 'Остаться', zh: '继续编辑'),
        icon: 'profilePhone',
      );
      _confirmingClose = false;
      if (!confirmed) return;
    }
    if (mounted && ModalRoute.of(context)?.isCurrent == true) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final pending = _pendingToken != null;
    final cancel = tr(context, ru: 'Отмена', zh: '取消');
    final request = _expired
        ? tr(context, ru: 'Запросить звонок', zh: '请求电话验证')
        : tr(context, ru: 'Подтвердить звонком', zh: '通过电话验证');
    final clock =
        '${(_secondsLeft ~/ 60).toString().padLeft(2, '0')}:${(_secondsLeft % 60).toString().padLeft(2, '0')}';
    return PopScope<String>(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_close());
      },
      child: CargoProfileSheet(
        title: pending
            ? tr(context, ru: 'Подтвердить номер', zh: '验证电话号码')
            : tr(context, ru: 'Изменить номер телефона', zh: '更改电话号码'),
        footer: pending
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 8,
                children: [
                  FilledButton(
                    style: design.filled(height: 52),
                    onPressed: _busy ? null : _check,
                    child: Text(
                      tr(
                        context,
                        ru: 'Проверить и сохранить номер',
                        zh: '验证并保存号码',
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                  OutlinedButton(
                    style: design.outline(radius: 12, height: 52),
                    onPressed: _busy ? null : _close,
                    child: Text(cancel),
                  ),
                ],
              )
            : CargoProfileActions(
                label: request,
                onSubmit: _busy ? null : _request,
                onCancel: _busy ? null : _close,
              ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            if (_expired)
              CargoProfileNotice(
                title: tr(context, ru: 'Время проверки истекло', zh: '验证已过期'),
                message: tr(
                  context,
                  ru: 'Запросите новый звонок, чтобы подтвердить номер.',
                  zh: '请重新请求通话验证电话号码。',
                ),
              ),
            Text(
              pending
                  ? tr(
                      context,
                      ru: 'Позвоните с нового номера $_verifiedNumber, затем вернитесь в приложение.',
                      en: 'Call the new number $_verifiedNumber, then return to the app.',
                      be: 'Патэлефануйце з новага нумара $_verifiedNumber, затым вярнуцеся ў дадатак.',
                      zh: '请使用新号码 $_verifiedNumber 拨打电话，完成后返回应用。',
                    )
                  : tr(
                      context,
                      ru: 'Прежний номер используется для восстановления доступа, пока вы подтверждаете новый.',
                      zh: '新号码验证完成前，原号码仍用于恢复账户。',
                    ),
              style: design.text(
                14,
                FontWeight.w600,
                color: design.secondary,
                lineHeight: 20,
              ),
            ),
            if (pending) ...[
              CargoProfileCard(
                children: [
                  CargoProfileRow(
                    icon: 'profilePhone',
                    title: tr(context, ru: 'Номер для звонка', zh: '拨打号码'),
                    subtitle: _callPhone,
                    trailing: OutlinedButton(
                      style: design.outline(radius: 10, height: 42),
                      onPressed: _busy ? null : _call,
                      child: Text(tr(context, ru: 'Позвонить', zh: '拨打电话')),
                    ),
                  ),
                ],
              ),
              Text(
                tr(
                  context,
                  ru: 'Осталось $clock',
                  en: 'The remaining $clock',
                  be: 'Засталося $clock',
                  zh: '剩余 $clock',
                ),
                style: design.text(
                  13,
                  FontWeight.w700,
                  color: design.secondary,
                  lineHeight: 18,
                ),
              ),
            ] else
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 5,
                children: [
                  Text(
                    tr(context, ru: 'Новый номер', zh: '新号码'),
                    style: design.text(13, FontWeight.w700, lineHeight: 17),
                  ),
                  PhoneInputField(
                    controller: _phone,
                    enabled: !_busy,
                    decoration: appInputDecoration(
                      context,
                      radius: 11,
                      fillColor: design.surface,
                      borderColor: _error == null
                          ? design.border
                          : cargoProfileDanger(context),
                      focusedBorderColor: design.accent,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 13,
                      ),
                    ),
                  ),
                ],
              ),
            if (_error case final error?) CargoProfileNotice(title: error),
          ],
        ),
      ),
    );
  }
}
