import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xtrafrosty/apis/twitch_gql_api.dart';
import 'package:xtrafrosty/constants.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';

void main() {
  late Dio dio;
  late DioAdapter adapter;
  late TwitchGqlApi api;

  setUp(() {
    dio = Dio(BaseOptions());
    adapter = DioAdapter(dio: dio);
    api = TwitchGqlApi(dio);
  });

  group('executeQuery', () {
    const endpoint = 'https://gql.twitch.tv/gql';
    final body = {
      'operationName': 'GuestProbe',
      'variables': <String, dynamic>{},
      'query': 'query GuestProbe { __typename }',
    };

    test('sends anonymous requests without an OAuth header', () async {
      adapter.onPost(endpoint, (server) {
        server.replyCallback(200, (requestOptions) {
          expect(requestOptions.data, body);
          expect(
            requestOptions.headers['Client-ID'],
            twitchGqlClientId,
          );
          expect(
            requestOptions.headers['User-Agent'],
            TwitchGqlApi.playbackUserAgent,
          );
          expect(
            requestOptions.headers.containsKey('Authorization'),
            isFalse,
          );
          return {'data': {'__typename': 'Query'}};
        });
      }, data: body);

      final response = await api.executeQuery(body: body);

      expect(response['data']['__typename'], 'Query');
    });

    test('adds the web OAuth header only when a token is supplied', () async {
      adapter.onPost(endpoint, (server) {
        server.replyCallback(200, (requestOptions) {
          expect(
            requestOptions.headers['Authorization'],
            'OAuth web-session-token',
          );
          return {'data': {'__typename': 'Query'}};
        });
      }, data: body);

      await api.executeQuery(body: body, authToken: 'web-session-token');
    });

    test('does not add an empty OAuth token', () async {
      adapter.onPost(endpoint, (server) {
        server.replyCallback(200, (requestOptions) {
          expect(
            requestOptions.headers.containsKey('Authorization'),
            isFalse,
          );
          return {'data': {'__typename': 'Query'}};
        });
      }, data: body);

      await api.executeQuery(body: body, authToken: '');
    });

    test('uses the candidate client ID override when supplied', () async {
      adapter.onPost(endpoint, (server) {
        server.replyCallback(200, (requestOptions) {
          expect(
            requestOptions.headers['Client-ID'],
            'android-player-client-id',
          );
          return {'data': {'__typename': 'Query'}};
        });
      }, data: body);

      await api.executeQuery(
        body: body,
        clientIdOverride: 'android-player-client-id',
      );
    });
  });

  test('reads public live stream metadata for VOD ad blocking', () async {
    const endpoint = 'https://gql.twitch.tv/gql';
    final requestBody = {
      'operationName': 'LiveStreamMetadata',
      'query':
          'query LiveStreamMetadata(\$login: String!) { user(login: \$login) { stream { id createdAt } } }',
      'variables': {'login': 'example'},
    };
    adapter.onPost(
      endpoint,
      (server) {
        server.replyCallback(200, (requestOptions) {
          expect(requestOptions.headers['Client-ID'], twitchGqlClientId);
          expect(
            requestOptions.headers.containsKey('Authorization'),
            isFalse,
          );
          return {
            'data': {
              'user': {
                'stream': {
                  'id': '123456789',
                  'createdAt': '2026-12-18T10:00:00Z',
                },
              },
            },
          };
        });
      },
      data: requestBody,
    );

    final metadata = await api.getLiveStreamMetadata(login: 'example');

    expect(metadata?.id, '123456789');
    expect(metadata?.createdAt, '2026-12-18T10:00:00Z');
  });
}
