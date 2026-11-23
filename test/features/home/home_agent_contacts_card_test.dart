import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogisticcabineuser/src/core/services/analytics_service.dart';
import 'package:twoalogisticcabineuser/src/features/home/presentation/home_agent_contacts_card.dart';
import 'package:twoalogisticcabineuser/src/features/profile/data/profile_provider.dart';

void main() {
  const populatedAgent = AgentInfo(
    id: 1,
    name: '2A Logistic',
    phone: '+7 900 000-00-00',
    email: 'hello@example.com',
    companyWebsiteUrl: 'https://example.com/',
    companyTelegramUrl: '@manager',
    companyTelegramChannelUrl: 'https://t.me/company',
    companyWhatsappUrl: '+7 911 111-11-11',
    companyVkUrl: 'vk.com/company',
  );

  testWidgets('shows every published company contact on Home', (tester) async {
    await _pumpCard(tester, populatedAgent);

    expect(
      find.byKey(const ValueKey('home-agent-contacts-card')),
      findsOneWidget,
    );
    expect(find.text('Контакты'), findsOneWidget);
    expect(find.text('2A Logistic'), findsOneWidget);
    expect(find.text('Телефон'), findsOneWidget);
    expect(find.text('+7 900 000-00-00'), findsOneWidget);
    expect(find.text('hello@example.com'), findsOneWidget);
    expect(find.text('Telegram'), findsOneWidget);
    expect(find.text('Telegram-канал'), findsOneWidget);
    expect(find.text('WhatsApp'), findsOneWidget);
    expect(find.text('VK'), findsOneWidget);
    expect(find.text('Сайт'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('reports one AppMetrica event for each company link tap', (
    tester,
  ) async {
    const pigeon = 'dev.flutter.pigeon.appmetrica_plugin';
    const appMetrica = '$pigeon.AppMetricaPigeon';
    const codec = StandardMessageCodec();
    final messenger = tester.binding.defaultBinaryMessenger;
    for (final channel in [
      '$appMetrica.activate',
      '$appMetrica.handlePluginInitFinished',
      '$pigeon.InitialDeepLinkHolderPigeon.getInitialDeeplink',
    ]) {
      messenger.setMockMessageHandler(
        channel,
        (_) async => codec.encodeMessage(<Object?>[null]),
      );
    }
    final events = <List<Object?>>[];
    messenger.setMockDecodedMessageHandler(
      const BasicMessageChannel<Object?>(
        '$appMetrica.reportEventWithJson',
        codec,
      ),
      (message) async {
        final args = message as List<Object?>;
        events.add([args[0], jsonDecode(args[1] as String)]);
        return <Object?>[null];
      },
    );
    final urls = <String>[];
    messenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/url_launcher'),
      (call) async {
        expect(call.method, 'launch');
        final url = call.arguments['url'] as String;
        urls.add(url);
        if (url == 'https://vk.com/company') {
          throw PlatformException(code: 'unavailable');
        }
        return url != 'https://example.com/';
      },
    );

    final originalErrorHandler = FlutterError.onError;
    try {
      await AnalyticsService.initialize();
    } finally {
      FlutterError.onError = originalErrorHandler;
    }
    await _pumpCard(tester, populatedAgent);

    for (final label in [
      'Telegram-канал',
      'Telegram',
      'WhatsApp',
      'Сайт',
      'VK',
      'Телефон',
      'Email',
    ]) {
      await tester.tap(find.byKey(ValueKey('home-contact-$label')));
      await tester.pump();
    }
    await tester.pump(const Duration(seconds: 3));

    expect(urls, hasLength(7));
    expect(events, [
      for (final (destination, result) in [
        ('telegramChannel', 'opened'),
        ('telegramContact', 'opened'),
        ('whatsapp', 'opened'),
        ('website', 'failed'),
        ('vk', 'failed'),
      ])
        [
          'company_link_click',
          {'source': 'home', 'destination': destination, 'result': result},
        ],
    ]);
  });

  testWidgets('uses Chinese labels when the system language is Chinese', (
    tester,
  ) async {
    await _pumpCard(tester, populatedAgent, locale: const Locale('zh'));

    expect(find.text('联系方式'), findsOneWidget);
    expect(find.text('电话'), findsOneWidget);
    expect(find.text('Telegram 频道'), findsOneWidget);
    expect(find.text('网站'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('does not render an empty contact block', (tester) async {
    await _pumpCard(tester, const AgentInfo(id: 2, name: 'Empty'));

    expect(
      find.byKey(const ValueKey('home-agent-contacts-card')),
      findsNothing,
    );
    expect(find.text('Контакты'), findsNothing);
  });

  testWidgets('keeps the contact card usable at 320px', (tester) async {
    await _pumpCard(tester, populatedAgent, width: 320);

    expect(
      find.byKey(const ValueKey('home-agent-contacts-card')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}

Future<void> _pumpCard(
  WidgetTester tester,
  AgentInfo agent, {
  Locale locale = const Locale('ru'),
  double width = 390,
}) {
  return tester.pumpWidget(
    MaterialApp(
      locale: locale,
      supportedLocales: const [Locale('ru'), Locale('zh')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: Scaffold(
        body: SingleChildScrollView(
          child: Center(
            child: SizedBox(
              width: width,
              child: HomeAgentContactsCard(agent: agent),
            ),
          ),
        ),
      ),
    ),
  );
}
