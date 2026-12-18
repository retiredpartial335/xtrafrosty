# Built-in Twitch ad blocker

xtrafrosty uses a Dart HLS proxy because its native player consumes Twitch's HLS
playlists directly. The proxy is loopback-only (`127.0.0.1`). Its default is enabled, while the
master switch and recovery options are persisted in `SettingsStore` and exposed
under **Settings → Video → Ad blocking**.

## Recovery flow

1. The player requests the original Usher master playlist through the local
   proxy. The proxy rewrites each video variant URL to a local endpoint.
2. When a media playlist contains Twitch stitched-ad markers, the proxy tries
   the Swap+ phase first. It requests alternate Twitch player types; strict
   quality matching can require the backup variant to use the same resolution.
3. If no same-resolution clean playlist is available, the classic Swap/VAFT
   phase tries the broader candidate list and may select the closest available
   quality instead. Swap+ and classic fallback can each be disabled in settings.
4. If enabled, the last-resort playlist-cleanup path removes ad segments while preserving live
   segments and important HLS tags. If it cannot identify any live segments,
   it returns the original playlist rather than an empty or malformed one.

A successful player type is pinned for the session and tried first on the next
ad break. Overlapping playlist refreshes share a single recovery request so the
proxy does not stampede Twitch with duplicate token requests.

## Authentication

Backup token requests reuse the current Twitch web-session token when one is
available. This matters for subscriber/Turbo playback. If that token is rejected,
the proxy retries the backup anonymously; guest playback remains anonymous.
The Helix app token is not used for Usher/GQL playback requests.

## Compatibility notes

Twitch's GQL playback-token endpoint, player types, and ad markers are internal
interfaces and can change without notice. The candidate order is therefore
kept in `ad_block_proxy.dart`, and marker parsing is isolated in
`ad_playlist.dart`.

XtraPlus's current README documents Swap+, classic Swap/VAFT, VOD, and proxy
modes. Its v1.4.22 release notes say the separate Swap+ mode was retired and
unified into Swap. xtrafrosty's implementation keeps the useful two-stage idea:
try to preserve resolution first, then use the broader classic backup path.
It does not yet implement XtraPlus's separate VOD ad-blocker or external proxy
fallbacks.

## Testing

Run:

```sh
flutter test test/services/adblock
flutter test test/apis/twitch_gql_api_test.dart
flutter analyze
```

Test on a real Android device with a stream that actually receives ad breaks.
A green unit-test suite cannot guarantee Twitch's live player types are still
returning ad-free playlists; verify that playback resumes after a preroll and a
mid-roll, that quality returns to the selected level, and that no long black
screen or buffering loop occurs.
