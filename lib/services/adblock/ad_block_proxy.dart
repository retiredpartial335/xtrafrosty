import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:xtrafrosty/services/adblock/ad_playlist.dart';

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

/// Quality-preserving candidates are attempted first (the Swap+ phase).
/// They are accepted only when Twitch offers the same resolution as the
/// currently selected stream.
const List<BackupCandidate> swapPlusCandidates = [
  BackupCandidate('web', 'popout'),
  BackupCandidate('web', 'embed'),
  BackupCandidate('web', 'picture-by-picture'),
  BackupCandidate('ios', 'site'),
  BackupCandidate('ps5', 'site'),
];

/// Classic VAFT-style candidates. This phase can choose a nearby lower
/// quality when no same-resolution backup is available.
const List<BackupCandidate> defaultBackupCandidates = [
  BackupCandidate('web', 'popout'),
  BackupCandidate('web', 'embed'),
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
    required this.vodMaster,
  });

  final String login;
  final String usherUrl;
  final Map<String, String> headers;
  final BackupUsherUrlBuilder backupBuilder;
  final String? vodMaster;
  List<HlsVariant> variants = const [];
  List<HlsVariant> fallbackVariants = const [];
  final Map<String, _BackupMaster> backups = {};
  String? workingKey;
  Future<String?>? backupFuture;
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

  /// Candidates to try for classic VAFT-style backup playlists.
  List<BackupCandidate> candidates = defaultBackupCandidates;

  /// Runtime preferences, configured from the persisted video settings.
  bool enabled = true;
  bool swapPlusEnabled = true;
  bool classicSwapEnabled = true;
  bool preserveQuality = true;
  bool stripOnFailure = true;
  bool vodMode = false;

  void configure({
    required bool enabled,
    required bool swapPlusEnabled,
    required bool classicSwapEnabled,
    required bool preserveQuality,
    required bool stripOnFailure,
    required bool vodMode,
  }) {
    this.enabled = enabled;
    this.swapPlusEnabled = swapPlusEnabled;
    this.classicSwapEnabled = classicSwapEnabled;
    this.preserveQuality = preserveQuality;
    this.stripOnFailure = stripOnFailure;
    this.vodMode = vodMode;
  }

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
    String? vodMaster,
  }) async {
    await _ensureStarted();
    final id = (_nextId++).toString();
    _sessions[id] = _Session(
      login: login,
      usherUrl: usherUrl,
      headers: headers,
      backupBuilder: backupUrlBuilder,
      vodMaster: vodMaster,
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
    final original = await _fetch(session.usherUrl, session.headers);
    if (original.status == HttpStatus.ok) {
      session.fallbackVariants = parseMasterVariants(
        original.body,
        session.usherUrl,
      );
    }
    final master = session.vodMaster ??
        (original.status == HttpStatus.ok ? original.body : null);
    if (master == null) {
      await _send(req, original.status, original.body);
      return;
    }

    session.variants = parseMasterVariants(master, session.usherUrl);
    final port = _server!.port;
    final rewritten = rewriteMasterVariants(
      master,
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
    if (session.vodMaster != null) {
      if (res.status == HttpStatus.ok && !isAdPlaylist(res.body)) {
        await _send(req, HttpStatus.ok, res.body);
        return;
      }

      final fallbackTarget = pickMatchingVariant(
        session.fallbackVariants,
        target,
      );
      if (fallbackTarget != null) {
        final fallback = await _fetch(fallbackTarget.uri, session.headers);
        if (fallback.status == HttpStatus.ok &&
            !isAdPlaylist(fallback.body)) {
          await _send(req, HttpStatus.ok, fallback.body);
          return;
        }
        if (fallback.status == HttpStatus.ok) {
          final backup = await _findBackup(session, fallbackTarget);
          if (backup != null) {
            await _send(req, HttpStatus.ok, backup);
            return;
          }
          await _send(
            req,
            HttpStatus.ok,
            stripOnFailure ? stripAdSegments(fallback.body) : fallback.body,
          );
          return;
        }
      }

      final backup = await _findBackup(session, fallbackTarget ?? target);
      if (backup != null) {
        await _send(req, HttpStatus.ok, backup);
      } else if (res.status == HttpStatus.ok &&
          stripOnFailure &&
          isAdPlaylist(res.body)) {
        await _send(req, HttpStatus.ok, stripAdSegments(res.body));
      } else {
        await _send(req, res.status, res.body);
      }
      return;
    }

    if (res.status != HttpStatus.ok || !enabled || !isAdPlaylist(res.body)) {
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
    // Player playlist refreshes can overlap. Share one recovery attempt per
    // session instead of issuing a burst of duplicate token/playlist requests.
    final pending = s.backupFuture;
    if (pending != null) return pending;

    final future = _findBackupInternal(s, target);
    s.backupFuture = future;
    try {
      return await future;
    } finally {
      if (identical(s.backupFuture, future)) s.backupFuture = null;
    }
  }

  Future<String?> _findBackupInternal(_Session s, HlsVariant target) async {
    final tried = <String>{};

    // Swap+ phase: prefer alternate player types while retaining quality.
    // If strict quality is disabled, allow the closest available variant.
    if (swapPlusEnabled) {
      final qualityCandidates = _orderedCandidates(s, swapPlusCandidates);
      final sameQuality = await _tryCandidates(
        s,
        target,
        qualityCandidates,
        tried: tried,
        requireSameResolution: true,
      );
      if (sameQuality != null) return sameQuality;
    }

    // Classic Swap/VAFT is the fallback when the quality-preserving phase fails.
    if (classicSwapEnabled) {
      final fallbackCandidates = _orderedCandidates(s, candidates);
      final fallback = await _tryCandidates(
        s,
        target,
        fallbackCandidates,
        tried: tried,
        requireSameResolution: preserveQuality,
      );
      if (fallback != null) return fallback;
    }

    s.workingKey = null;
    return null;
  }

  List<BackupCandidate> _orderedCandidates(
    _Session session,
    List<BackupCandidate> source,
  ) => [
    for (final candidate in source)
      if (candidate.key == session.workingKey) candidate,
    for (final candidate in source)
      if (candidate.key != session.workingKey) candidate,
  ];

  Future<String?> _tryCandidates(
    _Session session,
    HlsVariant target,
    List<BackupCandidate> candidates, {
    required Set<String> tried,
    required bool requireSameResolution,
  }) async {
    for (final candidate in candidates) {
      final attemptKey =
          '${candidate.key}/${requireSameResolution ? 'same' : 'fallback'}';
      if (!tried.add(attemptKey)) continue;
      try {
        var backup = session.backups[candidate.key];
        if (backup == null ||
            DateTime.now().difference(backup.fetchedAt) > _backupTtl) {
          final url = await session.backupBuilder(
            session.login,
            candidate.platform,
            candidate.playerType,
          );
          final master = await _fetch(url, session.headers);
          if (master.status != HttpStatus.ok) {
            session.backups.remove(candidate.key);
            continue;
          }
          final variants = parseMasterVariants(master.body, url);
          if (variants.isEmpty) {
            session.backups.remove(candidate.key);
            continue;
          }
          backup = _BackupMaster(variants);
          session.backups[candidate.key] = backup;
        }

        final match = requireSameResolution
            ? pickSameResolutionVariant(backup.variants, target)
            : pickMatchingVariant(backup.variants, target);
        if (match == null) continue;

        final media = await _fetch(match.uri, session.headers);
        if (media.status != HttpStatus.ok) {
          session.backups.remove(candidate.key);
          continue;
        }
        if (isAdPlaylist(media.body)) continue;

        session.workingKey = candidate.key;
        return media.body;
      } catch (_) {
        // One failed player type must not prevent trying the remaining types.
        session.backups.remove(candidate.key);
      }
    }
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
