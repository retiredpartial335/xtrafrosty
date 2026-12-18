import 'package:flutter_test/flutter_test.dart';
import 'package:xtrafrosty/services/adblock/ad_block_vod.dart';

void main() {
  test('builds the Twitch live-VOD directory from its stream metadata', () {
    expect(
      AdBlockVodResolver.buildVodDirectoryUrl(
        domain: 'https://vod.example/',
        channelLogin: 'Foo',
        streamId: '123',
        epochSeconds: 1700000000,
      ),
      'https://vod.example/d8fe94a4bd3377751031_foo_123_1700000000/',
    );
  });

  test('probes Twitch timestamp offsets in the upstream priority order', () {
    expect(AdBlockVodResolver.probeOffsets, [0, -1, 1, -2, 2]);
  });

  test('builds a multivariant playlist only for discovered qualities', () {
    final playlist = AdBlockVodResolver.buildMasterPlaylist(
      baseDirectoryUrl: 'https://vod.example/live/',
      availableFolders: {'chunked', '1080p60', '720p30'},
    );

    expect(playlist, startsWith('#EXTM3U\n'));
    expect(playlist, contains('https://vod.example/live/chunked/index-dvr.m3u8'));
    expect(playlist, contains('https://vod.example/live/1080p60/index-dvr.m3u8'));
    expect(playlist, contains('https://vod.example/live/720p30/index-dvr.m3u8'));
    expect(playlist, isNot(contains('480p30/index-dvr.m3u8')));
  });
}
