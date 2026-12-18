# Twitch ad blocking

This document describes xtrafrosty's current HLS ad-blocking implementation,
how it differs from the XtraPlus reference, and what remains unverified.

## xtrafrosty implementation

Live HLS playback passes through a loopback proxy at `127.0.0.1`. If Twitch's
media playlist contains ad markers, the proxy runs **Classic Swap**:

1. It tries the first direct player profile by itself.
2. It probes each following pair concurrently. If the lower-ranked profile
   succeeds first, the higher-ranked profile gets a 250 ms priority grace.
3. If enabled, it tries four diverse public HLS proxies after the first five
   direct candidates, then the remaining direct profiles, and finally the
   remaining public proxies. These third parties can see the requested channel
   and the viewer's network request; this option is off by default.
4. It falls back to cleaning marked ad segments when no clean backup is found.
   The cleanup retains playlist metadata, encryption keys, maps,
   discontinuities, program-date-time markers, and live segments. It advances
   `EXT-X-MEDIA-SEQUENCE` when leading ad segments are removed.

The winning candidate is remembered for 15 minutes. A winning direct profile
is promoted; a remembered public proxy keeps a direct profile ahead of it so a
third party is not preferred over Twitch when direct playback is clean again.
Overlapping playlist refreshes share one backup lookup. Backup discovery has a
four-second time budget; this caps the ad-recovery wait, not total stream
startup time. Losing GQL/HTTP requests are cancelled where possible.

Authenticated and anonymous candidates are distinct. Selected profiles are
tried with the valid Twitch web-session token and then anonymously; Android
profiles use their respective client IDs. Playback and backup requests do not
reuse Helix bearer tokens as web-session credentials.

Live VOD mode starts with normal Swap playback without waiting for DVR
discovery. It checks Twitch's live DVR playlist in the background, retries up
to four times while the playback session remains active, and upgrades playlist
requests when a VOD master becomes available. Growing DVR playlists are served
as live playlists about 32 seconds behind the newest segment. Completed VOD
playlists are not rewritten.

Settings are available under **Settings → Video → Ad blocking**. Preferences
are stored with `SettingsStore` in the `settings` SharedPreferences value.

| Preference | Effect | Default |
| --- | --- | --- |
| `adBlockEnabled` | Master switch for the local HLS proxy. | On |
| `adBlockClassicSwap` | Enables direct Classic Swap recovery. | On |
| `adBlockStripOnFailure` | Cleans identified ad segments after swap failure. | On |
| `adBlockPublicProxies` | Allows third-party HLS proxy candidates. | Off |
| `adBlockVodMode` | Enables background live-DVR discovery and playback. | Off |

Legacy `adBlockSwapPlus` and `adBlockPreserveQuality` values are normalized to
off when settings are loaded; neither Swap+ nor strict quality matching is an
active setting.

## XtraPlus behavior reference

The reference was inspected at XtraPlus commit
[`6806a1cf7e990ba9bacce128115cd85aad1fab23`](https://github.com/razeNFR/XtraPlus/commit/6806a1cf7e990ba9bacce128115cd85aad1fab23).
At that revision:

- **Classic Swap is the active swap engine.** XtraPlus retired Swap+ in 1.4.22
  and its runtime check always returns disabled. The previous xtrafrosty
  implementation's Swap+ phase was removed to match the reference.
- **Candidate coverage is broader.** Classic Swap orders direct player
  profiles across PlayStation, Android, web, and iOS. It includes separate
  Android mobile and TV client identities and the additional web player types.
- **Authentication variants are deliberate.** For selected profiles, signed-in
  and anonymous requests are tried as separate candidates when an account
  token is available; an authenticated request returning an ad-bearing
  playlist is not treated as equivalent to an anonymous request.
- **Successful candidates are remembered for 15 minutes.** The winner is
  promoted without permanently excluding other direct candidates. If a
  last-resort proxy wins, the top direct candidate stays first so playback can
  return to Twitch directly when it becomes clean again.
- **Probing balances latency and priority.** The first candidate is tried
  alone. Remaining candidates are tested in pairs; a 250 ms priority grace
  lets a higher-ranked candidate win if it is only slightly slower, while a
  clean second candidate is not missed if the first fails.
- **Public HLS proxies are fallback candidates** alongside direct player
  types. A proxy batch may be tried after the top direct candidates, before
  lower-priority player types. Their use is distinct from direct Swap and is
  exposed as an explicit, default-off privacy setting.
- **Live VOD is a separate playback strategy.** It plays Twitch's ongoing
  `index-dvr.m3u8` roughly 32 seconds behind the newest recorded segment. The
  reference also handles the growing playlist as a live DVR window and can
  upgrade a new stream from Swap to VOD after the DVR becomes available.

These are behavioral notes, not a promise that Twitch's private GQL, player
types, tokens, ad markers, or CDN behavior will remain stable. An implementation
can follow the inspected behavior, but identical results cannot be guaranteed
across Twitch changes or different accounts, regions, and devices.

## Licensing

xtrafrosty is licensed under AGPL-3.0-or-later; XtraPlus is licensed under
AGPL-3.0. Licensing is not a blanket blocker to a compliant port. Any copied
or adapted XtraPlus code must retain applicable copyright and license notices
and meet the license's source-availability requirements. This note is
informational, not legal advice. See the [XtraPlus license](https://github.com/razeNFR/XtraPlus/blob/6806a1cf7e990ba9bacce128115cd85aad1fab23/LICENSE)
and this repository's [`LICENSE`](../LICENSE).

## Verification status (as of 2026-12-18)

The Classic Swap, settings, and live-VOD changes have not been verified by
Flutter analysis, Dart tests, an Android build, or device playback in this
environment because Flutter and Dart are unavailable. Run analysis and tests
in an available Flutter environment, build Android through GitHub Actions,
and confirm ad transitions, public-proxy behavior, live-VOD upgrade, and
playback latency on a device before considering the behavior production-ready.
