# Parity status

Purpose: summarize verified baseline and explicitly unverified work.

Statuses describe checked-in behavior; active implementation changes remain
unverified. “Done” does not guarantee Twitch's internal endpoints remain live.

| Area | Status | Basis |
| --- | --- | --- |
| WebView OAuth | In progress | Uses configurable `TWITCH_REDIRECT_URI`; exact console registration needs device verification. |
| Device-code login | In progress | App `CLIENT_ID` accepted; end-to-end device verification pending. |
| Guest browsing | Partial | Playback GQL is anonymous; Helix still uses an app token. |
| Live HLS ad recovery | Partial | Proxy exists; Twitch interfaces are unstable. |
| VOD ad resolver | In progress | Implemented in `lib/services/adblock/ad_block_vod.dart`; not device-verified. |
| XtraPlus parity | In progress | Incomplete; remaining scope is TBD. |
| External proxy fallback | Unsupported | Absent from the checked-in baseline. |

See [`docs/ADBLOCK.md`](docs/ADBLOCK.md) for modes and
[`THIRD_PARTY_NOTICES.md`](THIRD_PARTY_NOTICES.md) for upstream references.
