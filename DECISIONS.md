# Decisions

Purpose: dated rationale for current authentication and playback choices.

## 2026-12-18

### Public Client ID

- **Status:** Current interim choice.
- **Choice:** Use build-supplied `CLIENT_ID` for Helix, device-code login, and
  WebView OAuth.
- **Why:** Existing Helix paths still need the client-credentials flow while
  anonymous API migration is incomplete. Twitch rejected the old hard-coded
  device ID but accepted the configured app ID. A Client ID is public.
- **See:** [`AUTH.md`](AUTH.md); secret-handling risks remain documented there.

### Login flow

- **Status:** Device-code flow starts with the configured ID; end-to-end
  verification pending. WebView uses the callback shown in the device error;
  console registration still needs verification.
- **Choice:** Route expired-session login through device code; retain WebView
  OAuth for other account/web-session paths with a configurable callback.
- **Why:** Device code avoids redirect callbacks and does not require a secret.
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
