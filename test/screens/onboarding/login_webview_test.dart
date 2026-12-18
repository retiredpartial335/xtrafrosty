import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:xtrafrosty/apis/twitch_api.dart';
import 'package:xtrafrosty/main.dart' show navigatorKey;
import 'package:xtrafrosty/screens/settings/stores/auth_store.dart';

void main() {
  testWidgets('redirect mismatch is stopped and explained', (tester) async {
    final authStore = AuthStore(twitchApi: TwitchApi(Dio()));

    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigatorKey,
        home: const Scaffold(body: SizedBox.shrink()),
      ),
    );

    final decision = await authStore.handleNavigation(
      request: NavigationRequest(
        url: 'https://localhost/?error=redirect_mismatch',
        isMainFrame: true,
      ),
    );

    expect(decision, NavigationDecision.prevent);
    await tester.pumpAndSettle();
    expect(find.text('Twitch login configuration error'), findsOneWidget);
    expect(find.textContaining('https://localhost/'), findsOneWidget);
  });
}
