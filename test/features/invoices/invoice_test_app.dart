import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:twoalogisticcabineuser/src/features/auth/data/auth_provider.dart';
import 'package:twoalogisticcabineuser/src/features/invoices/presentation/invoices_screen.dart';
import 'package:twoalogisticcabineuser/src/features/post/presentation/post_design.dart';

class InvoiceTestAuth extends AuthNotifier {
  @override
  AuthState build() => const AuthState(
    isLoggedIn: true,
    isLoading: false,
    clientId: 42,
    userDomain: 'test',
  );
}

Widget invoiceTestApp({
  String? initialId,
  String? initialCode,
  bool post = false,
  String language = 'ru',
}) {
  final screen = InvoicesScreen(
    initialInvoiceId: initialId,
    initialClientCode: initialCode,
    postDelivery: post,
  );
  return MaterialApp(
    locale: Locale(language),
    supportedLocales: const [Locale('ru'), Locale('zh')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: post ? PostPage(child: screen) : Scaffold(body: screen),
  );
}
