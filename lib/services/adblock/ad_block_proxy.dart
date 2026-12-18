import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:frosty/services/adblock/ad_playlist.dart';

/// Builds a fully-formed Usher URL (with a fresh token) for the given
/// platform / player type. Supplied by the video store so the proxy does not
/// depend on the Twitch API classes.
typedef BackupUsherUrlBuilder = Future<String> Function(
  String login,
  String platform,
  String playerType,
);

/// A (platform, playerType) pair used to request an ad-free playlist.
class BackupCandidate {
  const BackupCandidate(this.platform, this.playerType);

  final String platform;
  final String playerType;

  String get key => '$platform/$playerType';
}

/// Tried in order; the one that last worked is tried first.
const List<BackupCandidate> defaultBackupCandidates = [
  BackupCandidate('web', 'embed'),
  BackupCandidate('web', 'popout'),
  BackupCandidate('android', 'autoplay'),
  BackupCandidate('web', 'picture-by-picture'),
  BackupCandidate('ios', 'site'),
  BackupCandidate('ps5', 'site'),
];

class _Fetched {
  const _Fetched(this.status, this.body);
  final int status;
  final String body;
}

class _BackupMaster {
  _BackupMaster(this.variants) : fetchedAt = DateTime.now();
  final List<HlsVariant> variants;
  final DateTime fetchedAt;
}

class _Session {
  _Session({
    required this.login,
    required this.usherUrl,
    required this.headers,
    required this.backupBuilder,
  });

  final String login;
  final String usherUrl;
  final Map<String, String> headers;
  final BackupUsherUrlBuilder backupBuilder;
  List<HlsVariant> variants = const [];
  final Map<String, _BackupMaster> backups = {};
  String? workingKey;
}

/// Local HTTP proxy that sits between the native player and Twitch.
///
/// The player is given `http://127.0.0.1:<port>/m/<id>.m3u8`. The proxy
/// serves the real master playlist with variant URLs pointing back at itself,
/// and on every media-playlist refresh it checks for ads. If the playlist has
/// ads, it fetches the same quality from a backup player type and returns that
/// instead.
class AdBlockProxy {
  AdBlockProxy._();

  static final AdBlockProxy instance = AdBlockProxy._();

  static const Duration _timeout = Duration(seconds: 10);
  static const Duration _backupTtl = Duration(seconds: 90);
  static const int _maxSessions = 8;

  final HttpClient _client = HttpClient()..connectionTimeout = _timeout;
  final Map<String, _Session> _sessions = {};
  HttpServer? _server;
  int _nextId = 0;

  /// Candidates to try for ad-free playlists.
  List<BackupCandidate> candidates = defaultBackupCandidates;

  /// If every backup fails, strip ad segments instead of showing the ad.
  bool stripOnFailure = true;

  Future<void> _ensureStarted() async {
    if (_server != null) return;
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    _server = server;
    server.listen(_handle, onError: (Object _) {});
  }

  /// Registers a channel and returns the local URL to hand to the player.
  Future<String> register({
    required String login,
    required String usherUrl,
    required Map<String, String> headers,
    required BackupUsherUrlBuilder backupUrlBuilder,
  }) async {
    await _ensureStarted();
    final id = (_nextId++).toString();
    _sessions[id] = _Session(
      login: login,
      usherUrl: usherUrl,
      headers: headers,
      backupBuilder: backupUrlBuilder,
    );
    while (_sessions.length > _maxSessions) {
      _sessions.remove(_sessions.keys.first);
    }
    return 'http://127.0.0.1:${_server!.port}/m/$id.m3u8';
  }

  Future<void> stop() async {
    final server = _server;
    _server = null;
    _sessions.clear();
    await server?.close(force: true);
  }

