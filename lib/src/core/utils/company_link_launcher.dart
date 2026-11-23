import 'dart:async';

import 'package:url_launcher/url_launcher.dart';

import '../services/analytics_service.dart';

enum CompanyLinkSource { home, profile, verificationHelp }

enum CompanyLinkDestination {
  website,
  telegramChannel,
  telegramContact,
  whatsapp,
  vk,
}

Future<bool> launchCompanyLink(
  Uri uri, {
  required CompanyLinkSource source,
  CompanyLinkDestination? destination,
}) async {
  var opened = false;
  try {
    opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    return opened;
  } finally {
    if (destination != null) {
      unawaited(
        AnalyticsService.logEvent('company_link_click', {
          'source': source.name,
          'destination': destination.name,
          'result': opened ? 'opened' : 'failed',
        }),
      );
    }
  }
}
