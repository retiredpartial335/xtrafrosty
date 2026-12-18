import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobx/mobx.dart' show ObservableList;
import 'package:mocktail/mocktail.dart';
import 'package:provider/provider.dart';
import 'package:xtrafrosty/apis/unauthorized_interceptor.dart';
import 'package:xtrafrosty/main.dart' show navigatorKey;
import 'package:xtrafrosty/screens/settings/stores/auth_store.dart';

class MockAuthStore extends Mock implements AuthStore {}

void main() {
  testWidgets('expired-session login opens device-code login', (tester) async {
    final authStore = MockAuthStore();
    when(() => authStore.isLoggedIn).thenReturn(true);
    when(() => authStore.grantedScopes).thenReturn(ObservableList<String>());

    await tester.pumpWidget(
      Provider<AuthStore>.value(
        value: authStore,
        child: MaterialApp(
          navigatorKey: navigatorKey,
          home: const Scaffold(body: SizedBox.shrink()),
        ),
      ),
    );

    final requestOptions = RequestOptions(
      baseUrl: 'https://api.twitch.tv',
      path: '/helix/users',
    );
    final error = DioException(
      requestOptions: requestOptions,
      response: Response(requestOptions: requestOptions, statusCode: 401),
    );
    final handler = ErrorInterceptorHandler();
    UnauthorizedInterceptor(authStore).onError(error, handler);

    await expectLater(
      handler.future,
      throwsA(
        isA<InterceptorState<DioException>>().having(
          (state) => state.type,
          'type',
          InterceptorResultType.reject,
        ),
      ),
    );

    await tester.pumpAndSettle();
    await tester.tap(find.text('Log in'));
    await tester.pumpAndSettle();

    expect(
      find.text('Sign in without entering an app ID or token.'),
      findsOneWidget,
    );
  });

  testWidgets('anonymous Helix 401 does not prompt for login', (tester) async {
    final authStore = MockAuthStore();
    when(() => authStore.isLoggedIn).thenReturn(false);
    when(() => authStore.grantedScopes).thenReturn(ObservableList<String>());

    await tester.pumpWidget(
      Provider<AuthStore>.value(
        value: authStore,
        child: MaterialApp(
          navigatorKey: navigatorKey,
          home: const Scaffold(body: SizedBox.shrink()),
        ),
      ),
    );

    final requestOptions = RequestOptions(
      baseUrl: 'https://api.twitch.tv',
      path: '/helix/streams',
    );
    final error = DioException(
      requestOptions: requestOptions,
      response: Response(requestOptions: requestOptions, statusCode: 401),
    );
    final handler = ErrorInterceptorHandler();
    UnauthorizedInterceptor(authStore).onError(error, handler);

    await expectLater(
      handler.future,
      throwsA(
        isA<InterceptorState<DioException>>().having(
          (state) => state.type,
          'type',
          InterceptorResultType.reject,
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('Session expired'), findsNothing);
    expect(find.text('Log in'), findsNothing);
  });
}
