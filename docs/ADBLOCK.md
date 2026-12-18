# Built-in Twitch ad blocker

The native player consumes Twitch HLS playlists through a local Dart proxy
bound to `127.0.0.1`. The proxy rewrites master-playlist variant URLs and
attempts alternate playback playlists when stitched-ad markers are detected.
Twitch's GQL playback-token endpoint, player types, and ad markers are internal
interfaces and can change without notice.

## Modes and settings

The controls are under **Settings → Video → Ad blocking**. The settings are
serialized with the `settings` SharedPreferences value. Current field names:

| Setting | Purpose |
| --- | --- |
| `adBlockEnabled` | Master switch; defaults to enabled. |
| `adBlockSwapPlus` | Try quality-preserving alternate player types first. |
| `adBlockClassicSwap` | Try the broader classic Swap/VAFT candidate list as fallback. |
| `adBlockPreserveQuality` | Require the same resolution during the Swap+ phase. |
| `adBlockStripOnFailure` | Enable last-resort playlist cleanup. |

Recovery order is Swap+, classic fallback, then optional playlist cleanup.
Cleanup preserves identified live segments and important HLS tags; if it cannot
identify live segments, the original playlist is the safer fallback. A
successful player type may be preferred for a later break in the same session.

Backup playback requests may use the Twitch web-session cookie when available;
the proxy can fall back to an anonymous request if Twitch rejects it. The
Helix app token is not the GQL/Usher credential.

## Scope and known failures

The checked-in implementation covers live HLS recovery. The VOD ad resolver is
in progress and must not be treated as supported. Current working-tree changes
to ad-block code and settings are also in progress and have not been verified
by this documentation update.

Twitch can change or reject internal endpoints, player types, tokens, or ad
markers. Recovery can therefore fail, select a nearby quality, or require
playback to retry; playlist cleanup deliberately returns the original playlist
when it cannot safely identify live content. External proxy fallback is not
implemented in the checked-in design.

## Verification

Run `flutter test test/services/adblock`, then `flutter analyze`. Unit tests
cannot guarantee Twitch's live endpoints still work. Device testing should
confirm playback resumes after preroll and mid-roll ads, quality recovers, and
there is no prolonged black screen or buffering loop.

XtraPlus reference: [repository](https://github.com/razeNFR/XtraPlus/) and
[public commit 6806a1c](https://github.com/razeNFR/XtraPlus/commit/6806a1cf7e990ba9bacce128115cd85aad1fab23).
This is a behavioral reference only; no source code is copied.
