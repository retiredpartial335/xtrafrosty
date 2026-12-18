import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:xtrafrosty/apis/twitch_gql_api.dart';

class AdBlockVodResolver {
  AdBlockVodResolver(this._gqlApi) : _httpClient = HttpClient();

  static const probeOffsets = [0, -1, 1, -2, 2];
  static const _probeTimeout = Duration(seconds: 4);
  static const _domains = [
    'https://d2nvs31859zcd8.cloudfront.net',
    'https://d1m7jfoe9zdc1j.cloudfront.net',
    'https://d3vd9lfkzbru3h.cloudfront.net',
    'https://d2aba1wr3818hz.cloudfront.net',
    'https://d3c27h4odz752x.cloudfront.net',
    'https://dgeft87wbj63p.cloudfront.net',
    'https://ds0h3roq6wcgc.cloudfront.net',
    'https://ddacn6pr5v0tl.cloudfront.net',
    'https://d3aqoihi2n8ty8.cloudfront.net',
    'https://d3fi1amfgojobc.cloudfront.net',
    'https://d3stzm2eumvgb4.cloudfront.net',
    'https://d2vi6trrdongqn.cloudfront.net',
    'https://d1ndex63qxojbr.cloudfront.net',
    'https://vod-secure.twitch.tv',
    'https://vod-metro.twitch.tv',
    'https://vod-pop-secure.twitch.tv',
  ];

  static const _qualities = <_VodQuality>[
    _VodQuality('1440p60', 8500000, '2560x1440', '60.000'),
    _VodQuality('1440p30', 6500000, '2560x1440', '30.000'),
    _VodQuality('1080p60', 6200000, '1920x1080', '60.000'),
    _VodQuality('1080p30', 4500000, '1920x1080', '30.000'),
    _VodQuality('720p60', 3400000, '1280x720', '60.000'),
    _VodQuality('720p30', 2370000, '1280x720', '30.000'),
    _VodQuality('480p30', 1420000, '852x480', '30.000'),
    _VodQuality('360p30', 630000, '640x360', '30.000'),
    _VodQuality('160p30', 230000, '284x160', '30.000'),
  ];

  final TwitchGqlApi _gqlApi;
  final HttpClient _httpClient;

  static String buildVodDirectoryUrl({
    required String domain,
    required String channelLogin,
    required String streamId,
    required int epochSeconds,
  }) {
    final login = channelLogin.trim().toLowerCase();
    final slug = '${login}_${streamId.trim()}_$epochSeconds';
    final hash = _sha1Hex(slug).substring(0, 20);
    final normalizedDomain = domain.endsWith('/')
        ? domain.substring(0, domain.length - 1)
        : domain;
    return '$normalizedDomain/${hash}_$slug/';
  }

  static String buildMasterPlaylist({
    required String baseDirectoryUrl,
    required Set<String> availableFolders,
  }) {
    final base = baseDirectoryUrl.endsWith('/')
        ? baseDirectoryUrl
        : '$baseDirectoryUrl/';
    final has1440 = availableFolders.any((folder) => folder.startsWith('1440p'));
    final sourceResolution = has1440 ? '2560x1440' : '1920x1080';
    final variants = <_VodQuality>[
      _VodQuality('chunked', 9500000, sourceResolution, '60.000'),
      for (final quality in _qualities)
        if (availableFolders.contains(quality.folder)) quality,
    ];

    final playlist = StringBuffer('#EXTM3U\n');
    playlist.writeAll(
      variants.map((quality) {
        return '#EXT-X-STREAM-INF:BANDWIDTH=${quality.bandwidth},'
            'RESOLUTION=${quality.resolution},FRAME-RATE=${quality.frameRate}\n'
            '$base${quality.folder}/index-dvr.m3u8\n';
      }),
    );
    return playlist.toString();
  }

  Future<String?> resolveMasterPlaylist({
    required String channelLogin,
    String? authToken,
  }) async {
    final login = channelLogin.trim().toLowerCase();
    if (login.isEmpty) return null;

    final metadata = await _gqlApi.getLiveStreamMetadata(
      login: login,
      authToken: authToken,
    );
    if (metadata == null) return null;
    final createdAt = DateTime.tryParse(metadata.createdAt);
    if (createdAt == null) return null;
    final epochSeconds = createdAt.toUtc().millisecondsSinceEpoch ~/ 1000;

    String? baseDirectory;
    for (final offset in [
      probeOffsets.take(2).toList(),
      probeOffsets.skip(2).toList(),
    ]) {
      final candidates = [
        for (final delta in offset)
          for (final domain in _domains)
            buildVodDirectoryUrl(
              domain: domain,
              channelLogin: login,
              streamId: metadata.id,
              epochSeconds: epochSeconds + delta,
            ),
      ];
      baseDirectory = await _findFirstReachableDirectory(candidates);
      if (baseDirectory != null) break;
    }
    if (baseDirectory == null) return null;

    final available = <String>{'chunked'};
    final transcodeResults = await Future.wait(
      _qualities.map((quality) async {
        final url = '$baseDirectory/${quality.folder}/index-dvr.m3u8';
        return await _fetchPlaylist(url) == null ? null : quality.folder;
      }),
    );
    available.addAll(transcodeResults.whereType<String>());
    return buildMasterPlaylist(
      baseDirectoryUrl: baseDirectory,
      availableFolders: available,
    );
  }

