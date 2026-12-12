import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:khudkibook/pages2/tm.dart';
import 'package:khudkibook/theme/app_dimens.dart';
import 'package:khudkibook/theme/context_ext.dart';
import 'package:khudkibook/widgets/app_icon.dart';
import 'package:khudkibook/widgets/ui.dart';

/// Appearance screen.
///
/// A two-state choice does not need radio buttons and a scrolling list — it
/// needs two honest previews. Each option shows what the app will actually
/// look like, so the student picks the *result*, not the name of a theme.
class ChgTheme extends StatelessWidget {
  const ChgTheme({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<ThemeModel>(
      builder: (BuildContext context, ThemeModel themeNotifier, Widget? child) {
        return Scaffold(
          backgroundColor: context.canvas,
          appBar: AppBar(
            title: const Text('Appearance'),
            actions: <Widget>[
              IconButton(
                tooltip:
                    themeNotifier.isDark ? 'Switch to light' : 'Switch to dark',
                onPressed: () {
                  themeNotifier.isDark = !themeNotifier.isDark;
                },
                icon: AppIcon(
                  switch (themeNotifier.themeMode) {
                    ThemeMode.dark => Icons.light_mode_rounded,
                    ThemeMode.light => Icons.dark_mode_rounded,
                    ThemeMode.system => Icons.brightness_auto_rounded,
                  },
                  color: context.cs.primary,
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.lg,
              AppSpacing.lg,
              AppSpacing.xxl,
            ),
            children: <Widget>[
              const SectionHeader(
                title: 'Choose a mode',
                subtitle: 'Your choice is remembered on this device',
              ),
              _ThemeOption(
                title: 'System',
                subtitle: 'Follows your device setting',
                icon: Icons.brightness_auto_rounded,
                selected: themeNotifier.isSystem,
                onTap: () => themeNotifier.themeMode = ThemeMode.system,
                preview: const _Preview(
                  background: Color(0xFFEFE8E1),
                  card: Color(0xFFF8F3EE),
                  accent: AppColorsPreview.brand,
                  text: Color(0xFF2A1C15),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              _ThemeOption(
                title: 'Light',
                subtitle: 'Bright and easy in daylight',
                icon: Icons.light_mode_rounded,
                selected: themeNotifier.themeMode == ThemeMode.light,
                onTap: () => themeNotifier.themeMode = ThemeMode.light,
                preview: const _Preview(
                  background: Color(0xFFFBF6F1),
                  card: Color(0xFFFFFFFF),
                  accent: AppColorsPreview.brand,
                  text: Color(0xFF2A1C15),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              _ThemeOption(
                title: 'Dark',
                subtitle: 'Gentle on the eyes at night',
                icon: Icons.dark_mode_rounded,
                selected: themeNotifier.themeMode == ThemeMode.dark,
                onTap: () => themeNotifier.themeMode = ThemeMode.dark,
                preview: const _Preview(
                  background: Color(0xFF1B1512),
                  card: Color(0xFF2A211C),
                  accent: AppColorsPreview.brandSoft,
                  text: Color(0xFFF3E9E1),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Small colour swatches used by the previews.
class AppColorsPreview {
  const AppColorsPreview._();

  static const Color brand = Color(0xFFCD5D33);
  static const Color brandSoft = Color(0xFFF0A66E);
}

class _ThemeOption extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;
  final Widget preview;

  const _ThemeOption({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.selected,
    required this.onTap,
    required this.preview,
  });

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      borderColor: selected ? context.cs.primary : context.outlineSoft,
      elevated: selected,
      child: Row(
        children: <Widget>[
          SizedBox(width: 76, height: 56, child: preview),
          const SizedBox(width: AppSpacing.lg),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    AppIcon(icon, size: 17, color: context.cs.primary),
                    const SizedBox(width: AppSpacing.sm),
                    Text(title, style: context.tt.titleSmall),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: context.tt.bodySmall!.copyWith(color: context.muted),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          AnimatedContainer(
            duration: AppMotion.adaptive(context, AppMotion.fast),
            width: 22,
            height: 22,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: selected ? context.cs.primary : Colors.transparent,
              border: Border.all(
                color: selected ? context.cs.primary : context.outlineSoft,
                width: 2,
              ),
            ),
            child: selected
                ? const AppIcon(Icons.check_rounded,
                    size: 14, color: Colors.white)
                : null,
          ),
        ],
      ),
    );
  }
}

/// A miniature of the app in a given mode.
class _Preview extends StatelessWidget {
  final Color background;
  final Color card;
  final Color accent;
  final Color text;

  const _Preview({
    required this.background,
    required this.card,
    required this.accent,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: background,
        borderRadius: AppRadius.all(AppRadius.sm),
        border: Border.all(color: context.outlineSoft),
      ),
      padding: const EdgeInsets.all(6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            height: 10,
            width: 30,
            decoration: BoxDecoration(
              color: accent,
              borderRadius: AppRadius.all(3),
            ),
          ),
          const SizedBox(height: 5),
          Container(
            height: 16,
            decoration: BoxDecoration(
              color: card,
              borderRadius: AppRadius.all(4),
            ),
            padding: const EdgeInsets.all(4),
            child: Row(
              children: <Widget>[
                Container(width: 8, height: 8, color: accent),
                const SizedBox(width: 4),
                Expanded(
                  child:
                      Container(height: 4, color: text.withValues(alpha: 0.4)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
