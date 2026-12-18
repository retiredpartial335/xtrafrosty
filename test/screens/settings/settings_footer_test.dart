import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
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
    expect(find.textContaining('Frosty by', findRichText: true), findsOneWidget);
    expect(find.text('Tommy Chow'), findsOneWidget);
    expect(
      find.textContaining('Forked by retiredpartial335', findRichText: true),
      findsOneWidget,
    );
    expect(
      find.textContaining(
        'Adblock pulled from XtraPlus by razeNFR',
        findRichText: true,
      ),
      findsOneWidget,
    );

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
