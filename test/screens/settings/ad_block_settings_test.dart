import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xtrafrosty/screens/settings/ad_block_settings.dart';
import 'package:xtrafrosty/screens/settings/stores/settings_store.dart';

void main() {
  testWidgets('mode chips show their active state', (tester) async {
    final settings = SettingsStore.fromJson({
      'adBlockEnabled': true,
      'adBlockSwapPlus': true,
      'adBlockClassicSwap': false,
      'adBlockVodMode': false,
    });

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: AdBlockSettings(settingsStore: settings),
          ),
        ),
      ),
    );

    expect(find.text('Swap+ · ON'), findsOneWidget);
    expect(find.text('Classic Swap · OFF'), findsOneWidget);
    expect(find.text('Live VOD · OFF'), findsOneWidget);
    expect(find.text('Enable ad blocking'), findsOneWidget);
    expect(find.text('Swap+ quality matching'), findsOneWidget);
    expect(find.text('Classic Swap fallback'), findsOneWidget);
    expect(find.text('Strict quality matching'), findsOneWidget);
    expect(find.text('Clean ad segments on failure'), findsOneWidget);
    expect(find.text('Live VOD mode'), findsOneWidget);
  });
}
