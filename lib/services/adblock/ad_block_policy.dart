import 'dart:async';

const androidMobileClientId = 'kd1unb4b3q4t58fwlpcbzcbnm76a8fp';
const androidTvClientId = 'ue6666qo983tsx6so1t0vnawi233wa';

class BackupCandidate {
  const BackupCandidate(
    this.platform,
    this.playerType, {
    this.clientIdOverride,
    this.useAuthToken = false,
    this.proxyHost,
    this.proxyUrl,
  });

  final String platform;
  final String playerType;
  final String? clientIdOverride;
  final bool useAuthToken;
  final String? proxyHost;
  final String? proxyUrl;

  bool get isProxy => proxyUrl != null;

  String get profileKey => isProxy
      ? 'proxy/${proxyHost ?? Uri.parse(proxyUrl!).host}'
      : '$platform/$playerType/${clientIdOverride ?? 'default'}';

  String get key =>
      isProxy ? profileKey : '$profileKey/${useAuthToken ? 'auth' : 'anonymous'}';

  BackupCandidate withAuthToken(bool useAuthToken) => BackupCandidate(
    platform,
    playerType,
    clientIdOverride: clientIdOverride,
    useAuthToken: useAuthToken,
    proxyHost: proxyHost,
    proxyUrl: proxyUrl,
  );

  @override
  bool operator ==(Object other) =>
      other is BackupCandidate && other.key == key;

  @override
  int get hashCode => key.hashCode;
}

const _classicDirectCandidates = <BackupCandidate>[
  BackupCandidate('ps4', 'site'),
  BackupCandidate(
    'android',
    'site',
    clientIdOverride: androidMobileClientId,
  ),
  BackupCandidate(
    'android',
    'mobile_feed',
    clientIdOverride: androidMobileClientId,
  ),
  BackupCandidate('web', 'frontpage'),
  BackupCandidate('web', 'site'),
  BackupCandidate('ios', 'site'),
  BackupCandidate('ps5', 'site'),
  BackupCandidate(
    'android',
    'autoplay',
    clientIdOverride: androidMobileClientId,
  ),
  BackupCandidate(
    'android',
    'autoplay',
    clientIdOverride: androidTvClientId,
  ),
  BackupCandidate(
    'android',
    'picture-by-picture',
    clientIdOverride: androidMobileClientId,
  ),
  BackupCandidate('web', 'channel_home_live'),
  BackupCandidate('web', 'dashboard'),
  BackupCandidate('web', 'mobile_web'),
  BackupCandidate('web', 'picture-by-picture'),
  BackupCandidate('web', 'embed'),
  BackupCandidate('web', 'popout'),
  BackupCandidate('web', 'thunderdome'),
];

const _authenticatedProfiles = <String>{
  'ps4/site/default',
  'android/site/$androidMobileClientId',
  'android/mobile_feed/$androidMobileClientId',
  'web/frontpage/default',
  'web/site/default',
  'ios/site/default',
  'ps5/site/default',
  'android/autoplay/$androidMobileClientId',
};

const _publicProxyTemplates = <String>[
  'https://eu.luminous.dev/live/{channel}',
  'https://twitch-al.nadeko.net/live/{channel}',
  'https://lb-eu.cdn-perfprod.com/live/{channel}',
  'https://eu2.luminous.dev/live/{channel}',
  'https://lb-eu2.cdn-perfprod.com/live/{channel}',
  'https://eu3.luminous.dev/live/{channel}',
  'https://lb-eu3.cdn-perfprod.com/live/{channel}',
  'https://lb-eu4.cdn-perfprod.com/live/{channel}',
  'https://lb-eu5.cdn-perfprod.com/live/{channel}',
  'https://lb-na.cdn-perfprod.com/live/{channel}',
  'https://as.luminous.dev/live/{channel}',
  'https://lb-sa.cdn-perfprod.com/live/{channel}',
  'https://lb-as.cdn-perfprod.com/live/{channel}',
];

const _earlyProxyBatchSize = 4;

List<BackupCandidate> buildClassicSwapCandidates({
  required bool hasAuthToken,
  required bool includePublicProxies,
  required String channelLogin,
}) {
  final direct = <BackupCandidate>[];
  for (final candidate in _classicDirectCandidates) {
    if (hasAuthToken && _authenticatedProfiles.contains(candidate.profileKey)) {
      direct.add(candidate.withAuthToken(true));
    }
    direct.add(candidate);
  }

  if (!includePublicProxies) return direct;
  final login = channelLogin.trim().toLowerCase();
  if (login.isEmpty) {
    throw ArgumentError.value(
      channelLogin,
      'channelLogin',
      'A channel login is required for public proxy fallback.',
    );
  }

  final proxies = _publicProxyTemplates.map((template) {
    final expanded = template.replaceFirst('{channel}', Uri.encodeComponent(login));
    final uri = Uri.parse(expanded);
    final query = <String, String>{
      ...uri.queryParameters,
      'allow_source': 'true',
      'allow_audio_only': 'true',
      'fast_bread': 'true',
      'include_unavailable': 'true',
      'supported_codecs': 'av1,h265,h264',
    };
    final proxyUrl = uri.replace(queryParameters: query).toString();
    return BackupCandidate(
      'xtra_custom_proxy',
      proxyUrl,
      proxyHost: uri.host,
      proxyUrl: proxyUrl,
    );
  }).toList();

  const directHeadCount = 5;
  final insertionIndex = direct.length < directHeadCount
      ? direct.length
      : directHeadCount;
  return [
    ...direct.take(insertionIndex),
    ...proxies.take(_earlyProxyBatchSize),
    ...direct.skip(insertionIndex),
    ...proxies.skip(_earlyProxyBatchSize),
  ];
}

