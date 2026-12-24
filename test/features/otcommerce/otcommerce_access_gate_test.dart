import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogisticcabineuser/src/app/theme/app_theme.dart';
import 'package:twoalogisticcabineuser/src/core/network/api_client.dart';
import 'package:twoalogisticcabineuser/src/features/auth/data/auth_provider.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/presentation/otcommerce_access_gate.dart';

import '../../helpers/pixso_render.dart';
import '../../helpers/pump_app.dart';

class _Auth extends AuthNotifier {
  @override
  AuthState build() => const AuthState(
    isLoggedIn: true,
    isLoading: false,
    clientId: 1,
    clientData: {'agentId': 1},
  );
}

class _Availability extends Fake implements ApiClient {
  _Availability(this.reason);

  final String? reason;
  int requests = 0;

  @override
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    expect(path, '/shop/availability');
    final request = RequestOptions(path: path);
    final retry = ++requests > 1;
    if (!retry && reason == null) {
      throw DioException.badResponse(
        statusCode: 503,
        requestOptions: request,
        response: Response(requestOptions: request, statusCode: 503),
      );
    }
    return Response(
      requestOptions: request,
      statusCode: 200,
      data:
          <String, dynamic>{
                'available': false,
                'reason': 'agent_marketplaces_disabled',
                'otcommerce': {
                  'available': retry,
                  'reason': retry ? null : reason,
                  'providers': [
                    {'provider': '1688', 'available': retry},
                  ],
                },
              }
              as T,
    );
  }
}

void main() {
  setUpAll(loadPixsoFonts);
  for (final reason in [
    null,
    'agent_marketplaces_disabled',
    'integration_unhealthy',
  ]) {
    for (final zh in [false, true]) {
      testWidgets('catalog access $reason, retry, zh=$zh', (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(320, 520);
        addTearDown(tester.view.reset);
        final api = _Availability(reason);
        final key = GlobalKey();
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              apiClientProvider.overrideWithValue(api),
              authProvider.overrideWith(_Auth.new),
            ],
            child: localizedTestPage(
              zh: zh,
              boundary: key,
              theme: AppTheme.light(),
              body: const OtcommerceAccessGate(child: Text('catalog')),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(api.requests, 1);
        expect(find.text('catalog'), findsNothing);
        expect(find.text(zh ? '我的订单' : 'Мои заказы'), findsOneWidget);
        expect(
          find.text(zh ? '您的代理尚未启用商城。' : 'Ваш агент пока не включил магазин.'),
          reason == 'agent_marketplaces_disabled'
              ? findsOneWidget
              : findsNothing,
        );
        if (reason == null) {
          expect(
            find.text(zh ? '无法确认是否可用' : 'Не удалось проверить доступность'),
            findsOneWidget,
          );
          if (!zh) await savePixsoRender(tester, key, 'unit-store-503');
        }
        await tester.tap(find.text(zh ? '重新检查' : 'Проверить снова'));
        await tester.pumpAndSettle();
        expect(api.requests, 2);
        expect(find.text('catalog'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
