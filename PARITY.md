# Feature parity

Status is based on checked-in sources, with current working-tree implementation changes treated as in progress rather than verified.

| Area | Status | Notes |
| --- | --- | --- |
| Twitch account login | Partial | WebView OAuth is present; device-code login is in progress. |
| Public browsing without a Twitch account | Partial | Playback GQL can be unauthenticated, but the Helix app-token flow remains. |
| Live playback ad recovery | Partial | Local HLS proxy modes are present; Twitch playback interfaces can change. |
| VOD ad resolver | Partial | In progress; not yet claimed as working. |
| XtraPlus feature parity | Partial | Not a complete port; parity work is in progress. |
| External proxy fallback | Unsupported | No checked-in support is documented here. |

Reference: [XtraPlus](https://github.com/razeNFR/XtraPlus/), public latest reference commit
[6806a1c](https://github.com/razeNFR/XtraPlus/commit/6806a1cf7e990ba9bacce128115cd85aad1fab23).
This is an inspiration/reference link; no upstream source code is reproduced here.
