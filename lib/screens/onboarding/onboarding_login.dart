import 'package:flutter/material.dart';
import 'package:xtrafrosty/screens/onboarding/onboarding_scaffold.dart';
import 'package:xtrafrosty/screens/onboarding/onboarding_setup.dart';
import 'package:xtrafrosty/screens/onboarding/twitch_device_login.dart';
import 'package:simple_icons/simple_icons.dart';

class OnboardingLogin extends StatelessWidget {
  const OnboardingLogin({super.key});

  @override
  Widget build(BuildContext context) {
    return OnboardingScaffold(
      header: 'Log in',
      subtitle:
          'xtrafrosty needs permission to chat, view followed streams, and more.',
      disclaimer:
          'xtrafrosty only asks for the necessary permissions through the official Twitch API. You\'ll be able to review them before authorizing.',
      buttonText: 'Connect with Twitch',
      buttonIcon: const Icon(SimpleIcons.twitch),
      skipRoute: const OnboardingSetup(),
      route: TwitchDeviceLogin(routeAfter: const OnboardingSetup()),
    );
  }
}
