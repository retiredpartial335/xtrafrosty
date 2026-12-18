# Decisions

Purpose: dated rationale for current authentication and playback choices.

## 2026-12-18

### Public Client ID

- **Status:** Current interim choice.
- **Choice:** Keep build-supplied `CLIENT_ID` for Helix and WebView OAuth.
- **Why:** Existing Helix paths still need the client-credentials flow while
  anonymous API migration is incomplete. A Client ID is public, not a secret.
- **See:** [`AUTH.md`](AUTH.md); secret-handling risks remain documented there.

### Login flow

- **Status:** WebView and device-code flows implemented; verification pending.
- **Choice:** Keep WebView OAuth and add device-code login using the public
  Android flow used by XtraPlus.
- **Why:** Device-code login avoids requiring users to enter a Client ID or
  Client Secret. Validate on CI and a real Android device.
- **See:** [`AUTH.md`](AUTH.md).

### Ad recovery and parity

- **Status:** Live HLS recovery is partial; VOD resolution and XtraPlus parity
  are in progress.
- **Choice:** Retain the checked-in Swap+ → classic Swap/VAFT → optional
  playlist-cleanup sequence. Do not claim VOD or full parity.
- **Why:** Twitch playback endpoints and markers are internal and can change.
- **See:** [`docs/ADBLOCK.md`](docs/ADBLOCK.md),
  [`PARITY.md`](PARITY.md), and upstream references in
  [`THIRD_PARTY_NOTICES.md`](THIRD_PARTY_NOTICES.md).
