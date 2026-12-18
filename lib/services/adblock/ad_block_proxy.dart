import 'dart:async';
import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:xtrafrosty/services/adblock/ad_block_policy.dart';
import 'package:xtrafrosty/services/adblock/ad_playlist.dart';

/// Builds a fully-formed Usher URL (with a fresh token) for the given
/// platform / player type. Supplied by the video store so the proxy does not
/// depend on the Twitch API classes.
typedef BackupUsherUrlBuilder = Future<String> Function(
  String login,
  String platform,
  String playerType,
);

typedef BackupCandidateUrlBuilder = Future<String> Function(
  String login,
  BackupCandidate candidate,
  CancelToken cancelToken,
);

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
    required this.vodMasterBuilder,
    required this.hasAuthToken,
  });

  final String login;
  final String usherUrl;
  final Map<String, String> headers;
  final BackupCandidateUrlBuilder backupBuilder;
  final Future<String?> Function()? vodMasterBuilder;
  final bool hasAuthToken;
  String? vodMaster;
  bool masterUsesVod = false;
  List<HlsVariant> variants = const [];
  List<HlsVariant> fallbackVariants = const [];
  List<HlsVariant> vodVariants = const [];
  final Map<String, _BackupMaster> backups = {};
  final Map<String, CancelToken> backupTokens = {};
  Future<String?>? backupFuture;
  Future<String?>? vodMasterFuture;
  Timer? vodRetryTimer;
  int vodUpgradeAttempts = 0;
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
  static const Duration _backupSearchTimeout = Duration(seconds: 4);
  static const Duration _backupTtl = Duration(seconds: 90);
  static const int _maxSessions = 8;

  final HttpClient _client = HttpClient()..connectionTimeout = _timeout;
  final Map<String, _Session> _sessions = {};
  HttpServer? _server;
  int _nextId = 0;

  /// Runtime preferences, configured from the persisted video settings.
  bool enabled = true;
  bool classicSwapEnabled = true;
  bool stripOnFailure = true;
  bool vodMode = false;
  bool publicProxiesEnabled = false;

  void configure({
    required bool enabled,
    required bool classicSwapEnabled,
    required bool stripOnFailure,
    required bool vodMode,
    bool publicProxiesEnabled = false,
  }) {
    this.enabled = enabled;
    this.classicSwapEnabled = classicSwapEnabled;
    this.stripOnFailure = stripOnFailure;
    this.vodMode = vodMode;
    this.publicProxiesEnabled = publicProxiesEnabled;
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
    BackupUsherUrlBuilder? backupUrlBuilder,
    BackupCandidateUrlBuilder? backupCandidateUrlBuilder,
    String? vodMaster,
    Future<String?> Function()? vodMasterBuilder,
    bool hasAuthToken = false,
  }) async {
    if (backupUrlBuilder == null && backupCandidateUrlBuilder == null) {
      throw ArgumentError(
        'A backup URL builder is required for ad-block proxy sessions.',
      );
    }
    await _ensureStarted();
    final id = (_nextId++).toString();
    final candidateBuilder =
        backupCandidateUrlBuilder ??
        (String login, BackupCandidate candidate, CancelToken _) =>
            backupUrlBuilder!(login, candidate.platform, candidate.playerType);
    _sessions[id] = _Session(
      login: login,
      usherUrl: usherUrl,
      headers: headers,
      backupBuilder: candidateBuilder,
      vodMaster: vodMaster,
      vodMasterBuilder: vodMasterBuilder,
      hasAuthToken: hasAuthToken,
    );
    if (vodMode && vodMaster == null && vodMasterBuilder != null) {
      _startVodMasterUpgrade(_sessions[id]!);
    }
    while (_sessions.length > _maxSessions) {
      final removed = _sessions.remove(_sessions.keys.first);
      removed?.vodRetryTimer?.cancel();
      for (final token in removed?.backupTokens.values.toList() ??
          const <CancelToken>[]) {
        token.cancel('The playback session was evicted.');
      }
    }
    return 'http://127.0.0.1:${_server!.port}/m/$id.m3u8';
  }

  Future<void> stop() async {
    final server = _server;
    _server = null;
    for (final session in _sessions.values) {
      session.vodRetryTimer?.cancel();
      for (final token in session.backupTokens.values.toList()) {
        token.cancel('The ad-block proxy was stopped.');
      }
    }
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
    session.masterUsesVod = session.vodMaster != null;
    if (session.masterUsesVod) {
      session.vodVariants = session.variants;
    }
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
    if (vodMode) {
      await _serveVodMedia(req, session, target);
      return;
    }

    final res = await _fetch(target.uri, session.headers);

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

  Future<void> _serveVodMedia(
    HttpRequest req,
    _Session session,
    HlsVariant target,
  ) async {
    final vodTarget = session.masterUsesVod
        ? target
        : pickMatchingVariant(session.vodVariants, target);
    if (vodTarget != null) {
      final vod = await _fetch(vodTarget.uri, session.headers);
      if (vod.status == HttpStatus.ok && !isAdPlaylist(vod.body)) {
        await _send(req, HttpStatus.ok, prepareLiveVodPlaylist(vod.body));
        return;
      }
    }

    final fallbackTarget = session.masterUsesVod
        ? pickMatchingVariant(session.fallbackVariants, target)
        : target;
    final fallback = await _fetch(
      (fallbackTarget ?? target).uri,
      session.headers,
    );
    if (fallback.status == HttpStatus.ok && !isAdPlaylist(fallback.body)) {
      await _send(req, HttpStatus.ok, fallback.body);
      return;
    }

    if (fallback.status == HttpStatus.ok && isAdPlaylist(fallback.body)) {
      final backup = await _findBackup(session, fallbackTarget ?? target);
      if (backup != null) {
        await _send(req, HttpStatus.ok, backup);
      } else {
        await _send(
          req,
          HttpStatus.ok,
          stripOnFailure ? stripAdSegments(fallback.body) : fallback.body,
        );
      }
      return;
    }

    await _send(req, fallback.status, fallback.body);
  }

  Future<String?> _findBackup(_Session s, HlsVariant target) async {
    // Player playlist refreshes can overlap. Share one recovery attempt per
    // session instead of issuing a burst of duplicate token/playlist requests.
    final pending = s.backupFuture;
    if (pending != null) return pending;

    final attempt = _findBackupInternal(s, target);
    final future = attempt.timeout(
      _backupSearchTimeout,
      onTimeout: () {
        for (final token in s.backupTokens.values.toList()) {
          token.cancel('Backup search exceeded its time budget.');
        }
        s.backupTokens.clear();
        return null;
      },
    );
    s.backupFuture = future;
    void clearPending() {
      if (identical(s.backupFuture, future)) s.backupFuture = null;
    }
    unawaited(
      future.then<void>(
        (_) => clearPending(),
        onError: (Object _, StackTrace __) => clearPending(),
      ),
    );
    return future;
  }

  Future<String?> _findBackupInternal(_Session s, HlsVariant target) async {
    if (!classicSwapEnabled) return null;
    final candidates = buildClassicSwapCandidates(
      hasAuthToken: s.hasAuthToken,
      includePublicProxies: publicProxiesEnabled,
      channelLogin: s.login,
    );
    final winner = BackupWinnerMemory.current();
    final ordered = prioritizeBackupCandidates(
      candidates,
      winnerKey: winner?.key,
      winnerIsProxy: winner?.isProxy ?? false,
    );
    final result = await probeBackupCandidates<String>(
      ordered,
      (candidate) => _tryCandidate(s, target, candidate),
      onCancel: (candidate) =>
          s.backupTokens.remove(candidate.key)?.cancel(
            'A higher-priority backup candidate was selected.',
          ),
    );
    if (result == null) {
      return null;
    }
    BackupWinnerMemory.remember(result.candidate);
    return result.value;
  }

  Future<String?> _tryCandidate(
    _Session session,
    HlsVariant target,
    BackupCandidate candidate,
  ) async {
    final cancelToken = CancelToken();
    session.backupTokens[candidate.key] = cancelToken;
    try {
      if (candidate.isProxy) {
        final response = await _fetch(
          candidate.proxyUrl!,
          session.headers,
          cancelToken: cancelToken,
        );
        if (response.status != HttpStatus.ok ||
            !response.body.trimLeft().startsWith('#EXTM3U') ||
            isAdPlaylist(response.body)) {
          return null;
        }
        final variants = parseMasterVariants(
          response.body,
          candidate.proxyUrl!,
        );
        if (variants.isEmpty) return response.body;
        final match = pickMatchingVariant(variants, target);
        if (match == null) return null;
        final media = await _fetch(
          match.uri,
          session.headers,
          cancelToken: cancelToken,
        );
        return media.status == HttpStatus.ok &&
                media.body.trimLeft().startsWith('#EXTM3U') &&
                !isAdPlaylist(media.body)
            ? media.body
            : null;
      }

      var backup = session.backups[candidate.key];
      if (backup == null ||
          DateTime.now().difference(backup.fetchedAt) > _backupTtl) {
        final url = await session.backupBuilder(
          session.login,
          candidate,
          cancelToken,
        );
        final master = await _fetch(
          url,
          session.headers,
          cancelToken: cancelToken,
        );
        if (master.status != HttpStatus.ok) {
          session.backups.remove(candidate.key);
          return null;
        }
        final variants = parseMasterVariants(master.body, url);
        if (variants.isEmpty) {
          session.backups.remove(candidate.key);
          return null;
        }
        backup = _BackupMaster(variants);
        session.backups[candidate.key] = backup;
      }

      final match = pickMatchingVariant(backup.variants, target);
      if (match == null) return null;
      final media = await _fetch(
        match.uri,
        session.headers,
        cancelToken: cancelToken,
      );
      if (media.status != HttpStatus.ok ||
          !media.body.trimLeft().startsWith('#EXTM3U') ||
          isAdPlaylist(media.body)) {
        session.backups.remove(candidate.key);
        return null;
      }
      return media.body;
    } on DioException catch (error, stackTrace) {
      if (!CancelToken.isCancel(error)) {
        developer.log(
          'Classic Swap candidate failed: ${candidate.key}',
          error: error,
          stackTrace: stackTrace,
        );
      }
      session.backups.remove(candidate.key);
      return null;
    } on SocketException catch (error, stackTrace) {
      developer.log(
        'Classic Swap candidate failed: ${candidate.key}',
        error: error,
        stackTrace: stackTrace,
      );
      session.backups.remove(candidate.key);
      return null;
    } on HttpException catch (error, stackTrace) {
      developer.log(
        'Classic Swap candidate failed: ${candidate.key}',
        error: error,
        stackTrace: stackTrace,
      );
      session.backups.remove(candidate.key);
      return null;
    } on TimeoutException catch (error, stackTrace) {
      developer.log(
        'Classic Swap candidate timed out: ${candidate.key}',
        error: error,
        stackTrace: stackTrace,
      );
      session.backups.remove(candidate.key);
      return null;
    } on Exception catch (error, stackTrace) {
      developer.log(
        'Classic Swap candidate failed: ${candidate.key}',
        error: error,
        stackTrace: stackTrace,
      );
      session.backups.remove(candidate.key);
      return null;
    } finally {
      if (identical(session.backupTokens[candidate.key], cancelToken)) {
        session.backupTokens.remove(candidate.key);
      }
    }
  }

  Future<_Fetched> _fetch(
    String url,
    Map<String, String> headers, {
    CancelToken? cancelToken,
  }) async {
    final req = await _client.getUrl(Uri.parse(url)).timeout(_timeout);
    if (cancelToken?.isCancelled == true) {
      await req.abort();
      return const _Fetched(HttpStatus.requestTimeout, '');
    }
    if (cancelToken != null) {
      unawaited(
        cancelToken.whenCancel.then<void>((_) async {
          await req.abort();
        }),
      );
    }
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

  void _startVodMasterUpgrade(_Session session) {
    final builder = session.vodMasterBuilder;
    if (builder == null ||
        !vodMode ||
        session.vodMasterFuture != null ||
        session.vodUpgradeAttempts >= 4) {
      return;
    }
    session.vodUpgradeAttempts++;
    final future = builder();
    session.vodMasterFuture = future;
    unawaited(
      future.then<void>(
        (master) {
          if (!_sessions.values.contains(session)) return;
          if (master == null) {
            _scheduleVodMasterUpgrade(session);
            return;
          }
          session.vodMaster = master;
          session.vodVariants = parseMasterVariants(master, session.usherUrl);
        },
        onError: (Object error, StackTrace stackTrace) {
          developer.log(
            'Live VOD upgrade lookup failed.',
            error: error,
            stackTrace: stackTrace,
          );
          _scheduleVodMasterUpgrade(session);
        },
      ),
    );
  }

  void _scheduleVodMasterUpgrade(_Session session) {
    if (!vodMode ||
        !_sessions.values.contains(session) ||
        session.vodUpgradeAttempts >= 4) {
      return;
    }
    session.vodRetryTimer?.cancel();
    session.vodRetryTimer = Timer(
      const Duration(seconds: 15),
      () {
        session.vodMasterFuture = null;
        _startVodMasterUpgrade(session);
      },
    );
  }
}
