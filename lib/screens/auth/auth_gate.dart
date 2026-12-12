import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'package:khudkibook/dropdown.dart';
import 'package:khudkibook/main.dart';
import 'package:khudkibook/models/user_model.dart';
import 'package:khudkibook/screens/auth/login_screen.dart';
import 'package:khudkibook/screens/home/home_screen.dart';
import 'package:khudkibook/services/auth_service.dart';
import 'package:khudkibook/services/catalog_service.dart';
import 'package:khudkibook/theme/app_dimens.dart';
import 'package:khudkibook/theme/context_ext.dart';
import 'package:khudkibook/widgets/app_logo.dart';

class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  final AuthService _authService = AuthService();

  /// The resolution is cached. It used to be created inside `build`, so every
  /// rebuild (including the ones caused by the splash screen) re-read the
  /// profile and the branch catalog from disk.
  Future<_ResolvedAuth?>? _resolution;
  String? _resolutionUid;

  Future<_ResolvedAuth?> _resolveAuth(String uid) async {
    final profile = await _authService.getCurrentUserProfile(uid: uid);
    if (profile == null) return null;
    var slug = profile.branchSlug;
    var urlPrefix = '';
    try {
      final catalog = await CatalogService().loadCatalog();
      urlPrefix = catalog.urlPrefixFor(profile.university, profile.course);
      if (slug.isEmpty && profile.branch.isNotEmpty) {
        slug = catalog.branchSlugByName(profile.branch) ?? '';
      }
    } catch (_) {
      // Fall back to the diploma site defaults below.
    }
    return _ResolvedAuth(
      profile: profile,
      branchSlug: slug,
      urlPrefix: urlPrefix,
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (BuildContext context, AsyncSnapshot<User?> snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const _SplashScreen();
        }
        final User? user = snapshot.data;
        if (user != null) {
          if (_resolutionUid != user.uid) {
            _resolution = null;
            _resolutionUid = user.uid;
          }
          _resolution ??= _resolveAuth(user.uid);
          return FutureBuilder<_ResolvedAuth?>(
            future: _resolution,
            builder: (
              BuildContext context,
              AsyncSnapshot<_ResolvedAuth?> profileSnapshot,
            ) {
              if (profileSnapshot.connectionState == ConnectionState.waiting) {
                return const _SplashScreen();
              }
              final _ResolvedAuth? auth = profileSnapshot.data;
              if (auth == null) return const DropDownPage();
              final UserProfile profile = auth.profile;
              if (!profile.needsCompletion) {
                globalBranch = profile.branch;
                globalSemester = profile.semester;
                final String slug = auth.branchSlug.isNotEmpty
                    ? auth.branchSlug
                    : 'it';
                globalBranchSlug = slug;
                return HomeScreen(
                  branch: profile.branch,
                  branchSlug: slug,
                  semester: profile.semester,
                  urlPrefix: auth.urlPrefix,
                );
              }
              return DropDownPage(initialProfile: profile);
            },
          );
        }
        if (_resolutionUid != null) {
          _resolution = null;
          _resolutionUid = null;
        }
        return const LoginScreen();
      },
    );
  }
}

class _SplashScreen extends StatelessWidget {
  const _SplashScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.canvas,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            const AppLogo(size: 80),
            const SizedBox(height: AppSpacing.xl),
            Text('Khudkibook', style: context.tt.displaySmall),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Loading your library…',
              style: context.tt.bodySmall!.copyWith(color: context.muted),
            ),
            const SizedBox(height: AppSpacing.xl),
            const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2.4),
            ),
          ],
        ),
      ),
    );
  }
}

class _ResolvedAuth {
  final UserProfile profile;
  final String branchSlug;
  final String urlPrefix;

  const _ResolvedAuth({
    required this.profile,
    required this.branchSlug,
    this.urlPrefix = '',
  });
}
