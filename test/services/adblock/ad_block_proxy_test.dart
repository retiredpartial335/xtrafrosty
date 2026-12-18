import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:xtrafrosty/services/adblock/ad_block_proxy.dart';

void main() {
  test('a stalled backup does not hold up the media playlist', () async {
    final proxy = AdBlockProxy.instance;
    await proxy.stop();
    proxy.configure(
      enabled: true,
      classicSwapEnabled: true,
      stripOnFailure: true,
      vodMode: false,
    );

    final origin = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final backupBuilderStarted = Completer<void>();
    var backupBuilderCalls = 0;
    origin.listen((request) async {
      if (request.uri.path == '/master.m3u8') {
        request.response.write(
          '#EXTM3U\n'
          '#EXT-X-STREAM-INF:BANDWIDTH=1000000,RESOLUTION=1280x720\n'
          '/media.m3u8\n',
        );
      } else if (request.uri.path == '/backup-master.m3u8') {
        request.response.write(
          '#EXTM3U\n'
          '#EXT-X-STREAM-INF:BANDWIDTH=1000000,RESOLUTION=1280x720\n'
          '/backup-media.m3u8\n',
        );
      } else if (request.uri.path == '/backup-media.m3u8') {
        request.response.write(
          '#EXTM3U\n'
          '#EXTINF:6.0,live\n'
          'clean-live.ts\n',
        );
      } else {
        request.response.write(
          '#EXTM3U\n'
          '#EXT-X-CUE-OUT\n'
          '#EXTINF:6.0,\n'
          'ad.ts\n'
          '#EXT-X-CUE-IN\n'
          '#EXTINF:6.0,live\n'
          'live.ts\n',
        );
      }
      await request.response.close();
    });

    final client = HttpClient();
    addTearDown(() async {
      client.close(force: true);
      await origin.close(force: true);
      await proxy.stop();
    });

    final baseUrl = 'http://${origin.address.address}:${origin.port}';
    final proxyUrl = await proxy.register(
      login: 'test',
      usherUrl: '$baseUrl/master.m3u8',
      headers: const {},
      backupUrlBuilder: (_, __, ___) {
        backupBuilderCalls++;
        if (!backupBuilderStarted.isCompleted) {
          backupBuilderStarted.complete();
        }
        if (backupBuilderCalls > 1) {
          return Future<String>.value('$baseUrl/backup-master.m3u8');
        }
        return Completer<String>().future;
      },
    );

    final masterResponse = await (await client.getUrl(Uri.parse(proxyUrl)))
        .close();
    final master = await utf8.decodeStream(masterResponse);
    final mediaUrl = master
        .split('\n')
        .firstWhere((line) => line.startsWith('http://127.0.0.1:'));

    final mediaFuture = () async {
      final response = await (await client.getUrl(Uri.parse(mediaUrl))).close();
      return utf8.decodeStream(response);
    }();
    await backupBuilderStarted.future;
    final playlist = await mediaFuture.timeout(const Duration(seconds: 15));

    expect(playlist, contains('live.ts'));
    expect(playlist, isNot(contains('ad.ts')));

    final retryResponse = await (await client.getUrl(Uri.parse(mediaUrl)))
        .close();
    final retryPlaylist = await utf8.decodeStream(retryResponse);
    expect(retryPlaylist, contains('clean-live.ts'));
    expect(backupBuilderCalls, greaterThan(1));
  });

  test('live VOD media is prepared with a 32-second offset', () async {
    final proxy = AdBlockProxy.instance;
    await proxy.stop();
    proxy.configure(
      enabled: true,
      classicSwapEnabled: true,
      stripOnFailure: true,
      vodMode: true,
    );

    final origin = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final client = HttpClient();
    addTearDown(() async {
      client.close(force: true);
      await origin.close(force: true);
      await proxy.stop();
      proxy.configure(
        enabled: true,
        classicSwapEnabled: true,
        stripOnFailure: true,
        vodMode: false,
      );
    });

    origin.listen((request) async {
      if (request.uri.path == '/master.m3u8') {
        request.response.write(
          '#EXTM3U\n'
          '#EXT-X-STREAM-INF:BANDWIDTH=1000000,RESOLUTION=1280x720\n'
          '/live.m3u8\n',
        );
      } else {
        request.response.write(
          '#EXTM3U\n'
          '#EXT-X-PLAYLIST-TYPE:EVENT\n'
          '#EXT-X-TARGETDURATION:10\n'
          '#EXTINF:10.0,\n'
          'segment.ts\n',
        );
      }
      await request.response.close();
    });

    final baseUrl = 'http://${origin.address.address}:${origin.port}';
    final vodMaster = '#EXTM3U\n'
        '#EXT-X-STREAM-INF:BANDWIDTH=1000000,RESOLUTION=1280x720\n'
        '$baseUrl/live.m3u8\n';
    final proxyUrl = await proxy.register(
      login: 'test',
      usherUrl: '$baseUrl/master.m3u8',
      headers: const {},
      vodMaster: vodMaster,
      backupUrlBuilder: (_, __, ___) async => '',
    );

    final masterResponse = await (await client.getUrl(Uri.parse(proxyUrl)))
        .close();
    final master = await utf8.decodeStream(masterResponse);
    final mediaUrl = master
        .split('\n')
        .firstWhere((line) => line.startsWith('http://127.0.0.1:'));
    final mediaResponse = await (await client.getUrl(Uri.parse(mediaUrl)))
        .close();
    final playlist = await utf8.decodeStream(mediaResponse);

    expect(playlist, contains('#EXT-X-START:TIME-OFFSET=-32.0,PRECISE=YES'));
    expect(playlist, isNot(contains('#EXT-X-PLAYLIST-TYPE:EVENT')));
    expect(playlist, contains('segment.ts'));
  });

  test('live VOD discovery upgrades an already-started Swap session', () async {
    final proxy = AdBlockProxy.instance;
    await proxy.stop();
    proxy.configure(
      enabled: true,
      classicSwapEnabled: true,
      stripOnFailure: true,
      vodMode: true,
    );

    final origin = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final client = HttpClient();
    final upgradeStarted = Completer<void>();
    final vodMasterResult = Completer<String?>();
    addTearDown(() async {
      client.close(force: true);
      await origin.close(force: true);
      await proxy.stop();
      proxy.configure(
        enabled: true,
        classicSwapEnabled: true,
        stripOnFailure: true,
        vodMode: false,
      );
    });

    origin.listen((request) async {
      if (request.uri.path == '/master.m3u8') {
        request.response.write(
          '#EXTM3U\n'
          '#EXT-X-STREAM-INF:BANDWIDTH=1000000,RESOLUTION=1280x720\n'
          '/live.m3u8\n',
        );
      } else {
        request.response.write(
          '#EXTM3U\n'
          '#EXT-X-TARGETDURATION:10\n'
          '#EXTINF:10.0,\n'
          '${request.uri.path == '/dvr.m3u8' ? 'dvr' : 'swap'}.ts\n',
        );
      }
      await request.response.close();
    });

    final baseUrl = 'http://${origin.address.address}:${origin.port}';
    final proxyUrl = await proxy.register(
      login: 'test',
      usherUrl: '$baseUrl/master.m3u8',
      headers: const {},
      backupUrlBuilder: (_, __, ___) async => '',
      vodMasterBuilder: () {
        upgradeStarted.complete();
        return vodMasterResult.future;
      },
    );
    await upgradeStarted.future;

    final masterResponse = await (await client.getUrl(Uri.parse(proxyUrl)))
        .close();
    final master = await utf8.decodeStream(masterResponse);
    final mediaUrl = master
        .split('\n')
        .firstWhere((line) => line.startsWith('http://127.0.0.1:'));

    vodMasterResult.complete(
      '#EXTM3U\n'
      '#EXT-X-STREAM-INF:BANDWIDTH=1000000,RESOLUTION=1280x720\n'
      '$baseUrl/dvr.m3u8\n',
    );
    await Future<void>.delayed(Duration.zero);

    final mediaResponse = await (await client.getUrl(Uri.parse(mediaUrl)))
        .close();
    final playlist = await utf8.decodeStream(mediaResponse);
    expect(playlist, contains('#EXT-X-START:TIME-OFFSET=-32.0,PRECISE=YES'));
    expect(playlist, contains('dvr.ts'));
    expect(playlist, isNot(contains('swap.ts')));
  });

  test('runtime settings can independently control each fallback stage', () {
    final proxy = AdBlockProxy.instance;
    proxy.configure(
      enabled: false,
      classicSwapEnabled: true,
      stripOnFailure: false,
      vodMode: true,
      publicProxiesEnabled: true,
    );

    expect(proxy.enabled, isFalse);
    expect(proxy.classicSwapEnabled, isTrue);
    expect(proxy.stripOnFailure, isFalse);
    expect(proxy.vodMode, isTrue);
    expect(proxy.publicProxiesEnabled, isTrue);

    // Restore singleton defaults for other tests or subsequent playback.
    proxy.configure(
      enabled: true,
      classicSwapEnabled: true,
      stripOnFailure: true,
      vodMode: false,
      publicProxiesEnabled: false,
    );
  });

}
