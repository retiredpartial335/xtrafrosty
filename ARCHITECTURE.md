# Architecture

Purpose: map source areas and point to their canonical feature documentation.

## Source map

- `lib/apis/`: clients built on `BaseApiClient`; `TwitchApi` is Helix and
  `TwitchGqlApi` serves playback GQL.
- `lib/models/`: API and UI models.
- `lib/screens/{feature}/`: screens and feature-local MobX stores.
- `lib/stores/`: global state, including `GlobalAssetsStore`.
- `lib/services/`: shared services, including `lib/services/adblock/`.
- `lib/utils/` and `lib/widgets/`: shared helpers and reusable UI.
- `test/`: mirrors `lib/`.

`lib/main.dart` creates the shared Dio client, API clients, stores, and
providers.

## Authentication and playback

- Auth: `lib/screens/settings/stores/auth_store.dart`; see
  [`AUTH.md`](AUTH.md).
- Device-code UI: `lib/screens/onboarding/twitch_device_login.dart`.
- Helix request auth: `lib/apis/twitch_auth_interceptor.dart`.
- Unauthorized handling: `lib/apis/unauthorized_interceptor.dart`.
- Native video integration: `lib/screens/channel/video/native_video_store.dart`.
- Live HLS proxy: `lib/services/adblock/ad_block_proxy.dart`; details and
  current status are in [`docs/ADBLOCK.md`](docs/ADBLOCK.md).
- VOD resolver: `lib/services/adblock/ad_block_vod.dart` — **in progress**.
