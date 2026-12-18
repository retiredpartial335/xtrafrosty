# Anonymous access and authentication migration

## Current implementation (verified in this checkout)

- `lib/constants.dart` embeds `CLIENT_ID` and `SECRET` using Dart compile-time defines.
- `TwitchApi.getDefaultToken()` posts `client_id`, `client_secret`, and `grant_type=client_credentials` to Twitch OAuth.
- `AuthBase.init()` loads a persisted default token when there is no user token, validates it, and fetches another app token when needed.
- `AuthBase.headersTwitch` sends the current token as `Bearer` plus the app Client-ID on Helix requests.
- `AuthBase.createAuthWebViewController()` uses the app Client-ID and requests
  `TWITCH_REDIRECT_URI` (default `https://localhost/`); the exact callback
  still needs registration in the Twitch Developer Console.
- `TwitchAuthInterceptor` adds those headers to Helix requests; OAuth requests
  set their required headers separately.
- `UnauthorizedInterceptor` suppresses login modals for logged-out 401s and
  offers device-code login for authenticated-session failures.
- `TwitchGqlApi` is a separate playback client. It uses a web-client ID and can request a playback token without the user's OAuth cookie; a logged-in cookie is optional for account-specific playback behavior. This does not make Helix anonymous.
- Chat already uses a `justinfan` nickname when `AuthStore.isLoggedIn` is false.

## Important protocol constraint

Twitch's documented Client Credentials grant requires both a Client ID and Client Secret. A Client Secret must not be embedded in a distributed APK. Twitch documents client IDs as public, but secrets as confidential. A public/mobile OAuth flow can avoid shipping a secret, but it creates a **user access token** and therefore requires the user to authorize/sign in. It does not provide anonymous app access tokens.

Therefore, a truly logged-out experience cannot continue to call all the existing Helix endpoints in the same way. It needs a separate public-data path (for example, the public Twitch GQL/web endpoints that are already used by playback) and a clear capability boundary. Those endpoints are undocumented/unstable and may change; this is a compatibility risk, not a guaranteed official anonymous Helix API.

## Target architecture

1. **Anonymous session (default):** no Twitch account token; use public, unauthenticated data sources only. Never display a login dialog merely because an anonymous-only request is unavailable.
2. **Optional account session:** use the app's supported user OAuth flow and scopes. Use this for followed channels, personal settings, chat sending, moderation, polls, predictions, and other user-scoped features.
3. **Playback session:** keep playback token/cookie handling separate from Helix authentication. Do not assume a playback token authorizes Helix requests.
4. **No client secret in the APK:** remove `SECRET` from Dart compile-time configuration once every remaining app-token requirement has been migrated to a safe server-side design or removed. Do not replace it with a hard-coded third-party secret or copied client credentials.
5. **Capability-aware UI:** anonymous users can browse public content; user-scoped actions prompt for sign-in only when the user invokes them.

## Migration sequence

- Inventory every `TwitchApi` call and classify it as public browse, user-scoped read, or user-scoped write.
- Add a dedicated anonymous/public data client with typed models and request-level tests.
- Migrate public home feeds, channel/user lookup, category discovery, and search one endpoint at a time; compare response fields against existing models.
- Keep followed streams, subscriptions, blocked users, chat sending, moderator tools, and writes behind optional user authentication.
- Change the auth interceptor so absence of a user session is not treated as an expired session. Only explicit user-scoped operations should initiate login.
- Remove the embedded secret and the default app-token flow after no anonymous feature depends on Helix app tokens.
- Run Flutter analyze and tests, then build an Android APK in GitHub Actions and test it on a physical device.

## Scope notes

- This checkout already contains `lib/services/adblock/` with playlist parsing, proxy, and configuration files. Preserve and audit that implementation before replacing it.
- The repository has Android and iOS GitHub Actions release workflows.
- XtraPlus documents anonymous browsing as supported, while noting that several capabilities (such as polls, predictions, and channel points) require login. The target should follow that distinction rather than promising all features without an account.
