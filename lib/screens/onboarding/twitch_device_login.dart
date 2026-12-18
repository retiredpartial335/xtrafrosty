import 'dart:async' show unawaited;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:xtrafrosty/apis/base_api_client.dart';
import 'package:xtrafrosty/apis/twitch_api.dart';
import 'package:xtrafrosty/screens/settings/stores/auth_store.dart';
import 'package:xtrafrosty/widgets/frosty_app_bar.dart';

class TwitchDeviceLogin extends StatefulWidget {
  const TwitchDeviceLogin({super.key, this.routeAfter});

  final Widget? routeAfter;

  @override
  State<TwitchDeviceLogin> createState() => _TwitchDeviceLoginState();
}

class _TwitchDeviceLoginState extends State<TwitchDeviceLogin> {
  TwitchDeviceCode? _deviceCode;
  String? _error;
  bool _isRequesting = false;
  var _pollGeneration = 0;

  Future<void> _startLogin() async {
    if (_isRequesting) return;
    final pollGeneration = ++_pollGeneration;
    setState(() {
      _isRequesting = true;
      _error = null;
    });

    try {
      final authStore = context.read<AuthStore>();
      final code = await authStore.twitchApi.createDeviceCode(
        scopes: authStore.deviceLoginScopeQuery,
        deviceClientId: authStore.deviceLoginClientId,
      );
      if (!mounted) return;
      setState(() {
        _deviceCode = code;
        _isRequesting = false;
      });
      unawaited(_pollForAuthorization(code, pollGeneration));
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isRequesting = false;
        _error = 'Could not start Twitch login: $error';
      });
    }
  }

  Future<void> _pollForAuthorization(
    TwitchDeviceCode code,
    int pollGeneration,
  ) async {
    var interval = code.interval;
    final expiresAt = DateTime.now().add(Duration(seconds: code.expiresIn));

    while (mounted &&
        pollGeneration == _pollGeneration &&
        DateTime.now().isBefore(expiresAt)) {
      await Future<void>.delayed(Duration(seconds: interval));
      if (!mounted || pollGeneration != _pollGeneration) return;

      try {
        final token = await context.read<AuthStore>().twitchApi.pollDeviceCode(
          deviceCode: code.deviceCode,
          deviceClientId: context.read<AuthStore>().deviceLoginClientId,
        );
        if (!mounted || pollGeneration != _pollGeneration) return;
        if (token == null) {
          if (_error != null) setState(() => _error = null);
          continue;
        }

        final authStore = context.read<AuthStore>();
        await authStore.login(
          token: token.accessToken,
          refreshToken: token.refreshToken,
        );
        if (!mounted || pollGeneration != _pollGeneration) return;
        if (!authStore.isLoggedIn) {
          setState(() {
            _error = authStore.error ?? 'Twitch did not complete the login.';
          });
          return;
        }
        _finishLogin();
        return;
      } on TwitchDeviceCodeSlowDownException {
        interval += 5;
      } on ApiException catch (error) {
        if (error is NetworkException || error is TimeoutException) {
          if (!mounted || pollGeneration != _pollGeneration) return;
          setState(() => _error = 'Network problem. Retrying...');
          if (interval < 30) {
            interval = interval < 15 ? interval * 2 : 30;
          }
          continue;
        }
        if (!mounted || pollGeneration != _pollGeneration) return;
        setState(() => _error = 'Twitch login failed: $error');
        return;
      } catch (error) {
        if (!mounted || pollGeneration != _pollGeneration) return;
        setState(() => _error = 'Twitch login failed: $error');
        return;
      }
    }

    if (mounted && pollGeneration == _pollGeneration) {
      setState(() => _error = 'This Twitch login code expired. Try again.');
    }
  }

  @override
  void dispose() {
    _pollGeneration++;
    super.dispose();
  }

  void _finishLogin() {
    final routeAfter = widget.routeAfter;
    if (routeAfter == null) {
      Navigator.of(context).pop();
      return;
    }
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(builder: (_) => routeAfter),
    );
  }

  Future<void> _openActivationPage() async {
    final uri = Uri.parse(_deviceCode!.verificationUri);
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication) &&
        mounted) {
      setState(() => _error = 'Could not open Twitch. Copy the address below.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final deviceCode = _deviceCode;
    return Scaffold(
      appBar: const FrostyAppBar(title: Text('Connect with Twitch')),
      body: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Icon(Icons.devices_rounded, size: 44),
                      const SizedBox(height: 16),
                      Text(
                        deviceCode == null
                            ? 'Sign in without entering an app ID or token.'
                            : 'Enter this code on Twitch to authorize xtrafrosty.',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      if (deviceCode != null) ...[
                        const SizedBox(height: 20),
                        SelectableText(
                          deviceCode.userCode,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.headlineMedium
                              ?.copyWith(
                                fontWeight: FontWeight.bold,
                                letterSpacing: 2,
                              ),
                        ),
                        const SizedBox(height: 8),
                        SelectableText(
                          deviceCode.verificationUri,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 14),
                        OutlinedButton(
                          onPressed: _openActivationPage,
                          child: const Text('Open Twitch activation page'),
                        ),
                      ],
                      if (_error != null) ...[
                        const SizedBox(height: 12),
                        Text(
                          _error!,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ],
                      const SizedBox(height: 20),
                      FilledButton(
                        onPressed: _isRequesting ? null : _startLogin,
                        child: Text(
                          _isRequesting
                              ? 'Contacting Twitch...'
                              : deviceCode == null
                              ? 'Get login code'
                              : 'Get a new code',
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'The code expires automatically. xtrafrosty stores the resulting account token securely on this device.',
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