  Future<String?> _findFirstReachableDirectory(List<String> directories) async {
    final result = Completer<String?>();
    var next = 0;
    var completedWorkers = 0;
    const workerCount = 12;

    Future<void> worker() async {
      while (!result.isCompleted && next < directories.length) {
        final directory = directories[next++];
        final playlist = await _fetchPlaylist(
          '${directory}chunked/index-dvr.m3u8',
        );
        if (playlist != null && !result.isCompleted) {
          result.complete(directory);
        }
      }
      completedWorkers++;
      if (completedWorkers == workerCount && !result.isCompleted) {
        result.complete(null);
      }
    }

    unawaited(Future.wait(List.generate(workerCount, (_) => worker())).then((_) {}));
    return result.future;
  }

  Future<String?> _fetchPlaylist(String url) async {
    try {
      final request = await _httpClient
          .getUrl(Uri.parse(url))
          .timeout(_probeTimeout);
      request.headers.set(HttpHeaders.rangeHeader, 'bytes=0-2047');
      final response = await request.close().timeout(_probeTimeout);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        await response.drain<void>().timeout(_probeTimeout);
        return null;
      }

      final iterator = StreamIterator<List<int>>(response);
      try {
        final bytes = BytesBuilder(copy: false);
        while (bytes.length < 4096 &&
            await iterator.moveNext().timeout(_probeTimeout)) {
          bytes.add(iterator.current);
        }
        final playlist = utf8.decode(bytes.takeBytes(), allowMalformed: true);
        return playlist.startsWith('#EXTM3U') ? playlist : null;
      } finally {
        await iterator.cancel();
      }
    } on SocketException {
      return null;
    } on HttpException {
      return null;
    } on HandshakeException {
      return null;
    } on TimeoutException {
      return null;
    }
  }

  void close() => _httpClient.close(force: true);

  static String _sha1Hex(String input) {
    const mask = 0xffffffff;
    final bytes = utf8.encode(input).toList();
    final bitLength = bytes.length * 8;
    bytes.add(0x80);
    while (bytes.length % 64 != 56) {
      bytes.add(0);
    }
    for (var shift = 56; shift >= 0; shift -= 8) {
      bytes.add((bitLength >> shift) & 0xff);
    }

    var h0 = 0x67452301;
    var h1 = 0xefcdab89;
    var h2 = 0x98badcfe;
    var h3 = 0x10325476;
    var h4 = 0xc3d2e1f0;

    for (var block = 0; block < bytes.length; block += 64) {
      final words = List<int>.filled(80, 0);
      for (var i = 0; i < 16; i++) {
        final offset = block + i * 4;
        words[i] =
            (bytes[offset] << 24) |
            (bytes[offset + 1] << 16) |
            (bytes[offset + 2] << 8) |
            bytes[offset + 3];
      }
      for (var i = 16; i < 80; i++) {
        words[i] = _rotateLeft(
          words[i - 3] ^ words[i - 8] ^ words[i - 14] ^ words[i - 16],
          1,
        );
      }

      var a = h0;
      var b = h1;
      var c = h2;
      var d = h3;
      var e = h4;
      for (var i = 0; i < 80; i++) {
        late int f;
        late int k;
        if (i < 20) {
          f = (b & c) | ((~b) & d);
          k = 0x5a827999;
        } else if (i < 40) {
          f = b ^ c ^ d;
          k = 0x6ed9eba1;
        } else if (i < 60) {
          f = (b & c) | (b & d) | (c & d);
          k = 0x8f1bbcdc;
        } else {
          f = b ^ c ^ d;
          k = 0xca62c1d6;
        }
        final temp =
            (_rotateLeft(a, 5) + f + e + k + words[i]) & mask;
        e = d;
        d = c;
        c = _rotateLeft(b, 30);
        b = a;
        a = temp;
      }

      h0 = (h0 + a) & mask;
      h1 = (h1 + b) & mask;
      h2 = (h2 + c) & mask;
      h3 = (h3 + d) & mask;
      h4 = (h4 + e) & mask;
    }

    return [h0, h1, h2, h3, h4]
        .map((word) => word.toRadixString(16).padLeft(8, '0'))
        .join();
  }

  static int _rotateLeft(int value, int amount) =>
      ((value << amount) | (value >> (32 - amount))) & 0xffffffff;
}

class _VodQuality {
  const _VodQuality(this.folder, this.bandwidth, this.resolution, this.frameRate);

  final String folder;
  final int bandwidth;
  final String resolution;
  final String frameRate;
}
