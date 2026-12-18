# Architecture

The Flutter app is organized by feature. `lib/screens/` contains screen
widgets and feature-local MobX stores; `lib/stores/` is reserved for shared
global state. `lib/models/` holds API and UI data models, while `lib/utils/`
contains shared helpers. `lib/widgets/` contains reusable UI.

`lib/apis/` contains clients built on `BaseApiClient`. `TwitchApi` handles
Helix, while `TwitchGqlApi` handles Twitch playback GQL; third-party emote
clients are separate API clients. `main.dart` creates the shared Dio client,
API clients, stores, and providers.

Authentication lives in
`lib/screens/settings/stores/auth_store.dart`. The auth interceptor adds
Helix credentials, while the unauthorized interceptor handles API auth errors.
The WebView login token and Twitch web-session cookie used by playback are
stored and consumed separately.

Live ad recovery lives under `lib/services/adblock/`; the feature settings are
in `lib/screens/settings/` and persisted as part of `SettingsStore`. The
native video store integrates playback with the loopback HLS proxy. VOD
resolution is in progress.
