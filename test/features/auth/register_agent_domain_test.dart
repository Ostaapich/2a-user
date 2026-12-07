import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phone_form_field/phone_form_field.dart';
import 'package:twoalogisticcabineuser/src/core/network/api_client.dart';
import 'package:twoalogisticcabineuser/src/core/services/agent_domain_resolver.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_colors.dart';
import 'package:twoalogisticcabineuser/src/features/auth/presentation/auth_pixso.dart';
import 'package:twoalogisticcabineuser/src/features/auth/data/client_partner_invite_provider.dart';
import 'package:twoalogisticcabineuser/src/features/auth/data/partner_link_provider.dart';
import 'package:twoalogisticcabineuser/src/features/auth/data/registration_draft.dart';
import 'package:twoalogisticcabineuser/src/features/auth/presentation/register_screen.dart';

class _PartnerLink extends PartnerLinkNotifier {
  @override
  PartnerLinkState build() =>
      const PartnerLinkState(phase: PartnerLinkPhase.idle);
}

class _Invite extends ClientPartnerInviteNotifier {
  @override
  ClientPartnerInviteState build() =>
      const ClientPartnerInviteState(phase: ClientPartnerInvitePhase.idle);
}

class _Api implements ApiClient {
  Map<String, dynamic>? registration;

  @override
  Future<Response<T>> post<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    final body = switch (path) {
      '/register/phone-verification/request' => {
        'verificationToken': 'pending-test-phone',
        'callPhone': '+78005553535',
      },
      '/register/phone-verification/verify' => {
        'confirmed': true,
        'phoneVerificationToken': 'verified-test-phone',
      },
      '/register' => {'error': 'Test only: account not created'},
      _ => throw StateError('Unexpected test request: $path'),
    };
    if (path == '/register') {
      registration = Map<String, dynamic>.from(data as Map);
    }
    return Response<T>(
      requestOptions: RequestOptions(path: path),
      statusCode: path == '/register' ? 400 : 200,
      data: body as T,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Finder _field(String hint) => find.byWidgetPredicate(
  (widget) => widget is TextField && widget.decoration?.hintText == hint,
);

Future<void> _tap(WidgetTester tester, String text) async {
  await tester.pump();
  final target = find.text(text).last;
  await tester.ensureVisible(target);
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<_Api> _openCodes(
  WidgetTester tester,
  String? domain, {
  String? draftDomain,
}) async {
  tester.view.physicalSize = const Size(1200, 1800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final api = _Api();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        currentAgentDomainProvider.overrideWithValue(domain),
        if (draftDomain != null)
          registrationDraftStoreProvider.overrideWithValue(
            RegistrationDraftStore()
              ..value = RegistrationContactDraft(agentCode: draftDomain),
          ),
        apiClientProvider.overrideWithValue(api),
        brandColorsProvider.overrideWithValue(BrandColors.defaultColors),
        partnerLinkProvider.overrideWith(_PartnerLink.new),
        clientPartnerInviteProvider.overrideWith(_Invite.new),
      ],
      child: const MaterialApp(home: RegisterScreen()),
    ),
  );
  await tester.pumpAndSettle();
  await tester.enterText(_field('Введите имя и фамилию'), 'Test Client');
  await tester.enterText(_field('name@example.com'), 'test@example.com');
  final phone = tester.widget<AuthPhoneField>(find.byType(AuthPhoneField));
  phone.controller.value = const PhoneNumber(
    isoCode: IsoCode.RU,
    nsn: '9991234567',
  );
  phone.onChanged?.call(phone.controller.value);
  await tester.pump();
  await _tap(tester, 'Подтвердить телефон звонком');
  if (find.text('Телефон подтверждён').evaluate().isEmpty) {
    await _tap(tester, 'Я позвонил');
  }
  await _tap(tester, 'Продолжить');
  final passwords = find.byWidgetPredicate(
    (widget) => widget is TextField && widget.obscureText,
  );
  expect(passwords, findsNWidgets(2));
  await tester.enterText(passwords.at(0), 'password123');
  await tester.enterText(passwords.at(1), 'password123');
  await _tap(tester, 'Продолжить');
  expect(_field('Необязательно').first, findsOneWidget);
  return api;
}

void main() {
  testWidgets(
    'cabinet agent is prefilled, locked on web and sent with registration',
    (tester) async {
      final api = await _openCodes(
        tester,
        'keshadostavka.ru',
        draftDomain: 'saved.example',
      );
      final field = tester.widget<TextField>(_field('Необязательно').first);
      final expectedDomain = kIsWeb ? 'keshadostavka.ru' : 'saved.example';
      expect(field.controller!.text, expectedDomain);
      expect(field.readOnly, kIsWeb);
      await _tap(tester, 'Создать аккаунт');
      expect(api.registration?['agentCode'], expectedDomain);
      expect(
        api.registration?['phoneVerificationToken'],
        'verified-test-phone',
      );
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    },
  );

  testWidgets('native or unknown host leaves the agent optional', (
    tester,
  ) async {
    final api = await _openCodes(tester, null);
    final field = tester.widget<TextField>(_field('Необязательно').first);
    expect(field.controller!.text, isEmpty);
    expect(field.readOnly, isFalse);
    await _tap(tester, 'Создать аккаунт');
    expect(api.registration, isNotNull);
    expect(api.registration!.containsKey('agentCode'), isFalse);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });

  testWidgets('native manual override survives going back and forward', (
    tester,
  ) async {
    final api = await _openCodes(tester, 'keshadostavka.ru');
    await tester.enterText(_field('Необязательно').first, 'manual.example');
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    await _tap(tester, 'Продолжить');
    expect(
      tester.widget<TextField>(_field('Необязательно').first).controller!.text,
      'manual.example',
    );
    await _tap(tester, 'Создать аккаунт');
    expect(api.registration?['agentCode'], 'manual.example');
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  }, skip: kIsWeb);
}
