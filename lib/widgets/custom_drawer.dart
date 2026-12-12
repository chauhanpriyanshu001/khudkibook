import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:khudkibook/dropdown.dart';
import 'package:khudkibook/pages2/tm.dart';
import 'package:khudkibook/screens/profile/profile_screen.dart';
import 'package:khudkibook/services/share_service.dart';
import 'package:khudkibook/state/app_state.dart';
import 'package:khudkibook/theme/app_dimens.dart';
import 'package:khudkibook/theme/context_ext.dart';
import 'package:khudkibook/utils/routes.dart';
import 'package:khudkibook/widgets/app_logo.dart';
import 'package:khudkibook/widgets/app_icon.dart';

/// Secondary navigation only.
///
/// The five primary destinations moved to the bottom bar, so the drawer no
/// longer competes with it. What remains is genuinely occasional: switching
/// course/branch, appearance, sharing and feedback.
class CustomDrawer extends StatelessWidget {
  const CustomDrawer({super.key});

  @override
  Widget build(BuildContext context) {
    final AppState state = context.watch<AppState>();
    final ThemeModel themeModel = context.watch<ThemeModel>();

    return Drawer(
      backgroundColor: context.cs.surface,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.all(AppSpacing.xl),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const AppWordmark(logoSize: 44, tagline: 'Study smarter'),
                  const SizedBox(height: AppSpacing.lg),
                  Text(
                    state.branch.isEmpty ? 'Set your course' : state.branch,
                    style: context.tt.titleSmall,
                  ),
                  if (state.semester.isNotEmpty)
                    Text(
                      'Semester ${state.semester}',
                      style:
                          context.tt.bodySmall!.copyWith(color: context.muted),
                    ),
                ],
              ),
            ),
            const Divider(),
            _DrawerItem(
              icon: Icons.tune_rounded,
              label: 'Change course or branch',
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => const DropDownPage(),
                  ),
                );
              },
            ),
            SwitchListTile.adaptive(
              value: themeModel.isDark,
              onChanged: (bool value) => themeModel.isDark = value,
              secondary: AppIcon(
                switch (themeModel.themeMode) {
                  ThemeMode.dark => Icons.dark_mode_rounded,
                  ThemeMode.light => Icons.light_mode_rounded,
                  ThemeMode.system => Icons.brightness_auto_rounded,
                },
                color: context.muted,
              ),
              title: Text('Dark mode', style: context.tt.titleSmall),
              subtitle: Text(
                switch (themeModel.themeMode) {
                  ThemeMode.dark => 'On',
                  ThemeMode.light => 'Off',
                  ThemeMode.system => 'System default',
                },
                style: context.tt.bodySmall!.copyWith(color: context.muted),
              ),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.xl,
              ),
            ),
            _DrawerItem(
              icon: Icons.notifications_none_rounded,
              label: 'Notifications',
              onTap: () {
                Navigator.pop(context);
                Navigator.pushNamed(context, MyRoutes.notifications);
              },
            ),
            _DrawerItem(
              icon: Icons.policy_outlined,
              label: 'Legal & policies',
              onTap: () {
                Navigator.pop(context);
                Navigator.pushNamed(context, MyRoutes.legal);
              },
            ),
            _DrawerItem(
              icon: Icons.ios_share_rounded,
              label: 'Share Khudkibook',
              onTap: () {
                Navigator.pop(context);
                shareApp();
              },
            ),
            _DrawerItem(
              icon: Icons.feedback_outlined,
              label: 'Send feedback',
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => const ProfileScreen(),
                  ),
                );
              },
            ),
            const Spacer(),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.xl),
              child: Text(
                'Khudkibook · v2.0.0',
                style: context.tt.labelSmall!.copyWith(color: context.muted),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DrawerItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _DrawerItem({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
      leading: AppIcon(icon, color: context.muted),
      title: Text(label, style: context.tt.titleSmall),
      trailing: AppIcon(
        Icons.chevron_right_rounded,
        color: context.muted,
        size: 20,
      ),
      onTap: onTap,
    );
  }
}
