# Authentication

Purpose: document Client IDs, login, token storage, and rotation.

## Client IDs and current status

- `lib/constants.dart`: `clientId` reads build-time `CLIENT_ID` for Helix and
  Twitch WebView OAuth. `twitchGqlClientId` is a separate web-player ID for
  playback GQL; it is not the Helix ID.
- `lib/constants.dart`: `secret` reads build-time `SECRET` for the
  client-credentials flow. A distributed app cannot keep this value secret.
- **Status:** Helix still uses the app-token flow; migration to anonymous
  public data is incomplete. Device-code login is in progress, not supported.

## Login and storage

1. `lib/screens/settings/stores/auth_store.dart` opens Twitch OAuth in a
   WebView and captures the user token from the redirect.
2. `AuthStore` validates the token and stores the user token, default app
   token, and GQL web-session token separately with `FlutterSecureStorage`.
3. The GQL cookie is distinct from the Helix `Bearer` token. Do not use the
   Helix token for GQL/Usher playback.
4. Startup validates stored tokens. An absent/invalid default app token is
   reacquired through client credentials. No user refresh token is stored;
   transient validation failures enter a bounded reconnect loop.
5. Logout deletes the user and GQL tokens, then restores or reacquires the
   default app token.

## Changing the Helix Client ID

`CLIENT_ID` is a public identifier, not a credential. Update the local build
input and the `CLIENT_ID` value referenced by
`.github/workflows/gh-release.yml`, `.github/workflows/release-dryrun.yml`, and
`.github/workflows/store-release.yml`. Confirm Twitch OAuth app configuration,
then rebuild and test login and Helix calls. Never put the value in docs.

Changing the ID does not secure or rotate `SECRET`. Removing that dependency
requires completing the anonymous API migration. Secret migration plan: TBD.
