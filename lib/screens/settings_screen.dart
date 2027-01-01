import 'package:flutter/material.dart';

import '../l10n/strings.dart';
import '../services/audio_service.dart';
import '../storage/baithak_store.dart';
import '../theme/baithak_theme.dart';

/// Settings screen: Language (EN/Hindi), Theme (Ivory/Charcoal/System),
/// Sound, Haptics, Reduced Motion, Privacy statement, and Reset Data.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.store});

  final BaithakStore store;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        final c = context.bc;
        final s = store.strings;
        final st = store.settings;

        return Scaffold(
          appBar: AppBar(title: Text(s.settings)),
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
                  children: [
                    // Language
                    Text(s.language, style: context.bt.titleSmall),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: _OptionCard(
                            label: 'English',
                            selected: st.language == AppLanguage.en,
                            onTap: () {
                              AudioService.instance.hapticSelection();
                              store.updateSettings(
                                  st.copyWith(language: AppLanguage.en));
                            },
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _OptionCard(
                            label: 'हिन्दी (Hindi)',
                            selected: st.language == AppLanguage.hi,
                            onTap: () {
                              AudioService.instance.hapticSelection();
                              store.updateSettings(
                                  st.copyWith(language: AppLanguage.hi));
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 22),

                    // Appearance
                    Text(s.theme, style: context.bt.titleSmall),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: _OptionCard(
                            label: s.themeLight,
                            icon: Icons.light_mode_outlined,
                            selected: st.themeMode == ThemeMode.light,
                            onTap: () {
                              AudioService.instance.hapticSelection();
                              store.updateSettings(
                                  st.copyWith(themeMode: ThemeMode.light));
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _OptionCard(
                            label: s.themeDark,
                            icon: Icons.dark_mode_outlined,
                            selected: st.themeMode == ThemeMode.dark,
                            onTap: () {
                              AudioService.instance.hapticSelection();
                              store.updateSettings(
                                  st.copyWith(themeMode: ThemeMode.dark));
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _OptionCard(
                            label: s.themeSystem,
                            icon: Icons.brightness_auto_outlined,
                            selected: st.themeMode == ThemeMode.system,
                            onTap: () {
                              AudioService.instance.hapticSelection();
                              store.updateSettings(
                                  st.copyWith(themeMode: ThemeMode.system));
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 22),

                    // Sound / Haptics / Motion
                    Container(
                      decoration: BoxDecoration(
                        color: c.surfaceElevated,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: c.border),
                      ),
                      child: Column(
                        children: [
                          SwitchListTile(
                            title: Text(s.sound, style: context.bt.titleSmall),
                            subtitle:
                                Text(s.soundDesc, style: context.bt.bodySmall),
                            value: st.soundEnabled,
                            onChanged: (v) => store
                                .updateSettings(st.copyWith(soundEnabled: v)),
                          ),
                          Divider(height: 1, color: c.border),
                          SwitchListTile(
                            title:
                                Text(s.haptics, style: context.bt.titleSmall),
                            subtitle: Text(s.hapticsDesc,
                                style: context.bt.bodySmall),
                            value: st.hapticsEnabled,
                            onChanged: (v) => store
                                .updateSettings(st.copyWith(hapticsEnabled: v)),
                          ),
                          Divider(height: 1, color: c.border),
                          SwitchListTile(
                            title: Text(s.reducedMotion,
                                style: context.bt.titleSmall),
                            subtitle: Text(s.reducedMotionDesc,
                                style: context.bt.bodySmall),
                            value: st.reducedMotion,
                            onChanged: (v) => store
                                .updateSettings(st.copyWith(reducedMotion: v)),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 22),

                    // Privacy & Fairness
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: c.surface,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: c.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.verified_user_outlined,
                                  size: 20, color: c.sage),
                              const SizedBox(width: 8),
                              Text(s.privacyTitle,
                                  style: context.bt.titleSmall),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(s.privacyBody, style: context.bt.bodyMedium),
                        ],
                      ),
                    ),
                    const SizedBox(height: 22),

                    // Reset all saved data
                    OutlinedButton.icon(
                      onPressed: () => _confirmReset(context, s),
                      icon: Icon(Icons.delete_outline_rounded, color: c.danger),
                      label: Text(
                        s.resetAll,
                        style: TextStyle(color: c.danger),
                      ),
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: c.danger.withValues(alpha: 0.45)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _confirmReset(BuildContext context, S s) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.resetConfirmTitle),
        content: Text(s.resetConfirmBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(s.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: FilledButton.styleFrom(backgroundColor: ctx.bc.danger),
            child: Text(s.confirm),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      await store.resetAll();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(s.resetDone)),
        );
      }
    }
  }
}

class _OptionCard extends StatelessWidget {
  const _OptionCard({
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final c = context.bc;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
        decoration: BoxDecoration(
          color: selected ? c.ink : c.surfaceElevated,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: selected ? c.ink : c.border),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 18, color: selected ? c.bg : c.inkMuted),
              const SizedBox(height: 6),
            ],
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.bt.labelMedium?.copyWith(
                color: selected ? c.bg : c.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
