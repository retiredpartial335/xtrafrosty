# Decisions

## 2026-12-18

- **Use the build-supplied public Client ID for Helix and user OAuth for now.** `CLIENT_ID` is a client identifier, not a secret. The existing app still has Helix paths that use the client-credentials flow; anonymous API migration is incomplete. Do not put credential values in source or documentation.
- **Keep Twitch WebView login as the current user sign-in flow.** `AuthStore` uses Twitch's OAuth authorization page and handles the redirect token. A device-code flow is not implemented or verified; its status remains in progress.
- **Keep live ad recovery in ordered modes.** Try the quality-preserving Swap+ phase, then the broader classic Swap/VAFT candidates, then optional playlist cleanup. These rely on Twitch's undocumented playback interfaces and may need adjustment.
- **Treat VOD ad resolution and broader XtraPlus parity as in progress.** Do not describe them as supported until implementation and verification are complete.
