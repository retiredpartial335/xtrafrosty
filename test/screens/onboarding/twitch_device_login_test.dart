import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:provider/provider.dart';
import 'package:xtrafrosty/apis/base_api_client.dart';
import 'package:xtrafrosty/apis/twitch_api.dart';
import 'package:xtrafrosty/screens/onboarding/twitch_device_login.dart';
import 'package:xtrafrosty/screens/settings/stores/auth_store.dart';

class _MockAuthStore extends Mock implements AuthStore {}

class _MockTwitchApi extends Mock implements TwitchApi {}

void main() {
  testWidgets('retries device polling after a network interruption', (
    tester,
  ) async {
    final authStore = _MockAuthStore();
    final twitchApi = _MockTwitchApi();
    when(() => authStore.twitchApi).thenReturn(twitchApi);
    when(
      () => authStore.deviceLoginScopeQuery,
    ).thenReturn('user:read:follows');
    when(() => authStore.deviceLoginClientId).thenReturn('test-client-id');
    var isLoggedIn = false;
    when(() => authStore.isLoggedIn).thenAnswer((_) => isLoggedIn);
    when(
      () => authStore.login(
        token: 'test-access-token',
        refreshToken: any(named: 'refreshToken'),
      ),
    ).thenAnswer((_) async {
      isLoggedIn = true;
    });
    when(
      () => twitchApi.createDeviceCode(
        scopes: 'user:read:follows',
        deviceClientId: 'test-client-id',
      ),
    ).thenAnswer(
      (_) async => const TwitchDeviceCode(
        deviceCode: 'test-device-code',
        userCode: 'ABCD-EFGH',
        verificationUri: 'https://www.twitch.tv/activate',
        expiresIn: 60,
        interval: 1,
      ),
    );

    var pollAttempts = 0;
    when(
      () => twitchApi.pollDeviceCode(
        deviceCode: 'test-device-code',
        deviceClientId: 'test-client-id',
      ),
    ).thenAnswer((_) async {
      pollAttempts++;
      if (pollAttempts == 1) {
        throw const NetworkException('Network unavailable');
      }
      if (pollAttempts == 2) return null;
      return const TwitchOAuthToken(accessToken: 'test-access-token');
    });

    await tester.pumpWidget(
      Provider<AuthStore>.value(
        value: authStore,
        child: const MaterialApp(
          home: TwitchDeviceLogin(
            routeAfter: Scaffold(body: Text('Login complete')),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Get login code'));
    await tester.pumpAndSettle();

    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(pollAttempts, 1);
    expect(find.textContaining('Network problem'), findsOneWidget);

    await tester.pump(const Duration(seconds: 2));
    await tester.pump();
    expect(pollAttempts, 2);
    expect(find.textContaining('Network problem'), findsNothing);

    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(pollAttempts, 3);
    expect(isLoggedIn, isTrue);
    expect(find.text('Login complete'), findsOneWidget);
  });
}
