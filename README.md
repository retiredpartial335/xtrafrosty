<p align="center">
  <img src="./docs/assets/branding/hero.svg" alt="xtrafrosty — a cleaner twitch client for android" width="100%" />
</p>
<p align="center">
  <a href="https://github.com/retiredpartial335/xtrafrosty/actions/workflows/ci.yml"><img alt="CI status" src="https://github.com/retiredpartial335/xtrafrosty/actions/workflows/ci.yml/badge.svg" /></a>
  <a href="https://github.com/retiredpartial335/xtrafrosty/releases/latest"><img alt="Latest release" src="https://img.shields.io/github/v/release/retiredpartial335/xtrafrosty" /></a>
  <a href="https://github.com/retiredpartial335/xtrafrosty/blob/main/LICENSE"><img alt="License" src="https://img.shields.io/github/license/retiredpartial335/xtrafrosty" /></a>
  <a href="https://github.com/retiredpartial335/xtrafrosty/issues"><img alt="Open issues" src="https://img.shields.io/github/issues/retiredpartial335/xtrafrosty" /></a>
</p>

<p align="center">
  <img src="./assets/xtrafrosty-showcase.gif" alt="xtrafrosty app showcase" width="100%" />
  <br />
  <small>↑ these are old screenshots, ui looks better now</small>
</p>

## Download

The latest development APK is uploaded as the `xtrafrosty-apk` artifact from [GitHub Actions](https://github.com/retiredpartial335/xtrafrosty/actions/workflows/build-apk.yml).

Development builds are debug-signed when no upload keystore is configured. Do not install them over an APK signed with a different key.

## Why

The official Twitch mobile app doesn't support emotes from [7TV](https://chrome.google.com/webstore/detail/7tv/ammjkodgmmoknidbanneddgankgfejfh), [BetterTTV (BTTV)](https://chrome.google.com/webstore/detail/betterttv/ajopnjidmegmdimjlfnijceegpefgped), and [FrankerFaceZ (FFZ)](https://chrome.google.com/webstore/detail/frankerfacez/fadndhdgpmmaapbmfcknlfgcflmmmieb) — third-party extensions for Twitch used by millions. As a result, only emote text names are rendered rather than their actual image or GIF, making the chat unreadable in many channels.

## Features

- Support for 7TV, BetterTTV, and FrankerFaceZ emotes and badges
- Browse followed streams, top streams, and top categories
- Autocomplete for emotes and user mentions
- Light, dark, and black (OLED) themes
- Search for channels and categories
- See and filter chatters in a channel
- Local chat user message history
- Theater and fullscreen mode
- Watch live streams with chat
- Picture-in-picture mode
- Block and report users
- Emote menu
- Sleep timer
- And more...

## Ad blocking

xtrafrosty's HLS ad-blocking pipeline tries Classic Swap recovery and can clean
identified ad segments if a clean backup is unavailable. Live VOD and public
proxy fallback are optional; public proxies are off by default because they
send playback requests through third parties. See the [adblock documentation](docs/ADBLOCK.md).

<p align="center">
  <img src="./docs/assets/screenshots/adblock-settings.png" alt="Older xtrafrosty ad-blocking settings screen" width="320" />
  <br />
  <small>Older settings UI; Swap+ and strict-quality controls shown here are no longer available.</small>
</p>

## Branding

The default app accent is `#4A77C2`. The app icon uses the snowflake mark from
the [xtrafrosty brand guide](BRAND.md).

## Development setup

1. [Install Flutter](https://docs.flutter.dev/get-started/install).

2. Clone this repo:

   ```bash
   git clone https://github.com/retiredpartial335/xtrafrosty.git
   ```

3. Go to the [Twitch dev console](https://dev.twitch.tv/login) and register a public application. Add `https://localhost/` as its OAuth redirect URL. The current mobile login flow needs the **Client ID**, not a client secret.

4. Copy `.env.example` to `.env` and set `CLIENT_ID` and `TWITCH_REDIRECT_URI` to match the application you registered. Leave `SECRET` blank for normal app login:

   ```bash
   cp .env.example .env
   ```

5. Run `flutter pub get` to fetch all the dependencies.

6. Choose an emulator or device and run the app! The included VS Code launch configurations will automatically read your `.env` file.

7. (Optional) Run `dart run scripts/get_twitch_token.dart` to generate a user auth token for emulator testing. Tap the **Anonymous** account tile in the app to open the device-code login flow.

> [!IMPORTANT]
> xtrafrosty uses [MobX](https://mobx.netlify.app/) for state management. Please refer to the documentation about code generation, otherwise your changes within MobX stores may not be applied.

## License

xtrafrosty is licensed under [AGPL-3.0-or-later](LICENSE).
