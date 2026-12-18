import 'package:flutter_test/flutter_test.dart';
import 'package:xtrafrosty/screens/settings/stores/settings_store.dart';

void main() {
  test('ad-block preferences default on and persist through settings JSON', () {
    final settings = SettingsStore.fromJson({
      'adBlockSwapPlus': true,
      'adBlockPreserveQuality': true,
    });

    expect(settings.adBlockEnabled, isTrue);
    expect(settings.adBlockVodMode, isFalse);
    expect(settings.adBlockSwapPlus, isFalse);
    expect(settings.adBlockClassicSwap, isTrue);
    expect(settings.adBlockPreserveQuality, isFalse);
    expect(settings.adBlockStripOnFailure, isTrue);
    expect(settings.adBlockPublicProxies, isFalse);

    settings.adBlockEnabled = false;
    settings.adBlockVodMode = true;
    settings.adBlockSwapPlus = false;
    settings.adBlockClassicSwap = true;
    settings.adBlockPreserveQuality = false;
    settings.adBlockStripOnFailure = false;
    settings.adBlockPublicProxies = true;

    final restored = SettingsStore.fromJson(settings.toJson());
    expect(restored.adBlockEnabled, isFalse);
    expect(restored.adBlockVodMode, isTrue);
    expect(restored.adBlockSwapPlus, isFalse);
    expect(restored.adBlockClassicSwap, isTrue);
    expect(restored.adBlockPreserveQuality, isFalse);
    expect(restored.adBlockStripOnFailure, isFalse);
    expect(restored.adBlockPublicProxies, isTrue);
  });
}
