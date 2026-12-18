import 'package:flutter_test/flutter_test.dart';
import 'package:xtrafrosty/services/adblock/ad_playlist.dart';

const _master = '''#EXTM3U
#EXT-X-STREAM-INF:BANDWIDTH=6000000,RESOLUTION=1920x1080,FRAME-RATE=60.000
https://a.example/1080p60.m3u8
#EXT-X-STREAM-INF:BANDWIDTH=3000000,RESOLUTION=1280x720,FRAME-RATE=30.000
https://a.example/720p30.m3u8
#EXT-X-STREAM-INF:BANDWIDTH=160000
https://a.example/audio.m3u8''';

void main() {
  test('detects ad playlists', () {
    expect(isAdPlaylist('#EXT-X-DATERANGE:ID="stitched-ad-1",CLASS="twitch-stitched-ad"'), isTrue);
    expect(isAdPlaylist('#EXTINF:2.000,live\nhttps://x/seg.ts'), isFalse);
    expect(isAdPlaylist('#EXT-X-CUE-OUT:30.0'), isTrue);
    expect(isAdPlaylist('#EXT-X-TV-TWITCH-AD:1'), isTrue);
  });

  test('parses and rewrites master variants', () {
    final variants = parseMasterVariants(_master, 'https://usher.example/m.m3u8');
    expect(variants.length, 3);
    expect(variants[0].resolution, '1920x1080');
    expect(variants[2].resolution, isNull);

    final rewritten = rewriteMasterVariants(_master, (i) => 'local/$i');
    expect(rewritten, contains('local/0'));
    expect(rewritten, contains('local/2'));
    expect(rewritten, isNot(contains('a.example')));
  });

  test('picks matching variant', () {
    final variants = parseMasterVariants(_master, 'https://usher.example/m.m3u8');
    final picked = pickMatchingVariant(variants, variants[1]);
    expect(picked?.resolution, '1280x720');
    final audio = pickMatchingVariant(variants, variants[2]);
    expect(audio?.resolution, isNull);
  });

  test('quality-preserving swap refuses a lower resolution', () {
    final variants = parseMasterVariants(_master, 'https://usher.example/m.m3u8');
    final target = HlsVariant(
      uri: 'https://usher.example/1080p60.m3u8',
      resolution: '1920x1080',
      bandwidth: 6000000,
      frameRate: 60,
    );
    expect(pickSameResolutionVariant(variants, target)?.resolution, '1920x1080');
    expect(
      pickSameResolutionVariant(variants.skip(1).toList(), target),
      isNull,
    );
  });

  test('strips ad segments but keeps live tags and segments', () {
    const ad = '''#EXTM3U
#EXT-X-VERSION:3
#EXT-X-TARGETDURATION:2
#EXT-X-MEDIA-SEQUENCE:100
#EXT-X-KEY:METHOD=AES-128,URI="key.bin"
#EXT-X-MAP:URI="init.mp4"
#EXT-X-DATERANGE:ID="stitched-ad-1",CLASS="twitch-stitched-ad"
#EXTINF:2.000,Amazon
https://x/ad1.ts
#EXT-X-PROGRAM-DATE-TIME:2026-12-18T00:00:00Z
#EXT-X-DISCONTINUITY
#EXTINF:2.000,live
https://x/live1.ts''';
    final out = stripAdSegments(ad);
    expect(out, contains('live1.ts'));
    expect(out, isNot(contains('ad1.ts')));
    expect(out, isNot(contains('stitched-ad')));
    expect(out, contains('#EXT-X-KEY:'));
    expect(out, contains('#EXT-X-MAP:'));
    expect(out, contains('#EXT-X-PROGRAM-DATE-TIME:'));
    expect(out, contains('#EXT-X-DISCONTINUITY'));
  });

  test('advances media sequence when leading ad segments are removed', () {
    const ad = '''#EXTM3U
#EXT-X-MEDIA-SEQUENCE:100
#EXTINF:2.000,Amazon
https://x/ad1.ts
#EXTINF:2.000,live
https://x/live1.ts''';

    final out = stripAdSegments(ad);

    expect(out, contains('#EXT-X-MEDIA-SEQUENCE:101'));
    expect(out, isNot(contains('ad1.ts')));
    expect(out, contains('live1.ts'));
  });

  test('prepares growing Twitch DVR playlists with a 32-second live offset', () {
    const playlist = '''#EXTM3U
#EXT-X-VERSION:3
#EXT-X-PLAYLIST-TYPE:EVENT
#EXT-X-START:TIME-OFFSET=-5
#EXT-X-TARGETDURATION:10
#EXT-X-MEDIA-SEQUENCE:20
#EXT-X-KEY:METHOD=AES-128,URI="key.bin"
#EXT-X-MAP:URI="init.mp4"
#EXTINF:10.0,
segment.ts''';

    final prepared = prepareLiveVodPlaylist(playlist);

    expect(prepared, isNot(contains('#EXT-X-PLAYLIST-TYPE:EVENT')));
    expect(prepared, contains('#EXT-X-START:TIME-OFFSET=-32.0,PRECISE=YES'));
    expect(prepared, contains('#EXT-X-KEY:METHOD=AES-128,URI="key.bin"'));
    expect(prepared, contains('#EXT-X-MAP:URI="init.mp4"'));
    expect(prepared, contains('segment.ts'));
  });

  test('does not rewrite completed DVR playlists', () {
    const playlist = '''#EXTM3U
#EXT-X-PLAYLIST-TYPE:VOD
#EXT-X-ENDLIST''';

    expect(prepareLiveVodPlaylist(playlist), playlist);
  });
}
