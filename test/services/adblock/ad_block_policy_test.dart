import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:xtrafrosty/services/adblock/ad_block_policy.dart';

void main() {
  test('Classic Swap starts with source-quality player profiles', () {
    final candidates = buildClassicSwapCandidates(
      hasAuthToken: false,
      includePublicProxies: false,
      channelLogin: 'example',
    );

    expect(
      candidates.take(7).map((candidate) => candidate.profileKey),
      [
        'ps4/site/default',
        'android/site/$androidMobileClientId',
        'android/mobile_feed/$androidMobileClientId',
        'web/frontpage/default',
        'web/site/default',
        'ios/site/default',
        'ps5/site/default',
      ],
    );
    expect(candidates.any((candidate) => candidate.isProxy), isFalse);
  });

  test('authenticated profiles are followed by their anonymous variants', () {
    final candidates = buildClassicSwapCandidates(
      hasAuthToken: true,
      includePublicProxies: false,
      channelLogin: 'example',
    );
    final webSiteIndex = candidates.indexWhere(
      (candidate) => candidate.profileKey == 'web/site/default',
    );

    expect(candidates[webSiteIndex].useAuthToken, isTrue);
    expect(candidates[webSiteIndex + 1].useAuthToken, isFalse);
    expect(candidates[webSiteIndex + 1].profileKey, 'web/site/default');
  });

  test('public proxies are opt-in and inserted after the direct head', () {
    final disabled = buildClassicSwapCandidates(
      hasAuthToken: false,
      includePublicProxies: false,
      channelLogin: 'example',
    );
    final enabled = buildClassicSwapCandidates(
      hasAuthToken: false,
      includePublicProxies: true,
      channelLogin: 'example',
    );
    final firstProxyIndex = enabled.indexWhere((candidate) => candidate.isProxy);

    expect(disabled.any((candidate) => candidate.isProxy), isFalse);
    expect(firstProxyIndex, 5);
    expect(enabled.take(firstProxyIndex).every((candidate) => !candidate.isProxy), isTrue);
    final firstProxy = enabled[firstProxyIndex];
    final proxyUri = Uri.parse(firstProxy.proxyUrl!);
    expect(firstProxy.proxyHost, 'eu.luminous.dev');
    expect(proxyUri.path, '/live/example');
    expect(proxyUri.queryParameters['allow_source'], 'true');
    expect(proxyUri.queryParameters['supported_codecs'], 'av1,h265,h264');
    expect(
      enabled.where((candidate) => candidate.isProxy).any(
        (candidate) => candidate.proxyHost == 'lb-as.cdn-perfprod.com',
      ),
      isTrue,
    );
  });

  test('a direct winner is promoted without removing other candidates', () {
    final candidates = buildClassicSwapCandidates(
      hasAuthToken: false,
      includePublicProxies: false,
      channelLogin: 'example',
    );
    final reordered = prioritizeBackupCandidates(
      candidates,
      winnerKey: candidates.last.key,
      winnerIsProxy: false,
    );

    expect(reordered.first.key, candidates.last.key);
    expect(reordered.toSet(), candidates.toSet());
  });

  test('a remembered proxy winner stays behind the first direct profile', () {
    final candidates = buildClassicSwapCandidates(
      hasAuthToken: false,
      includePublicProxies: true,
      channelLogin: 'example',
    );
    final proxyWinner = candidates.firstWhere((candidate) => candidate.isProxy);
    final reordered = prioritizeBackupCandidates(
      candidates,
      winnerKey: proxyWinner.key,
      winnerIsProxy: true,
    );

    expect(reordered.first.isProxy, isFalse);
    expect(reordered[1].key, proxyWinner.key);
    expect(reordered.toSet(), candidates.toSet());
  });

  test('remembers a successful candidate for 15 minutes', () {
    const winner = BackupCandidate('web', 'frontpage');
    final selectedAt = DateTime.utc(2026, 12, 18);

    BackupWinnerMemory.clearForTest();
    BackupWinnerMemory.remember(winner, now: selectedAt);

    expect(
      BackupWinnerMemory.current(now: selectedAt.add(const Duration(minutes: 14)))?.key,
      winner.key,
    );
    expect(
      BackupWinnerMemory.current(now: selectedAt.add(const Duration(minutes: 16))),
      isNull,
    );
  });

  test('first clean candidate is probed alone', () async {
    const first = BackupCandidate('web', 'frontpage');
    const second = BackupCandidate('web', 'site');
    final calls = <String>[];

    final result = await probeBackupCandidates<String>(
      const [first, second],
      (candidate) async {
        calls.add(candidate.playerType);
        return 'clean';
      },
    );

    expect(result?.candidate, first);
    expect(calls, ['frontpage']);
  });

  test('pair probing gives the higher-priority candidate a short grace', () async {
    const first = BackupCandidate('web', 'frontpage');
    const higherPriority = BackupCandidate('web', 'site');
    const lowerPriority = BackupCandidate('ios', 'site');
    final cancelled = <String>[];

    final result = await probeBackupCandidates<String>(
      const [first, higherPriority, lowerPriority],
      (candidate) async {
        if (candidate == first) return null;
        if (candidate == higherPriority) {
          await Future<void>.delayed(const Duration(milliseconds: 25));
        }
        return candidate.playerType;
      },
      pairPriorityGrace: const Duration(milliseconds: 100),
      onCancel: (candidate) => cancelled.add(candidate.key),
    );

    expect(result?.candidate, higherPriority);
    expect(cancelled, contains(lowerPriority.key));
  });

  test('a clean second candidate wins when the first exceeds the grace', () async {
    const first = BackupCandidate('web', 'frontpage');
    const slow = BackupCandidate('web', 'site');
    const fast = BackupCandidate('ios', 'site');
    final cancelled = <String>[];

    final result = await probeBackupCandidates<String>(
      const [first, slow, fast],
      (candidate) {
        if (candidate == first) return Future<String?>.value(null);
        if (candidate == slow) {
          return Completer<String?>().future;
        }
        return Future<String?>.value('clean');
      },
      pairPriorityGrace: const Duration(milliseconds: 10),
      onCancel: (candidate) => cancelled.add(candidate.key),
    );

    expect(result?.candidate, fast);
    expect(cancelled, contains(slow.key));
  });
}
