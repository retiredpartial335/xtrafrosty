# Anonymous Twitch API migration

## Goal

Allow a user to browse public Twitch content without signing into a Twitch account and without shipping a confidential Twitch client secret in the APK. Account-only features must remain opt-in and must explain when login is required.

## Current xtrafrosty architecture (verified in this checkout)

- `lib/constants.dart`
  - `clientId` is injected at build time with `--dart-define CLIENT_ID=...`.
  - `secret` is injected at build time with `--dart-define SECRET=...`.
  - `twitchGqlClientId` is already a separate, hard-coded web-client ID.
- `lib/apis/twitch_api.dart`
  - All Helix calls share the main Dio client.
  - `getDefaultToken()` calls Twitch OAuth `client_credentials` with both `client_id` and `client_secret`.
  - Public-looking operations such as top streams, category streams, channel search, user/channel lookup, emotes and badges currently use Helix.
- `lib/screens/settings/stores/auth_store.dart`
  - `init()` obtains and validates a default app token before the app can use the Helix client.
  - Login stores a user OAuth token; logout returns to the default app token.
  - User login is therefore distinct from the app's required Helix app token.
- `lib/apis/twitch_auth_interceptor.dart`
  - Adds `Authorization: Bearer $_token` and `Client-Id` to Helix and OAuth requests.
- `lib/apis/unauthorized_interceptor.dart`
  - Treats Helix/OAuth 401s as session/authentication problems and may show a login prompt.
- `lib/apis/twitch_gql_api.dart`
  - Already supports unauthenticated GQL playback-token requests because `authToken` is optional.
  - This is currently used for playback access tokens, not as a replacement for the Helix browse API.
- `lib/main.dart`
  - Creates the shared Dio clients and installs both Twitch interceptors.
- `.github/workflows/build-apk.yml`
  - Builds the development APK without `CLIENT_ID` or `SECRET` Dart defines.
  - Store/release workflows inject them explicitly; the development build uses
    the default `CLIENT_ID` and an empty `SECRET`.

## Required behavior

| Capability | Guest | Signed in |
|---|---:|---:|
| Public live directory / top streams | Yes | Yes |
| Public category browsing | Yes | Yes |
| Public channel and user pages | Yes | Yes |
| Public search | Yes | Yes |
| Public emotes and badges | Yes | Yes |
| Followed streams / followed channels | No | Yes |
| Chat read-only | Yes, via anonymous IRC identity where supported | Yes |
| Send chat messages | No | Yes |
| Moderation / block actions | No | Yes, with scopes |
| Polls, predictions, channel points, Drops | No | Yes, with required account authorization |
| Enhanced Broadcasting 1440p/4K | Not guaranteed | Web login may be required |

## Migration plan

1. Introduce a guest-session state that does not pretend a user is logged in and does not attempt to create a Helix app token.
2. Add a dedicated anonymous GQL transport using the existing GQL client ID and explicit request headers. Keep it isolated from the Helix Dio interceptor so a stale user token is never accidentally attached to guest requests.
3. Port public browse operations one vertical slice at a time: top streams, category streams, user/channel lookup, search, then emotes/badges. Map GQL responses into the existing model classes so UI and MobX stores remain stable.
4. Keep account-only Helix operations behind an authenticated capability check. Missing login should produce a feature-specific explanation, not a generic session-expired dialog.
5. Keep playback-token GQL behavior separate. A guest can request public playback; a logged-in web session may improve access/quality but must remain optional.
6. Remove `SECRET` from APK build configuration only after no runtime path depends on `getDefaultToken()`. Do not simply delete the secret today: the current app would lose its Helix token and most current browse calls would fail.
7. Add tests for guest startup, signed-in startup, logout-to-guest, request headers, and each migrated GQL response mapper.

## Important constraints

- Twitch Helix app access tokens require a client-credentials flow using a client secret. A secret embedded in an APK is extractable and is not confidential.
- Twitch's GQL endpoint and its web client ID are undocumented/internal interfaces, not a stable public API contract. They can change or be restricted without notice. Treat them as a compatibility layer and keep parsers/tests isolated.
- Do not describe guest browsing as universally credential-free until all guest-facing operations have been migrated and tested on-device.
- Preserve OAuth for actions that genuinely require a user identity or scopes. Do not try to perform those actions as a guest.

## XtraPlus behavior reference

XtraPlus documents guest browsing as supported. It separately documents account authorization for polls, predictions, channel points, Drops and clip creation, and web login for Enhanced Broadcasting. Match this capability split rather than treating all features as anonymous.

## Implementation progress

- Added `TwitchGqlApi.executeQuery()` as a reusable anonymous-capable GQL transport. It sends the Twitch web client ID and browser User-Agent, and only sends an `OAuth` header when a non-empty web-session token is explicitly supplied.
- Refactored playback-token requests to use this transport, keeping their existing persisted-query and fallback behavior.
- Added request-level tests for anonymous headers, optional authenticated headers, and empty-token handling.
- This is the transport foundation only. It does **not** yet migrate home feeds, search, channel profiles, or category browsing away from Helix, and the default app-token/secret flow remains in place until those paths are migrated.
