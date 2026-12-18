import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:xtrafrosty/apis/twitch_api.dart';
import 'package:xtrafrosty/screens/settings/settings.dart';
import 'package:xtrafrosty/screens/settings/stores/auth_store.dart';
import 'package:xtrafrosty/screens/settings/stores/settings_store.dart';

void main() {
  testWidgets('shows fork attribution and source link in the footer', (
    tester,
  ) async {
    const urlLauncherChannel = MethodChannel('plugins.flutter.io/url_launcher');
    final launchedUrls = <String>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(urlLauncherChannel, (call) async {
          final arguments = call.arguments as Map<dynamic, dynamic>;
          launchedUrls.add(arguments['url'] as String);
          return true;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding
          .instance
          .defaultBinaryMessenger
          .setMockMethodCallHandler(urlLauncherChannel, null),
    );

    final authStore = AuthStore(twitchApi: TwitchApi(Dio()));

    await tester.pumpWidget(
      Provider<AuthStore>.value(
        value: authStore,
        child: MaterialApp(
          home: Settings(settingsStore: SettingsStore()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -1200));
    await tester.pumpAndSettle();

    expect(find.byTooltip('Support xtrafrosty'), findsNothing);
    expect(find.text('Frosty'), findsOneWidget);
    expect(find.text('Tommy Chow'), findsOneWidget);
    expect(find.text('retiredpartial335'), findsOneWidget);
    expect(find.text('XtraPlus'), findsOneWidget);
    expect(find.text('razeNFR'), findsOneWidget);

    await tester.tap(find.text('Frosty'));
    await tester.tap(find.text('Tommy Chow'));
    await tester.tap(find.text('retiredpartial335'));
    await tester.tap(find.text('XtraPlus'));
    await tester.tap(find.text('razeNFR'));
    expect(launchedUrls, [
      'https://github.com/tommyxchow/frosty',
      'https://tommychow.com',
      'https://github.com/retiredpartial335/',
      'https://github.com/razeNFR/XtraPlus',
      'https://github.com/razeNFR/XtraPlus',
    ]);

    final sourceLink = find.byTooltip('View xtrafrosty on GitHub');
    expect(
      find.descendant(
        of: find.byType(SliverFillRemaining),
        matching: sourceLink,
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(of: find.byType(AppBar), matching: sourceLink),
      findsNothing,
    );
  });
}
