# Authentication

## Current flow

- `CLIENT_ID` is supplied at build time and is used by Helix requests and the Twitch WebView OAuth login.
- The app also has a separate Twitch web-player Client ID in `lib/constants.dart` for playback GQL. It is not the Helix Client ID.
- The WebView requests a user access token, captures it from Twitch's redirect, and `AuthStore` validates it before marking the user logged in.
- `AuthStore` stores the user token, default app token, and GQL web-session token separately with `FlutterSecureStorage`. The GQL cookie is not a Helix bearer token.
- On startup, the stored user token is validated. The default app token is validated and reacquired through the app-token flow when absent or invalid. User-token validation does not use a stored refresh token; transient validation errors enter a bounded reconnect loop.
- Logout removes the user token and GQL web-session token, then restores or reacquires the default app token.

## Client ID changes

`CLIENT_ID` is a public identifier, not a credential. To change it, update the value supplied to local and release builds and confirm the Twitch OAuth app configuration still matches. Rebuild and validate login and Helix requests. Changing a Client ID does not rotate or protect a client secret.

The current app also defines `SECRET` as a build-time value for the client-credentials flow. Never place its value, any access token, or any web cookie in documentation or source control. Build-time injection into a distributed app does not make a secret confidential; removing that dependency requires completing the anonymous/public API migration.

Device-code login is not verified in the checked-in implementation and remains in progress. Do not assume it is available.
