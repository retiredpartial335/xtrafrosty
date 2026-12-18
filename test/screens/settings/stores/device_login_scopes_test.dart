import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xtrafrosty/apis/twitch_api.dart';
import 'package:xtrafrosty/screens/settings/stores/auth_store.dart';

void main() {
  test('device login requests every core Twitch permission', () {
    final authStore = AuthStore(twitchApi: TwitchApi(Dio()));

    expect(authStore.deviceLoginScopeQuery.split(' '), [
      'chat:read',
      'chat:edit',
      'user:read:follows',
      'user:read:blocked_users',
      'user:manage:blocked_users',
      'user:manage:chat_color',
    ]);
  });
}
