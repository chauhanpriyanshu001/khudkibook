import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:khudkibook/models/user_model.dart';
import 'package:khudkibook/pages2/tm.dart';
import 'package:khudkibook/screens/profile/edit_profile_screen.dart';
import 'package:khudkibook/services/auth_service.dart';
import 'package:khudkibook/services/contributions_repository.dart';
import 'package:khudkibook/services/contributions_service.dart';
import 'package:khudkibook/services/firestore_service.dart';
import 'package:khudkibook/services/gtu_notification_service.dart';
import 'package:khudkibook/services/share_service.dart';
import 'package:khudkibook/state/app_state.dart';
import 'package:khudkibook/theme/app_colors.dart';
import 'package:khudkibook/theme/app_dimens.dart';
import 'package:khudkibook/theme/context_ext.dart';
import 'package:khudkibook/utils/routes.dart';
import 'package:khudkibook/widgets/confirm_bottom_sheet.dart';
import 'package:khudkibook/widgets/skeleton.dart';
import 'package:khudkibook/widgets/ui.dart';
import 'package:khudkibook/widgets/app_icon.dart';

/// "You" tab: identity, appearance, and support in one place.
///
/// Before: profile data, theme switching and feedback were spread across
/// three screens and a drawer. After: one screen grouped into labelled
/// sections, with the destructive action visually separated and confirmed.
class ProfileScreen extends StatefulWidget {
  final bool embedded;
  final ScrollController? scrollController;

  /// Opens the contribution tab of the shell.
  final VoidCallback? onOpenContributions;

  /// Injected in tests; the screen creates a Firestore one otherwise.
  final ContributionsRepository? repository;

  const ProfileScreen({
    super.key,
    this.embedded = false,
    this.scrollController,
    this.onOpenContributions,
    this.repository,
  });

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final AuthService _authService = AuthService();
  final FirestoreService _firestoreService = FirestoreService();

  UserProfile? _profile;
  bool _loading = true;

