# Authentication

Purpose: document Client IDs, login, token storage, and rotation.

## Client IDs and current status

- `lib/constants.dart`: `clientId` reads build-time `CLIENT_ID` for Helix and
  Twitch OAuth; the APK workflow uses its existing default.
- `twitchOAuthRedirectUri` reads `TWITCH_REDIRECT_URI`; default:
  `https://localhost/`, matching the callback shown in the device error.
- `AuthBase.deviceLoginClientId` uses the same configured `clientId` for
  device-code authorization.
- `twitchGqlClientId`: separate web-player ID for playback GQL; do not use it
  for Helix or device-code authorization.
- `lib/constants.dart`: `secret` reads build-time `SECRET` for the
  optional client-credentials flow. A distributed app cannot keep it secret.
- **Status:** Twitch accepts the device-code request with the configured
  Client ID; end-to-end device verification remains pending.
- **WebView callback:** the app requests `twitchOAuthRedirectUri`, intercepts
  the callback, and prevents navigation to localhost. Register the exact
  `TWITCH_REDIRECT_URI` for the configured Client ID; the device-reported
  default is not yet verified against the Twitch Developer Console.

## Login and storage

1. `TwitchDeviceLogin` requests and polls device codes with `clientId`, without
   a secret. Authenticated-session prompts open this flow; logged-out 401s do
   not open a modal.
2. WebView OAuth remains available for account and web-session flows through
   `AuthStore.handleNavigation`; its redirect must match the Twitch app config.
3. `AuthStore.login` validates tokens and pairs them with Twitch's returned
   `client_id`.
4. `FlutterSecureStorage` keys: `user_token`, `user_token_client_id`,
   `user_refresh_token`, `default_token`, `default_token_client_id`,
   `gql_token`.
5. Refresh uses the stored refresh token and paired Client ID.
6. GQL cookie and Helix `Bearer` token are separate; playback uses the cookie.
7. Startup validates tokens; logout deletes user and GQL tokens.

## Rotating Client IDs

- Register an app you control in the Twitch Developer Console.
- Set build-time `CLIENT_ID` for Helix and both login flows; set
  `TWITCH_REDIRECT_URI` to the exact registered callback for WebView OAuth.
- For GitHub APK builds, optionally set repository variables
  `TWITCH_CLIENT_ID` and `TWITCH_REDIRECT_URI`. The workflow omits each define
  when its variable is empty, so builds do not require Twitch configuration.
- Keep `twitchGqlClientId` separate; it identifies Twitch's web player.
- Validate the new app configuration, device login, refresh, and Helix calls.

Never commit `SECRET`, access tokens, or refresh tokens. Device-code login
does not require Twitch Client Secret. The registered Client ID is public and
belongs in a GitHub Actions variable, not a secret. Removing app-token
dependence from all Helix browsing remains in progress.