List<BackupCandidate> prioritizeBackupCandidates(
  List<BackupCandidate> candidates, {
  String? winnerKey,
  bool winnerIsProxy = false,
}) {
  if (winnerKey == null || candidates.length < 2) return candidates;
  final winnerIndex = candidates.indexWhere(
    (candidate) => candidate.key == winnerKey,
  );
  if (winnerIndex < 0) return candidates;

  final winner = candidates[winnerIndex];
  final remaining = [
    for (var index = 0; index < candidates.length; index++)
      if (index != winnerIndex) candidates[index],
  ];

  if (!winnerIsProxy) return [winner, ...remaining];
  final firstDirectIndex = remaining.indexWhere(
    (candidate) => !candidate.isProxy,
  );
  if (firstDirectIndex < 0) return [winner, ...remaining];
  final firstDirect = remaining.removeAt(firstDirectIndex);
  return [firstDirect, winner, ...remaining];
}

class BackupWinner {
  const BackupWinner({
    required this.key,
    required this.isProxy,
    required this.recordedAt,
  });

  final String key;
  final bool isProxy;
  final DateTime recordedAt;
}

class BackupWinnerMemory {
  BackupWinnerMemory._();

  static const ttl = Duration(minutes: 15);
  static BackupWinner? _winner;

  static void remember(BackupCandidate candidate, {DateTime? now}) {
    _winner = BackupWinner(
      key: candidate.key,
      isProxy: candidate.isProxy,
      recordedAt: now ?? DateTime.now(),
    );
  }

  static BackupWinner? current({DateTime? now}) {
    final winner = _winner;
    if (winner == null) return null;
    if ((now ?? DateTime.now()).difference(winner.recordedAt) > ttl) {
      _winner = null;
      return null;
    }
    return winner;
  }

  static void clearForTest() => _winner = null;
}

class BackupProbeResult<T> {
  const BackupProbeResult(this.candidate, this.value);

  final BackupCandidate candidate;
  final T value;
}

Future<BackupProbeResult<T>?> probeBackupCandidates<T>(
  List<BackupCandidate> candidates,
  Future<T?> Function(BackupCandidate candidate) probe, {
  Duration pairPriorityGrace = const Duration(milliseconds: 250),
  void Function(BackupCandidate candidate)? onCancel,
}) async {
  if (candidates.isEmpty) return null;

  final first = candidates.first;
  final firstValue = await probe(first);
  if (firstValue != null) return BackupProbeResult(first, firstValue);

  var index = 1;
  while (index < candidates.length) {
    final higherPriority = candidates[index];
    final lowerPriorityIndex = index + 1;
    if (lowerPriorityIndex >= candidates.length) {
      final value = await probe(higherPriority);
      if (value != null) {
        return BackupProbeResult(higherPriority, value);
      }
      break;
    }

    final lowerPriority = candidates[lowerPriorityIndex];
    final higherFuture = probe(higherPriority);
    final lowerFuture = probe(lowerPriority);
    final completedFirst = await Future.any([
      higherFuture.then((value) => (higherPriority, value)),
      lowerFuture.then((value) => (lowerPriority, value)),
    ]);

    if (completedFirst.$1 == higherPriority) {
      if (completedFirst.$2 != null) {
        onCancel?.call(lowerPriority);
        return BackupProbeResult(higherPriority, completedFirst.$2!);
      }
      final lowerValue = await lowerFuture;
      if (lowerValue != null) {
        return BackupProbeResult(lowerPriority, lowerValue);
      }
    } else {
      final lowerValue = completedFirst.$2;
      if (lowerValue != null) {
        final higherValue = await higherFuture.timeout(
          pairPriorityGrace,
          onTimeout: () => null,
        );
        if (higherValue != null) {
          onCancel?.call(lowerPriority);
          return BackupProbeResult(higherPriority, higherValue);
        }
        onCancel?.call(higherPriority);
        return BackupProbeResult(lowerPriority, lowerValue);
      }
      final higherValue = await higherFuture;
      if (higherValue != null) {
        return BackupProbeResult(higherPriority, higherValue);
      }
    }

    index += 2;
  }

  return null;
}