  Future<void> _handle(HttpRequest req) async {
    try {
      final segs = req.uri.pathSegments;
      if (segs.length == 2 && segs[0] == 'm') {
        await _serveMaster(req, segs[1].replaceAll('.m3u8', ''));
      } else if (segs.length == 2 && segs[0] == 'v') {
        await _serveMedia(req, segs[1].replaceAll('.m3u8', ''));
      } else {
        req.response.statusCode = HttpStatus.notFound;
        await req.response.close();
      }
    } catch (_) {
      try {
        req.response.statusCode = HttpStatus.badGateway;
        await req.response.close();
      } catch (_) {}
    }
  }

  Future<void> _serveMaster(HttpRequest req, String id) async {
    final session = _sessions[id];
    if (session == null) {
      req.response.statusCode = HttpStatus.notFound;
      await req.response.close();
      return;
    }
    final res = await _fetch(session.usherUrl, session.headers);
    if (res.status != HttpStatus.ok) {
      await _send(req, res.status, res.body);
      return;
    }
    session.variants = parseMasterVariants(res.body, session.usherUrl);
    final port = _server!.port;
    final rewritten = rewriteMasterVariants(
      res.body,
      (i) => 'http://127.0.0.1:$port/v/$id.m3u8?i=$i',
    );
    await _send(req, HttpStatus.ok, rewritten);
  }

  Future<void> _serveMedia(HttpRequest req, String id) async {
    final session = _sessions[id];
    final index = int.tryParse(req.uri.queryParameters['i'] ?? '');
    if (session == null ||
        index == null ||
        index < 0 ||
        index >= session.variants.length) {
      req.response.statusCode = HttpStatus.notFound;
      await req.response.close();
      return;
    }
    final target = session.variants[index];
    final res = await _fetch(target.uri, session.headers);
    if (res.status != HttpStatus.ok || !isAdPlaylist(res.body)) {
      await _send(req, res.status, res.body);
      return;
    }

    final backup = await _findBackup(session, target);
    if (backup != null) {
      await _send(req, HttpStatus.ok, backup);
    } else if (stripOnFailure) {
      await _send(req, HttpStatus.ok, stripAdSegments(res.body));
    } else {
      await _send(req, HttpStatus.ok, res.body);
    }
  }

  Future<String?> _findBackup(_Session s, HlsVariant target) async {
    final ordered = <BackupCandidate>[
      for (final c in candidates)
        if (c.key == s.workingKey) c,
      for (final c in candidates)
        if (c.key != s.workingKey) c,
    ];

    for (final c in ordered) {
      try {
        var backup = s.backups[c.key];
        if (backup == null ||
            DateTime.now().difference(backup.fetchedAt) > _backupTtl) {
          final url = await s.backupBuilder(s.login, c.platform, c.playerType);
          final master = await _fetch(url, s.headers);
          if (master.status != HttpStatus.ok) {
            s.backups.remove(c.key);
            continue;
          }
          backup = _BackupMaster(parseMasterVariants(master.body, url));
          s.backups[c.key] = backup;
        }
        final match = pickMatchingVariant(backup.variants, target);
        if (match == null) continue;
        final media = await _fetch(match.uri, s.headers);
        if (media.status != HttpStatus.ok) {
          s.backups.remove(c.key);
          continue;
        }
        if (isAdPlaylist(media.body)) continue;
        s.workingKey = c.key;
        return media.body;
      } catch (_) {
        s.backups.remove(c.key);
      }
    }
    s.workingKey = null;
    return null;
  }

  Future<_Fetched> _fetch(String url, Map<String, String> headers) async {
    final req = await _client.getUrl(Uri.parse(url)).timeout(_timeout);
    for (final entry in headers.entries) {
      req.headers.set(entry.key, entry.value);
    }
    final res = await req.close().timeout(_timeout);
    final body = await utf8.decodeStream(res).timeout(_timeout);
    return _Fetched(res.statusCode, body);
  }

  Future<void> _send(HttpRequest req, int status, String body) async {
    final response = req.response;
    response.statusCode = status;
    response.headers.contentType = ContentType(
      'application',
      'vnd.apple.mpegurl',
      charset: 'utf-8',
    );
    response.headers.set('Cache-Control', 'no-cache');
    response.write(body);
    await response.close();
  }
}
