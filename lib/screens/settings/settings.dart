import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:xtrafrosty/screens/settings/account/widgets/profile_card.dart';
import 'package:xtrafrosty/screens/settings/chat_settings.dart';
import 'package:xtrafrosty/screens/settings/general_settings.dart';
import 'package:xtrafrosty/screens/settings/other_settings.dart';
import 'package:xtrafrosty/screens/settings/stores/auth_store.dart';
import 'package:xtrafrosty/screens/settings/stores/settings_store.dart';
import 'package:xtrafrosty/screens/settings/video_settings.dart';
import 'package:xtrafrosty/screens/settings/widgets/settings_tile_route.dart';
import 'package:xtrafrosty/widgets/blurred_container.dart';
import 'package:xtrafrosty/widgets/frosty_scrollbar.dart';
import 'package:xtrafrosty/widgets/section_header.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:simple_icons/simple_icons.dart';
import 'package:url_launcher/url_launcher.dart';

class Settings extends StatelessWidget {
  static const routeName = 'Settings';

  final SettingsStore settingsStore;

  const Settings({super.key, required this.settingsStore});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      extendBody: true,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        centerTitle: false,
        elevation: 0,
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        systemOverlayStyle: SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: theme.brightness == Brightness.dark
              ? Brightness.light
              : Brightness.dark,
        ),
        leading: IconButton(
          tooltip: 'Back',
          icon: Icon(Icons.adaptive.arrow_back_rounded),
          onPressed: Navigator.of(context).pop,
        ),
        title: const Text('Settings'),
      ),
      body: Stack(
        children: [
          // Main scrollable content
          SafeArea(
            top: false,
            bottom: false,
            child: FrostyScrollbar(
              padding: EdgeInsets.only(
                top: MediaQuery.of(context).padding.top + kToolbarHeight,
              ),
              child: CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: EdgeInsets.only(
                    top: MediaQuery.of(context).padding.top +
                        kToolbarHeight +
                        8,
                  ),
                  sliver: SliverList.list(
                    children: [
                      const SectionHeader('Account', isFirst: true),
                      ProfileCard(authStore: context.read<AuthStore>()),
                      const SectionHeader('Customize'),
                      SettingsTileRoute(
                        leading: const Icon(Icons.settings_outlined),
                        title: 'General',
                        child: GeneralSettings(settingsStore: settingsStore),
                      ),
                      SettingsTileRoute(
                        leading: const Icon(Icons.tv_rounded),
                        title: 'Video',
                        child: VideoSettings(settingsStore: settingsStore),
                      ),
                      SettingsTileRoute(
                        leading: const Icon(Icons.chat_outlined),
                        title: 'Chat',
                        child: ChatSettings(settingsStore: settingsStore),
                      ),
                      const SectionHeader('Other'),
                      OtherSettings(settingsStore: settingsStore),
                    ],
                  ),
                ),
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: FutureBuilder<PackageInfo>(
                      future: PackageInfo.fromPlatform(),
                      builder: (context, snapshot) {
                        final version = snapshot.data?.version ?? '';
                        final buildNumber = snapshot.data?.buildNumber ?? '';
                        final mutedColor = theme.colorScheme.onSurfaceVariant
                            .withValues(alpha: 0.5);
                        WidgetSpan footerLink(String label, String url) =>
                            WidgetSpan(
                              alignment: PlaceholderAlignment.baseline,
                              baseline: TextBaseline.alphabetic,
                              child: GestureDetector(
                                onTap: () => launchUrl(
                                  Uri.parse(url),
                                  mode: settingsStore.launchUrlExternal
                                      ? LaunchMode.externalApplication
                                      : LaunchMode.inAppBrowserView,
                                ),
                                child: Text(
                                  label,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: mutedColor,
                                    decoration: TextDecoration.underline,
                                    decorationColor: mutedColor,
                                  ),
                                ),
                              ),
                            );
                        return Padding(
                          padding: EdgeInsets.only(
                            top: 16,
                            bottom: MediaQuery.of(context).padding.bottom,
                            left: 8,
                            right: 8,
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Expanded(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text.rich(
                                      TextSpan(
                                        style: theme.textTheme.bodySmall
                                            ?.copyWith(color: mutedColor),
                                        children: [
                                          footerLink(
                                            'Frosty',
                                            'https://github.com/tommyxchow/frosty',
                                          ),
                                          const TextSpan(text: ' by '),
                                          footerLink(
                                            'Tommy Chow',
                                            'https://tommychow.com',
                                          ),
                                          const TextSpan(text: ', Forked by '),
                                          footerLink(
                                            'retiredpartial335',
                                            'https://github.com/retiredpartial335/',
                                          ),
                                          const TextSpan(
                                            text: '\nAdblock pulled from ',
                                          ),
                                          footerLink(
                                            'XtraPlus',
                                            'https://github.com/razeNFR/XtraPlus',
                                          ),
                                          const TextSpan(text: ' by '),
                                          footerLink(
                                            'razeNFR',
                                            'https://github.com/razeNFR/XtraPlus',
                                          ),
                                        ],
                                      ),
                                      textAlign: TextAlign.center,
                                    ),
                                    const SizedBox(height: 4),
                                    if (snapshot.hasData)
                                      GestureDetector(
                                        onTap: () => launchUrl(
                                          Uri.parse(
                                            'https://github.com/retiredpartial335/xtrafrosty/releases/latest',
                                          ),
                                          mode: settingsStore.launchUrlExternal
                                              ? LaunchMode.externalApplication
                                              : LaunchMode.inAppBrowserView,
                                        ),
                                        child: Text(
                                          'v$version ($buildNumber)',
                                          style: theme.textTheme.bodySmall
                                              ?.copyWith(color: mutedColor),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              IconButton(
                                tooltip: 'View xtrafrosty on GitHub',
                                onPressed: () => launchUrl(
                                  Uri.parse(
                                    'https://github.com/retiredpartial335/xtrafrosty',
                                  ),
                                  mode: settingsStore.launchUrlExternal
                                      ? LaunchMode.externalApplication
                                      : LaunchMode.inAppBrowserView,
                                ),
                                icon: const Icon(SimpleIcons.github),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
          ),
          // Blurred app bar overlay
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: BlurredContainer(
              gradientDirection: GradientDirection.up,
              padding: EdgeInsets.only(
                top: MediaQuery.of(context).padding.top,
                left: MediaQuery.of(context).padding.left,
                right: MediaQuery.of(context).padding.right,
              ),
              child: const SizedBox(height: kToolbarHeight),
            ),
          ),
        ],
      ),
    );
  }
}
