import 'package:flutter/material.dart';
import 'package:xtrafrosty/screens/settings/stores/settings_store.dart';
import 'package:xtrafrosty/services/adblock/ad_block_proxy.dart';

/// Polished controls for the native HLS ad-blocking pipeline.
class AdBlockSettings extends StatefulWidget {
  const AdBlockSettings({super.key, required this.settingsStore});

  final SettingsStore settingsStore;

  @override
  State<AdBlockSettings> createState() => _AdBlockSettingsState();
}

class _AdBlockSettingsState extends State<AdBlockSettings> {
  SettingsStore get settings => widget.settingsStore;

  void _update(VoidCallback update) {
    setState(update);
    AdBlockProxy.instance.configure(
      enabled: settings.adBlockEnabled,
      swapPlusEnabled: settings.adBlockSwapPlus,
      classicSwapEnabled: settings.adBlockClassicSwap,
      preserveQuality: settings.adBlockPreserveQuality,
      stripOnFailure: settings.adBlockStripOnFailure,
      vodMode: settings.adBlockVodMode,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final enabled = settings.adBlockEnabled;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: colors.outlineVariant.withValues(alpha: .55)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 17, 16, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: colors.primaryContainer,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    Icons.shield_moon_rounded,
                    color: colors.onPrimaryContainer,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'xtrafrosty adblock',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        enabled
                            ? 'Playback protection is enabled'
                            : 'Ad blocking is paused',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  enabled
                      ? Icons.check_circle_rounded
                      : Icons.pause_circle_outline_rounded,
                  color: enabled ? colors.primary : colors.onSurfaceVariant,
                ),
              ],
            ),
            const SizedBox(height: 14),
            const _GroupLabel('Recovery modes'),
            Wrap(
              spacing: 7,
              runSpacing: 7,
              children: [
                _ModeChip(
                  label: 'Swap+',
                  active: enabled && settings.adBlockSwapPlus,
                ),
                _ModeChip(
                  label: 'Classic Swap',
                  active: enabled && settings.adBlockClassicSwap,
                ),
                _ModeChip(
                  label: 'Live VOD',
                  active: enabled && settings.adBlockVodMode,
                ),
              ],
            ),
            const SizedBox(height: 10),
            Divider(color: colors.outlineVariant.withValues(alpha: .6), height: 1),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              minVerticalPadding: 8,
              title: const Text('Enable ad blocking'),
              subtitle: const Text(
                'Route native-player HLS playlists through the local ad filter.',
              ),
              value: enabled,
              onChanged: (value) => _update(() => settings.adBlockEnabled = value),
            ),
            Divider(color: colors.outlineVariant.withValues(alpha: .45), height: 1),
            const SizedBox(height: 8),
            const _GroupLabel('Recovery options'),
            _OptionTile(
              icon: Icons.high_quality_rounded,
              title: 'Swap+ quality matching',
              subtitle: 'Try the same resolution before using classic Swap.',
              value: settings.adBlockSwapPlus,
              enabled: enabled,
              onChanged: (value) =>
                  _update(() => settings.adBlockSwapPlus = value),
            ),
            _OptionTile(
              icon: Icons.swap_horiz_rounded,
              title: 'Classic Swap fallback',
              subtitle:
                  'Try broader player types if Swap+ cannot recover playback.',
              value: settings.adBlockClassicSwap,
              enabled: enabled,
              onChanged: (value) =>
                  _update(() => settings.adBlockClassicSwap = value),
            ),
            _OptionTile(
              icon: Icons.lock_clock_rounded,
              title: 'Strict quality matching',
              subtitle: 'Do not switch to a different resolution during recovery.',
              value: settings.adBlockPreserveQuality,
              enabled: enabled,
              onChanged: (value) =>
                  _update(() => settings.adBlockPreserveQuality = value),
            ),
            _OptionTile(
              icon: Icons.cleaning_services_rounded,
              title: 'Clean ad segments on failure',
              subtitle: 'Remove identified ad segments if both Swap attempts fail.',
              value: settings.adBlockStripOnFailure,
              enabled: enabled,
              onChanged: (value) =>
                  _update(() => settings.adBlockStripOnFailure = value),
            ),
            Divider(color: colors.outlineVariant.withValues(alpha: .45), height: 1),
            const SizedBox(height: 8),
            const _GroupLabel('Playback mode'),
            _OptionTile(
              icon: Icons.live_tv_rounded,
              title: 'Live VOD mode',
              subtitle:
                  "Use Twitch's live DVR playlist when available; fall back to Swap if it is not ready.",
              value: settings.adBlockVodMode,
              enabled: enabled,
              onChanged: (value) => _update(() => settings.adBlockVodMode = value),
            ),
            const SizedBox(height: 7),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: colors.surfaceContainerHighest.withValues(alpha: .55),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.info_outline_rounded, size: 18, color: colors.onSurfaceVariant),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      'Swap+ and classic Swap are configurable recovery steps. '
                      'Live VOD can add about 30 seconds of delay and falls '
                      'back to Swap when Twitch has not published its DVR '
                      'playlist yet.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 5),
          ],
        ),
      ),
    );
  }
}

class _GroupLabel extends StatelessWidget {
  const _GroupLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        text.toUpperCase(),
        style: theme.textTheme.labelSmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
          fontWeight: FontWeight.w700,
          letterSpacing: .7,
        ),
      ),
    );
  }
}

class _OptionTile extends StatelessWidget {
  const _OptionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.enabled,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final bool enabled;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SwitchListTile.adaptive(
      contentPadding: EdgeInsets.zero,
      minVerticalPadding: 8,
      secondary: Icon(
        icon,
        color: enabled ? colors.primary : colors.onSurfaceVariant,
      ),
      title: Text(title),
      subtitle: Text(subtitle),
      value: value,
      onChanged: enabled ? onChanged : null,
    );
  }
}

class _ModeChip extends StatelessWidget {
  const _ModeChip({required this.label, required this.active});

  final String label;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: active ? colors.secondaryContainer : colors.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(30),
        border: Border.all(
          color: active
              ? colors.secondary.withValues(alpha: .32)
              : colors.outlineVariant,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            active ? Icons.check_rounded : Icons.remove_rounded,
            size: 15,
            color: active ? colors.onSecondaryContainer : colors.onSurfaceVariant,
          ),
          const SizedBox(width: 5),
          Text(
            '$label · ${active ? 'ON' : 'OFF'}',
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: active ? colors.onSecondaryContainer : colors.onSurfaceVariant,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
