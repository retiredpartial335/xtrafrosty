import 'package:flutter_test/flutter_test.dart';
import 'package:xtrafrosty/services/adblock/ad_block_proxy.dart';

void main() {
  test('runtime settings can independently control each fallback stage', () {
    final proxy = AdBlockProxy.instance;
    proxy.configure(
      enabled: false,
      swapPlusEnabled: false,
      classicSwapEnabled: true,
      preserveQuality: false,
      stripOnFailure: false,
      vodMode: true,
    );

    expect(proxy.enabled, isFalse);
    expect(proxy.swapPlusEnabled, isFalse);
    expect(proxy.classicSwapEnabled, isTrue);
    expect(proxy.preserveQuality, isFalse);
    expect(proxy.stripOnFailure, isFalse);
    expect(proxy.vodMode, isTrue);

    // Restore singleton defaults for other tests or subsequent playback.
    proxy.configure(
      enabled: true,
      swapPlusEnabled: true,
      classicSwapEnabled: true,
      preserveQuality: true,
      stripOnFailure: true,
      vodMode: false,
    );
  });

  test('quality-preserving phase avoids autoplay quality caps', () {
    expect(
      swapPlusCandidates.any((candidate) => candidate.playerType == 'autoplay'),
      isFalse,
    );
  });

  test('classic swap phase retains autoplay as a compatibility fallback', () {
    expect(
      defaultBackupCandidates.any((candidate) => candidate.playerType == 'autoplay'),
      isTrue,
    );
  });
}
