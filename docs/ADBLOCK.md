# Twitch ad blocking

Purpose: document live HLS proxy modes, settings, and known limits.

## Status and flow

- **Live HLS:** partial; recovery uses internal Twitch interfaces that may
  change. Active proxy/settings edits await CI and device playback checks.
- **VOD resolver:** in progress in `lib/services/adblock/ad_block_vod.dart`;
  do not treat as supported.
- Native playback routes HLS through the loopback proxy at `127.0.0.1`.
- On stitched-ad markers, recovery tries configured Swap+, classic Swap/VAFT,
  then optional playlist cleanup.
- Cleanup preserves identified live segments and returns the original
  playlist if it cannot identify live content.
- Backup GQL requests may use the Twitch web-session cookie and retry
  anonymously if Twitch rejects it. The Helix app token is not that cookie.

## Settings

Controls are in `lib/screens/settings/ad_block_settings.dart`, under
**Settings → Video → Ad blocking**. `SettingsStore` serializes these fields in
the SharedPreferences value `settings`.

| `SettingsStore` field | Effect |
| --- | --- |
| `adBlockEnabled` | Master switch; default enabled. |
| `adBlockSwapPlus` | Try same-resolution alternate player types first; default enabled. |
| `adBlockClassicSwap` | Try classic candidates after Swap+; default enabled. |
| `adBlockPreserveQuality` | Require matching resolution in both phases; default enabled. |
| `adBlockStripOnFailure` | Clean identified ad segments after swap failure; default enabled. |
| `adBlockVodMode` | Prefer the live DVR playlist; default off. |

Controls are in `lib/screens/settings/ad_block_settings.dart`.
`SettingsStore` stores preferences in the `settings` SharedPreferences value.

## Limits

Twitch may change or reject GQL playback-token endpoints, player types, tokens,
or ad markers. Recovery may fail, choose a nearby quality, or require retry.
External proxy fallback is unsupported.

See [`AUTH.md`](../AUTH.md) for credential separation and
[`THIRD_PARTY_NOTICES.md`](../THIRD_PARTY_NOTICES.md) for the XtraPlus reference.
