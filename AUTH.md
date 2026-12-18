# Authentication

Purpose: document Client IDs, login, token storage, and rotation.

## Client IDs and current status

- `lib/constants.dart`: `clientId` reads build-time `CLIENT_ID` for Helix and
  Twitch WebView OAuth; default: existing Helix ID.
- `twitchDeviceLoginClientId`: public Android Client ID used for device-code
  login; based on XtraPlus's device flow.
- `twitchGqlClientId`: separate web-player ID for playback GQL; not the
  Helix or device-login ID.
- `lib/constants.dart`: `secret` reads build-time `SECRET` for the
  optional client-credentials flow. A distributed app cannot keep it secret.
- **Status:** device-code flow is implemented but awaits CI and real-device
  verification. Anonymous Helix migration remains incomplete.

## Login and storage

1. `TwitchDeviceLogin` requests and polls Twitch device codes without a secret.
2. WebView OAuth remains available through `AuthStore.handleNavigation`.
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
- Set build-time `CLIENT_ID` for Helix/WebView OAuth; update workflow references.
- Update `twitchDeviceLoginClientId` only to an app ID you control and have
  configured for device authorization.
- Keep `twitchGqlClientId` separate; it identifies Twitch's web player.
- Validate the new app configuration, device login, refresh, and Helix calls.

Never commit `SECRET`, access tokens, or refresh tokens. Device-code login
does not require Twitch Client Secret. Removing app-token dependence from all
Helix browsing remains in progress.
