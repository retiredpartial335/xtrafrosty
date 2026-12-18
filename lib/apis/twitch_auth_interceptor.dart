import 'package:dio/dio.dart';
import 'package:xtrafrosty/screens/settings/stores/auth_store.dart';

/// Dio interceptor that automatically adds Twitch authentication headers
/// to requests targeting Twitch API endpoints.
class TwitchAuthInterceptor extends Interceptor {
  final AuthStore _authStore;

  const TwitchAuthInterceptor(this._authStore);

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    if (_shouldAddTwitchHeaders(options.uri)) {
      final existingHeaders = options.headers.keys
          .map((key) => key.toString().toLowerCase())
          .toSet();
      for (final entry in _authStore.headersTwitch.entries) {
        if (!existingHeaders.contains(entry.key.toLowerCase())) {
          options.headers[entry.key] = entry.value;
        }
      }
    }

    handler.next(options);
  }

  bool _shouldAddTwitchHeaders(Uri uri) {
    return uri.scheme == 'https' &&
        uri.host == 'api.twitch.tv' &&
        uri.path.startsWith('/helix/');
  }
}