  /// The points, uploads and badges of the student.
  Stream<ContributionStats>? _stats;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final UserProfile? profile = await _authService.getCurrentUserProfile();
      if (!mounted) return;
      setState(() {
        _profile = profile;
        _loading = false;
      });
      if (profile != null) {
        setState(() {
          _stats = (widget.repository ?? ContributionsService())
              .watchStats(profile.uid);
        });
        context.read<AppState>().hydrateProfile(
              displayName: profile.username,
              branch: profile.branch,
              branchSlug: profile.branchSlug,
              semester: profile.semester,
            );
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  Future<void> _logout() async {
    final bool confirmed = await showConfirmSheet(
          context,
          title: 'Sign out?',
          message:
              'Your downloads stay on this device. You can sign back in any time.',
          confirmLabel: 'Sign out',
        ) ??
        false;
    if (!confirmed) return;
    await _authService.logout();
    if (!mounted) return;
    Navigator.pushNamedAndRemoveUntil(
      context,
      MyRoutes.loginRoute,
      (Route<dynamic> route) => false,
    );
  }

  Future<void> _editProfile() async {
    final bool? saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const EditProfileScreen()),
    );
    if (saved == true && mounted) {
      await _load();
      if (!mounted) return;
      showAppSnack(
        context,
        'Profile updated',
        icon: Icons.check_circle_outline_rounded,
        accent: AppColors.success,
      );
    }
  }

  Future<void> _sendFeedback() async {
    final TextEditingController controller = TextEditingController();
    final String? message = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext sheetContext) {
        return Padding(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.lg,
            AppSpacing.lg,
            MediaQuery.of(sheetContext).viewInsets.bottom + AppSpacing.lg,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text('Tell us what to fix', style: sheetContext.tt.titleMedium),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Missing material, a broken link, an idea — anything.',
                style: sheetContext.tt.bodySmall!
                    .copyWith(color: sheetContext.muted),
              ),
              const SizedBox(height: AppSpacing.lg),
              TextField(
                controller: controller,
                maxLines: 4,
                autofocus: true,
                decoration: const InputDecoration(
                  hintText: 'Your feedback',
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () =>
                      Navigator.pop(sheetContext, controller.text.trim()),
                  child: const Text('Send feedback'),
                ),
              ),
            ],
          ),
        );
      },
    );

    if (message == null || message.isEmpty) return;
    try {
      await _firestoreService.submitFeedback(
        _profile?.email ?? 'anonymous',
        message,
      );
      if (!mounted) return;
      showAppSnack(
        context,
        'Thanks — feedback sent',
        icon: Icons.check_circle_outline_rounded,
        accent: AppColors.success,
      );
    } catch (_) {
      if (!mounted) return;
      showAppSnack(
        context,
        'Could not send that. Try again later.',
        icon: Icons.error_outline_rounded,
        accent: AppColors.danger,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppState state = context.watch<AppState>();
    final ThemeModel themeModel = context.watch<ThemeModel>();

    return Scaffold(
      backgroundColor: context.canvas,
      appBar: AppBar(
        automaticallyImplyLeading: !widget.embedded,
        title: const Text('You'),
        titleSpacing: widget.embedded ? AppSpacing.lg : null,
      ),
      body: _loading
          ? const SkeletonList(count: 4)
          : ListView(
              controller: widget.scrollController,
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.sm,
                AppSpacing.lg,
                AppSpacing.xxl,
              ),
              children: <Widget>[
                _IdentityCard(
                    profile: _profile, state: state, onEdit: _editProfile),
                const SizedBox(height: AppSpacing.xl),
                const SectionHeader(
                  title: 'Contributions',
                  subtitle: 'Share your notes, earn points and badges.',
                ),
                _ContributionSummary(
                  stats: _stats,
                  onOpen: widget.onOpenContributions,
                ),
                const SizedBox(height: AppSpacing.xl),
                const SectionHeader(title: 'Appearance'),
                AppCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: <Widget>[
                      SwitchListTile.adaptive(
                        value: themeModel.isDark,
                        onChanged: (bool value) => themeModel.isDark = value,
                        title: Text('Dark mode', style: context.tt.titleSmall),
                        subtitle: Text(
                          themeModel.isSystem
                              ? 'Following your device setting'
                              : 'Easier on the eyes for late-night revision',
                          style: context.tt.bodySmall!
                              .copyWith(color: context.muted),
                        ),
                        secondary: AppIcon(
                          switch (themeModel.themeMode) {
                            ThemeMode.dark => Icons.dark_mode_rounded,
                            ThemeMode.light => Icons.light_mode_rounded,
                            ThemeMode.system => Icons.brightness_auto_rounded,
                          },
                          color: context.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),
                SectionHeader(
                  title: 'Notifications',
                  subtitle: 'GTU results, circulars and exam updates.',
                  actionLabel: 'View all',
                  onAction: () =>
                      Navigator.pushNamed(context, MyRoutes.notifications),
                ),
                AppCard(
                  padding: EdgeInsets.zero,
                  child: ValueListenableBuilder<bool>(
                    valueListenable:
                        GtuNotificationService.instance.permissionGranted,
                    builder:
                        (BuildContext context, bool granted, Widget? child) {
                      return ListTile(
                        leading: AppIcon(
                          granted
                              ? Icons.notifications_active_outlined
                              : Icons.notifications_off_outlined,
                          color: context.muted,
                        ),
                        title: Text(
                          'GTU updates',
                          style: context.tt.titleSmall,
                        ),
                        subtitle: Text(
                          granted
                              ? 'Tap an alert to open the full guide'
                              : 'Permission needed to receive alerts',
                          style: context.tt.bodySmall!.copyWith(
                            color: context.muted,
                          ),
                        ),
                        trailing: Text(
                          granted ? 'On' : 'Off',
                          style: context.tt.bodySmall!.copyWith(
                            color: context.muted,
                          ),
                        ),
                        onTap: () async {
                          final GtuNotificationService service =
                              GtuNotificationService.instance;
                          if (granted) {
                            await service.openSettings();
                            return;
                          }
                          final bool allowed = await service.ensurePermission();
                          if (allowed && _profile != null) {
                            await service.registerToken(_profile!.uid);
                          }
                          await service.checkPermission();
                        },
                      );
                    },
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),
                const SectionHeader(title: 'Support'),
                AppCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: <Widget>[
                      ListTile(
                        leading: AppIcon(
                          Icons.feedback_outlined,
                          color: context.muted,
                        ),
                        title: Text(
                          'Send feedback',
                          style: context.tt.titleSmall,
                        ),
                        subtitle: const Text('Report a broken or missing file'),
                        trailing: const AppIcon(
                          Icons.chevron_right_rounded,
                          size: 20,
                        ),
                        onTap: _sendFeedback,
                      ),
                      const Divider(height: 1),
                      const Divider(height: 1),
                      ListTile(
                        leading: AppIcon(
                          Icons.policy_outlined,
                          color: context.muted,
                        ),
                        title: Text(
                          'Legal & policies',
                          style: context.tt.titleSmall,
                        ),
                        subtitle: const Text('Terms, privacy and more'),
                        trailing: const AppIcon(
                          Icons.chevron_right_rounded,
                          size: 20,
                        ),
                        onTap: () =>
                            Navigator.pushNamed(context, MyRoutes.legal),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: AppIcon(
                          Icons.ios_share_rounded,
                          color: context.muted,
                        ),
                        title: Text(
                          'Share Khudkibook',
                          style: context.tt.titleSmall,
                        ),
                        subtitle: const Text('Help a classmate out'),
                        trailing: const AppIcon(
                          Icons.chevron_right_rounded,
                          size: 20,
                        ),
                        onTap: shareApp,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),
                OutlinedButton.icon(
                  onPressed: _logout,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.danger,
                    side: BorderSide(
                      color: AppColors.danger.withValues(alpha: 0.4),
                    ),
                  ),
                  icon: const AppIcon(Icons.logout_rounded),
                  label: const Text('Sign out'),
                ),
                const SizedBox(height: AppSpacing.lg),
                Center(
                  child: Text(
                    'Khudkibook · v2.0.0',
                    style:
                        context.tt.labelSmall!.copyWith(color: context.muted),
                  ),
                ),
              ],
            ),
    );
  }
}

/// The points, the uploads and the badges of the student, with a way into the
/// contribution tab.
class _ContributionSummary extends StatelessWidget {
  const _ContributionSummary({required this.stats, required this.onOpen});

  final Stream<ContributionStats>? stats;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<ContributionStats>(
      stream: stats,
      builder: (
        BuildContext context,
        AsyncSnapshot<ContributionStats> snapshot,
      ) {
        final ContributionStats value =
            snapshot.data ?? ContributionStats.empty;
        return AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: AppStat(
                      value: '${value.points}',
                      label: 'Points',
                      icon: Icons.star_rounded,
                      valueColor: AppColors.amber,
                    ),
                  ),
                  Expanded(
                    child: AppStat(
                      value: '${value.uploads}',
                      label: 'Uploads',
                      icon: Icons.upload_file_rounded,
                    ),
                  ),
                  Expanded(
                    child: AppStat(
                      value: '${value.badges.length}',
                      label: 'Badges',
                      icon: Icons.workspace_premium_outlined,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: onOpen,
                  icon: const AppIcon(Icons.arrow_forward_rounded, size: 16),
                  label: const Text('Open contribution tab'),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _IdentityCard extends StatelessWidget {
  final UserProfile? profile;
  final AppState state;
  final VoidCallback onEdit;

  const _IdentityCard({
    required this.profile,
    required this.state,
    required this.onEdit,
  });

  @override
  Widget build(BuildContext context) {
    final String name = profile?.username.isNotEmpty == true
        ? profile!.username
        : (state.displayName.isEmpty ? 'Student' : state.displayName);
    final String initials = name.trim().isEmpty
        ? 'S'
        : name.trim().split(RegExp(r'\s+')).take(2).map((p) => p[0]).join();

    return Stack(
      children: <Widget>[
        Container(
          padding: const EdgeInsets.all(AppSpacing.xl),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: context.brandGradient,
            ),
            borderRadius: AppRadius.all(AppRadius.xl),
          ),
          child: Row(
            children: <Widget>[
              Container(
                width: 58,
                height: 58,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.22),
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: Text(
                    initials.toUpperCase(),
                    style: context.tt.titleLarge!.copyWith(color: Colors.white),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.lg),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style:
                          context.tt.titleMedium!.copyWith(color: Colors.white),
                    ),
                    if (profile?.email.isNotEmpty == true)
                      Text(
                        profile!.email,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.tt.bodySmall!.copyWith(
                          color: Colors.white.withValues(alpha: 0.85),
                        ),
                      ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      <String>[
                        if ((profile?.branch ?? state.branch).isNotEmpty)
                          profile?.branch ?? state.branch,
                        if ((profile?.semester ?? state.semester).isNotEmpty)
                          'Sem ${profile?.semester ?? state.semester}',
                      ].join('  ·  '),
                      style: context.tt.labelMedium!.copyWith(
                        color: Colors.white.withValues(alpha: 0.95),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Positioned(
          top: AppSpacing.sm,
          right: AppSpacing.sm,
          child: Material(
            color: Colors.white.withValues(alpha: 0.22),
            shape: const CircleBorder(),
            child: IconButton(
              onPressed: onEdit,
              tooltip: 'Edit profile',
              icon: const AppIcon(Icons.edit_outlined, color: Colors.white),
            ),
          ),
        ),
      ],
    );
  }
}
