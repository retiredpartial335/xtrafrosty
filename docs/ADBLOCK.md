# Twitch ad blocking

Purpose: document live HLS proxy modes, settings, and known limits.

## Status and flow

- **Live HLS:** partial; recovery uses internal Twitch interfaces that may
  change. Active proxy/settings edits are not verified.
- **VOD resolver:** in progress in `lib/services/adblock/ad_block_vod.dart`;
  do not treat as supported.
- Native playback routes HLS through the loopback proxy at `127.0.0.1`.
- On stitched-ad markers, recovery tries Swap+, classic Swap/VAFT, then
  optional playlist cleanup. Cleanup preserves identified live segments and
  returns the original playlist if it cannot identify live content.
- Backup GQL requests may use the Twitch web-session cookie and retry
  anonymously if Twitch rejects it. The Helix app token is not that cookie.

## Settings

Controls are in `lib/screens/settings/ad_block_settings.dart`, under
**Settings → Video → Ad blocking**. `SettingsStore` serializes these fields in
the SharedPreferences value `settings`.

| `SettingsStore` field | Effect |
| --- | --- |
| `adBlockEnabled` | Master switch; default enabled. |
| `adBlockSwapPlus` | Try quality-preserving alternate player types first. |
| `adBlockClassicSwap` | Try broader classic candidates as fallback. |
| `adBlockPreserveQuality` | Require matching resolution in the Swap+ phase. |
| `adBlockStripOnFailure` | Enable playlist cleanup as last resort. |

## Limits and checks

Twitch may change or reject GQL playback-token endpoints, player types, tokens,
or ad markers. Recovery may fail, choose a nearby quality, or require retry.
External proxy fallback is unsupported.

Run `flutter test test/services/adblock` and
`flutter test test/apis/twitch_gql_api_test.dart`; run `flutter analyze` after
code changes. Device-test preroll/mid-roll recovery, quality restoration, and
extended black-screen or buffering behavior.

See [`AUTH.md`](../AUTH.md) for credential separation and
[`THIRD_PARTY_NOTICES.md`](../THIRD_PARTY_NOTICES.md) for the XtraPlus reference.
